//! Boxes of text in the old dot font, for the stage times (`stage_times.rs`): what the stats
//! panel (F3) was drawn with before it moved to the anti-aliased canvas of `font.rs`
//! (trustno1-coder/VIctory-NVIDIA 3bde49236). A box is a `Shape` of lines and characters,
//! each character a 5x7 glyph, a dot `scale` pixels; it is painted into an upload buffer and
//! copied onto the back buffer, as the panel's was.

use windows::Win32::Graphics::Direct3D12::*;
use windows::Win32::Graphics::Dxgi::Common::*;

use super::font::{colours, glyph};
use super::{Host, transition};

/// A character's dots, and with the space beside and below it.
const GLYPH: (u32, u32) = (5, 7);

const CELL: (u32, u32) = (6, 9);

const RIM: u32 = 3;

const GRAPH: u32 = 16;

const GRAPH_GAP: u32 = 3;

/// The texts are put into one of these in turn: the card reads the others,
/// at most half a second old.
const UPLOADS: usize = 4;

/// A box's characters in a line, and lines.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(super) struct Shape {
    columns: u32,
    lines: u32,
    /// Graphs under the lines ([`GRAPHS`]).
    graphs: u32,
}

impl Shape {
    /// A box of text alone: `columns` characters a line, `lines` lines, no
    /// graphs (the stage times, `stage_times.rs`).
    pub(super) const fn text(columns: u32, lines: u32) -> Shape {
        Shape { columns, lines, graphs: 0 }
    }
}

/// The height in pixels of the top `lines` lines of a text box with its rim,
/// a dot being `scale` pixels: what [`Buffers::copy_high`] copies of a box
/// whose lower lines are empty.
pub(super) const fn lines_high(lines: u32, scale: u32) -> u32 {
    (lines * CELL.1 + 2 * RIM) * scale
}

/// The box's size in pixels, a dot being `scale` of them each way.
const fn size(shape: Shape, scale: u32) -> (u32, u32) {
    (
        (shape.columns * CELL.0 + 2 * RIM) * scale,
        (shape.lines * CELL.1 + shape.graphs * (GRAPH + GRAPH_GAP) + 2 * RIM) * scale,
    )
}

/// Pixels to a dot for a picture that high: a 720-line screenshot of it
/// shows one and a third.
pub(super) fn scale(height: u32) -> u32 {
    (height / 540).max(1)
}

/// Whether a dot of the picture of `lines` and `graphs` is white.
fn lit(lines: &[String], graphs: &[Vec<f32>], shape: Shape, x: u32, y: u32) -> bool {
    let (Some(x), Some(y)) = (x.checked_sub(RIM), y.checked_sub(RIM)) else {
        return false;
    };
    if let Some(below) = y.checked_sub(shape.lines * CELL.1) {
        return graph_lit(graphs, shape, x, below);
    }
    if x % CELL.0 >= GLYPH.0 || y % CELL.1 >= GLYPH.1 || x / CELL.0 >= shape.columns {
        return false;
    }
    let Some(&c) = lines.get((y / CELL.1) as usize).and_then(|l| l.as_bytes().get((x / CELL.0) as usize)) else {
        return false;
    };
    (glyph(c.to_ascii_uppercase())[(y % CELL.1) as usize] >> (GLYPH.0 - 1 - x % CELL.0)) & 1 != 0
}

/// Whether a dot `below` the lines, `x` across, is white: a bar as high as
/// the sample in its column (0 to 1 of the graph's scale), and a dotted line
/// at the bottom of each graph.
fn graph_lit(graphs: &[Vec<f32>], shape: Shape, x: u32, below: u32) -> bool {
    let (i, within) = ((below / (GRAPH + GRAPH_GAP)) as usize, below % (GRAPH + GRAPH_GAP));
    let width = shape.columns * CELL.0;
    if i >= shape.graphs as usize || within >= GRAPH || x >= width {
        return false;
    }
    if within == GRAPH - 1 {
        return x % 2 == 0;
    }
    let Some(samples) = graphs.get(i) else {
        return false;
    };
    // The newest on the right.
    let back = (width - 1 - x) as usize;
    let Some(&value) = samples.len().checked_sub(1 + back).and_then(|k| samples.get(k)) else {
        return false;
    };
    let high = (value.clamp(0.0, 1.0) * (GRAPH - 1) as f32).round() as u32;
    within + high >= GRAPH - 1
}

/// The box as rows of `pitch` bytes.
fn painted(lines: &[String], graphs: &[Vec<f32>], shape: Shape, scale: u32, colours: [&[u8]; 2], pitch: usize) -> Vec<u8> {
    let (width, height) = size(shape, scale);
    let bytes = colours[0].len();
    let mut out = vec![0; pitch * height as usize];
    for y in 0..height / scale {
        let top = pitch * (y * scale) as usize;
        for x in 0..width / scale {
            let colour = colours[usize::from(lit(lines, graphs, shape, x, y))];
            for i in 0..scale {
                let at = top + (x * scale + i) as usize * bytes;
                out[at..at + bytes].copy_from_slice(colour);
            }
        }
        for i in 1..scale as usize {
            out.copy_within(top..top + pitch, top + i * pitch);
        }
    }
    out
}

/// Show the applied mode and, when the backend reports it, the last present count.
pub(super) fn generated(fps: f64, reading: crate::streamline::FramegenReading) -> String {
    use crate::streamline::FramegenReading;
    match reading {
        FramegenReading::Off => "FRAME GEN OFF".to_owned(),
        FramegenReading::Dlss(None) => "FRAME GEN ON  WAITING FOR PRESENT".to_owned(),
        FramegenReading::Dlss(Some(per)) => {
            format!("FRAME GEN ON {per}X  SHOWN {:.1} FPS", fps * f64::from(per))
        }
        FramegenReading::Fsr => "FSR 3 FRAME GEN ON  TARGET 2X".to_owned(),
    }
}

/// The buffers of a box that size and format.
pub(super) struct Buffers {
    shape: Shape,
    format: DXGI_FORMAT,
    scale: u32,
    pitch: u32,
    uploads: Vec<(ID3D12Resource, *mut u8)>,
    card: ID3D12Resource,
    /// The upload written last.
    turn: usize,
    /// It is not in the card's buffer yet.
    fresh: bool,
}

// SAFETY: free-threaded resources, and memory only written under the presenter's lock.
unsafe impl Send for Buffers {}

impl Buffers {
    /// The swap chain format and pixels to a dot these were made for.
    pub(super) fn made_for(&self) -> (DXGI_FORMAT, u32) {
        (self.format, self.scale)
    }

    pub(super) fn new(host: &Host, shape: Shape, format: DXGI_FORMAT, scale: u32) -> Option<Buffers> {
        let (width, height) = size(shape, scale);
        let pitch = (width * colours(format)?[0].len() as u32).next_multiple_of(256);
        let bytes = u64::from(pitch) * u64::from(height);
        let uploads = (0..UPLOADS).map(|_| host.upload_buffer(bytes)).collect::<Option<Vec<_>>>()?;
        let heap = D3D12_HEAP_PROPERTIES {
            Type: D3D12_HEAP_TYPE_DEFAULT,
            ..Default::default()
        };
        let desc = D3D12_RESOURCE_DESC {
            Dimension: D3D12_RESOURCE_DIMENSION_BUFFER,
            Width: bytes,
            Height: 1,
            DepthOrArraySize: 1,
            MipLevels: 1,
            SampleDesc: DXGI_SAMPLE_DESC { Count: 1, Quality: 0 },
            Layout: D3D12_TEXTURE_LAYOUT_ROW_MAJOR,
            ..Default::default()
        };
        let mut card: Option<ID3D12Resource> = None;
        // SAFETY: plain creation of a buffer.
        unsafe {
            host.device
                .CreateCommittedResource(&heap, D3D12_HEAP_FLAG_NONE, &desc, D3D12_RESOURCE_STATE_COMMON, None, &mut card)
                .ok()?;
        }
        Some(Buffers { shape, format, scale, pitch, uploads, card: card?, turn: 0, fresh: false })
    }

    pub(super) fn write(&mut self, lines: &[String], graphs: &[Vec<f32>]) {
        let Some(colours) = colours(self.format) else { return };
        let picture = painted(lines, graphs, self.shape, self.scale, colours, self.pitch as usize);
        self.turn = (self.turn + 1) % UPLOADS;
        // SAFETY: a mapped upload buffer of the picture's size, which the card read a second or more ago.
        unsafe { std::ptr::copy_nonoverlapping(picture.as_ptr(), self.uploads[self.turn].1, picture.len()) };
        self.fresh = true;
    }

    /// Records the copy onto `back` (of `width` x `height`, in the state to be copied
    /// into), its upper left corner at `at`, of the top `high` pixels of the box at most: a box
    /// made for more lines than it holds now is copied down to its last line
    /// and rim ([`lines_high`]), the rest of the picture left alone.
    pub(super) fn copy_high(
        &mut self,
        list: &ID3D12GraphicsCommandList,
        back: &ID3D12Resource,
        at: (u32, u32),
        (width, height): (u32, u32),
        high: u32,
    ) {
        let (w, full) = size(self.shape, self.scale);
        let h = full.min(high);
        if at.0 >= width || at.1 >= height || h == 0 {
            return;
        }
        // SAFETY: an open list and live resources; the box lies within both.
        unsafe {
            if std::mem::take(&mut self.fresh) {
                list.CopyResource(&self.card, &self.uploads[self.turn].0);
                crate::barstat::rb(list, &[transition(&self.card, D3D12_RESOURCE_STATE_COPY_DEST, D3D12_RESOURCE_STATE_COPY_SOURCE)]);
            }
            let from = D3D12_TEXTURE_COPY_LOCATION {
                pResource: std::mem::transmute_copy(&self.card),
                Type: D3D12_TEXTURE_COPY_TYPE_PLACED_FOOTPRINT,
                Anonymous: D3D12_TEXTURE_COPY_LOCATION_0 {
                    PlacedFootprint: D3D12_PLACED_SUBRESOURCE_FOOTPRINT {
                        Offset: 0,
                        Footprint: D3D12_SUBRESOURCE_FOOTPRINT {
                            Format: self.format,
                            Width: w,
                            Height: h,
                            Depth: 1,
                            RowPitch: self.pitch,
                        },
                    },
                },
            };
            let to = D3D12_TEXTURE_COPY_LOCATION {
                pResource: std::mem::transmute_copy(back),
                Type: D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX,
                Anonymous: D3D12_TEXTURE_COPY_LOCATION_0 { SubresourceIndex: 0 },
            };
            let part = D3D12_BOX { left: 0, top: 0, front: 0, right: w.min(width - at.0), bottom: h.min(height - at.1), back: 1 };
            list.CopyTextureRegion(&to, at.0, at.1, 0, &from, Some(&part));
        }
    }
}
