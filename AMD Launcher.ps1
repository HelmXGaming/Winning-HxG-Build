# VIctory AMD launcher (DexNom RayTime) with graphics presets, fitted to the PC's graphics card.
# Start it with "AMD Launcher.cmd" (double-click). Enter on the first screen starts your last choice.
#
# - Runs DexNom's own programs (victory-play.exe, victory-warm.exe, victory.exe), copied into
#   %LOCALAPPDATA%\victory-amd: saves (state), shader cache (cache) and logs (logs) live there, so a new zip
#   keeps them. A DexNom Setup.cmd install's saves and cache are copied in on the first start.
# - FSR 4 (the 4K presets): AMD's FidelityFX provider (amd_fidelityfx_upscaler_dx12.dll), not included: in
#   VICTORY_FIDELITYFX_DIR, a "fidelityfx" folder beside this file or in %LOCALAPPDATA%\victory-amd, or a
#   DexNom install's. Without it the presets use 1440p and the game's own upscaler.
# - The game: the folder picked with G (checked, kept in game-dir.txt), else VICTORY_GAME_DIR, else a DexNom
#   install's game-path.txt, else asked.
# -DryRun: show the command, start nothing. -TestHome: another folder for everything (testing a fresh install).
param([switch]$DryRun, [string]$TestHome = '')
$ErrorActionPreference = 'Stop'
# Whatever goes wrong is shown, and the window waits, instead of closing at once.
trap {
  Write-Host ''
  Write-Host "The launcher stopped: $($_.Exception.Message)" -ForegroundColor Red
  Write-Host "  at line $($_.InvocationInfo.ScriptLineNumber): $($_.InvocationInfo.Line.Trim())" -ForegroundColor DarkGray
  Read-Host 'Enter to close' | Out-Null
  exit 3   # shown already: AMD Launcher.cmd does not wait again
}
$root = $PSScriptRoot
# Joins two parts of a path as text. (Join-Path fails when the path names a drive this PC does not have,
# such as a D: folder on a PC with only C:.)
function Join-Any([string]$a, [string]$b) { [IO.Path]::Combine($a, $b) }
$programs = @('victory.exe', 'victory-play.exe', 'victory-warm.exe')
# The programs beside this file (the release zip), else the ones built in this folder.
$from = $root
if (-not (Test-Path -LiteralPath (Join-Any $from 'victory-play.exe'))) { $from = Join-Any $root 'target\release' }
$home2 = if ($TestHome) { $TestHome } else { Join-Any $env:LOCALAPPDATA 'victory-amd' }
$dexnom = Join-Any $env:LOCALAPPDATA 'DexNom Runtime'
$lastFile = Join-Any $home2 'launcher-last.json'
$userFfx = $env:VICTORY_FIDELITYFX_DIR

function Stop-WithMessage([string]$text) { Write-Host $text -ForegroundColor Red; Read-Host 'Enter to exit' | Out-Null; exit 3 }
foreach ($p in $programs) { if (-not (Test-Path -LiteralPath (Join-Any $from $p))) { Stop-WithMessage "Not built: $(Join-Any $from $p)" } }

# ---- the game ----
$gameDirFile = Join-Any $home2 'game-dir.txt'
$isGame = { param($d) $d -and (Test-Path -LiteralPath (Join-Any $d 'game_scarlett_master.exe') -PathType Leaf) }
# What a complete dump has: the game's exe, its archives (shaders.rpf is what W reads) and folders.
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
function Save-GameDir([string]$d) {
  New-Item -ItemType Directory -Force $home2 | Out-Null
  Set-Content -LiteralPath $gameDirFile -Value $d -Encoding utf8
}
# G (and a first start with no game found): asks for the folder, checks it, keeps it in game-dir.txt.
# Returns the folder, or $null when left with Enter.
function Select-GameDir([string]$current) {
  Write-Host ''
  Write-Host 'Game folder: your own dump of the game, the folder with game_scarlett_master.exe in it.' -ForegroundColor Cyan
  if ($current) { Write-Host "  Now: $current" }
  while ($true) {
    $d = Read-Host 'Folder (paste the path; Enter to leave it as it is)'
    if (-not $d) { return $null }
    $d = "$d".Trim().Trim('"').Trim("'").Trim()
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
      Save-GameDir $d
      return $d
    }
    Write-Host '  That folder is not a complete game dump:' -ForegroundColor Red
    $problems | Select-Object -First 8 | ForEach-Object { Write-Host "    - $_" -ForegroundColor Red }
    if ($problems.Count -gt 8) { Write-Host "    ... and $($problems.Count - 8) more" -ForegroundColor Red }
    if ((& $isGame $d) -and (Read-Host '  Use it anyway? [y = yes, Enter = give another folder]') -match '^[yY]') {
      $d = (Resolve-Path -LiteralPath $d).ProviderPath
      Save-GameDir $d
      return $d
    }
  }
}
$gameDir = $null
if (Test-Path -LiteralPath $gameDirFile) { $gameDir = [string](Get-Content -LiteralPath $gameDirFile -TotalCount 1); if ($gameDir) { $gameDir = $gameDir.Trim() } }
if (-not (& $isGame $gameDir)) { $gameDir = $env:VICTORY_GAME_DIR }
if (-not (& $isGame $gameDir) -and (Test-Path -LiteralPath (Join-Any $dexnom 'game-path.txt'))) {
  $g = [string](Get-Content -LiteralPath (Join-Any $dexnom 'game-path.txt') -TotalCount 1)
  if ($g) { $g = $g.Trim(); if (-not [IO.Path]::IsPathRooted($g)) { $g = Join-Any $dexnom $g }; $gameDir = Split-Path $g -Parent }
}
if (-not (& $isGame $gameDir)) {
  Write-Host 'The game was not found.'
  $gameDir = Select-GameDir $null
  if (-not $gameDir) { exit 0 }
} else { Save-GameDir $gameDir }
$game = Join-Any $gameDir 'game_scarlett_master.exe'
if (-not $DryRun -and -not $TestHome -and (Get-Process victory, victory-play -ErrorAction SilentlyContinue)) { Stop-WithMessage 'The game is already running. Close it first.' }

# ---- this PC: graphics card, processor, memory ----
function Get-Specs {
  $s = [ordered]@{ Gpu = 'unknown graphics card'; VramGb = 0; Cpu = 'unknown processor'; Cores = 0; Threads = 0; RamGb = 0
                   Amd = $false; Nvidia = $false; Integrated = $false; Rdna = 0 }
  try {
    $cards = @(Get-CimInstance Win32_VideoController -ErrorAction Stop | Where-Object { $_.Name -notmatch 'Basic Display|Remote|Virtual|Parsec|Meta' })
    # A Radeon card first (one with "RX" in its name over the processor's built-in one), else any.
    $card = $cards | Where-Object { $_.Name -match 'Radeon.*RX|RX\s*\d{4}' } | Select-Object -First 1
    if (-not $card) { $card = $cards | Where-Object { $_.Name -match 'NVIDIA' } | Select-Object -First 1 }
    if (-not $card) { $card = $cards | Where-Object { $_.Name -match 'Radeon|AMD' } | Select-Object -First 1 }
    if (-not $card) { $card = $cards | Select-Object -First 1 }
    if ($card) { $s.Gpu = $card.Name.Trim() }
  } catch {}
  # The card's memory from the driver's own record (Win32's figure stops at 4 GB).
  try {
    $class = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
    foreach ($k in Get-ChildItem $class -ErrorAction SilentlyContinue) {
      $p = Get-ItemProperty $k.PSPath -ErrorAction SilentlyContinue
      if ($p.DriverDesc -and $p.DriverDesc -eq $s.Gpu) {
        $bytes = $p.'HardwareInformation.qwMemorySize'
        if (-not $bytes -and $p.'HardwareInformation.MemorySize' -is [byte[]]) { $bytes = [BitConverter]::ToUInt32($p.'HardwareInformation.MemorySize', 0) }
        if ($bytes) { $s.VramGb = [Math]::Round([double]$bytes / 1GB) }
        break
      }
    }
  } catch {}
  try {
    $p = Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object -First 1
    $s.Cpu = ($p.Name -replace '\s+', ' ').Trim(); $s.Cores = [int]$p.NumberOfCores; $s.Threads = [int]$p.NumberOfLogicalProcessors
  } catch {}
  try { $s.RamGb = [Math]::Round((Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).TotalPhysicalMemory / 1GB) } catch {}
  if (-not $s.Threads) { $s.Threads = [Environment]::ProcessorCount }
  # (Testing: AMD_LAUNCHER_TEST_GPU="name;GB" stands in for the card.)
  if ($env:AMD_LAUNCHER_TEST_GPU -match '^(.+);(\d+)$') { $s.Gpu = $Matches[1]; $s.VramGb = [int]$Matches[2] }
  $s.Amd = $s.Gpu -match 'Radeon|AMD'
  $s.Nvidia = $s.Gpu -match 'NVIDIA'
  $s.Integrated = $s.Amd -and $s.Gpu -notmatch 'RX\s*\d{4}'
  # RDNA generation: RX 9000 = 4, RX 7000 = 3, RX 6000 = 2, RX 5000 = 1.
  if ($s.Gpu -match 'RX\s*([5-9])\d{3}') { $s.Rdna = switch ([int]$Matches[1]) { 9 { 4 } 7 { 3 } 6 { 2 } 5 { 1 } default { 0 } } }
  $s
}
$spec = Get-Specs

# AMD's FSR 4 provider: where the user put it, else beside this file, else the launcher's folder, else DexNom's.
$ffxDir = @($userFfx, (Join-Any $root 'fidelityfx'), (Join-Any $home2 'fidelityfx'), (Join-Any $dexnom 'fidelityfx')) |
  Where-Object { $_ -and (Test-Path -LiteralPath (Join-Any $_ 'amd_fidelityfx_upscaler_dx12.dll')) } | Select-Object -First 1

# ---- presets: console, ray tracing (on / static / off), output, DexNom's memory settings, texture copy queue ----
# Output: game = the game's own display path; 1440 = 2560x1440; 1080to1440 = 1920x1080 scene shown at 1440p;
# fsr-* = FSR 4 to 3840x2160 (Series X only).
$presets = [ordered]@{
  '1' = @{ Name = 'Recommended';   Console = 'x'; Rt = 'on';     Output = 'fsr-quality';     Memory = $true; Upload = 'off'
           Note = "Series X, ray tracing, FSR Quality 1440p to 4K (DexNom's tested profile)" }
  '2' = @{ Name = 'Faster RT';     Console = 'x'; Rt = 'on';     Output = 'fsr-performance'; Memory = $true; Upload = 'off'
           Note = 'Series X, ray tracing, FSR Performance 1080p to 4K' }
  '3' = @{ Name = 'Balanced';      Console = 'x'; Rt = 'on';     Output = 'fsr-balanced';    Memory = $true; Upload = 'off'
           Note = 'Series X, ray tracing, FSR Balanced to 4K' }
  '4' = @{ Name = 'No ray tracing'; Console = 'x'; Rt = 'off';   Output = '1440';            Memory = $true; Upload = 'default'
           Note = 'Series X 1440p, ray tracing off (lighting filled in; some rooms darker)' }
  '5' = @{ Name = 'Light';         Console = 'x'; Rt = 'off';    Output = '1080to1440';      Memory = $true; Upload = 'default'
           Note = 'Series X, 1080p shown at 1440p, ray tracing off' }
  '6' = @{ Name = 'Max FPS';       Console = 's'; Rt = 'off';    Output = 'game';            Memory = $true; Upload = 'default'
           Note = 'Series S, ray tracing off (softest picture)' }
  '7' = @{ Name = 'Partial RT';    Console = 'x'; Rt = 'static'; Output = '1440';            Memory = $true; Upload = 'default'
           Note = 'Series X 1440p, ray tracing on the still world only (moving things may lack shadows)' }
}
# What this PC can do: FSR 4 only with the provider; on NVIDIA DexNom's advice (ray tracing off, no FSR).
function Limit-ToCard($c) {
  if ($c.Console -eq 's') { $c.Output = 'game' }
  if ("$($c.Output)" -like 'fsr-*' -and (-not $ffxDir -or $spec.Nvidia)) { $c.Output = '1440' }
  if ($spec.Nvidia -or $spec.Rdna -eq 1) { $c.Rt = 'off' }
  $c
}
function Get-CardNote($p) {
  $c = Limit-ToCard (@{ Console = $p.Console; Rt = $p.Rt; Output = $p.Output })
  $n = @()
  if ($c.Output -ne $p.Output) { $n += 'no FSR 4 here: 1440p' }
  if ($c.Rt -ne $p.Rt) { $n += 'ray tracing off' }
  if ($n) { "  [this PC: $($n -join ', ')]" } else { '' }
}
$defaults = @{ Name = 'Recommended'; Console = 'x'; Rt = 'on'; Output = 'fsr-quality'; Memory = $true; Upload = 'off'
               Workers = $false; Hud = $true }

function Read-Last {
  $c = $defaults.Clone()
  try { if (Test-Path -LiteralPath $lastFile) { (Get-Content -LiteralPath $lastFile -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $c[$_.Name] = $_.Value } } } catch {}
  $c
}
$outputText = @{ 'game' = "the game's own (its display path)"; '1440' = '2560x1440'; '1080to1440' = '1920x1080 shown at 2560x1440'
                 'fsr-quality' = 'FSR 4 Quality, 2560x1440 to 3840x2160'; 'fsr-balanced' = 'FSR 4 Balanced, 2258x1270 to 3840x2160'
                 'fsr-performance' = 'FSR 4 Performance, 1920x1080 to 3840x2160' }
function Show-Choice($c) {
  Write-Host "  Preset         $($c.Name)"
  Write-Host "  Console        $(if ($c.Console -eq 's') { 'Series S (faster, softer)' } else { 'Series X' })"
  Write-Host "  Ray tracing    $(@{ on = 'on'; off = 'off'; static = 'still world only' }[[string]$c.Rt])"
  Write-Host "  Output         $($outputText[[string]$c.Output])"
  Write-Host "  Memory         $(if ($c.Memory) { "DexNom's settings (graphics memory for inputs, textures on demand, changed-page readback)" } else { 'plain' })"
  Write-Host "  Texture queue  $($c.Upload)"
  Write-Host "  CPU workers    $(if ($c.Workers) { '4 (experimental)' } else { 'off' })"
  Write-Host "  Stats overlay  $(if ($c.Hud) { 'on' } else { 'off' })"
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
# victory-play's options for a choice (the game path comes last).
function Get-PlayArgs($c) {
  $a = @()
  $a += switch ([string]$c.Rt) { 'on' { '--rt' } 'static' { '--rt-static-bvh' } default { '--no-rt' } }
  $a += @('--console', $(if ($c.Console -eq 's') { 'series-s' } else { 'series-x' }))
  switch ([string]$c.Output) {
    '1440' { $a += '--native-1440p' }
    '1080to1440' { $a += '--1080p-to-1440p' }
    { $_ -like 'fsr-*' } { $a += "--$_" }
  }
  if ($c.Memory) { $a += @('--local-gpu-memory', '--sparse-textures', '--capture-readbacks') }
  if ($c.Upload -eq 'on') { $a += '--upload-ahead' } elseif ($c.Upload -eq 'off') { $a += '--no-upload-ahead' }
  $a
}

$c = Limit-ToCard (Read-Last)
do {
$gameProblems = @(Test-GameDir $gameDir)
Clear-Host
Write-Host '============================================================' -ForegroundColor Red
Write-Host '  VIctory AMD (DexNom RayTime)' -ForegroundColor Red
Write-Host '============================================================' -ForegroundColor Red
$vram = if ($spec.VramGb) { " ($($spec.VramGb) GB)" } else { '' }
$kind = if ($spec.Rdna) { "RDNA $($spec.Rdna)" } elseif ($spec.Integrated) { 'built into the processor' } else { '' }
Write-Host "  Graphics   $($spec.Gpu)${vram}$(if ($kind) { ": $kind" })"
Write-Host "  Processor  $($spec.Cpu)$(if ($spec.Cores) { ", $($spec.Cores) cores / $($spec.Threads) threads" })"
Write-Host "  Memory     $(if ($spec.RamGb) { "$($spec.RamGb) GB" } else { 'unknown' })"
Write-Host "  FSR 4      $(if ($ffxDir) { "provider found: $ffxDir" } else { 'no provider (amd_fidelityfx_upscaler_dx12.dll): the 4K presets use 1440p' })"
if ($spec.Nvidia) { Write-Host '  This build is made for AMD Radeon. On NVIDIA it follows DexNom''s advice (ray tracing off, no FSR); the NVIDIA build runs better there.' -ForegroundColor Yellow }
elseif (-not $spec.Amd) { Write-Host '  This build is made for AMD Radeon cards; on this card it may not run well, or at all.' -ForegroundColor Yellow }
elseif ($spec.Integrated) { Write-Host '  This is the processor''s built-in graphics: far too slow to play. Use a Radeon RX card if there is one.' -ForegroundColor Yellow }
elseif ($spec.Rdna -eq 1) { Write-Host '  RDNA 1 (RX 5000) has no ray tracing hardware: the presets run with ray tracing off.' -ForegroundColor Yellow }
if ($spec.VramGb -and $spec.VramGb -lt 12) { Write-Host "  $($spec.VramGb) GB of graphics memory is little: ray tracing at 4K may not fit; try No ray tracing or Max FPS." -ForegroundColor Yellow }
if ($spec.RamGb -and $spec.RamGb -lt 30) { Write-Host "  $($spec.RamGb) GB of memory: 32 GB or more is needed; it may not start or may stop part way." -ForegroundColor Yellow }
Write-Host "  Game       $gameDir"
if ($gameProblems.Count) { Write-Host "  The game folder is not complete ($($gameProblems[0])$(if ($gameProblems.Count -gt 1) { " and $($gameProblems.Count - 1) more" })): press G to check it or pick another." -ForegroundColor Yellow }
Write-Host ''
Write-Host 'Last choice:'
Show-Choice $c
Write-Host ''
Write-Host 'Presets (not yet measured with this launcher):'
foreach ($k in $presets.Keys) { Write-Host ("  {0}. {1,-15} {2}{3}" -f $k, $presets[$k].Name, $presets[$k].Note, (Get-CardNote $presets[$k])) }
Write-Host '  (DexNom''s report, RX 7900 XTX with Recommended: about 1.1-1.3 fps in the City; ray tracing is the heavy part.)' -ForegroundColor DarkGray
Write-Host '  C. Custom: pick every setting yourself'
Write-Host '  W. Warm up first: translate the game''s shaders and make its compute pipelines, then start'
Write-Host '     the last choice (once after an update or a new driver)'
Write-Host '  G. Game folder: pick it and check that the game is all there'
Write-Host ''
$a = Read-Host 'Enter starts the last choice, or pick 1-7 / C / W / G'
$a = if ($a) { "$a".Trim() } else { '' }
if ($a -ieq 'G') {
  $picked = Select-GameDir $gameDir
  if ($picked) { $gameDir = $picked; $game = Join-Any $gameDir 'game_scarlett_master.exe' }
  else { Write-Host ''; $problems = @(Test-GameDir $gameDir); if ($problems.Count) { $problems | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red } } else { Write-Host "  Kept, and checked: $gameDir" -ForegroundColor Green } }
  if ($DryRun) { Write-Output "DRYRUN game: $gameDir" }
  Read-Host 'Enter to go back to the menu' | Out-Null
}
} while ($a -ieq 'G')
$warm = $a -ieq 'W'
if ($presets.Contains($a)) {
  foreach ($k in 'Name', 'Console', 'Rt', 'Output', 'Memory', 'Upload') { $c[$k] = $presets[$a][$k] }
} elseif ($a -ieq 'C') {
  $c.Name = 'Custom'
  $c.Console = Read-Pick 'Console profile' @('Series X (sharper)', 'Series S (faster, softer; the game''s own output)') @('x', 's') $c.Console
  if (-not $spec.Nvidia -and $spec.Rdna -ne 1) {
    $c.Rt = Read-Pick 'Ray tracing' @('On (heaviest)', 'Still world only (moving things may lack shadows)', 'Off (lighting filled in; some rooms darker)') @('on', 'static', 'off') $c.Rt
  }
  if ($c.Console -eq 'x') {
    $labels = @('2560x1440', '1920x1080 shown at 2560x1440 (lighter)', "The game's own display path")
    $values = @('1440', '1080to1440', 'game')
    if ($ffxDir -and -not $spec.Nvidia) {
      $labels += @('FSR 4 Quality to 4K', 'FSR 4 Balanced to 4K', 'FSR 4 Performance to 4K (fastest FSR)')
      $values += @('fsr-quality', 'fsr-balanced', 'fsr-performance')
    }
    $c.Output = Read-Pick 'Output' $labels $values $c.Output
  }
  $c.Memory = Read-Pick 'Memory settings' @("DexNom's (recommended: graphics memory for inputs, textures on demand, changed-page readback)", 'Plain') @($true, $false) $c.Memory
  $c.Upload = Read-Pick 'Texture copy queue' @('Off (as the tested profile)', 'On', "The build's default") @('off', 'on', 'default') $c.Upload
  $c.Workers = Read-Pick 'CPU submission workers (experimental)' @('Off', '4 workers and parallel transition lists') @($false, $true) $c.Workers
  $c.Hud = Read-Pick 'Stats overlay' @('On', 'Off') @($true, $false) $c.Hud
}
$c = Limit-ToCard $c
$playArgs = Get-PlayArgs $c
if ($DryRun) {
  Write-Output ("DRYRUN $($c.Name): " + ($playArgs -join ' ') + " workers=$($c.Workers) hud=$($c.Hud) warm=$warm fsr=$([bool]$ffxDir)")
  exit 0
}

# ---- the programs and their folder (saves in state, shaders in cache, logs in logs) ----
New-Item -ItemType Directory -Force $home2 | Out-Null
try { ($c | ConvertTo-Json) | Set-Content -LiteralPath $lastFile -Encoding utf8 } catch {}
foreach ($p in $programs) {
  $src = Join-Any $from $p; $dst = Join-Any $home2 $p
  if (-not (Test-Path -LiteralPath $dst) -or (Get-FileHash -LiteralPath $src).Hash -ne (Get-FileHash -LiteralPath $dst).Hash) {
    Copy-Item -LiteralPath $src -Destination $dst -Force
  }
}
Set-Content -LiteralPath (Join-Any $home2 'game-path.txt') -Value $game -Encoding utf8
# First start: a DexNom Setup.cmd install's saves and shader cache, if there is one.
foreach ($sub in 'state', 'cache') {
  $mine = Join-Any $home2 $sub; $theirs = Join-Any $dexnom $sub
  if (-not $TestHome -and -not (Test-Path -LiteralPath $mine) -and (Test-Path -LiteralPath $theirs)) {
    Write-Host "Copying the DexNom install's $sub (first start only)..." -ForegroundColor Cyan
    Copy-Item -LiteralPath $theirs -Destination $mine -Recurse
  }
}
Remove-Item -LiteralPath (Join-Any $home2 'state\launcher.lock') -ErrorAction SilentlyContinue

Get-ChildItem Env:VICTORY_* -ErrorAction SilentlyContinue | ForEach-Object { Remove-Item "Env:$($_.Name)" }
if ($ffxDir -and $ffxDir -ne (Join-Any $home2 'fidelityfx')) { $env:VICTORY_FIDELITYFX_DIR = $ffxDir }
$env:VICTORY_DEBUG_HUD = $(if ($c.Hud) { '1' } else { '0' })
if ($c.Workers) { $env:VICTORY_FILL_WORKERS = '4'; $env:VICTORY_PARALLEL_PRELUDES = '1' }

# ---- W: DexNom's shader preload (shaders and compute pipelines; graphics pipelines come during play) ----
if ($warm) {
  Write-Host ''
  Write-Host 'Translating the game''s shaders and making its compute pipelines (several minutes)...' -ForegroundColor Cyan
  $ErrorActionPreference = 'Continue'
  Push-Location -LiteralPath $home2
  & (Join-Any $home2 'victory-warm.exe') @playArgs $game 2>&1 | ForEach-Object {
    $l = "$_" -replace '\x1b\[[0-9;]*m', ''
    if ($l -and $l -notmatch '^\S+\s+(INFO|DEBUG|TRACE)\s') { Write-Host "  $l" }
  }
  $warmOk = $LASTEXITCODE -eq 0
  Pop-Location
  $ErrorActionPreference = 'Stop'
  if ($warmOk) { Write-Host 'Warm-up done.' -ForegroundColor Green } else { Write-Host "The warm-up stopped with an error (above). Log: $home2\logs" -ForegroundColor Yellow }
  if ((Read-Host 'Start the game now? [Enter = yes, N = no]') -match '^[nN]') { exit 0 }
}

Write-Host ''
Write-Host "Starting ($($c.Name)). The first minutes stutter while shaders are made; they are kept for next time." -ForegroundColor Cyan
Write-Host "Saves, cache and logs: $home2"
# victory-play has no console window: it waits for the game and shows its own message if the game stops with an error.
$quoted = @($playArgs) + @("`"$game`"")
$p = Start-Process -FilePath (Join-Any $home2 'victory-play.exe') -ArgumentList $quoted -WorkingDirectory $home2 -Wait -PassThru
$log = Join-Any $home2 'logs\latest.txt'
Write-Host "The game exited (code $($p.ExitCode))." -ForegroundColor Cyan
if (Test-Path -LiteralPath $log) { Write-Host "Log: $((Get-Content -LiteralPath $log -TotalCount 1))" }
Read-Host 'Enter to close' | Out-Null
