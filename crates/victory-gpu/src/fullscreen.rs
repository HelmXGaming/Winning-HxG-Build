//! Borderless fullscreen for the window the title is presented in: F11 or Alt+Enter switches
//! between the window and the whole monitor it is on, while one of this process's windows is in
//! front. `VICTORY_FULLSCREEN=1` starts fullscreen.
//!
//! The picture keeps its proportions: the title's window takes the largest rectangle of its own
//! shape that fits the monitor, centred, and a black window of ours fills the monitor behind it
//! (16:9 on a 16:10 screen: bars above and below). The taskbar is told the window is fullscreen.
//! The swap chain stays windowed (flip model, scaled to the window), so nothing is made again and
//! the overlay still composes above it. `VICTORY_FULLSCREEN_STRETCH=1`: fill the monitor instead.

use windows_sys::Win32::Foundation::{HWND, LPARAM, LRESULT, RECT, WPARAM};
use windows_sys::Win32::Graphics::Gdi::{
    BLACK_BRUSH, GetMonitorInfoW, GetStockObject, HBRUSH, MONITOR_DEFAULTTONEAREST, MONITORINFO, MonitorFromWindow,
};
use windows_sys::Win32::System::LibraryLoader::GetModuleHandleW;
use windows_sys::Win32::System::Threading::GetCurrentProcessId;
use windows_sys::Win32::UI::HiDpi::{DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2, SetThreadDpiAwarenessContext};
use windows_sys::Win32::UI::Input::KeyboardAndMouse::GetAsyncKeyState;
use windows_sys::Win32::UI::WindowsAndMessaging::*;

const VK_RETURN: i32 = 0x0D;
const VK_MENU: i32 = 0x12;
const VK_F11: i32 = 0x7A;
/// Window styles taken away while fullscreen.
const FRAME: u32 = WS_CAPTION | WS_THICKFRAME | WS_SYSMENU | WS_MINIMIZEBOX | WS_MAXIMIZEBOX;

/// Watches the keys for `game` on a thread of its own; `shape` is the picture's size (the swap
/// chain's), whose proportions fullscreen keeps.
pub(crate) fn start(game: HWND, shape: (u32, u32)) {
    static ONCE: std::sync::Once = std::sync::Once::new();
    let at = game as usize;
    ONCE.call_once(|| {
        let _ = std::thread::Builder::new().name("victory-fullscreen".into()).spawn(move || run(at as HWND, shape));
    });
}

fn ours(window: HWND) -> bool {
    if window.is_null() {
        return false;
    }
    let mut process = 0;
    // SAFETY: a plain query.
    unsafe { GetWindowThreadProcessId(window, &mut process) };
    // SAFETY: a plain query.
    process == unsafe { GetCurrentProcessId() }
}

/// What fullscreen changed, to put back.
struct Saved {
    style: isize,
    place: RECT,
}

struct State {
    game: HWND,
    backdrop: HWND,
    saved: Option<Saved>,
    stretch: bool,
    shape: (u32, u32),
}

fn run(game: HWND, shape: (u32, u32)) {
    // SAFETY: this thread's own awareness: monitor sizes and places in the screen's pixels.
    unsafe { SetThreadDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2) };
    let flag = |name| std::env::var(name).is_ok_and(|v| v.trim() == "1");
    let mut state = State { game, backdrop: backdrop(), saved: None, stretch: flag("VICTORY_FULLSCREEN_STRETCH"), shape };
    if flag("VICTORY_FULLSCREEN") {
        state.switch();
    }
    let (mut held, mut front) = (false, std::ptr::null_mut());
    loop {
        std::thread::sleep(std::time::Duration::from_millis(40));
        // SAFETY: plain window calls on this thread's queue and windows of this process.
        unsafe {
            let mut msg = std::mem::zeroed::<MSG>();
            while PeekMessageW(&mut msg, std::ptr::null_mut(), 0, 0, PM_REMOVE) != 0 {
                TranslateMessage(&msg);
                DispatchMessageW(&msg);
            }
            if IsWindow(game) == 0 {
                if !state.backdrop.is_null() {
                    DestroyWindow(state.backdrop);
                }
                return;
            }
            let down = |vk| GetAsyncKeyState(vk) < 0;
            let pressed = down(VK_F11) || (down(VK_MENU) && down(VK_RETURN));
            let now = GetForegroundWindow();
            // Edge-triggered: acts on the press, not the hold.
            if pressed && !held && ours(now) {
                state.switch();
            }
            held = pressed;
            // Keep the backdrop right behind the title's window when it comes to the front,
            // and out of sight while the window is minimized.
            if state.saved.is_some() && !state.backdrop.is_null() && now != front {
                if IsIconic(game) != 0 {
                    ShowWindow(state.backdrop, SW_HIDE);
                } else if now == game {
                    SetWindowPos(state.backdrop, game, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_SHOWWINDOW);
                }
            }
            front = now;
        }
    }
}

extern "system" fn backdrop_proc(hwnd: HWND, msg: u32, wp: WPARAM, lp: LPARAM) -> LRESULT {
    // SAFETY: the default handling for our window.
    unsafe {
        match msg {
            // A click on a bar gives the title's window the focus, not ours.
            WM_MOUSEACTIVATE => MA_NOACTIVATE as LRESULT,
            _ => DefWindowProcW(hwnd, msg, wp, lp),
        }
    }
}

/// The black window behind the title's while fullscreen (hidden otherwise).
fn backdrop() -> HWND {
    let class: Vec<u16> = "VictoryFullscreenBackdrop\0".encode_utf16().collect();
    // SAFETY: a class and a window of this thread.
    unsafe {
        let instance = GetModuleHandleW(std::ptr::null());
        let wc = WNDCLASSW {
            style: 0,
            lpfnWndProc: Some(backdrop_proc),
            cbClsExtra: 0,
            cbWndExtra: 0,
            hInstance: instance,
            hIcon: std::ptr::null_mut(),
            hCursor: LoadCursorW(std::ptr::null_mut(), IDC_ARROW),
            hbrBackground: GetStockObject(BLACK_BRUSH) as HBRUSH,
            lpszMenuName: std::ptr::null(),
            lpszClassName: class.as_ptr(),
        };
        RegisterClassW(&wc);
        CreateWindowExW(
            WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE,
            class.as_ptr(),
            class.as_ptr(),
            WS_POPUP,
            0,
            0,
            1,
            1,
            std::ptr::null_mut(),
            std::ptr::null_mut(),
            instance,
            std::ptr::null(),
        )
    }
}

/// The largest `width` x `height`-shaped rectangle inside `area`, centred.
fn fit(area: &RECT, width: i32, height: i32) -> RECT {
    let (aw, ah) = (area.right - area.left, area.bottom - area.top);
    if width <= 0 || height <= 0 {
        return *area;
    }
    let (w, h) = if i64::from(aw) * i64::from(height) > i64::from(ah) * i64::from(width) {
        ((i64::from(ah) * i64::from(width) / i64::from(height)) as i32, ah)
    } else {
        (aw, (i64::from(aw) * i64::from(height) / i64::from(width)) as i32)
    };
    let left = area.left + (aw - w) / 2;
    let top = area.top + (ah - h) / 2;
    RECT { left, top, right: left + w, bottom: top + h }
}

/// Tells the taskbar to stay behind `window` while it is in front (or no longer).
fn mark_fullscreen(window: HWND, on: bool) {
    use windows::Win32::System::Com::{CLSCTX_INPROC_SERVER, COINIT_APARTMENTTHREADED, CoCreateInstance, CoInitializeEx};
    use windows::Win32::UI::Shell::{ITaskbarList2, TaskbarList};
    // SAFETY: COM on this thread; a window of this process.
    unsafe {
        let _ = CoInitializeEx(None, COINIT_APARTMENTTHREADED);
        if let Ok(list) = CoCreateInstance::<_, ITaskbarList2>(&TaskbarList, None, CLSCTX_INPROC_SERVER) {
            if list.HrInit().is_ok() {
                let _ = list.MarkFullscreenWindow(windows::Win32::Foundation::HWND(window), on);
            }
        }
    }
}

impl State {
    fn switch(&mut self) {
        let game = self.game;
        // SAFETY: windows of this process; style and place changes only.
        unsafe {
            match self.saved.take() {
                None => {
                    let style = GetWindowLongPtrW(game, GWL_STYLE);
                    let mut place = std::mem::zeroed::<RECT>();
                    GetWindowRect(game, &mut place);
                    let mut monitor = std::mem::zeroed::<MONITORINFO>();
                    monitor.cbSize = size_of::<MONITORINFO>() as u32;
                    if GetMonitorInfoW(MonitorFromWindow(game, MONITOR_DEFAULTTONEAREST), &mut monitor) == 0 {
                        tracing::warn!("fullscreen: no monitor information");
                        return;
                    }
                    let m = monitor.rcMonitor;
                    let to = if self.stretch { m } else { fit(&m, self.shape.0 as i32, self.shape.1 as i32) };
                    let whole = (to.left, to.top, to.right, to.bottom) == (m.left, m.top, m.right, m.bottom);
                    if !self.backdrop.is_null() && !whole {
                        SetWindowPos(
                            self.backdrop,
                            HWND_TOP,
                            m.left,
                            m.top,
                            m.right - m.left,
                            m.bottom - m.top,
                            SWP_NOACTIVATE | SWP_SHOWWINDOW,
                        );
                    }
                    SetWindowLongPtrW(game, GWL_STYLE, (style & !(FRAME as isize)) | WS_POPUP as isize);
                    SetWindowPos(
                        game,
                        HWND_TOP,
                        to.left,
                        to.top,
                        to.right - to.left,
                        to.bottom - to.top,
                        SWP_FRAMECHANGED | SWP_NOOWNERZORDER | SWP_SHOWWINDOW,
                    );
                    SetForegroundWindow(game);
                    mark_fullscreen(game, true);
                    self.saved = Some(Saved { style, place });
                    tracing::info!(
                        monitor = ?(m.right - m.left, m.bottom - m.top),
                        picture = ?(to.right - to.left, to.bottom - to.top),
                        "fullscreen (F11 or Alt+Enter: window)"
                    );
                }
                Some(Saved { style, place }) => {
                    mark_fullscreen(game, false);
                    if !self.backdrop.is_null() {
                        ShowWindow(self.backdrop, SW_HIDE);
                    }
                    SetWindowLongPtrW(game, GWL_STYLE, style);
                    SetWindowPos(
                        game,
                        std::ptr::null_mut(),
                        place.left,
                        place.top,
                        place.right - place.left,
                        place.bottom - place.top,
                        SWP_FRAMECHANGED | SWP_NOZORDER | SWP_NOOWNERZORDER | SWP_SHOWWINDOW,
                    );
                    tracing::info!("windowed (F11 or Alt+Enter: fullscreen)");
                }
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_wide_picture_on_a_taller_screen_gets_bars_above_and_below() {
        let screen = RECT { left: 0, top: 0, right: 2560, bottom: 1600 };
        let r = fit(&screen, 1920, 1080);
        assert_eq!((r.left, r.top, r.right, r.bottom), (0, 80, 2560, 1520));
    }

    #[test]
    fn a_picture_of_the_screens_shape_fills_it() {
        let screen = RECT { left: -1920, top: 0, right: 0, bottom: 1080 };
        let r = fit(&screen, 1280, 720);
        assert_eq!((r.left, r.top, r.right, r.bottom), (-1920, 0, 0, 1080));
    }
}
