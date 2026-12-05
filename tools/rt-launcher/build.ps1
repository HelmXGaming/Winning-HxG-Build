# Builds "Winning Launcher.exe" from RtLauncher.cs with the C# compiler of the .NET Framework that comes with
# Windows (no downloads). Its icon: -Logo <image> (a logo on a white background, as PNG, JPG or BMP; the
# white around it is taken away and it is centred on a square), else a green V drawn here (the repository
# holds no binary files, so a logo is given from outside it).
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\rt-launcher\build.ps1 [-Out <folder>] [-Logo <image>]
# The exe goes into -Out (default: the repository's root, beside "Winning Launcher.ps1").
param([string]$Out = '', [string]$Logo = '')
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
if (-not $Out) { $Out = (Resolve-Path (Join-Path $here '..\..')).Path }
New-Item -ItemType Directory -Force $Out | Out-Null
$csc = Join-Path ([Runtime.InteropServices.RuntimeEnvironment]::GetRuntimeDirectory()) 'csc.exe'
if (-not (Test-Path -LiteralPath $csc)) { throw "The .NET Framework C# compiler was not found ($csc)." }

# ---- the icon: a dark rounded square with a green V, at 16, 24, 32, 48 and 256 pixels (PNG images in an .ico) ----
Add-Type -AssemblyName System.Drawing
function New-IconImage([int]$size) {
  $bmp = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'; $g.Clear([System.Drawing.Color]::Transparent)
  $r = [Math]::Max(2, [int]($size * 0.2)); $d = 2 * $r; $e = $size - 1
  $path = New-Object System.Drawing.Drawing2D.GraphicsPath
  $path.AddArc(0, 0, $d, $d, 180, 90); $path.AddArc($e - $d, 0, $d, $d, 270, 90)
  $path.AddArc($e - $d, $e - $d, $d, $d, 0, 90); $path.AddArc(0, $e - $d, $d, $d, 90, 90); $path.CloseFigure()
  $g.FillPath((New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(30, 33, 38))), $path)
  # The V as two strokes, thick enough to read at 16 pixels.
  $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(118, 185, 0), [single][Math]::Max(2.0, $size * 0.14))
  $pen.StartCap = 'Round'; $pen.EndCap = 'Round'; $pen.LineJoin = 'Round'
  $top = [single]($size * 0.24); $bottom = [single]($size * 0.76); $left = [single]($size * 0.26); $right = [single]($size * 0.74); $mid = [single]($size * 0.5)
  $g.DrawLines($pen, [System.Drawing.PointF[]]@((New-Object System.Drawing.PointF($left, $top)), (New-Object System.Drawing.PointF($mid, $bottom)), (New-Object System.Drawing.PointF($right, $top))))
  $g.Dispose()
  $ms = New-Object IO.MemoryStream
  $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
  , $ms.ToArray()
}
# A logo given with -Logo: the white connected to its edges made transparent (the anti-aliased edge
# pixels given the alpha their darkness says, so no white fringe shows on a dark taskbar), cut to the
# logo, and centred on a square at each size.
if ($Logo) {
  Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
public static class LogoCut {
    public static Bitmap Cut(string path) {
        Bitmap src;
        using (Bitmap loaded = new Bitmap(path)) {
            src = new Bitmap(loaded.Width, loaded.Height, PixelFormat.Format32bppArgb);
            using (Graphics g = Graphics.FromImage(src)) { g.DrawImage(loaded, 0, 0, loaded.Width, loaded.Height); }
        }
        int w = src.Width, h = src.Height;
        BitmapData d = src.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
        int[] px = new int[w * h];
        Marshal.Copy(d.Scan0, px, 0, px.Length);
        bool[] outside = new bool[w * h];
        Queue<int> q = new Queue<int>();
        for (int x = 0; x < w; x++) { Seed(px, outside, q, x); Seed(px, outside, q, (h - 1) * w + x); }
        for (int y = 0; y < h; y++) { Seed(px, outside, q, y * w); Seed(px, outside, q, y * w + w - 1); }
        while (q.Count > 0) {
            int i = q.Dequeue(), x = i % w, y = i / w;
            if (x > 0) Seed(px, outside, q, i - 1);
            if (x < w - 1) Seed(px, outside, q, i + 1);
            if (y > 0) Seed(px, outside, q, i - w);
            if (y < h - 1) Seed(px, outside, q, i + w);
        }
        int minX = w, minY = h, maxX = -1, maxY = -1;
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int i = y * w + x;
                if (outside[i]) { px[i] = 0; continue; }
                // An edge pixel (beside the white taken away): as much of it is logo as it is darker than white.
                bool edge = (x > 0 && outside[i - 1]) || (x < w - 1 && outside[i + 1]) || (y > 0 && outside[i - w]) || (y < h - 1 && outside[i + w]);
                if (edge) {
                    int l = Light(px[i]);
                    if (l > 140) {
                        double a = Math.Max(0.0, Math.Min(1.0, (255 - l) / 215.0));
                        px[i] = ((int)(a * 255) << 24) | (px[i] & 0xFFFFFF);
                    }
                }
                if (x < minX) minX = x;
                if (x > maxX) maxX = x;
                if (y < minY) minY = y;
                if (y > maxY) maxY = y;
            }
        }
        Marshal.Copy(px, 0, d.Scan0, px.Length);
        src.UnlockBits(d);
        Bitmap cut = src.Clone(new Rectangle(minX, minY, maxX - minX + 1, maxY - minY + 1), PixelFormat.Format32bppArgb);
        src.Dispose();
        return cut;
    }
    static int Light(int c) { return Math.Min((c >> 16) & 255, Math.Min((c >> 8) & 255, c & 255)); }
    static void Seed(int[] px, bool[] outside, Queue<int> q, int i) {
        if (!outside[i] && Light(px[i]) >= 232) { outside[i] = true; q.Enqueue(i); }
    }
}
'@
  $script:logoArt = [LogoCut]::Cut((Resolve-Path -LiteralPath $Logo).Path)
  function New-IconImage([int]$size) {
    $bmp = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'; $g.SmoothingMode = 'AntiAlias'
    $g.Clear([System.Drawing.Color]::Transparent)
    $art = $script:logoArt
    $scale = [Math]::Min($size / $art.Width, $size / $art.Height)
    $w = [single]($art.Width * $scale); $h = [single]($art.Height * $scale)
    $g.DrawImage($art, [single](($size - $w) / 2), [single](($size - $h) / 2), $w, $h)
    $g.Dispose()
    $ms = New-Object IO.MemoryStream
    $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
    , $ms.ToArray()
  }
}
$sizes = 16, 24, 32, 48, 256
$images = @(foreach ($s in $sizes) { , (New-IconImage $s) })
# (Testing: the 256-pixel image, to look at.)
if ($env:RT_LAUNCHER_ICON_PREVIEW) { [IO.File]::WriteAllBytes($env:RT_LAUNCHER_ICON_PREVIEW, $images[-1]) }
$ico = Join-Path ([IO.Path]::GetTempPath()) "rt-launcher-$PID.ico"
$w = New-Object IO.BinaryWriter([IO.File]::Create($ico))
try {
  $w.Write([UInt16]0); $w.Write([UInt16]1); $w.Write([UInt16]$sizes.Count)
  $offset = 6 + 16 * $sizes.Count
  for ($i = 0; $i -lt $sizes.Count; $i++) {
    $s = $sizes[$i]; $png = $images[$i]
    $w.Write([byte]($s % 256)); $w.Write([byte]($s % 256)); $w.Write([byte]0); $w.Write([byte]0)
    $w.Write([UInt16]1); $w.Write([UInt16]32); $w.Write([UInt32]$png.Length); $w.Write([UInt32]$offset)
    $offset += $png.Length
  }
  foreach ($png in $images) { $w.Write($png) }
} finally { $w.Dispose() }

# ---- the exe ----
$exePath = Join-Path $Out 'Winning Launcher.exe'
& $csc /nologo /target:exe /platform:x64 /optimize+ "/win32icon:$ico" "/out:$exePath" (Join-Path $here 'RtLauncher.cs')
$code = $LASTEXITCODE
Remove-Item -LiteralPath $ico -ErrorAction SilentlyContinue
if ($code -ne 0) { throw "csc failed ($code)" }
"built $exePath ($((Get-Item -LiteralPath $exePath).Length) bytes)"
