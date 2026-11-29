# VIctory-NVIDIA-RT launcher with graphics presets, fitted to the PC's graphics card.
# Start it with "RT Launcher.cmd" (double-click). Enter on the first screen starts your last choice.
#
# - Runs the exe built from Kemerd's VIctory-NVIDIA-RT source (target\release\victory.exe), through its own
#   `victory play`, so the F1 menu works (LIVE items change at once, the rest with SAVE AND RESTART NOW).
# - Its own folder %LOCALAPPDATA%\victory-nvidia-rt (saves, caches, logs, F1 settings); the Victory and
#   Neptune launchers' folders are never written.
# - DLSS and frame generation: NVIDIA's signed Streamline files, used where they are (VICTORY_STREAMLINE_DIR,
#   or Cyberpunk 2077's), else `victory play` looks for nvidia-sdk and offers NVIDIA's download.
# - The game: the folder picked with G (checked, kept in game-dir.txt), else VICTORY_GAME_DIR, else
#   victory.toml's game_dir, else asked.
# Measured at the prison window on an RTX 5070 Laptop (12 GB): Recommended about 18 fps rendered / 36 shown.
# -DryRun: show the command, start nothing. -TestHome: another folder for everything (testing a fresh install).
param([switch]$DryRun, [string]$TestHome = '')
$ErrorActionPreference = 'Stop'
# Whatever goes wrong is shown, and the window waits, instead of closing at once.
trap {
  Write-Host ''
  Write-Host "The launcher stopped: $($_.Exception.Message)" -ForegroundColor Red
  Write-Host "  at line $($_.InvocationInfo.ScriptLineNumber): $($_.InvocationInfo.Line.Trim())" -ForegroundColor DarkGray
  Read-Host 'Enter to close' | Out-Null
  exit 3   # shown already: RT Launcher.cmd does not wait again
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

function Stop-WithMessage([string]$text) { Write-Host $text -ForegroundColor Red; Read-Host 'Enter to exit' | Out-Null; exit 3 }
if (-not (Test-Path -LiteralPath $exe)) { Stop-WithMessage "Not built: $exe" }
# The game's folder (your own dump, with game_scarlett_master.exe): VICTORY_GAME_DIR, else victory.toml's
# game_dir in this folder, else a Victory set-up beside this one, else asked once and remembered.
$gameDirFile = Join-Any $home2 'game-dir.txt'
function Get-ConfigGameDir([string]$program, [string]$folder) {
  if (-not (Test-Path -LiteralPath $program)) { return $null }
  Push-Location -LiteralPath $folder
  try { $m = (& $program config 2>$null) | Select-String '^game_dir\s*:\s*(.+)$' | Select-Object -First 1 } finally { Pop-Location }
  if ($m -and $m.Matches[0].Groups[1].Value -notmatch '^\(') { $m.Matches[0].Groups[1].Value.Trim() } else { $null }
}
$isGame = { param($d) $d -and (Test-Path -LiteralPath (Join-Any $d 'game_scarlett_master.exe') -PathType Leaf) }
# What a complete dump has: the game's exe, its archives (shaders.rpf is what W translates) and folders.
$gameFiles = @('game_scarlett_master.exe', 'common.rpf', 'data.rpf', 'shaders.rpf', 'script.rpf', 'textures.rpf',
               'levels.rpf', 'anim.rpf', 'audio.rpf', 'movies.rpf', 'packs.rpf', 'navmeshes.rpf', 'MicrosoftGame.Config')
$gameFolders = @('data', 'pack')
# Checks a game folder; returns its problems (none = good).
function Test-GameDir([string]$d) {
  $p = @()
  if (-not $d) { return @('no folder given') }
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
# G (and a first start with no game found): asks for the folder, checks it, keeps it in game-dir.txt.
# Returns the folder, or $null when left with Enter.
function Select-GameDir([string]$current) {
  Write-Host ''
  Write-Host 'Game folder: your own dump of the game, the folder with game_scarlett_master.exe in it.' -ForegroundColor Cyan
  if ($current) { Write-Host "  Now: $current" }
  while ($true) {
    $d = ([string](Read-Host 'Folder (paste the path; Enter to leave it as it is)')).Trim().Trim('"').Trim("'").Trim()
    if (-not $d) { return $null }
    $d = $d.TrimEnd('\', '/')
    if ($d -match '^[A-Za-z]:$') { $d += '\' }
    if ((Test-Path -LiteralPath $d -PathType Leaf) -and (Split-Path $d -Leaf) -ieq 'game_scarlett_master.exe') { $d = Split-Path $d -Parent }
    if ((Test-Path -LiteralPath $d -PathType Container) -and -not (& $isGame $d)) {
      $below = @(Find-GameDirBelow $d)
      if ($below.Count -eq 1) { Write-Host "  The game is one folder down: $($below[0])" -ForegroundColor Yellow; $d = $below[0] }
      elseif ($below.Count -gt 1) { Write-Host '  More than one game folder is below that one; give one of these:' -ForegroundColor Yellow; $below | ForEach-Object { Write-Host "    $_" }; continue }
    }
    $problems = @(Test-GameDir $d)
    if ($problems.Count -eq 0) {
      $d = (Resolve-Path -LiteralPath $d).ProviderPath
      Write-Host "  Checked: the game and all $($gameFiles.Count) of its files and both folders are there." -ForegroundColor Green
      New-Item -ItemType Directory -Force $home2 | Out-Null
      Set-Content -LiteralPath $gameDirFile -Value $d -Encoding utf8
      if ($env:VICTORY_GAME_DIR -and $env:VICTORY_GAME_DIR -ne $d) { Write-Host "  (VICTORY_GAME_DIR is set to $($env:VICTORY_GAME_DIR) on this PC; this launcher now uses the folder above.)" -ForegroundColor DarkGray }
      return $d
    }
    Write-Host '  That folder is not a complete game dump:' -ForegroundColor Red
    $problems | Select-Object -First 8 | ForEach-Object { Write-Host "    - $_" -ForegroundColor Red }
    if ($problems.Count -gt 8) { Write-Host "    ... and $($problems.Count - 8) more" -ForegroundColor Red }
    if (& $isGame $d) {
      if ((Read-Host '  Use it anyway? [y = yes, Enter = give another folder]') -match '^[yY]') {
        $d = (Resolve-Path -LiteralPath $d).ProviderPath
        New-Item -ItemType Directory -Force $home2 | Out-Null
        Set-Content -LiteralPath $gameDirFile -Value $d -Encoding utf8
        return $d
      }
    }
  }
}
# Where the game is: the folder picked with G (game-dir.txt), else VICTORY_GAME_DIR, else victory.toml's
# game_dir here, else a Victory set-up beside this one, else asked.
$gameDir = $null
if (Test-Path -LiteralPath $gameDirFile) { $gameDir = [string](Get-Content -LiteralPath $gameDirFile -TotalCount 1) ; if ($gameDir) { $gameDir = $gameDir.Trim() } }
if (-not (& $isGame $gameDir)) { $gameDir = $env:VICTORY_GAME_DIR }
if (-not (& $isGame $gameDir)) { $gameDir = Get-ConfigGameDir $exe $root }
if (-not (& $isGame $gameDir)) {
  $sibling = Join-Any (Split-Path $root -Parent) 'victory-gta6'
  $gameDir = Get-ConfigGameDir (Join-Any $sibling 'target\release\victory.exe') $sibling
}
if (-not (& $isGame $gameDir)) {
  Write-Host 'The game was not found.'
  $gameDir = Select-GameDir $null
  if (-not $gameDir) { exit 0 }
} else {
  New-Item -ItemType Directory -Force $home2 | Out-Null
  Set-Content -LiteralPath $gameDirFile -Value $gameDir -Encoding utf8
}
$game = Join-Any $gameDir 'game_scarlett_master.exe'
if (-not $DryRun -and -not $TestHome -and (Get-Process victory -ErrorAction SilentlyContinue)) { Stop-WithMessage 'Victory is already running. Close it first.' }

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
$presets = [ordered]@{
  '1' = @{ Name = 'Recommended';  Console = 'x'; Res = '1440'; Dlss = 'performance'; Fg = 2; Fps = 1000
           Note = 'Series X 1440p, DLSS Performance, 2x frame gen' }
  '2' = @{ Name = 'Smoothest';    Console = 'x'; Res = '1440'; Dlss = 'performance'; Fg = 3; Fps = 1000
           Note = 'Series X 1440p, DLSS Performance, 3x frame gen (more input lag)' }
  '3' = @{ Name = 'Max FPS';      Console = 's'; Res = '1440'; Dlss = 'performance'; Fg = 4; Fps = 1000
           Note = 'Series S, DLSS Performance, 4x frame gen (softest picture)' }
  '4' = @{ Name = 'Balanced';     Console = 'x'; Res = '1440'; Dlss = 'balanced';    Fg = 2; Fps = 1000
           Note = 'Series X 1440p, DLSS Balanced, 2x frame gen' }
  '5' = @{ Name = 'Sharpest';     Console = 'x'; Res = '1440'; Dlss = 'quality';     Fg = 2; Fps = 1000
           Note = 'Series X 1440p, DLSS Quality, 2x frame gen' }
  '6' = @{ Name = 'Low latency';  Console = 'x'; Res = '1440'; Dlss = 'performance'; Fg = 0; Fps = 1000
           Note = 'Series X 1440p, DLSS Performance, no frame gen (most responsive)' }
  '7' = @{ Name = 'Series S classic'; Console = 's'; Res = '1440'; Dlss = 'off'; Fg = 0; Fps = 1000
           Note = "Series S with the game's own upscaler, no DLSS (if DLSS gives trouble)" }
}
# What this card can do: no DLSS without an RTX card, and frame generation no further than the card goes.
function Limit-ToCard($c) {
  if (-not $spec.Rtx) { $c.Dlss = 'off' }
  if ($c.Dlss -eq 'off') { $c.Fg = 0 }
  if ([int]$c.Fg -gt $spec.MaxFg) { $c.Fg = if ($spec.MaxFg -ge 2) { $spec.MaxFg } else { 0 } }
  $c
}
function Get-CardNote($p) {
  $c = Limit-ToCard (@{ Dlss = $p.Dlss; Fg = $p.Fg })
  if ($c.Dlss -ne $p.Dlss) { return '  [this card: no DLSS, the game''s own upscaler]' }
  $by = if ($spec.FgKind -eq 'FSR 3') { ' by FSR 3' } else { '' }
  if ([int]$c.Fg -ne [int]$p.Fg) { return $(if ([int]$c.Fg -ge 2) { "  [this card: $($c.Fg)x$by]" } else { '  [this card: no frame gen]' }) }
  if ($by -and [int]$c.Fg -ge 2) { return "  [this card: frame gen$by]" }
  ''
}
$defaults = @{ Name = 'Recommended'; Console = 'x'; Res = '1440'; Dlss = 'performance'; Fg = 2; Fps = 1000
               Fast = $true; Window = 'full'; Reflex = 'boost' }

function Read-Last {
  $c = $defaults.Clone()
  try { if (Test-Path -LiteralPath $lastFile) { (Get-Content -LiteralPath $lastFile -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $c[$_.Name] = $_.Value } } } catch {}
  $c
}
function Show-Choice($c) {
  $console = if ($c.Console -eq 's') { 'Series S (1280x720 inside, faster, softer)' } else { 'Series X' }
  $res = @{ '1440' = '2560x1440'; '1080to1440' = '1920x1080 upscaled to 2560x1440'; '4k' = '3840x2160' }[[string]$c.Res]
  $fg = if ([int]$c.Fg -ge 2) { "$($c.Fg)x (frames shown for each one rendered)" } elseif ($spec.MaxFg -ge 2) { 'off (F1 can switch it on)' } else { 'off (this card has none)' }
  $fps = if ([int]$c.Fps -ge 1000) { 'none' } else { "$($c.Fps)" }
  Write-Host "  Preset         $($c.Name)"
  Write-Host "  Console        $console"
  Write-Host "  Resolution     $res"
  Write-Host "  DLSS           $($c.Dlss)"
  Write-Host "  Frame gen      $fg"
  Write-Host "  Frame cap      $fps"
  Write-Host "  Speed          $(if ($c.Fast) { 'fast' } else { 'plain (official settings)' })"
  Write-Host "  Window         $(if ($c.Window -eq 'full') { 'fullscreen, no border' } else { 'window' })"
  Write-Host "  Reflex         $($c.Reflex)"
}
function Read-Pick([string]$title, [string[]]$labels, [object[]]$values, $current) {
  Write-Host ''
  Write-Host $title -ForegroundColor Cyan
  for ($i = 0; $i -lt $labels.Count; $i++) {
    $mark = if ("$($values[$i])" -eq "$current") { '  <- now' } else { '' }
    Write-Host "  $($i + 1). $($labels[$i])$mark"
  }
  $a = Read-Host 'Choice [Enter keeps it]'
  if ($a -match '^\d+$' -and [int]$a -ge 1 -and [int]$a -le $labels.Count) { return $values[[int]$a - 1] }
  $current
}

$c = Limit-ToCard (Read-Last)
# P: the perf logger after each run (`Perf Logger.ps1`, beside this script): on while this file says so.
$perfAuto = Join-Any (Join-Any $home2 'perf') 'after-each-run.txt'
$perfOn = (Test-Path -LiteralPath $perfAuto) -and ((Get-Content -LiteralPath $perfAuto -Raw) -match 'on')
do {
$gameProblems = @(Test-GameDir $gameDir)
Clear-Host
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '  VIctory-NVIDIA-RT' -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan
$vram = if ($spec.VramGb) { " ($($spec.VramGb) GB)" } else { '' }
$fgText = switch ($spec.MaxFg) { 4 { 'DLSS and frame generation up to 4x' } 2 { if ($spec.FgKind -eq 'FSR 3') { 'DLSS, and 2x frame generation by AMD FSR 3 (DLSS''s needs RTX 40 or later)' } else { 'DLSS and 2x frame generation' } } default { 'no DLSS or frame generation' } }
Write-Host "  Graphics   $($spec.Gpu)${vram}: $fgText"
Write-Host "  Processor  $($spec.Cpu)$(if ($spec.Cores) { ", $($spec.Cores) cores / $($spec.Threads) threads" })"
Write-Host "  Memory     $(if ($spec.RamGb) { "$($spec.RamGb) GB" } else { 'unknown' })"
if (-not $spec.Nvidia) { Write-Host '  This build is made for NVIDIA GeForce RTX cards; on this card it may not run well, or at all.' -ForegroundColor Yellow }
elseif (-not $spec.Rtx) { Write-Host '  DLSS needs a GeForce RTX card: the presets use the game''s own upscaler here.' -ForegroundColor Yellow }
if ($spec.VramGb -and $spec.VramGb -lt 10) { Write-Host "  $($spec.VramGb) GB of graphics memory is little for Series X: try Max FPS (Series S) if it stutters or crashes." -ForegroundColor Yellow }
if ($spec.RamGb -and $spec.RamGb -lt 30) { Write-Host "  $($spec.RamGb) GB of memory: 32 GB or more is needed; it may not start or may stop part way." -ForegroundColor Yellow }
Write-Host "  Game       $gameDir"
if ($gameProblems.Count) { Write-Host "  The game folder is not complete ($($gameProblems[0])$(if ($gameProblems.Count -gt 1) { " and $($gameProblems.Count - 1) more" })): press G to check it or pick another." -ForegroundColor Yellow }
Write-Host ''
Write-Host 'Last choice:'
Show-Choice $c
Write-Host ''
Write-Host 'Presets:'
foreach ($k in $presets.Keys) { Write-Host ("  {0}. {1,-17} {2}{3}" -f $k, $presets[$k].Name, $presets[$k].Note, (Get-CardNote $presets[$k])) }
Write-Host '  (Measured on an RTX 5070 Laptop: Recommended about 18 fps rendered, 36 shown.)' -ForegroundColor DarkGray
Write-Host '  C. Custom: pick every setting yourself'
Write-Host '  W. Precompile first: every shader and the pipelines earlier runs used, then start the'
Write-Host '     last choice (once after an update or a new driver; a minute or a few, and closing'
Write-Host '     the window stops it: the next W goes on where it stopped)'
Write-Host '  G. Game folder: pick it and check that the game is all there'
Write-Host "  P. Performance report after each run: $(if ($perfOn) { 'ON' } else { 'off' }) (P switches it; reports are uploaded,"
Write-Host '     no account needed; the first one is shown before it is sent)'
Write-Host ''
$a = ([string](Read-Host 'Enter starts the last choice, or pick 1-7 / C / W / G / P')).Trim()
if ($a -ieq 'G') {
  $picked = Select-GameDir $gameDir
  if ($picked) { $gameDir = $picked; $game = Join-Any $gameDir 'game_scarlett_master.exe' }
  else { Write-Host ''; $problems = @(Test-GameDir $gameDir); if ($problems.Count) { $problems | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red } } else { Write-Host "  Kept, and checked: $gameDir" -ForegroundColor Green } }
  if ($DryRun) { Write-Output "DRYRUN game: $gameDir" }
  Read-Host 'Enter to go back to the menu' | Out-Null
}
if ($a -ieq 'P') {
  $perfOn = -not $perfOn
  if (-not $DryRun) { New-Item -ItemType Directory -Force -Path (Split-Path $perfAuto) | Out-Null; Set-Content -LiteralPath $perfAuto -Value $(if ($perfOn) { 'on' } else { 'off' }) }
  if ($DryRun) { Write-Output "DRYRUN perf: $perfOn" }
}
} while ($a -ieq 'G' -or $a -ieq 'P')
$warm = $a -ieq 'W'
if ($presets.Contains($a)) {
  foreach ($k in 'Name', 'Console', 'Res', 'Dlss', 'Fg', 'Fps') { $c[$k] = $presets[$a][$k] }
} elseif ($a -ieq 'C') {
  $c.Name = 'Custom'
  $c.Console = Read-Pick 'Console profile' @('Series X (sharper)', 'Series S (1280x720 inside: faster, softer)') @('x', 's') $c.Console
  if ($c.Console -eq 'x') {
    $c.Res = Read-Pick 'Resolution' @('2560x1440 native', '1920x1080 upscaled to 1440 (lighter)', '3840x2160 (heavy)') @('1440', '1080to1440', '4k') $c.Res
  }
  $c.Dlss = Read-Pick 'DLSS (upscaler)' @('Performance (fastest)', 'Balanced', 'Quality', 'DLAA (no upscaling, heaviest)', "Off (the game's own upscaler)") @('performance', 'balanced', 'quality', 'dlaa', 'off') $c.Dlss
  if ($c.Dlss -ne 'off' -and $spec.MaxFg -ge 2) {
    $fgLabels = @('Off (ready: F1 can switch it on)', '2x', '3x', '4x') | Select-Object -First ($spec.MaxFg)
    $fgValues = @(0, 2, 3, 4) | Select-Object -First ($spec.MaxFg)
    $c.Fg = Read-Pick 'Frame generation (needs DLSS; more = smoother, more input lag)' $fgLabels $fgValues $c.Fg
  } else { $c.Fg = 0 }
  $c.Fps = Read-Pick 'Frame rate cap (rendered frames)' @('None', '30 (the game''s own)', '60') @(1000, 30, 60) $c.Fps
  $c.Fast = Read-Pick 'Speed settings' @('Fast (recommended: pipelines from pieces, parallel submit)', 'Plain (the official settings only)') @($true, $false) $c.Fast
  $c.Window = Read-Pick 'Window' @('Fullscreen, no border', 'Window') @('full', 'window') $c.Window
  $c.Reflex = Read-Pick 'NVIDIA Reflex (lower input lag)' @('On + boost', 'On', 'Off (still on with frame generation)') @('boost', 'on', 'off') $c.Reflex
}
$c = Limit-ToCard $c
if ($DryRun) {
  $playArgs = @('play', $game, '--res', [string]$c.Res, '--dlss', [string]$c.Dlss, '--fps', [string]$c.Fps)
  if ($c.Console -eq 's') { $playArgs += '--series-s' }
  if ([int]$c.Fg -ge 2) { $playArgs += @('--framegen', [string]$c.Fg) }
  Write-Output ("DRYRUN $($c.Name): " + (($playArgs | Select-Object -Skip 2) -join ' ') + " fast=$($c.Fast) window=$($c.Window) reflex=$($c.Reflex)")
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
  VICTORY_DISCORD_STATE = "$($c.Name) preset$(if ([int]$c.Fg -ge 2) { ", $($c.Fg)x frame gen" })"
}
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
  $drop = '^(VICTORY_MENU_(RES|DLSS|FRAMEGEN|FPS|CONSOLE)|VICTORY_FULLSCREEN|VICTORY_REFLEX)='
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

# ---- W: precompile (Kemerd's `victory precompile`): every shader translated and the pipelines of
# earlier runs made, with this preset's own settings (some are in the shader cache's key), without starting
# the game. It goes on where it stopped.
if ($warm) {
  # Progress as it comes (the program's own lines, not its log).
  $show = { process { $l = "$_" -replace '\x1b\[[0-9;]*m', ''; if ($l -and $l -notmatch '^\S+\s+(INFO|DEBUG|TRACE|WARN)\s') { Write-Host "  $l" } } }
  $ErrorActionPreference = 'Continue'
  Push-Location -LiteralPath $root
  Write-Host ''
  Write-Host "Precompiling for $($c.Name): every shader, then the pipelines earlier runs used (a minute or a few)..." -ForegroundColor Cyan
  Write-Host '  Closing this window stops it; the next W goes on where it stopped.'
  $pre = @('precompile') + @($playArgs | Select-Object -Skip 1)
  & $exe @pre 2>&1 | & $show
  # 3 and 4: finished, with shaders that could not be translated or pipelines left (as PRECOMPILE.cmd reads them).
  $warmOk = $LASTEXITCODE -in 0, 3, 4
  if (-not $warmOk) { Write-Host "The precompile stopped (status $LASTEXITCODE); what it did is kept." -ForegroundColor Yellow }
  Pop-Location
  if ($warmOk) { Write-Host 'Precompile done.' -ForegroundColor Green }
  $ErrorActionPreference = 'Stop'
  if ((Read-Host 'Start the game now? [Enter = yes, N = no]') -match '^[nN]') { exit 0 }
}

Write-Host ''
Write-Host "Starting ($($c.Name)). F1 settings, F3 stats. Logs: $home2\logs" -ForegroundColor Cyan
Write-Host 'The first minutes of a new preset stutter while its shaders are made; they are kept for next time.'
Push-Location -LiteralPath $root
$ErrorActionPreference = 'Continue'
# Straight to this window, not through a filter: `victory play` asks questions on a line of their own
# (download NVIDIA's DLSS files? AMD's FSR 3 files? Direct3D 12's update? MFG Unlocker?), and a filter
# would hold them back until the line ends: the start looked frozen, waiting for an answer not shown.
$started = Get-Date
& $exe @playArgs
$code = $LASTEXITCODE
Pop-Location
Write-Host "VIctory-NVIDIA-RT exited (code $code)." -ForegroundColor Cyan
if ($perfOn) {
  $runLog = Get-ChildItem -LiteralPath (Join-Any $home2 'logs') -Filter '*play-*.log' -ErrorAction SilentlyContinue |
    Where-Object { $_.LastWriteTime -ge $started } | Sort-Object LastWriteTime | Select-Object -Last 1
  $logger = Join-Any $PSScriptRoot 'Perf Logger.ps1'
  if ($runLog -and (Test-Path -LiteralPath $logger)) {
    Write-Host ''
    Write-Host 'Performance report (P in the menu switches it off):' -ForegroundColor Cyan
    & powershell -NoProfile -ExecutionPolicy Bypass -File $logger -Log $runLog.FullName -Preset $c.Name -VictoryHome $home2 -NoPause
  } elseif (-not $runLog) { Write-Host 'No log of this run to report on.' -ForegroundColor Yellow }
}
Read-Host 'Enter to close' | Out-Null
