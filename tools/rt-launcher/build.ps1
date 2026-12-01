# Builds "RT Launcher.exe" from RtLauncher.cs with the C# compiler of the .NET Framework that comes with
# Windows (no downloads), and draws its icon here (the repository holds no binary files).
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\rt-launcher\build.ps1 [-Out <folder>]
# The exe goes into -Out (default: the repository's root, beside "RT Launcher.ps1").
param([string]$Out = '')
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
$sizes = 16, 24, 32, 48, 256
$images = @(foreach ($s in $sizes) { , (New-IconImage $s) })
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
$exePath = Join-Path $Out 'RT Launcher.exe'
& $csc /nologo /target:exe /platform:x64 /optimize+ "/win32icon:$ico" "/out:$exePath" (Join-Path $here 'RtLauncher.cs')
$code = $LASTEXITCODE
Remove-Item -LiteralPath $ico -ErrorAction SilentlyContinue
if ($code -ne 0) { throw "csc failed ($code)" }
"built $exePath ($((Get-Item -LiteralPath $exePath).Length) bytes)"
