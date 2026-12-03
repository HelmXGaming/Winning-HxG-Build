# Winning - HxG Build launcher with graphics presets, fitted to the PC's graphics card.
# Start it with "Winning Launcher.cmd" (double-click): a window to pick the preset, the game folder and the
# performance report, then Play (or Precompile, then play). The game itself runs in the console window.
#
# - Runs the exe built from Kemerd's VIctory-NVIDIA-RT source (target\release\victory.exe), through its own
#   `victory play`, so the F1 menu works (LIVE items change at once, the rest with SAVE AND RESTART NOW).
# - Its own folder %LOCALAPPDATA%\victory-nvidia-rt (saves, caches, logs, F1 settings); the Victory and
#   Neptune launchers' folders are never written.
# - DLSS and frame generation: NVIDIA's signed Streamline files, used where they are (VICTORY_STREAMLINE_DIR,
#   or Cyberpunk 2077's), else `victory play` looks for nvidia-sdk and offers NVIDIA's download.
# - The game: the folder picked in the window (checked, kept in game-dir.txt), else VICTORY_GAME_DIR, else
#   victory.toml's game_dir.
# Measured at the prison window on an RTX 5070 Laptop (12 GB): Recommended about 18 fps rendered / 36 shown.
# -DryRun: show the command, start nothing. -TestHome: another folder for everything (testing a fresh install).
# Testing the window: RT_LAUNCHER_TEST_SHOT=<png> saves a picture of it, RT_LAUNCHER_TEST_PRESET=<name>
# picks a preset, RT_LAUNCHER_TEST_ACTION=play|warm|close presses that button once it is shown.
param([switch]$DryRun, [string]$TestHome = '')
$ErrorActionPreference = 'Stop'

# The console window hides while the launcher's window is up, and comes back for the game.
Add-Type -Namespace RtLauncher -Name Console -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern System.IntPtr GetConsoleWindow();
[DllImport("user32.dll")] public static extern bool ShowWindow(System.IntPtr hWnd, int nCmdShow);
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
'@
function Show-Console([bool]$on) {
  $h = [RtLauncher.Console]::GetConsoleWindow()
  if ($h -ne [IntPtr]::Zero) { [void][RtLauncher.Console]::ShowWindow($h, $(if ($on) { 5 } else { 0 })) }
}

# Whatever goes wrong is shown, and the window waits, instead of closing at once.
trap {
  Show-Console $true
  Write-Host ''
  Write-Host "The launcher stopped: $($_.Exception.Message)" -ForegroundColor Red
  Write-Host "  at line $($_.InvocationInfo.ScriptLineNumber): $($_.InvocationInfo.Line.Trim())" -ForegroundColor DarkGray
  Read-Host 'Enter to close' | Out-Null
  exit 3   # shown already: Winning Launcher.cmd does not wait again
}
$root = $PSScriptRoot
# Joins two parts of a path as text. (Join-Path fails when the path names a drive this PC does not have,
# such as a D: folder on a PC with only C:.)
function Join-Any([string]$a, [string]$b) { [IO.Path]::Combine($a, $b) }
# victory.exe beside this file (the release zip), else the one built in this folder.
$exe = Join-Any $root 'victory.exe'
if (-not (Test-Path -LiteralPath $exe)) { $exe = Join-Any $root 'target\release\victory.exe' }
$sl = 'D:\Games\Steam\steamapps\common\Cyberpunk 2077\bin\x64'
$userSl = $env:VICTORY_STREAMLINE_DIR
$home2 = if ($TestHome) { $TestHome } else { Join-Any $env:LOCALAPPDATA 'victory-nvidia-rt' }
$cache = Join-Any $home2 'cache'
$data = Join-Any $home2 'data'
$lastFile = Join-Any $home2 'launcher-last.json'
$testCache = Join-Any $env:LOCALAPPDATA 'victory-smoke\nvidia-rt-cache'
$testSave = Join-Any $env:LOCALAPPDATA 'victory-smoke\nvidia-rt-x-perf-fg2\data'
$victoryData = Join-Any $env:LOCALAPPDATA 'victory\data'

function Stop-WithMessage([string]$text) { Show-Console $true; Write-Host $text -ForegroundColor Red; Read-Host 'Enter to exit' | Out-Null; exit 3 }
if (-not (Test-Path -LiteralPath $exe)) { Stop-WithMessage "Not built: $exe" }
if (-not $DryRun -and -not $TestHome -and (Get-Process victory -ErrorAction SilentlyContinue)) { Stop-WithMessage 'Victory is already running. Close it first.' }

# ---- the game's folder (your own dump, with game_scarlett_master.exe) ----
$gameDirFile = Join-Any $home2 'game-dir.txt'
function Get-ConfigGameDir([string]$program, [string]$folder) {
  if (-not (Test-Path -LiteralPath $program)) { return $null }
  Push-Location -LiteralPath $folder
  try { $m = (& $program config 2>$null) | Select-String '^game_dir\s*:\s*(.+)$' | Select-Object -First 1 } finally { Pop-Location }
  if ($m -and $m.Matches[0].Groups[1].Value -notmatch '^\(') { $m.Matches[0].Groups[1].Value.Trim() } else { $null }
}
$isGame = { param($d) $d -and (Test-Path -LiteralPath (Join-Any $d 'game_scarlett_master.exe') -PathType Leaf) }
# What a complete dump has: the game's exe, its archives (shaders.rpf is what precompiling translates) and folders.
$gameFiles = @('game_scarlett_master.exe', 'common.rpf', 'data.rpf', 'shaders.rpf', 'script.rpf', 'textures.rpf',
               'levels.rpf', 'anim.rpf', 'audio.rpf', 'movies.rpf', 'packs.rpf', 'navmeshes.rpf', 'MicrosoftGame.Config')
$gameFolders = @('data', 'pack')
# Checks a game folder; returns its problems (none = good).
function Test-GameDir([string]$d) {
  $p = @()
  if (-not $d) { return @('no folder chosen') }
  if (-not (Test-Path -LiteralPath $d -PathType Container)) { return @("the folder does not exist: $d") }
  foreach ($f in $gameFiles) {
    $item = Get-Item -LiteralPath (Join-Any $d $f) -ErrorAction SilentlyContinue
    if (-not $item -or $item.PSIsContainer) { $p += "missing $f" } elseif ($item.Length -eq 0) { $p += "$f is empty (copy or extract it again)" }
  }
  foreach ($f in $gameFolders) { if (-not (Test-Path -LiteralPath (Join-Any $d $f) -PathType Container)) { $p += "missing the $f folder" } }
  return $p
}
# A folder picked one or two levels too high: the game folders below it.
function Find-GameDirBelow([string]$d) {
  if (-not $d -or -not (Test-Path -LiteralPath $d -PathType Container)) { return @() }
  @(Get-ChildItem -LiteralPath $d -Directory -ErrorAction SilentlyContinue | ForEach-Object {
      $_.FullName; Get-ChildItem -LiteralPath $_.FullName -Directory -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName } } |
    Where-Object { & $isGame $_ })
}
function Save-GameDir([string]$d) {
  New-Item -ItemType Directory -Force $home2 | Out-Null
  Set-Content -LiteralPath $gameDirFile -Value $d -Encoding utf8
}
# Where the game is: the folder chosen before (game-dir.txt), else VICTORY_GAME_DIR, else victory.toml's
# game_dir here, else a Victory set-up beside this one; else none yet (the window asks for it).
$gameDir = $null
if (Test-Path -LiteralPath $gameDirFile) { $gameDir = [string](Get-Content -LiteralPath $gameDirFile -TotalCount 1) ; if ($gameDir) { $gameDir = $gameDir.Trim() } }
if (-not (& $isGame $gameDir)) { $gameDir = $env:VICTORY_GAME_DIR }
if (-not (& $isGame $gameDir)) { $gameDir = Get-ConfigGameDir $exe $root }
if (-not (& $isGame $gameDir)) {
  $sibling = Join-Any (Split-Path $root -Parent) 'victory-gta6'
  $gameDir = Get-ConfigGameDir (Join-Any $sibling 'target\release\victory.exe') $sibling
}
if (& $isGame $gameDir) { if (-not $DryRun) { Save-GameDir $gameDir } } else { $gameDir = $null }

# ---- this PC: graphics card (and what it can do), processor, memory ----
function Get-Specs {
  $s = [ordered]@{ Gpu = 'unknown graphics card'; VramGb = 0; Cpu = 'unknown processor'; Cores = 0; Threads = 0; RamGb = 0
                   Nvidia = $false; Rtx = $false; MaxFg = 0 }
  try {
    $cards = @(Get-CimInstance Win32_VideoController -ErrorAction Stop | Where-Object { $_.Name -notmatch 'Basic Display|Remote|Virtual|Parsec|Meta' })
    $card = $cards | Where-Object { $_.Name -match 'NVIDIA' } | Select-Object -First 1
    if (-not $card) { $card = $cards | Where-Object { $_.Name -match 'Radeon|AMD|Arc' } | Select-Object -First 1 }
    if (-not $card) { $card = $cards | Select-Object -First 1 }
    if ($card) { $s.Gpu = $card.Name.Trim() }
  } catch {}
  # The card's memory: nvidia-smi (comes with NVIDIA's driver), else the driver's own record (Win32's caps at 4 GB).
  try {
    $smi = Get-Command nvidia-smi -ErrorAction SilentlyContinue
    if ($smi -and $s.Gpu -match 'NVIDIA') {
      $line = (& $smi.Source --query-gpu=name,memory.total --format=csv,noheader,nounits 2>$null | Select-Object -First 1)
      if ($line -match '^(.+?),\s*(\d+)') { $s.Gpu = $Matches[1].Trim(); $s.VramGb = [Math]::Round([int]$Matches[2] / 1024) }
    }
    if (-not $s.VramGb) {
      $class = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
      foreach ($k in Get-ChildItem $class -ErrorAction SilentlyContinue) {
        $p = Get-ItemProperty $k.PSPath -ErrorAction SilentlyContinue
        if ($p.DriverDesc -and $p.DriverDesc -eq $s.Gpu -and $p.'HardwareInformation.qwMemorySize') {
          $s.VramGb = [Math]::Round([double]$p.'HardwareInformation.qwMemorySize' / 1GB); break
        }
      }
    }
  } catch {}
  try {
    $p = Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object -First 1
    $s.Cpu = ($p.Name -replace '\s+', ' ').Trim(); $s.Cores = [int]$p.NumberOfCores; $s.Threads = [int]$p.NumberOfLogicalProcessors
  } catch {}
  try { $s.RamGb = [Math]::Round((Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).TotalPhysicalMemory / 1GB) } catch {}
  if (-not $s.Threads) { $s.Threads = [Environment]::ProcessorCount }
  # (Testing: RT_LAUNCHER_TEST_GPU="name;GB" stands in for the card.)
  if ($env:RT_LAUNCHER_TEST_GPU -match '^(.+);(\d+)$') { $s.Gpu = $Matches[1]; $s.VramGb = [int]$Matches[2] }
  $s.Nvidia = $s.Gpu -match 'NVIDIA'
  $s.Rtx = $s.Gpu -match 'RTX'
  # DLSS frame generation: RTX 40 (2x) and RTX 50 (more frames from one); DLSS itself: every RTX card.
  if ($s.Gpu -match 'RTX\s*(PRO\s*)?(\d)0\d\d') {
    $s.MaxFg = switch ([int]$Matches[2]) { { $_ -ge 5 } { 4 } 4 { 2 } default { 0 } }
  } elseif ($s.Gpu -match 'RTX.*(Blackwell|50\d\d)') { $s.MaxFg = 4 } elseif ($s.Gpu -match 'RTX.*Ada') { $s.MaxFg = 2 }
  # RTX 20 and 30: no DLSS frame generation, but AMD's FSR 3 frame generation (2x; with DLSS on, as the
  # program needs it on Series X). The program picks it by itself there and offers AMD's files once.
  $s.FgKind = 'DLSS'
  if ($s.Rtx -and $s.MaxFg -eq 0) { $s.MaxFg = 2; $s.FgKind = 'FSR 3' }
  $s
}
$spec = Get-Specs

# ---- presets: console, resolution, DLSS mode, frame generation (0 = ready, off in F1), frame cap ----
$presets = @(
  @{ Name = 'Recommended';  Console = 'x'; Res = '1440'; Dlss = 'performance'; Fg = 2; Fps = 1000
     Note = 'Series X 1440p, DLSS Performance, 2x frame gen' }
  @{ Name = 'Smoothest';    Console = 'x'; Res = '1440'; Dlss = 'performance'; Fg = 3; Fps = 1000
     Note = 'Series X 1440p, DLSS Performance, 3x frame gen (more input lag)' }
  @{ Name = 'Max FPS';      Console = 's'; Res = '1440'; Dlss = 'performance'; Fg = 4; Fps = 1000
     Note = 'Series S, DLSS Performance, 4x frame gen (softest picture)' }
  @{ Name = 'Balanced';     Console = 'x'; Res = '1440'; Dlss = 'balanced';    Fg = 2; Fps = 1000
     Note = 'Series X 1440p, DLSS Balanced, 2x frame gen' }
  @{ Name = 'Sharpest';     Console = 'x'; Res = '1440'; Dlss = 'quality';     Fg = 2; Fps = 1000
     Note = 'Series X 1440p, DLSS Quality, 2x frame gen' }
  @{ Name = 'Low latency';  Console = 'x'; Res = '1440'; Dlss = 'performance'; Fg = 0; Fps = 1000
     Note = 'Series X 1440p, DLSS Performance, no frame gen (most responsive)' }
  @{ Name = 'Series S classic'; Console = 's'; Res = '1440'; Dlss = 'off'; Fg = 0; Fps = 1000
     Note = "Series S with the game's own upscaler, no DLSS (if DLSS gives trouble)" }
)
# What this card can do: no DLSS without an RTX card, and frame generation no further than the card goes.
function Limit-ToCard($c) {
  if (-not $spec.Rtx) { $c.Dlss = 'off' }
  if ($c.Dlss -eq 'off') { $c.Fg = 0 }
  if ([int]$c.Fg -gt $spec.MaxFg) { $c.Fg = if ($spec.MaxFg -ge 2) { $spec.MaxFg } else { 0 } }
  $c
}
function Get-CardNote($p) {
  $c = Limit-ToCard (@{ Dlss = $p.Dlss; Fg = $p.Fg })
  if ($c.Dlss -ne $p.Dlss) { return 'On this card: no DLSS, the game''s own upscaler.' }
  $by = if ($spec.FgKind -eq 'FSR 3') { ' by AMD FSR 3' } else { '' }
  if ([int]$c.Fg -ne [int]$p.Fg) { return $(if ([int]$c.Fg -ge 2) { "On this card: $($c.Fg)x frame gen$by." } else { 'On this card: no frame gen.' }) }
  if ($by -and [int]$c.Fg -ge 2) { return "On this card: frame gen$by." }
  ''
}
$defaults = @{ Name = 'Recommended'; Console = 'x'; Res = '1440'; Dlss = 'performance'; Fg = 2; Fps = 1000
               Fast = $true; Window = 'full'; Reflex = 'boost'; Controls = 'auto' }

function Read-Last {
  $c = $defaults.Clone()
  try { if (Test-Path -LiteralPath $lastFile) { (Get-Content -LiteralPath $lastFile -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $c[$_.Name] = $_.Value } } } catch {}
  $c
}

$c = Limit-ToCard (Read-Last)
# The performance report after each run (`Perf Logger.ps1`, beside this script): on while this file says so.
$perfAuto = Join-Any (Join-Any $home2 'perf') 'after-each-run.txt'
$perfOn = (Test-Path -LiteralPath $perfAuto) -and ((Get-Content -LiteralPath $perfAuto -Raw) -match 'on')

# ---- the folder picker: Windows' own (Explorer's) folder dialog ----
try {
  Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace RtLauncher {
  public static class FolderPicker {
    [ComImport, Guid("DC1C5A9C-E88A-4dde-A5A1-60F82A20AEF7")] class FileOpenDialogCom { }
    [ComImport, Guid("42f85136-db7e-439c-85f1-e4075d135fc8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IFileDialog {
      [PreserveSig] int Show(IntPtr parent);
      void SetFileTypes(uint count, IntPtr specs);
      void SetFileTypeIndex(uint index);
      void GetFileTypeIndex(out uint index);
      void Advise(IntPtr events, out uint cookie);
      void Unadvise(uint cookie);
      void SetOptions(uint options);
      void GetOptions(out uint options);
      void SetDefaultFolder(IShellItem item);
      void SetFolder(IShellItem item);
      void GetFolder(out IShellItem item);
      void GetCurrentSelection(out IShellItem item);
      void SetFileName([MarshalAs(UnmanagedType.LPWStr)] string name);
      void GetFileName([MarshalAs(UnmanagedType.LPWStr)] out string name);
      void SetTitle([MarshalAs(UnmanagedType.LPWStr)] string title);
      void SetOkButtonLabel([MarshalAs(UnmanagedType.LPWStr)] string text);
      void SetFileNameLabel([MarshalAs(UnmanagedType.LPWStr)] string text);
      void GetResult(out IShellItem item);
    }
    [ComImport, Guid("43826D1E-E718-42EE-BC55-A1E261C37BFE"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IShellItem {
      void BindToHandler(IntPtr bindContext, ref Guid handler, ref Guid iid, out IntPtr result);
      void GetParent(out IShellItem parent);
      void GetDisplayName(uint form, [MarshalAs(UnmanagedType.LPWStr)] out string name);
      void GetAttributes(uint mask, out uint attributes);
      void Compare(IShellItem other, uint hint, out int order);
    }
    [DllImport("shell32.dll", CharSet = CharSet.Unicode, PreserveSig = false)]
    static extern void SHCreateItemFromParsingName(string path, IntPtr bindContext, [MarshalAs(UnmanagedType.LPStruct)] Guid iid, out IShellItem item);

    // The folder chosen, or null when the dialog was cancelled.
    public static string Pick(IntPtr owner, string title, string start) {
      IFileDialog dialog = (IFileDialog)new FileOpenDialogCom();
      uint options;
      dialog.GetOptions(out options);
      // pick folders, file system only, the path must exist
      dialog.SetOptions(options | 0x20 | 0x40 | 0x800);
      dialog.SetTitle(title);
      dialog.SetOkButtonLabel("Use this folder");
      if (!String.IsNullOrEmpty(start) && System.IO.Directory.Exists(start)) {
        try { IShellItem folder; SHCreateItemFromParsingName(start, IntPtr.Zero, typeof(IShellItem).GUID, out folder); dialog.SetFolder(folder); } catch { }
      }
      if (dialog.Show(owner) != 0) return null;
      IShellItem result; string path;
      dialog.GetResult(out result);
      result.GetDisplayName(0x80058000, out path);
      return path;
    }
  }
}
'@
  $modernPicker = $true
} catch { $modernPicker = $false }

# ---- the window ----
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
# The build's label, shown in the windows' titles, beside the name and in Discord's status.
$brand = 'Winning - HxG Build'
# The windows' icon: Winning Launcher.exe's (in the folder above this one in a release, or beside it), else victory.exe's.
$appIconFrom = @((Join-Any (Split-Path $root -Parent) 'Winning Launcher.exe'), (Join-Any $root 'Winning Launcher.exe'), $exe) |
  Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
try { [void][RtLauncher.Console]::SetProcessDPIAware() } catch {}
[System.Windows.Forms.Application]::EnableVisualStyles()
try {
  Add-Type -Namespace RtLauncher -Name Dwm -MemberDefinition '[DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(System.IntPtr hwnd, int attribute, ref int value, int size);'
} catch {}

# ---- controls: keyboard and mouse (GTA V's layout on PC, the mouse moving the camera), or a controller ----
try {
  Add-Type -Namespace RtLauncher -Name XInput -MemberDefinition '[DllImport("xinput1_4.dll")] public static extern int XInputGetState(int user, byte[] state);'
} catch {}
# Whether an XInput controller (an Xbox pad, or one that acts as one) is plugged in now.
function Test-PadConnected {
  try {
    for ($i = 0; $i -lt 4; $i++) { if ([RtLauncher.XInput]::XInputGetState($i, (New-Object byte[] 16)) -eq 0) { return $true } }
  } catch {}
  $false
}
# Keyboard and mouse for this start: chosen so, or Auto with no controller plugged in.
function Test-UseMnk([string]$controls) {
  switch ($controls) { 'mnk' { $true } 'pad' { $false } default { -not (Test-PadConnected) } }
}

# ---- theme: System (as Windows' apps are), Light or Dark; kept in launcher-theme.txt ----
$themeFile = Join-Any $home2 'launcher-theme.txt'
$themeNames = @('System', 'Light', 'Dark')
function Get-ThemeName {
  $t = $null
  try { if (Test-Path -LiteralPath $themeFile) { $t = ([string](Get-Content -LiteralPath $themeFile -TotalCount 1)).Trim() } } catch {}
  if ($env:RT_LAUNCHER_TEST_THEME) { $t = $env:RT_LAUNCHER_TEST_THEME }
  if ($t -in $themeNames) { $t } else { 'System' }
}
function Test-WindowsDark {
  try { (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name AppsUseLightTheme -ErrorAction Stop).AppsUseLightTheme -eq 0 } catch { $false }
}
function New-Rgb([int]$r, [int]$g, [int]$b) { [System.Drawing.Color]::FromArgb($r, $g, $b) }
function Get-Palette([string]$name) {
  $isDark = $name -eq 'Dark' -or ($name -eq 'System' -and (Test-WindowsDark))
  if ($isDark) {
    @{ Dark = $true; Back = (New-Rgb 32 34 38); Band = (New-Rgb 20 22 25); Text = (New-Rgb 232 232 232); Sub = (New-Rgb 160 164 170)
       Field = (New-Rgb 45 48 54); Button = (New-Rgb 56 60 67); Border = (New-Rgb 84 88 96); Off = (New-Rgb 56 60 67)
       Warn = (New-Rgb 240 170 70); Bad = (New-Rgb 255 120 120); Ok = (New-Rgb 130 205 95); Accent = (New-Rgb 118 185 0)
       Disabled = (New-Rgb 70 74 80); Stop = (New-Rgb 200 55 55); Highlight = (New-Rgb 58 86 130) }
  } else {
    @{ Dark = $false; Back = [System.Drawing.Color]::White; Band = (New-Rgb 30 33 38); Text = (New-Rgb 30 30 30); Sub = (New-Rgb 110 110 110)
       Field = [System.Drawing.Color]::White; Button = (New-Rgb 240 240 240); Border = (New-Rgb 190 190 190); Off = (New-Rgb 235 235 235)
       Warn = (New-Rgb 176 96 0); Bad = (New-Rgb 190 30 30); Ok = (New-Rgb 40 130 40); Accent = (New-Rgb 118 185 0)
       Disabled = [System.Drawing.Color]::Silver; Stop = (New-Rgb 196 43 43); Highlight = (New-Rgb 0 120 215) }
  }
}
# Windows' own title bar in the theme's shade (Windows 10 2004 and later; elsewhere nothing happens).
function Set-TitleBar($window, [bool]$dark) {
  try { $v = [int]$dark; [void][RtLauncher.Dwm]::DwmSetWindowAttribute($window.Handle, 20, [ref]$v, 4) } catch {}
}

# ---- saves: the same zip as the F1 menu's EXPORT SAVE (saves and storage of <data>\<title id>, the game's
# own settings left out), and an import put where IMPORT SAVE puts it (import-pending): the game puts it in
# place at its next start, after zipping the save it replaces into the game folder's Saves.
$saveUser = '0009000000000001'
$saveScid = '00000000-0000-0000-0000-00007952987a'
function Get-SaveTitleDir {
  $found = Get-ChildItem -LiteralPath $data -Directory -ErrorAction SilentlyContinue |
    Where-Object { Test-Path -LiteralPath (Join-Any $_.FullName 'saves') -PathType Container } | Select-Object -First 1
  if ($found) { $found.FullName } else { Join-Any $data '7952987A' }
}
function Test-SettingsName([string]$n) { $n -like 'SettingsProfileSettings*' }
function Export-Save([string]$zipPath) {
  Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
  $t = Get-SaveTitleDir
  if (-not (Test-Path -LiteralPath (Join-Any $t 'saves') -PathType Container)) { throw 'There is no save yet: play until the game has saved once.' }
  $part = "$zipPath.part"
  Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue
  $stream = [IO.File]::Open($part, [IO.FileMode]::CreateNew)
  $zip = New-Object IO.Compression.ZipArchive($stream, [IO.Compression.ZipArchiveMode]::Create)
  try {
    foreach ($name in 'saves', 'storage') {
      $from = Join-Any $t $name
      if (-not (Test-Path -LiteralPath $from -PathType Container)) { continue }
      [void]$zip.CreateEntry("$name/")
      foreach ($item in Get-ChildItem -LiteralPath $from -Recurse -Force) {
        $rel = $item.FullName.Substring($from.Length).TrimStart('\').Replace('\', '/')
        if (@($rel -split '/' | Where-Object { Test-SettingsName $_ }).Count) { continue }
        if ($item.PSIsContainer) { [void]$zip.CreateEntry("$name/$rel/") }
        else { [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $item.FullName, "$name/$rel") }
      }
    }
  } finally { $zip.Dispose(); $stream.Dispose() }
  Move-Item -LiteralPath $part -Destination $zipPath -Force
}
# Where an entry of a save zip goes in <data>\<title id> (as the program's own import reads zips:
# `saves/...` or `storage/...` with at most one folder around them, or a zip that starts inside
# `saves`); $null for anything else.
function Get-SavePlace([string]$name) {
  $parts = @($name -split '/' | Where-Object { $_ -and $_ -ne '.' })
  foreach ($q in $parts) { if ($q -eq '..' -or $q -match '[<>:"|?*\x00-\x1f]' -or $q -match '[ .]$') { throw "$name is not a name a save has" } }
  if (@($parts | Where-Object { Test-SettingsName $_ }).Count) { return $null }
  $from = { param($at) if ($at -lt $parts.Count) { @($parts[$at..($parts.Count - 1)]) } else { @() } }
  for ($i = 0; $i -lt [Math]::Min(2, $parts.Count); $i++) {
    foreach ($k in 'saves', 'storage') { if ($parts[$i] -ieq $k) { return ((@($k) + (& $from ($i + 1))) -join '\') } }
  }
  $first = [Math]::Min(3, $parts.Count)
  for ($i = 0; $i -lt $first; $i++) { if ($parts[$i] -ieq $saveUser) { return ((@('saves') + (& $from $i)) -join '\') } }
  for ($i = 0; $i -lt $first; $i++) { if ($parts[$i] -ieq $saveScid) { return ((@('saves', $saveUser) + (& $from $i)) -join '\') } }
  for ($i = 0; $i -lt $first; $i++) { if ($parts[$i] -match '^[^~]+~[0-9A-Fa-f]{16}$') { return ((@('saves', $saveUser, $saveScid) + (& $from $i)) -join '\') } }
  $null
}
function Import-Save([string]$zipPath) {
  Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
  $t = Get-SaveTitleDir
  New-Item -ItemType Directory -Force $t | Out-Null
  $scratch = Join-Any $t "import-staging-launcher-$PID"
  Remove-Item -LiteralPath $scratch -Recurse -Force -ErrorAction SilentlyContinue
  New-Item -ItemType Directory -Force $scratch | Out-Null
  try {
    $zip = [IO.Compression.ZipFile]::OpenRead($zipPath)
    try {
      foreach ($e in $zip.Entries) {
        $rel = Get-SavePlace $e.FullName
        if (-not $rel) { continue }
        $to = Join-Any $scratch $rel
        if ($e.FullName.EndsWith('/')) { New-Item -ItemType Directory -Force $to | Out-Null; continue }
        New-Item -ItemType Directory -Force (Split-Path $to -Parent) | Out-Null
        [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $to, $true)
      }
    } finally { $zip.Dispose() }
    if (-not (Test-Path -LiteralPath (Join-Any $scratch 'saves') -PathType Container)) { throw 'There is no save in that zip (no saves folder and no save files).' }
    $pending = Join-Any $t 'import-pending'
    Remove-Item -LiteralPath $pending -Recurse -Force -ErrorAction SilentlyContinue
    Move-Item -LiteralPath $scratch -Destination $pending
  } catch {
    Remove-Item -LiteralPath $scratch -Recurse -Force -ErrorAction SilentlyContinue
    throw
  }
}

# ---- the performance report after a run: its numbers, and Upload / Don't upload ----
function Show-ReportDialog([string]$path) {
  $r = Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
  $me = $r.measured
  $n = { param($v, $d = 1) if ($null -eq $v) { '-' } else { ([double]$v).ToString("N$d") } }
  $pal = Get-Palette (Get-ThemeName)
  $f = New-Object System.Windows.Forms.Form
  $f.Text = "Performance report - $brand"; $f.Font = New-Object System.Drawing.Font('Segoe UI', 10)
  $f.AutoScaleMode = [System.Windows.Forms.AutoScaleMode]::Dpi
  $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false; $f.MinimizeBox = $false
  $f.AutoSize = $true; $f.AutoSizeMode = 'GrowAndShrink'; $f.StartPosition = 'CenterScreen'; $f.BackColor = $pal.Back
  $f.TopMost = $true
  try { $f.Icon = [System.Drawing.Icon]::ExtractAssociatedIcon($appIconFrom) } catch {}
  $t = New-Object System.Windows.Forms.TableLayoutPanel
  $t.ColumnCount = 1; $t.AutoSize = $true; $t.Padding = New-Object System.Windows.Forms.Padding(18, 14, 18, 14)
  $add = {
    param([string]$text, $font, $color, [int]$top = 2)
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $text; $l.AutoSize = $true; $l.MaximumSize = New-Object System.Drawing.Size(470, 0); $l.ForeColor = $color
    if ($font) { $l.Font = $font }
    $l.Margin = New-Object System.Windows.Forms.Padding(0, $top, 0, 2)
    $t.Controls.Add($l)
  }
  $big = New-Object System.Drawing.Font('Segoe UI', 13, [System.Drawing.FontStyle]::Bold)
  $small = New-Object System.Drawing.Font('Segoe UI', 9)
  & $add "$($r.run.preset) on $($r.machine.gpu)" (New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)) $pal.Text 0
  & $add ("{0} min measured (the first {1} s left out while shaders are made)" -f (& $n ([double]$me.seconds / 60) 0), $me.first_seconds_left_out) $small $pal.Sub
  & $add ("{0} fps rendered" -f (& $n $me.fps_median)) $big $pal.Accent 10
  & $add ("median; slowest tenth {0}, fastest tenth {1}. Shown with frame generation: about {2} fps." -f (& $n $me.fps_slowest_tenth), (& $n $me.fps_fastest_tenth), (& $n $me.shown_fps_median 0)) $null $pal.Text
  & $add ("A frame takes {0} ms, {1} ms of it preparing on the CPU; {2} draws a frame." -f (& $n $me.ms_per_frame_median), (& $n $me.preparing_ms_median), (& $n $me.draws_median 0)) $null $pal.Text
  & $add 'Where did you play? (optional, e.g. prison window, city drive)' $null $pal.Text 14
  $where = New-Object System.Windows.Forms.TextBox
  $where.Width = 460; $where.MaxLength = 80; $where.BorderStyle = 'FixedSingle'; $where.BackColor = $pal.Field; $where.ForeColor = $pal.Text
  $t.Controls.Add($where)
  & $add "Uploading adds this run to the project's performance page, to compare PCs. Only numbers, hardware names and settings are sent: no log text, folder paths or user names. The report is kept on this PC either way." $small $pal.Sub 10
  $row = New-Object System.Windows.Forms.FlowLayoutPanel
  $row.AutoSize = $true; $row.WrapContents = $false; $row.Anchor = 'Right'; $row.Margin = New-Object System.Windows.Forms.Padding(0, 14, 0, 0)
  $skip = New-Object System.Windows.Forms.Button
  $skip.Text = "Don't upload"; $skip.AutoSize = $true; $skip.FlatStyle = 'Flat'; $skip.BackColor = $pal.Button; $skip.ForeColor = $pal.Text
  $skip.FlatAppearance.BorderColor = $pal.Border; $skip.Padding = New-Object System.Windows.Forms.Padding(10, 3, 10, 3); $skip.DialogResult = 'Cancel'
  $send = New-Object System.Windows.Forms.Button
  $send.Text = 'Upload'; $send.AutoSize = $true; $send.FlatStyle = 'Flat'; $send.BackColor = $pal.Accent; $send.ForeColor = [System.Drawing.Color]::White
  $send.FlatAppearance.BorderColor = $pal.Accent; $send.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
  $send.Padding = New-Object System.Windows.Forms.Padding(18, 3, 18, 3); $send.Margin = New-Object System.Windows.Forms.Padding(8, 3, 0, 3); $send.DialogResult = 'OK'
  $row.Controls.Add($skip); $row.Controls.Add($send)
  $t.Controls.Add($row)
  $f.Controls.Add($t)
  $f.AcceptButton = $send; $f.CancelButton = $skip
  $f.Add_Shown({
    Set-TitleBar $f $pal.Dark
    $f.Activate(); $where.Focus()
    if ($env:RT_LAUNCHER_TEST_NOTE) { $where.Text = $env:RT_LAUNCHER_TEST_NOTE }
    if ($env:RT_LAUNCHER_TEST_SHOT3) {
      $bmp = New-Object System.Drawing.Bitmap($f.Width, $f.Height)
      $f.DrawToBitmap($bmp, (New-Object System.Drawing.Rectangle(0, 0, $f.Width, $f.Height)))
      $bmp.Save($env:RT_LAUNCHER_TEST_SHOT3, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
    }
    if ($env:RT_LAUNCHER_TEST_REPORT -eq 'send') { $send.PerformClick() } elseif ($env:RT_LAUNCHER_TEST_REPORT -eq 'skip') { $skip.PerformClick() }
  })
  $answer = $f.ShowDialog()
  $out = @{ Send = ($answer -eq 'OK'); Note = $where.Text.Trim() }
  $f.Dispose()
  $out
}

# ---- Stop game: the game, and the helper processes it started, ended at once (as Task Manager's End task) ----
function Stop-GameTree([int]$id) {
  $all = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue)
  $ids = New-Object System.Collections.Generic.List[int]
  $ids.Add($id)
  for ($i = 0; $i -lt $ids.Count; $i++) { foreach ($p in $all) { if ($p.ParentProcessId -eq $ids[$i] -and -not $ids.Contains([int]$p.ProcessId)) { $ids.Add([int]$p.ProcessId) } } }
  for ($i = $ids.Count - 1; $i -ge 0; $i--) { Stop-Process -Id $ids[$i] -Force -ErrorAction SilentlyContinue }
}
# The small window shown while the game runs: its preset, and Stop game. It closes by itself when the game ends.
function Show-RunningWindow($proc, [string]$preset) {
  $pal = Get-Palette (Get-ThemeName)
  $f = New-Object System.Windows.Forms.Form
  $f.Text = "Game running - $brand"; $f.Font = New-Object System.Drawing.Font('Segoe UI', 10)
  $f.AutoScaleMode = [System.Windows.Forms.AutoScaleMode]::Dpi
  $f.FormBorderStyle = 'FixedSingle'; $f.MaximizeBox = $false; $f.AutoSize = $true; $f.AutoSizeMode = 'GrowAndShrink'
  $f.BackColor = $pal.Back; $f.StartPosition = 'Manual'
  try { $f.Icon = [System.Drawing.Icon]::ExtractAssociatedIcon($appIconFrom) } catch {}
  $t = New-Object System.Windows.Forms.TableLayoutPanel
  $t.ColumnCount = 1; $t.AutoSize = $true; $t.Padding = New-Object System.Windows.Forms.Padding(16, 12, 16, 14)
  $head = New-Object System.Windows.Forms.Label
  $head.AutoSize = $true; $head.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold); $head.ForeColor = $pal.Text
  $head.Text = "Playing: $preset"
  $note = New-Object System.Windows.Forms.Label
  $note.AutoSize = $true; $note.MaximumSize = New-Object System.Drawing.Size(380, 0); $note.ForeColor = $pal.Sub
  $note.Font = New-Object System.Drawing.Font('Segoe UI', 9); $note.Margin = New-Object System.Windows.Forms.Padding(0, 4, 0, 10)
  $note.Text = "Stop game ends it at once, as Task Manager's End task does: what the game has not saved is lost. Questions the game asks show in the console window."
  $stop = New-Object System.Windows.Forms.Button
  $stop.Text = 'Stop game'; $stop.AutoSize = $true; $stop.FlatStyle = 'Flat'
  $stop.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
  $stop.BackColor = $pal.Stop; $stop.ForeColor = [System.Drawing.Color]::White; $stop.FlatAppearance.BorderColor = $pal.Stop
  $stop.Padding = New-Object System.Windows.Forms.Padding(16, 3, 16, 3)
  $t.Controls.Add($head); $t.Controls.Add($note); $t.Controls.Add($stop)
  $f.Controls.Add($t)
  $tick = New-Object System.Windows.Forms.Timer
  $tick.Interval = 1000
  $run = @{ Asked = $null; Stopped = $false }
  $tick.Add_Tick({
    if ($proc.HasExited) { $tick.Stop(); $f.Close(); return }
    if ($run.Asked -and ((Get-Date) - $run.Asked).TotalSeconds -ge 15) {
      $run.Asked = $null
      $note.Text = "Windows could not end the game: it is stuck inside the graphics driver or Windows itself. Save what you can in other programs and restart the PC (if Restart does not work, hold the power button)."
      $note.ForeColor = $pal.Bad
    }
  })
  $stop.Add_Click({
    if (-not $env:RT_LAUNCHER_TEST_RUNNING) {
      $a = [System.Windows.Forms.MessageBox]::Show($f, "Stop the game now? What it has not saved is lost.", 'Stop game', 'YesNo', 'Warning')
      if ($a -ne 'Yes') { return }
    }
    $stop.Enabled = $false; $stop.Text = 'Stopping...'
    $run.Asked = Get-Date
    $run.Stopped = $true
    Stop-GameTree $proc.Id
  })
  $f.Add_Shown({
    $area = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $f.Location = New-Object System.Drawing.Point(($area.Right - $f.Width - 24), ($area.Bottom - $f.Height - 24))
    Set-TitleBar $f $pal.Dark
    if ($env:RT_LAUNCHER_TEST_SHOT2) {
      $bmp = New-Object System.Drawing.Bitmap($f.Width, $f.Height)
      $f.DrawToBitmap($bmp, (New-Object System.Drawing.Rectangle(0, 0, $f.Width, $f.Height)))
      $bmp.Save($env:RT_LAUNCHER_TEST_SHOT2, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
    }
    if ($env:RT_LAUNCHER_TEST_RUNNING -eq 'stop') { $stop.PerformClick() }
  })
  $tick.Start()
  [void]$f.ShowDialog()
  $tick.Stop(); $tick.Dispose(); $f.Dispose()
  $run.Stopped
}

function Show-LauncherWindow {
  $state = @{ Busy = $false; Game = $script:gameDir; Action = 'close'; Theme = (Get-ThemeName) }
  $state.Pal = Get-Palette $state.Theme
  $green = $state.Pal.Accent
  $roles = @{}
  $drawCombo = {
    $box = $this; $e = $_
    if ($e.Index -lt 0) { return }
    $pal = $state.Pal
    $onBand = $box.Tag -eq 'band'
    $field = if ($onBand) { New-Rgb 45 48 54 } elseif ($box.Enabled) { $pal.Field } else { $pal.Back }
    $text = if ($onBand) { [System.Drawing.Color]::Gainsboro } elseif ($box.Enabled) { $pal.Text } else { $pal.Sub }
    $edit = ($e.State -band [System.Windows.Forms.DrawItemState]::ComboBoxEdit) -ne 0
    $picked = ($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -ne 0
    $back = if ($picked -and -not $edit) { $pal.Highlight } else { $field }
    if ($picked -and -not $edit) { $text = [System.Drawing.Color]::White }
    $brush = New-Object System.Drawing.SolidBrush($back)
    $e.Graphics.FillRectangle($brush, $e.Bounds); $brush.Dispose()
    $r = New-Object System.Drawing.Rectangle(($e.Bounds.X + 3), $e.Bounds.Y, ($e.Bounds.Width - 3), $e.Bounds.Height)
    [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, [string]$box.Items[$e.Index], $box.Font, $r, $text,
      [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::EndEllipsis)
  }
  $ownerDraw = {
    param($box)
    $box.DrawMode = 'OwnerDrawFixed'
    $box.ItemHeight = [System.Windows.Forms.TextRenderer]::MeasureText('Xg', $box.Font).Height + 8
    $box.Add_DrawItem($drawCombo)
  }
  $font = New-Object System.Drawing.Font('Segoe UI', 10)
  $bold = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
  $small = New-Object System.Drawing.Font('Segoe UI', 9)

  $form = New-Object System.Windows.Forms.Form
  $form.Text = "$brand"
  $form.Font = $font
  $form.AutoScaleMode = [System.Windows.Forms.AutoScaleMode]::Dpi
  $form.StartPosition = 'CenterScreen'
  $form.FormBorderStyle = 'FixedSingle'
  $form.MaximizeBox = $false
  $form.AutoSize = $true
  $form.AutoSizeMode = 'GrowAndShrink'
  $form.BackColor = $state.Pal.Back
  try { $form.Icon = [System.Drawing.Icon]::ExtractAssociatedIcon($appIconFrom) } catch {}
  $tips = New-Object System.Windows.Forms.ToolTip
  $tips.AutoPopDelay = 20000

  $page = New-Object System.Windows.Forms.TableLayoutPanel
  $page.ColumnCount = 1
  $page.AutoSize = $true
  $page.AutoSizeMode = 'GrowAndShrink'
  $page.Padding = New-Object System.Windows.Forms.Padding(0, 0, 0, 12)
  $form.Controls.Add($page)

  # The band at the top: the name and this PC.
  $band = New-Object System.Windows.Forms.TableLayoutPanel
  $band.ColumnCount = 2; $band.AutoSize = $true; $band.Dock = 'Fill'
  [void]$band.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 100)))
  [void]$band.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::AutoSize)))
  $band.BackColor = $state.Pal.Band
  $band.Padding = New-Object System.Windows.Forms.Padding(16, 12, 16, 12)
  $band.Margin = New-Object System.Windows.Forms.Padding(0)
  $title = New-Object System.Windows.Forms.Label
  $title.Text = 'Winning - HxG Build'; $title.AutoSize = $true
  $title.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 16)
  $title.ForeColor = $green
  $title.Margin = New-Object System.Windows.Forms.Padding(0)
  # The name, and the build's label as a green badge beside it.
  $badge = New-Object System.Windows.Forms.Label
  $badge.Text = 'Xbox Series'; $badge.AutoSize = $true
  $badge.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
  $badge.BackColor = $green; $badge.ForeColor = (New-Rgb 20 22 25)
  $badge.Padding = New-Object System.Windows.Forms.Padding(6, 2, 6, 2)
  $badge.Margin = New-Object System.Windows.Forms.Padding(10, 9, 0, 0)
  $titleRow = New-Object System.Windows.Forms.FlowLayoutPanel
  $titleRow.AutoSize = $true; $titleRow.WrapContents = $false; $titleRow.Margin = New-Object System.Windows.Forms.Padding(0)
  $titleRow.Controls.Add($title); $titleRow.Controls.Add($badge)
  $band.Controls.Add($titleRow, 0, 0)
  $themeRow = New-Object System.Windows.Forms.FlowLayoutPanel
  $themeRow.AutoSize = $true; $themeRow.WrapContents = $false; $themeRow.Anchor = 'Top, Right'
  $themeRow.Margin = New-Object System.Windows.Forms.Padding(12, 4, 0, 0)
  $themeLabel = New-Object System.Windows.Forms.Label
  $themeLabel.Text = 'Theme'; $themeLabel.AutoSize = $true; $themeLabel.ForeColor = [System.Drawing.Color]::Gainsboro
  $themeLabel.Font = $small; $themeLabel.Margin = New-Object System.Windows.Forms.Padding(0, 6, 6, 0)
  $themeBox = New-Object System.Windows.Forms.ComboBox
  $themeBox.DropDownStyle = 'DropDownList'; $themeBox.Width = 100; $themeBox.FlatStyle = 'Flat'; $themeBox.Font = $small
  $themeBox.BackColor = (New-Rgb 45 48 54); $themeBox.ForeColor = [System.Drawing.Color]::Gainsboro
  foreach ($n in $themeNames) { [void]$themeBox.Items.Add($n) }
  $themeBox.SelectedItem = $state.Theme
  $themeBox.Tag = 'band'
  & $ownerDraw $themeBox
  $tips.SetToolTip($themeBox, 'The launcher''s colours. System: dark when Windows'' apps are dark.')
  $themeRow.Controls.Add($themeLabel); $themeRow.Controls.Add($themeBox)
  $band.Controls.Add($themeRow, 1, 0)
  $vram = if ($spec.VramGb) { " ($($spec.VramGb) GB)" } else { '' }
  $fgText = switch ($spec.MaxFg) { 4 { 'DLSS and frame generation up to 4x' } 2 { if ($spec.FgKind -eq 'FSR 3') { 'DLSS, and 2x frame generation by AMD FSR 3' } else { 'DLSS and 2x frame generation' } } default { 'no DLSS or frame generation' } }
  $pc = New-Object System.Windows.Forms.Label
  $pc.AutoSize = $true; $pc.ForeColor = [System.Drawing.Color]::Gainsboro; $pc.Font = $small
  $pc.Text = "$($spec.Gpu)${vram}: $fgText`n$($spec.Cpu)$(if ($spec.Cores) { ", $($spec.Cores) cores / $($spec.Threads) threads" })`n$(if ($spec.RamGb) { "$($spec.RamGb) GB of memory" } else { 'memory: unknown' })"
  $band.Controls.Add($pc, 0, 1)
  $page.Controls.Add($band)

  $body = New-Object System.Windows.Forms.TableLayoutPanel
  $body.ColumnCount = 1; $body.AutoSize = $true
  $body.Padding = New-Object System.Windows.Forms.Padding(16, 8, 16, 0)
  $page.Controls.Add($body)
  $heading = {
    param([string]$text)
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $text; $l.AutoSize = $true; $l.Font = $bold
    $l.Margin = New-Object System.Windows.Forms.Padding(0, 12, 0, 4)
    $body.Controls.Add($l)
  }

  # Warnings about this PC.
  $warnings = @()
  if (-not $spec.Nvidia) { $warnings += 'This build is made for NVIDIA GeForce RTX cards; on this card it may not run well, or at all.' }
  elseif (-not $spec.Rtx) { $warnings += 'DLSS needs a GeForce RTX card: the presets use the game''s own upscaler here.' }
  if ($spec.VramGb -and $spec.VramGb -lt 10) { $warnings += "$($spec.VramGb) GB of graphics memory is little for Series X: try Max FPS (Series S) if it stutters or crashes." }
  if ($spec.RamGb -and $spec.RamGb -lt 30) { $warnings += "$($spec.RamGb) GB of memory: 32 GB or more is needed; it may not start or may stop part way." }
  foreach ($w in $warnings) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $w; $l.AutoSize = $true; $l.MaximumSize = New-Object System.Drawing.Size(660, 0); $roles[$l] = 'warn'
    $l.Margin = New-Object System.Windows.Forms.Padding(0, 8, 0, 0)
    $body.Controls.Add($l)
  }

  # ---- game folder: the path, Choose..., and whether the game is all there ----
  & $heading 'Game folder'
  $gameRow = New-Object System.Windows.Forms.TableLayoutPanel
  $gameRow.ColumnCount = 2; $gameRow.AutoSize = $true; $gameRow.Margin = New-Object System.Windows.Forms.Padding(0)
  $gamePath = New-Object System.Windows.Forms.TextBox
  $gamePath.ReadOnly = $true; $gamePath.Width = 470; $gamePath.TabStop = $false
  $gamePath.Anchor = 'Left'
  $chooseGame = New-Object System.Windows.Forms.Button
  $chooseGame.Text = 'Choose folder...'; $chooseGame.AutoSize = $true
  $chooseGame.Margin = New-Object System.Windows.Forms.Padding(8, 0, 0, 0)
  $tips.SetToolTip($chooseGame, 'Your own dump of the game: the folder with game_scarlett_master.exe in it.')
  $gameRow.Controls.Add($gamePath, 0, 0); $gameRow.Controls.Add($chooseGame, 1, 0)
  $body.Controls.Add($gameRow)
  $gameState = New-Object System.Windows.Forms.Label
  $gameState.AutoSize = $true; $gameState.Font = $small; $gameState.MaximumSize = New-Object System.Drawing.Size(660, 0)
  $gameState.Margin = New-Object System.Windows.Forms.Padding(0, 4, 0, 0)
  $body.Controls.Add($gameState)
  $roles[$gameState] = 'keep'

  # ---- preset: one dropdown, and what it means ----
  & $heading 'Preset'
  $presetBox = New-Object System.Windows.Forms.ComboBox
  $presetBox.DropDownStyle = 'DropDownList'; $presetBox.Width = 300
  foreach ($p in $presets) { [void]$presetBox.Items.Add($p.Name) }
  [void]$presetBox.Items.Add('Custom')
  & $ownerDraw $presetBox
  $body.Controls.Add($presetBox)
  $presetNote = New-Object System.Windows.Forms.Label
  $presetNote.AutoSize = $true; $presetNote.Font = $small; $roles[$presetNote] = 'sub'
  $presetNote.MaximumSize = New-Object System.Drawing.Size(660, 0)
  $presetNote.Margin = New-Object System.Windows.Forms.Padding(0, 4, 0, 0)
  $body.Controls.Add($presetNote)

  # ---- the settings the preset sets; changing one makes it Custom ----
  & $heading 'Settings'
  $grid = New-Object System.Windows.Forms.TableLayoutPanel
  $grid.ColumnCount = 4; $grid.AutoSize = $true; $grid.Margin = New-Object System.Windows.Forms.Padding(0)
  $body.Controls.Add($grid)
  $picks = @{}
  $addPick = {
    param([string]$key, [string]$label, [string[]]$labels, [object[]]$values, [string]$tip)
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $label; $l.AutoSize = $true; $l.Anchor = 'Left'
    $l.Margin = New-Object System.Windows.Forms.Padding(0, 6, 8, 6)
    $box = New-Object System.Windows.Forms.ComboBox
    $box.DropDownStyle = 'DropDownList'; $box.Width = 215
    $box.Margin = New-Object System.Windows.Forms.Padding(0, 3, 20, 3)
    $box.Tag = @{ Labels = $labels; Values = $values }
    foreach ($t in $labels) { [void]$box.Items.Add($t) }
    & $ownerDraw $box
    if ($tip) { $tips.SetToolTip($box, $tip); $tips.SetToolTip($l, $tip) }
    $grid.Controls.Add($l); $grid.Controls.Add($box)
    $picks[$key] = $box
  }
  & $addPick 'Console' 'Console' @('Series X (sharper)', 'Series S (faster)') @('x', 's') 'Series S draws at 1280x720 inside: faster and softer.'
  & $addPick 'Res' 'Resolution' @('2560x1440', '1080p up to 1440p', '3840x2160', '3440x1440 (21:9)', '5120x1440 (32:9)') @('1440', '1080to1440', '4k', 'ultrawide', 'wide') 'Series X only. 1080p upscaled to 1440p is lighter; 4K is heavy. The ultrawide sizes fill a 21:9 or 32:9 screen, with the game''s menus and HUD kept 16:9 in the middle.'
  & $addPick 'Dlss' 'DLSS' @('Performance', 'Balanced', 'Quality', 'DLAA', "Off (game's own)") @('performance', 'balanced', 'quality', 'dlaa', 'off') 'Performance is fastest; DLAA does no upscaling and is heaviest.'
  & $addPick 'Fg' 'Frame gen' @('Off', '2x', '3x', '4x') @(0, 2, 3, 4) "Frames shown for each one rendered: smoother, with more input lag. Needs DLSS. Off: F1 can still switch it on."
  & $addPick 'Fps' 'Frame cap' @('None', '30', '60') @(1000, 30, 60) 'A cap on rendered frames. 30 is the game''s own.'
  & $addPick 'Reflex' 'NVIDIA Reflex' @('On + boost', 'On', 'Off') @('boost', 'on', 'off') 'Lower input lag. Always on with frame generation.'
  & $addPick 'Window' 'Window' @('Fullscreen', 'Window') @('full', 'window') 'Fullscreen without a border, or a window. F11 switches while playing.'
  & $addPick 'Fast' 'Speed' @('Fast', 'Plain (official)') @($true, $false) 'Fast: pipelines from pieces and parallel sending (recommended). Plain: the official settings only.'
  & $addPick 'Controls' 'Controls' @('Auto', 'Keyboard & mouse', 'Controller') @('auto', 'mnk', 'pad') "Keyboard and mouse: GTA V's keys on PC (WASD, Shift sprint, Space jump, F vehicle, R reload, Q cover, Tab weapons, Ctrl crouch), the mouse moves the camera, aims and shoots.`nController: an Xbox or PlayStation pad. Auto: keyboard and mouse unless a controller is plugged in when the game starts."

  $getPick = { param($key) $b = $picks[$key]; if ($b.SelectedIndex -lt 0) { $null } else { $b.Tag.Values[$b.SelectedIndex] } }
  $setPick = {
    param($key, $value)
    $b = $picks[$key]; $vals = $b.Tag.Values
    for ($i = 0; $i -lt $vals.Count; $i++) { if ("$($vals[$i])" -eq "$value") { $b.SelectedIndex = $i; return } }
    $b.SelectedIndex = 0
  }

  # ---- saves: export to a zip, import from one (put in place when the game next starts) ----
  & $heading 'Saves'
  $saveRow = New-Object System.Windows.Forms.FlowLayoutPanel
  $saveRow.AutoSize = $true; $saveRow.WrapContents = $false; $saveRow.Margin = New-Object System.Windows.Forms.Padding(0)
  $exportSave = New-Object System.Windows.Forms.Button
  $exportSave.Text = 'Export save...'; $exportSave.AutoSize = $true
  $exportSave.Margin = New-Object System.Windows.Forms.Padding(0, 0, 8, 0)
  $importSave = New-Object System.Windows.Forms.Button
  $importSave.Text = 'Import save...'; $importSave.AutoSize = $true
  $tips.SetToolTip($exportSave, 'Your save (progress and the game''s own storage, not its settings) into one .zip file: the same file the F1 menu''s EXPORT SAVE makes.')
  $tips.SetToolTip($importSave, "A save .zip (from the launcher, the F1 menu or another player). It is put in place when the game next starts;`nthe save it replaces is zipped into the game folder's Saves first, and your game settings are kept.")
  $saveRow.Controls.Add($exportSave); $saveRow.Controls.Add($importSave)
  $body.Controls.Add($saveRow)
  $saveNote = New-Object System.Windows.Forms.Label
  $saveNote.AutoSize = $true; $saveNote.Font = $small; $saveNote.MaximumSize = New-Object System.Drawing.Size(660, 0)
  $saveNote.Margin = New-Object System.Windows.Forms.Padding(0, 4, 0, 0)
  $roles[$saveNote] = 'sub'
  $body.Controls.Add($saveNote)

  # ---- the bottom row: performance report toggle, Precompile, Play ----
  $bottom = New-Object System.Windows.Forms.TableLayoutPanel
  $bottom.ColumnCount = 4; $bottom.AutoSize = $true; $bottom.Dock = 'Fill'
  $bottom.Margin = New-Object System.Windows.Forms.Padding(0, 20, 0, 0)
  [void]$bottom.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::AutoSize)))
  [void]$bottom.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 100)))
  [void]$bottom.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::AutoSize)))
  [void]$bottom.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::AutoSize)))
  $perf = New-Object System.Windows.Forms.CheckBox
  $perf.Appearance = 'Button'; $perf.FlatStyle = 'Flat'
  $perf.TextAlign = 'MiddleCenter'; $perf.AutoSize = $false
  $perfWidth = [System.Windows.Forms.TextRenderer]::MeasureText('Performance report: OFF', $font).Width + 36
  $perf.Size = New-Object System.Drawing.Size($perfWidth, ([System.Windows.Forms.TextRenderer]::MeasureText('Xg', $font).Height + 18))
  $perf.Checked = $perfOn
  $tips.SetToolTip($perf, "After each run, a report of its frame rate is uploaded to the project's performance page.`nNo account needed; only numbers, hardware names and settings are sent. The first one is shown before it is sent.")
  $roles[$perf] = 'keep'
  $showPerf = {
    $pal = $state.Pal
    $perf.FlatAppearance.CheckedBackColor = $pal.Accent
    if ($perf.Checked) { $perf.Text = 'Performance report: ON'; $perf.BackColor = $pal.Accent; $perf.ForeColor = [System.Drawing.Color]::White; $perf.FlatAppearance.BorderColor = $pal.Accent }
    else { $perf.Text = 'Performance report: OFF'; $perf.BackColor = $pal.Off; $perf.ForeColor = $pal.Sub; $perf.FlatAppearance.BorderColor = $pal.Border }
  }
  & $showPerf
  $perf.Add_CheckedChanged($showPerf)
  $warm = New-Object System.Windows.Forms.Button
  $warm.Text = 'Precompile, then play'; $warm.AutoSize = $true
  $warm.Padding = New-Object System.Windows.Forms.Padding(8, 4, 8, 4)
  $tips.SetToolTip($warm, "Every shader, and the pipelines earlier runs used, made before the game starts:`nonce after an update or a new graphics driver. A minute or a few; it goes on where it stopped.")
  $play = New-Object System.Windows.Forms.Button
  $play.Text = 'Play'; $play.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
  $play.AutoSize = $true; $play.FlatStyle = 'Flat'; $play.BackColor = $green; $play.ForeColor = [System.Drawing.Color]::White
  $play.FlatAppearance.BorderColor = $green
  $play.Padding = New-Object System.Windows.Forms.Padding(24, 4, 24, 4)
  $play.Margin = New-Object System.Windows.Forms.Padding(8, 3, 0, 3)
  $roles[$play] = 'keep'
  $bottom.Controls.Add($perf, 0, 0); $bottom.Controls.Add($warm, 2, 0); $bottom.Controls.Add($play, 3, 0)
  $body.Controls.Add($bottom)
  $lastLine = New-Object System.Windows.Forms.Label
  $lastLine.AutoSize = $true; $lastLine.Font = $small; $lastLine.MaximumSize = New-Object System.Drawing.Size(660, 0)
  $lastLine.Margin = New-Object System.Windows.Forms.Padding(0, 10, 0, 0)
  $lastLine.Text = $script:lastRun; $lastLine.Visible = [bool]$script:lastRun
  $body.Controls.Add($lastLine)
  $measured = New-Object System.Windows.Forms.Label
  $measured.AutoSize = $true; $measured.Font = $small; $roles[$measured] = 'sub'
  $measured.Text = 'Measured on an RTX 5070 Laptop: Recommended about 18 fps rendered, 36 shown. F1 in the game: settings.'
  $measured.Margin = New-Object System.Windows.Forms.Padding(0, 10, 0, 0)
  $body.Controls.Add($measured)
  $form.AcceptButton = $play
  $form.ActiveControl = $play

  # ---- behaviour ----
  $showGame = {
    $pal = $state.Pal
    $problems = @(Test-GameDir $state.Game)
    $gamePath.Text = if ($state.Game) { $state.Game } else { '(not chosen yet)' }
    $gamePath.SelectionStart = 0; $gamePath.SelectionLength = 0
    $tips.SetToolTip($gamePath, $gamePath.Text)
    if (-not $state.Game) {
      $gameState.Text = 'Choose the folder of your own dump of the game (the one with game_scarlett_master.exe).'; $gameState.ForeColor = $pal.Bad
    } elseif ($problems.Count -eq 0) {
      $gameState.Text = "$([char]0x2713) The game and all $($gameFiles.Count) of its files and both folders are there."; $gameState.ForeColor = $pal.Ok
    } else {
      $more = if ($problems.Count -gt 1) { " and $($problems.Count - 1) more" } else { '' }
      $gameState.Text = "Not complete: $($problems[0])$more."; $gameState.ForeColor = $pal.Bad
    }
    $ready = [bool](& $isGame $state.Game)
    $play.Enabled = $ready; $warm.Enabled = $ready
    $play.BackColor = if ($ready) { $pal.Accent } else { $pal.Disabled }
    $play.FlatAppearance.BorderColor = $play.BackColor
  }
  $chooseGame.Add_Click({
    $start = if ($state.Game) { Split-Path $state.Game -Parent } else { $null }
    $d = $null
    if ($modernPicker) {
      try { $d = [RtLauncher.FolderPicker]::Pick($form.Handle, 'Choose the game folder (the one with game_scarlett_master.exe)', $start) } catch { $d = $null; $script:modernPicker = $false }
    }
    if (-not $modernPicker) {
      $fb = New-Object System.Windows.Forms.FolderBrowserDialog
      $fb.Description = 'Choose the game folder (the one with game_scarlett_master.exe)'
      if ($start) { $fb.SelectedPath = $start }
      if ($fb.ShowDialog($form) -eq 'OK') { $d = $fb.SelectedPath }
    }
    if (-not $d) { return }
    $d = $d.TrimEnd('\', '/'); if ($d -match '^[A-Za-z]:$') { $d += '\' }
    if (-not (& $isGame $d)) {
      $below = @(Find-GameDirBelow $d)
      if ($below.Count -eq 1) { $d = $below[0] }
      elseif ($below.Count -gt 1) {
        [void][System.Windows.Forms.MessageBox]::Show($form, "More than one game folder is inside that one. Choose one of these:`n`n$($below -join "`n")", 'Game folder', 'OK', 'Information')
        return
      }
    }
    $problems = @(Test-GameDir $d)
    if ($problems.Count -gt 0) {
      $list = ($problems | Select-Object -First 8) -join "`n- "
      if ($problems.Count -gt 8) { $list += "`n... and $($problems.Count - 8) more" }
      if (-not (& $isGame $d)) {
        [void][System.Windows.Forms.MessageBox]::Show($form, "That folder does not hold the game:`n`n- $list`n`nChoose the folder with game_scarlett_master.exe in it.", 'Game folder', 'OK', 'Warning')
        return
      }
      $answer = [System.Windows.Forms.MessageBox]::Show($form, "That folder is not a complete game dump:`n`n- $list`n`nUse it anyway?", 'Game folder', 'YesNo', 'Warning')
      if ($answer -ne 'Yes') { return }
    }
    $state.Game = (Resolve-Path -LiteralPath $d).ProviderPath
    if (-not $DryRun) { Save-GameDir $state.Game }
    & $showGame
  })

  # What the frame generation box offers: what this card does, and nothing without DLSS.
  $limitFg = {
    $dlssOn = (& $getPick 'Dlss') -ne 'off'
    $picks.Fg.Enabled = $dlssOn -and $spec.MaxFg -ge 2
    $picks.Res.Enabled = (& $getPick 'Console') -eq 'x'
    if (-not $picks.Fg.Enabled) { & $setPick 'Fg' 0 }
    elseif ([int](& $getPick 'Fg') -gt $spec.MaxFg) { & $setPick 'Fg' $spec.MaxFg }
  }
  $showChoice = {
    param($ch)
    $state.Busy = $true
    foreach ($k in 'Console', 'Res', 'Dlss', 'Fg', 'Fps', 'Reflex', 'Window', 'Fast', 'Controls') { & $setPick $k $ch[$k] }
    $picks.Dlss.Enabled = [bool]$spec.Rtx
    & $limitFg
    $state.Busy = $false
  }
  $showNote = {
    $name = [string]$presetBox.SelectedItem
    $p = $presets | Where-Object { $_.Name -eq $name } | Select-Object -First 1
    if ($p) { $presetNote.Text = (@($p.Note, (Get-CardNote $p)) | Where-Object { $_ }) -join '. ' }
    else { $presetNote.Text = 'Your own settings below.' }
  }
  $presetBox.Add_SelectedIndexChanged({
    if ($state.Busy) { return }
    $name = [string]$presetBox.SelectedItem
    $p = $presets | Where-Object { $_.Name -eq $name } | Select-Object -First 1
    if ($p) {
      $ch = @{}; foreach ($k in 'Console', 'Res', 'Dlss', 'Fg', 'Fps') { $ch[$k] = $p[$k] }
      foreach ($k in 'Reflex', 'Window', 'Fast', 'Controls') { $ch[$k] = & $getPick $k }
      & $showChoice (Limit-ToCard $ch)
    }
    & $showNote
  })
  foreach ($k in $picks.Keys) {
    $picks[$k].Add_SelectionChangeCommitted({
      if ($state.Busy) { return }
      $state.Busy = $true
      & $limitFg
      if ($presetBox.SelectedItem -ne 'Custom') { $presetBox.SelectedItem = 'Custom' }
      & $showNote
      $state.Busy = $false
    })
  }

  # ---- the theme on every control but the band (which is dark in both) ----
  $applyTheme = {
    $pal = $state.Pal
    $form.BackColor = $pal.Back
    $band.BackColor = $pal.Band
    $walk = {
      param($parent)
      foreach ($ctl in $parent.Controls) {
        if ($ctl -eq $band) { continue }
        $r = $roles[$ctl]
        if ($r -eq 'keep') { continue }
        $kind = $ctl.GetType().Name
        if ($kind -eq 'TableLayoutPanel' -or $kind -eq 'FlowLayoutPanel') { $ctl.BackColor = $pal.Back; & $walk $ctl }
        elseif ($kind -eq 'Label') { $ctl.ForeColor = $(if ($r -eq 'sub') { $pal.Sub } elseif ($r -eq 'warn') { $pal.Warn } else { $pal.Text }) }
        elseif ($kind -eq 'ComboBox') { $ctl.FlatStyle = 'Flat'; $ctl.BackColor = $pal.Field; $ctl.ForeColor = $pal.Text; $ctl.Invalidate() }
        elseif ($kind -eq 'TextBox') { $ctl.BorderStyle = 'FixedSingle'; $ctl.BackColor = $pal.Field; $ctl.ForeColor = $pal.Text }
        elseif ($kind -eq 'Button') { $ctl.FlatStyle = 'Flat'; $ctl.BackColor = $pal.Button; $ctl.ForeColor = $pal.Text; $ctl.FlatAppearance.BorderColor = $pal.Border }
      }
    }
    & $walk $page
    & $showPerf
    & $showGame
    if ($form.IsHandleCreated) { Set-TitleBar $form $pal.Dark; $form.Invalidate($true) }
  }
  $themeBox.Add_SelectionChangeCommitted({
    $state.Theme = [string]$themeBox.SelectedItem
    $state.Pal = Get-Palette $state.Theme
    if (-not $DryRun) { try { New-Item -ItemType Directory -Force $home2 | Out-Null; Set-Content -LiteralPath $themeFile -Value $state.Theme -Encoding ascii } catch {} }
    & $applyTheme
  })

  # ---- saves ----
  $showSaves = {
    $t = Get-SaveTitleDir
    $has = Test-Path -LiteralPath (Join-Any $t 'saves') -PathType Container
    $pending = Test-Path -LiteralPath (Join-Any $t 'import-pending\saves') -PathType Container
    $exportSave.Enabled = $has
    $saveNote.Text = if ($pending) { 'A save import is waiting: the game puts it in place when it next starts (the save it replaces is zipped first).' }
                     elseif ($has) { 'Export makes one .zip of your save, to keep or to share. Import takes such a .zip (from here, the F1 menu or another player).' }
                     else { 'No save yet: play until the game has saved once. Import takes a save .zip (from the F1 menu or another player).' }
  }
  $saveFolder = { if ($state.Game) { Join-Any $state.Game 'Saves' } else { [Environment]::GetFolderPath('MyDocuments') } }
  $exportSave.Add_Click({
    $d = New-Object System.Windows.Forms.SaveFileDialog
    $d.Title = 'Export your save'; $d.Filter = 'Save zip (*.zip)|*.zip'; $d.OverwritePrompt = $true
    $d.FileName = "save $(Get-Date -Format 'yyyy-MM-dd HH-mm').zip"
    $folder = & $saveFolder
    if (-not (Test-Path -LiteralPath $folder)) { try { New-Item -ItemType Directory -Force $folder | Out-Null } catch { $folder = [Environment]::GetFolderPath('MyDocuments') } }
    $d.InitialDirectory = $folder
    if ($d.ShowDialog($form) -ne 'OK') { return }
    try {
      Export-Save $d.FileName
      [void][System.Windows.Forms.MessageBox]::Show($form, "Your save is in:`n$($d.FileName)`n`nAnother player imports it with Import save... in this launcher, or puts it in their game folder's Saves and picks it with IMPORT SAVE in the F1 menu.", 'Export save', 'OK', 'Information')
    } catch {
      [void][System.Windows.Forms.MessageBox]::Show($form, "The save could not be exported: $($_.Exception.Message)", 'Export save', 'OK', 'Error')
    }
  })
  $importSave.Add_Click({
    $d = New-Object System.Windows.Forms.OpenFileDialog
    $d.Title = 'Import a save'; $d.Filter = 'Save zip (*.zip)|*.zip'
    $folder = & $saveFolder
    if (Test-Path -LiteralPath $folder) { $d.InitialDirectory = $folder }
    if ($d.ShowDialog($form) -ne 'OK') { return }
    $a = [System.Windows.Forms.MessageBox]::Show($form, "Import $([IO.Path]::GetFileName($d.FileName))?`n`nIt replaces your save when the game next starts. Your save now is zipped into the game folder's Saves first, so it is not lost, and your game settings are kept.", 'Import save', 'YesNo', 'Question')
    if ($a -ne 'Yes') { return }
    try {
      Import-Save $d.FileName
      [void][System.Windows.Forms.MessageBox]::Show($form, 'Imported: the save is put in place when the game next starts.', 'Import save', 'OK', 'Information')
    } catch {
      [void][System.Windows.Forms.MessageBox]::Show($form, "The save could not be imported: $($_.Exception.Message)", 'Import save', 'OK', 'Error')
    }
    & $showSaves
  })

  $finish = {
    param([string]$action)
    $state.Action = $action
    $form.Close()
  }
  $play.Add_Click({ & $finish 'play' })
  $warm.Add_Click({ & $finish 'warm' })

  # The last choice, shown as it was.
  & $showChoice $script:c
  $state.Busy = $true
  $name = if ($presets | Where-Object { $_.Name -eq $script:c.Name }) { $script:c.Name } else { 'Custom' }
  if ($env:RT_LAUNCHER_TEST_PRESET) { $name = $env:RT_LAUNCHER_TEST_PRESET }
  $presetBox.SelectedItem = $name
  $state.Busy = $false
  if ($env:RT_LAUNCHER_TEST_PRESET) { $presetBox.SelectedItem = 'Custom'; $presetBox.SelectedItem = $name }
  & $showNote
  & $showGame
  & $showSaves
  & $applyTheme

  # (Testing: a picture of the window, and a button pressed for you.)
  $form.Add_Shown({
    Set-TitleBar $form $state.Pal.Dark
    $form.Activate()
    # (After a run: RT_LAUNCHER_TEST_SHOT_NEXT and RT_LAUNCHER_TEST_ACTION_NEXT instead.)
    $shot = if ($script:lastRun) { $env:RT_LAUNCHER_TEST_SHOT_NEXT } else { $env:RT_LAUNCHER_TEST_SHOT }
    $act = if ($script:lastRun) { $env:RT_LAUNCHER_TEST_ACTION_NEXT } else { $env:RT_LAUNCHER_TEST_ACTION }
    if ($shot) {
      $bmp = New-Object System.Drawing.Bitmap($form.Width, $form.Height)
      $form.DrawToBitmap($bmp, (New-Object System.Drawing.Rectangle(0, 0, $form.Width, $form.Height)))
      $bmp.Save($shot, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
    }
    if ($act) { & $finish $act }
  })

  Show-Console $false
  [void]$form.ShowDialog()
  Show-Console $true

  $out = @{ Action = $state.Action; Game = $state.Game; Perf = $perf.Checked }
  $ch = @{ Name = [string]$presetBox.SelectedItem }
  foreach ($k in 'Console', 'Res', 'Dlss', 'Fg', 'Fps', 'Reflex', 'Window', 'Fast', 'Controls') { $ch[$k] = & $getPick $k }
  $out.Choice = $ch
  $form.Dispose()
  $out
}

# The launcher window, then the game; after the game (and its performance report) the window opens
# again, with a line about the run, until it is closed.
$lastRun = ''
while ($true) {
  $picked = Show-LauncherWindow
  if ($picked.Perf -ne $perfOn -and -not $DryRun) {
    New-Item -ItemType Directory -Force -Path (Split-Path $perfAuto) | Out-Null
    Set-Content -LiteralPath $perfAuto -Value $(if ($picked.Perf) { 'on' } else { 'off' })
  }
  $perfOn = $picked.Perf
  if ($picked.Action -notin 'play', 'warm') { break }
  $warm = $picked.Action -eq 'warm'
  $gameDir = $picked.Game
  $game = Join-Any $gameDir 'game_scarlett_master.exe'
  foreach ($k in $picked.Choice.Keys) { $c[$k] = $picked.Choice[$k] }
  $c.Fg = [int]$c.Fg; $c.Fps = [int]$c.Fps; $c.Fast = [bool]$c.Fast
  $c = Limit-ToCard $c
  if ($DryRun) {
    $playArgs = @('play', $game, '--res', [string]$c.Res, '--dlss', [string]$c.Dlss, '--fps', [string]$c.Fps)
    if ($c.Console -eq 's') { $playArgs += '--series-s' }
    if ([int]$c.Fg -ge 2) { $playArgs += @('--framegen', [string]$c.Fg) }
    Write-Output "DRYRUN game: $gameDir"
    Write-Output "DRYRUN perf: $perfOn"
    Write-Output ("DRYRUN $(if ($warm) { 'precompile, then ' })$($c.Name): " + (($playArgs | Select-Object -Skip 2) -join ' ') + " fast=$($c.Fast) window=$($c.Window) reflex=$($c.Reflex) controls=$($c.Controls) mnk=$(Test-UseMnk $c.Controls)")
    if ($env:RT_LAUNCHER_TEST_RUNNING) {
      # (Testing the Stop game window: a stand-in process with a child of its own.)
      $standIn = Start-Process powershell -ArgumentList '-NoProfile', '-Command', 'Start-Process powershell -ArgumentList ''-NoProfile'',''-Command'',''Start-Sleep 60'' -WindowStyle Hidden; Start-Sleep 60' -WindowStyle Hidden -PassThru
      Start-Sleep 2
      $kids = @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($standIn.Id)").Count
      $t0 = Get-Date
      [void](Show-RunningWindow $standIn $c.Name)
      $left = @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($standIn.Id)").Count
      Write-Output ("DRYRUN running window: closed after {0:N0} s, stand-in ended={1}, its children before={2} after={3}" -f ((Get-Date) - $t0).TotalSeconds, $standIn.HasExited, $kids, $left)
    }
    exit 0
  }
  New-Item -ItemType Directory -Force $home2 | Out-Null
  try { ($c | ConvertTo-Json) | Set-Content -LiteralPath $lastFile -Encoding utf8 } catch {}

  # ---- first start: the shader cache and save from testing (else a copy of the Victory save) ----
  if (-not (Test-Path -LiteralPath $cache)) {
    if (-not $TestHome -and (Test-Path -LiteralPath $testCache)) { Write-Host 'Copying the shader cache from testing (first start only)...' -ForegroundColor Cyan; Copy-Item -LiteralPath $testCache -Destination $cache -Recurse }
    else { New-Item -ItemType Directory -Force $cache | Out-Null }
  }
  if (-not (Test-Path -LiteralPath $data)) {
    if (-not $TestHome -and (Test-Path -LiteralPath $testSave)) { Copy-Item -LiteralPath $testSave -Destination $data -Recurse }
    elseif (Test-Path -LiteralPath $victoryData) { Copy-Item -LiteralPath $victoryData -Destination $data -Recurse }
    else { New-Item -ItemType Directory -Force $data | Out-Null }
  }

  # ---- the command ----
  $playArgs = @('play', $game, '--res', [string]$c.Res, '--dlss', [string]$c.Dlss, '--fps', [string]$c.Fps)
  if ($c.Console -eq 's') { $playArgs += '--series-s' }
  if ([int]$c.Fg -ge 2) { $playArgs += @('--framegen', [string]$c.Fg) }
  $sets = [ordered]@{
    VICTORY_PIPELINE_SAMPLER_TABLE = '1'
    VICTORY_FULLSCREEN = $(if ($c.Window -eq 'full') { '1' } else { '0' })
    # Discord: "Playing GTA VI" with the logo; the second line names the preset. '0' turns it off.
    VICTORY_DISCORD = '1'
    VICTORY_DISCORD_STATE = "$($c.Name) preset$(if ([int]$c.Fg -ge 2) { ", $($c.Fg)x frame gen" }) | $brand"
  }
  # Keyboard and mouse: F1's MOUSE AND KEYBOARD (the mouse moves the camera, aims and shoots; the
  # keys are GTA V's), and CONTROLS left to AUTO; a controller: neither.
  if (Test-UseMnk ([string]$c.Controls)) { $sets.VICTORY_MNK = '1'; $sets.VICTORY_CONTROLS = 'auto' }
  else { $sets.VICTORY_MNK = '0'; $sets.VICTORY_CONTROLS = 'auto' }
  if ($c.Reflex -ne 'off') { $sets.VICTORY_REFLEX = $c.Reflex }
  if ($c.Fast) {
    $fast = 'VICTORY_PIPELINE_WAIT_ONCE=1 VICTORY_PIPELINE_WAIT_BACKLOG=64 VICTORY_PIPELINE_SLOW_WORKERS=8 ' +
            'VICTORY_TEXTURE_LOOK_ONCE=1 VICTORY_TEXTURE_READ_AHEAD=1 VICTORY_STAGING_NO_ZERO=1 ' +
            'VICTORY_SEND_COPIED_FIND=1 VICTORY_FILES_BUFFERED=1 ' +
            'VICTORY_MEMORY_FRESH=1 VICTORY_MEMORY_ARENAS_AHEAD=1 VICTORY_MEMORY_QUIET=1 ' +
            'VICTORY_MEMORY_LAND_SENT=1 VICTORY_MEMORY_ASK_RUNS=1 VICTORY_MEMORY_LEAN=1 ' +
            'VICTORY_MEMORY_DIRTY=1 VICTORY_MEMORY_BUFFER_FAULTS=1 VICTORY_MEMORY_FAULT_PAGES=40000 ' +
            'VICTORY_REFRESH_PROBE_US=300 VICTORY_DECLARE_ACROSS_LISTS=1 VICTORY_REFRESH_PROBE_TEXTURES=1 ' +
            'VICTORY_PIPELINE_PIECES=1 VICTORY_PIPELINE_PIECES_REFUSE_UNTRANSLATED=1 VICTORY_PIPELINE_PIECES_ONLY=graphics ' +
            'VICTORY_REFRESH_SET=1 VICTORY_TITLE_WRITE_RANGE=1 VICTORY_UNDER_PARTS=1 VICTORY_SEND_THREAD=1'
    foreach ($kv in $fast -split ' ' | Where-Object { $_ }) { $k, $v = $kv -split '=', 2; $sets[$k] = $v }
  }
  foreach ($k in $sets.Keys) { $playArgs += @('--set', "$k=$($sets[$k])") }

  # The F1 menu's own picture choices would win over this launcher's: dropped, every other F1 choice kept.
  $menuFile = Join-Any $home2 'victory-settings.txt'
  if (Test-Path -LiteralPath $menuFile) {
    $drop = '^(VICTORY_MENU_(RES|DLSS|FRAMEGEN|FPS|CONSOLE)|VICTORY_FULLSCREEN|VICTORY_REFLEX|VICTORY_MNK|VICTORY_CONTROLS)='
    (Get-Content -LiteralPath $menuFile) | Where-Object { $_ -notmatch $drop } | Set-Content -LiteralPath $menuFile -Encoding ascii
  }

  Get-ChildItem Env:VICTORY_* -ErrorAction SilentlyContinue | ForEach-Object { Remove-Item "Env:$($_.Name)" }
  $env:VICTORY_HOME = $home2
  $env:VICTORY_GAME_DIR = $gameDir
  $env:VICTORY_CACHE_DIR = $cache
  $env:VICTORY_DATA_DIR = $data
  # NVIDIA's files: VICTORY_STREAMLINE_DIR in this window, else a game's signed copies (Cyberpunk 2077), else
  # victory play's own search (nvidia-sdk beside it or in its folder; it offers NVIDIA's download).
  $slFound = @($userSl, $sl,
               'C:\Program Files (x86)\Steam\steamapps\common\Cyberpunk 2077\bin\x64') |
    Where-Object { $_ -and (Test-Path -LiteralPath (Join-Any $_ 'sl.interposer.dll')) } | Select-Object -First 1
  if ($slFound) { $env:VICTORY_STREAMLINE_DIR = $slFound }

  # ---- Precompile, then play (Kemerd's `victory precompile`): every shader translated and the pipelines of
  # earlier runs made, with this preset's own settings (some are in the shader cache's key), without starting
  # the game. It goes on where it stopped.
  if ($warm) {
    # Progress as it comes (the program's own lines, not its log).
    $show = { process { $l = "$_" -replace '\x1b\[[0-9;]*m', ''; if ($l -and $l -notmatch '^\S+\s+(INFO|DEBUG|TRACE|WARN)\s') { Write-Host "  $l" } } }
    $ErrorActionPreference = 'Continue'
    Push-Location -LiteralPath $root
    Write-Host ''
    Write-Host "Precompiling for $($c.Name): every shader, then the pipelines earlier runs used (a minute or a few)..." -ForegroundColor Cyan
    Write-Host '  Closing this window stops it; the next precompile goes on where it stopped.'
    $pre = @('precompile') + @($playArgs | Select-Object -Skip 1)
    & $exe @pre 2>&1 | & $show
    # 3 and 4: finished, with shaders that could not be translated or pipelines left (as PRECOMPILE.cmd reads them).
    $warmOk = $LASTEXITCODE -in 0, 3, 4
    Pop-Location
    $ErrorActionPreference = 'Stop'
    if ($warmOk) { Write-Host 'Precompile done. Starting the game.' -ForegroundColor Green }
    else {
      Write-Host "The precompile stopped (status $LASTEXITCODE); what it did is kept." -ForegroundColor Yellow
      if ((Read-Host 'Start the game anyway? [Enter = yes, N = no]') -match '^[nN]') { $lastRun = 'Last run: the precompile stopped, and the game was not started.'; continue }
    }
  }

  Write-Host ''
  Write-Host "Starting ($($c.Name)). F1 settings, F3 stats. Logs: $home2\logs" -ForegroundColor Cyan
  Write-Host 'The first minutes of a new preset stutter while its shaders are made; they are kept for next time.'
  $ErrorActionPreference = 'Continue'
  # In this console window, not through a filter: `victory play` asks questions on a line of their own
  # (download NVIDIA's DLSS files? AMD's FSR 3 files? Direct3D 12's update? MFG Unlocker?), and a filter
  # would hold them back until the line ends: the start looked frozen, waiting for an answer not shown.
  # Meanwhile a small window offers Stop game.
  $started = Get-Date
  $argLine = ($playArgs | ForEach-Object { if ($_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ } }) -join ' '
  $proc = Start-Process -FilePath $exe -ArgumentList $argLine -WorkingDirectory $root -NoNewWindow -PassThru
  $null = $proc.Handle   # (so its exit code can be read once it ends)
  $stopped = Show-RunningWindow $proc $c.Name
  $proc.WaitForExit()
  $code = $proc.ExitCode
  $minutes = [Math]::Round(((Get-Date) - $started).TotalMinutes)
  Write-Host "Winning - HxG Build exited (code $code)." -ForegroundColor Cyan
  $howLong = if ($minutes -lt 1) { 'under a minute' } else { "$minutes min" }
  $howEnded = if ($stopped) { 'stopped with Stop game' } elseif ($code -eq 0) { 'closed normally' } else { "ended with code $code" }
  $lastRun = "Last run: $($c.Name), $howLong, $howEnded."
  $perfResult = Join-Any (Join-Any $home2 'perf') 'last-result.txt'
  Remove-Item -LiteralPath $perfResult -ErrorAction SilentlyContinue
  if ($perfOn) {
    $runLog = Get-ChildItem -LiteralPath (Join-Any $home2 'logs') -Filter '*play-*.log' -ErrorAction SilentlyContinue |
      Where-Object { $_.LastWriteTime -ge $started } | Sort-Object LastWriteTime | Select-Object -Last 1
    $logger = Join-Any $PSScriptRoot 'Perf Logger.ps1'
    if ($runLog -and (Test-Path -LiteralPath $logger)) {
      # The report is made quietly and kept; the launcher shows it and asks whether to upload it.
      Write-Host 'Making the performance report...' -ForegroundColor Cyan
      $readResult = { if (Test-Path -LiteralPath $perfResult) { ([string](Get-Content -LiteralPath $perfResult -Raw)).Trim() } else { 'no answer from the logger' } }
      & powershell -NoProfile -ExecutionPolicy Bypass -File $logger -Log $runLog.FullName -Preset $c.Name -VictoryHome $home2 -Quiet -NoUpload -ResultFile $perfResult
      $said = & $readResult
      $kept = Get-ChildItem -LiteralPath (Join-Any $home2 'perf') -Filter '*.json' -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -ge $started } | Sort-Object LastWriteTime | Select-Object -Last 1
      if ($kept -and $said -like 'kept*') {
        $ask = Show-ReportDialog $kept.FullName
        if ($ask.Send) {
          Write-Host 'Uploading the performance report...' -ForegroundColor Cyan
          $relayArgs = if ($env:RT_LAUNCHER_TEST_RELAY) { @('-Relay', $env:RT_LAUNCHER_TEST_RELAY) } else { @() }
          & powershell -NoProfile -ExecutionPolicy Bypass -File $logger -Send $kept.FullName -Note $ask.Note -VictoryHome $home2 -Quiet -ResultFile $perfResult @relayArgs
          $said = & $readResult
        } else { $said = 'kept on this PC, not uploaded' }
      } elseif ($said -like 'stopped*') { $said = "none ($($said -replace '^stopped: ', ''))" }
      $lastRun += " Performance report: $said."
    } elseif (-not $runLog) {
      Write-Host 'No log of this run to report on.' -ForegroundColor Yellow
      $lastRun += ' Performance report: no log of this run.'
    }
  }
  Write-Host 'Back to the launcher window.' -ForegroundColor Cyan
}
