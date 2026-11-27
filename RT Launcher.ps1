# VIctory-NVIDIA-RT launcher for an RTX 5070 Laptop (12 GB) with graphics presets.
# Start it with "RT Launcher.cmd" (double-click). Enter on the first screen starts your last choice.
#
# - Runs the exe built from Kemerd's VIctory-NVIDIA-RT source (target\release\victory.exe), through its own
#   `victory play`, so the F1 menu works (LIVE items change at once, the rest with SAVE AND RESTART NOW).
# - Its own folder %LOCALAPPDATA%\victory-nvidia-rt (saves, caches, logs, F1 settings); the Victory and
#   Neptune launchers' folders are never written.
# - DLSS and frame generation: NVIDIA's signed Streamline files, used where they are (VICTORY_STREAMLINE_DIR,
#   or Cyberpunk 2077's), else `victory play` looks for nvidia-sdk and offers NVIDIA's download.
# - The game: VICTORY_GAME_DIR, victory.toml's game_dir, or asked once (kept in game-dir.txt).
# Prison window measured on this laptop: Recommended about 18 fps rendered / 36 shown (Neptune: 11).
param([switch]$DryRun)   # -DryRun: show the command, start nothing
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
# victory.exe beside this file (the release zip), else the one built in this folder.
$exe = Join-Path $root 'victory.exe'
if (-not (Test-Path -LiteralPath $exe)) { $exe = Join-Path $root 'target\release\victory.exe' }
$sl = 'D:\Games\Steam\steamapps\common\Cyberpunk 2077\bin\x64'
$userSl = $env:VICTORY_STREAMLINE_DIR
$home2 = Join-Path $env:LOCALAPPDATA 'victory-nvidia-rt'
$cache = Join-Path $home2 'cache'
$data = Join-Path $home2 'data'
$lastFile = Join-Path $home2 'launcher-last.json'
$testCache = Join-Path $env:LOCALAPPDATA 'victory-smoke\nvidia-rt-cache'
$testSave = Join-Path $env:LOCALAPPDATA 'victory-smoke\nvidia-rt-x-perf-fg2\data'
$victoryData = Join-Path $env:LOCALAPPDATA 'victory\data'

function Stop-WithMessage([string]$text) { Write-Host $text -ForegroundColor Red; Read-Host 'Enter to exit' | Out-Null; exit 1 }
if (-not (Test-Path -LiteralPath $exe)) { Stop-WithMessage "Not built: $exe" }
# The game's folder (your own dump, with game_scarlett_master.exe): VICTORY_GAME_DIR, else victory.toml's
# game_dir in this folder, else a Victory set-up beside this one, else asked once and remembered.
$gameDirFile = Join-Path $home2 'game-dir.txt'
function Get-ConfigGameDir([string]$program, [string]$folder) {
  if (-not (Test-Path -LiteralPath $program)) { return $null }
  Push-Location -LiteralPath $folder
  try { $m = (& $program config 2>$null) | Select-String '^game_dir\s*:\s*(.+)$' | Select-Object -First 1 } finally { Pop-Location }
  if ($m -and $m.Matches[0].Groups[1].Value -notmatch '^\(') { $m.Matches[0].Groups[1].Value.Trim() } else { $null }
}
$isGame = { param($d) $d -and (Test-Path -LiteralPath (Join-Path $d 'game_scarlett_master.exe')) }
$gameDir = $env:VICTORY_GAME_DIR
if (-not (& $isGame $gameDir)) { $gameDir = Get-ConfigGameDir $exe $root }
if (-not (& $isGame $gameDir) -and (Test-Path -LiteralPath $gameDirFile)) { $gameDir = (Get-Content -LiteralPath $gameDirFile -TotalCount 1).Trim() }
if (-not (& $isGame $gameDir)) {
  $sibling = Join-Path (Split-Path $root -Parent) 'victory-gta6'
  $gameDir = Get-ConfigGameDir (Join-Path $sibling 'target\release\victory.exe') $sibling
}
while (-not (& $isGame $gameDir)) {
  $gameDir = (Read-Host 'Folder of your own game dump (the one with game_scarlett_master.exe); Enter to exit').Trim('" ')
  if (-not $gameDir) { exit 1 }
}
New-Item -ItemType Directory -Force $home2 | Out-Null
Set-Content -LiteralPath $gameDirFile -Value $gameDir -Encoding utf8
$game = Join-Path $gameDir 'game_scarlett_master.exe'
if (-not $DryRun -and (Get-Process victory -ErrorAction SilentlyContinue)) { Stop-WithMessage 'Victory is already running. Close it first.' }

# ---- presets: console, resolution, DLSS mode, frame generation (0 = ready, off in F1), frame cap ----
$presets = [ordered]@{
  '1' = @{ Name = 'Recommended';  Console = 'x'; Res = '1440'; Dlss = 'performance'; Fg = 2; Fps = 1000
           Note = 'Series X 1440p, DLSS Performance, 2x frame gen   (~18 rendered / ~36 shown)' }
  '2' = @{ Name = 'Smoothest';    Console = 'x'; Res = '1440'; Dlss = 'performance'; Fg = 3; Fps = 1000
           Note = 'Series X 1440p, DLSS Performance, 3x frame gen   (~18 / ~54, more lag)' }
  '3' = @{ Name = 'Max FPS';      Console = 's'; Res = '1440'; Dlss = 'performance'; Fg = 4; Fps = 1000
           Note = 'Series S, DLSS Performance, 4x frame gen         (~19 / ~76, softest picture)' }
  '4' = @{ Name = 'Balanced';     Console = 'x'; Res = '1440'; Dlss = 'balanced';    Fg = 2; Fps = 1000
           Note = 'Series X 1440p, DLSS Balanced, 2x frame gen      (a little sharper, a little slower)' }
  '5' = @{ Name = 'Sharpest';     Console = 'x'; Res = '1440'; Dlss = 'quality';     Fg = 2; Fps = 1000
           Note = 'Series X 1440p, DLSS Quality, 2x frame gen       (~15 / ~30)' }
  '6' = @{ Name = 'Low latency';  Console = 'x'; Res = '1440'; Dlss = 'performance'; Fg = 0; Fps = 1000
           Note = 'Series X 1440p, DLSS Performance, no frame gen   (~18, most responsive)' }
  '7' = @{ Name = 'Series S classic'; Console = 's'; Res = '1440'; Dlss = 'off'; Fg = 0; Fps = 1000
           Note = "Series S with the game's own upscaler, no DLSS   (if DLSS gives trouble)" }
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
  $fg = if ([int]$c.Fg -ge 2) { "$($c.Fg)x (frames shown for each one rendered)" } else { 'off (F1 can switch it on)' }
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

$c = Read-Last
Clear-Host
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '  VIctory-NVIDIA-RT  (RTX 5070 Laptop)' -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host 'Last choice:'
Show-Choice $c
Write-Host ''
Write-Host 'Presets:'
foreach ($k in $presets.Keys) { Write-Host ("  {0}. {1,-17} {2}" -f $k, $presets[$k].Name, $presets[$k].Note) }
Write-Host '  C. Custom: pick every setting yourself'
Write-Host '  W. Warm up first: translate every shader and make every known pipeline, then start'
Write-Host '     the last choice (once after an update or a new driver; can take an hour or more,'
Write-Host '     and closing the window stops it: the next W goes on where it stopped)'
Write-Host ''
$a = (Read-Host 'Enter starts the last choice, or pick 1-7 / C / W').Trim()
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
  if ($c.Dlss -ne 'off') {
    $c.Fg = Read-Pick 'Frame generation (needs DLSS; more = smoother, more input lag)' @('Off (ready: F1 can switch it on)', '2x', '3x', '4x') @(0, 2, 3, 4) $c.Fg
  } else { $c.Fg = 0 }
  $c.Fps = Read-Pick 'Frame rate cap (rendered frames)' @('None', '30 (the game''s own)', '60') @(1000, 30, 60) $c.Fps
  $c.Fast = Read-Pick 'Speed settings' @('Fast (recommended: pipelines from pieces, parallel submit)', 'Plain (the official settings only)') @($true, $false) $c.Fast
  $c.Window = Read-Pick 'Window' @('Fullscreen, no border', 'Window') @('full', 'window') $c.Window
  $c.Reflex = Read-Pick 'NVIDIA Reflex (lower input lag)' @('On + boost', 'On', 'Off (still on with frame generation)') @('boost', 'on', 'off') $c.Reflex
}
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
  if (Test-Path -LiteralPath $testCache) { Write-Host 'Copying the shader cache from testing (first start only)...' -ForegroundColor Cyan; Copy-Item -LiteralPath $testCache -Destination $cache -Recurse }
  else { New-Item -ItemType Directory -Force $cache | Out-Null }
}
if (-not (Test-Path -LiteralPath $data)) {
  if (Test-Path -LiteralPath $testSave) { Copy-Item -LiteralPath $testSave -Destination $data -Recurse }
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
$menuFile = Join-Path $home2 'victory-settings.txt'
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
  Where-Object { $_ -and (Test-Path -LiteralPath (Join-Path $_ 'sl.interposer.dll')) } | Select-Object -First 1
if ($slFound) { $env:VICTORY_STREAMLINE_DIR = $slFound }

# ---- W: shaders and pipelines made ahead (after WARM_SHADERS_PIPELINES.bat) ----
# With the game's own switches (the sampler table changes how pipelines are made, so the driver's cache
# must hold them that way) and NVIDIA's 32-lane waves, as the game sets them on this card.
if ($warm) {
  foreach ($k in $sets.Keys) { Set-Item "Env:$k" $sets[$k] }
  $env:VICTORY_HOST_WAVE = '32'
  $threads = [Environment]::ProcessorCount
  $ErrorActionPreference = 'Continue'
  Push-Location $root
  Write-Host ''
  Write-Host "[1/2] Translating every shader of the game into the cache ($([Math]::Max(1, $threads - 4)) threads)..." -ForegroundColor Cyan
  & $exe shaders --jobs ([Math]::Max(1, $threads - 4)) 2>&1 | ForEach-Object { "$_" } | Select-Object -Last 3
  $shadersOk = $LASTEXITCODE -eq 0
  if ($shadersOk) {
    Write-Host "[2/2] Making every known pipeline in the NVIDIA driver's cache ($([Math]::Max(1, $threads / 2)) at once)..." -ForegroundColor Cyan
    Write-Host '      (pipelines earlier runs wrote down; it goes on where it stopped if closed)'
    & $exe warm --jobs ([Math]::Max(1, $threads / 2)) 2>&1 | ForEach-Object { "$_" } | Select-Object -Last 3
  }
  Pop-Location
  if (-not $shadersOk -or $LASTEXITCODE -ne 0) { Write-Host 'The warm-up stopped with an error (above); the game starts anyway.' -ForegroundColor Yellow }
  else { Write-Host 'Warm-up done.' -ForegroundColor Green }
  $ErrorActionPreference = 'Stop'
  foreach ($k in @($sets.Keys) + 'VICTORY_HOST_WAVE') { Remove-Item "Env:$k" -ErrorAction SilentlyContinue }
}

Write-Host ''
Write-Host "Starting ($($c.Name)). F1 settings, F3 stats. Logs: $home2\logs" -ForegroundColor Cyan
Write-Host 'The first minutes of a new preset stutter while its shaders are made; they are kept for next time.'
Push-Location $root
$ErrorActionPreference = 'Continue'
& $exe @playArgs 2>&1 | ForEach-Object { "$_" } | Select-String -NotMatch ' (DEBUG|TRACE) ' | ForEach-Object { $_.Line }
$code = $LASTEXITCODE
Pop-Location
Write-Host "VIctory-NVIDIA-RT exited (code $code)." -ForegroundColor Cyan
Read-Host 'Enter to close' | Out-Null
