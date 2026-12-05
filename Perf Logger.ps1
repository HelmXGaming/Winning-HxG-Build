# Perf Logger: a performance report of a Winning - HxG Build run, uploaded to the repository's
# `perf-reports` branch (reports\<date>_<machine>_<preset>.json) through the GitHub CLI.
#
# It reads the game's own log (a frame-rate line every 5 seconds), leaves out the first minute
# (shaders being made), and sums the rest: rendered frames a second (median, slowest tenth, fastest
# tenth), the time a frame takes and where it goes. What is uploaded: numbers, the hardware's names,
# Windows' build and the run's settings. No log text, no folder paths, no user name.
#
#   Perf Logger.cmd                  waits for the next run, follows it, reports when the game closes
#   Perf Logger.cmd -Latest          reports on the last run
#   Perf Logger.cmd -Log <file>      reports on that log
#   -NoUpload                        keeps the report on this PC only
#
# Uploading goes through the relay (perf-relay\worker.js, $DefaultRelay below): no account needed, and
# the relay stores the report in the repository. Without a relay, the GitHub CLI (`gh auth login`, an
# account that can write to the repository) is used. Every report is also kept on this PC
# (%LOCALAPPDATA%\darner\perf). The first upload shows the report and asks first.
param(
  [string]$Log = '',
  [switch]$Latest,
  [switch]$NoUpload,
  [string]$Preset = '',
  [string]$DarnerHome = '',
  # The relay that stores reports for everyone (perf-relay\worker.js, a Cloudflare Worker): its
  # address, or VICTORY_PERF_RELAY, or $DefaultRelay below. Without one, the GitHub CLI is used.
  [string]$Relay = '',
  [string]$Repo = 'HelmXGaming/Winning-HxG-Build',
  [string]$Branch = 'perf-reports',
  [int]$SkipSeconds = 60,
  # No questions and no pause at the end (tests); -NoPause: the question, no pause (the launcher's run).
  [switch]$Quiet,
  [switch]$NoPause,
  # One line of what happened (uploaded, not uploaded and why, kept, stopped), for the launcher.
  [string]$ResultFile = '',
  # Uploads a report kept earlier (the launcher asks first, in its own window), with -Note as where it was played.
  [string]$Send = '',
  [string]$Note = ''
)

$ErrorActionPreference = 'Stop'
function Set-Result([string]$text) {
  if ($ResultFile) { try { [IO.File]::WriteAllText($ResultFile, $text, [Text.UTF8Encoding]::new($false)) } catch {} }
}
trap {
  Set-Result "stopped: $($_.Exception.Message)"
  Write-Host ''
  Write-Host "The perf logger stopped: $($_.Exception.Message)" -ForegroundColor Red
  if (-not $Quiet -and -not $NoPause) { Read-Host 'Enter to close' | Out-Null }
  exit 3
}
$inv = [Globalization.CultureInfo]::InvariantCulture
# The relay's address once it is deployed (https://<name>.<account>.workers.dev).
$DefaultRelay = 'https://victory-perf.helmxgaming.workers.dev'
if (-not $Relay) { $Relay = if ($env:VICTORY_PERF_RELAY) { $env:VICTORY_PERF_RELAY } else { $DefaultRelay } }
$Relay = $Relay.TrimEnd('/')
if (-not $DarnerHome) { $DarnerHome = if ($env:DARNER_HOME) { $env:DARNER_HOME } else { [IO.Path]::Combine($env:LOCALAPPDATA, 'darner') } }
$logs = [IO.Path]::Combine($DarnerHome, 'logs')
$perf = [IO.Path]::Combine($DarnerHome, 'perf')

# ---- the run's log ----
function Get-RunLogs { @(Get-ChildItem -LiteralPath $logs -Filter 'darner-*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime) }

# "victory-nvidia-play-20261129-211612-2448.log" (or the older "play-..."): the process that writes it.
function Get-LogPid([string]$path) { if ([IO.Path]::GetFileName($path) -match '-(\d+)\.log$') { [int]$Matches[1] } else { 0 } }

# Waits for a run that starts after now and follows it until its process is gone and the log stops
# growing, showing each frame-rate line as it comes.
function Watch-NextRun {
  $since = Get-Date
  $known = @{}; foreach ($f in Get-RunLogs) { $known[$f.FullName] = $true }
  Write-Host "Waiting for the game to start (logs in $logs). Ctrl+C stops." -ForegroundColor Cyan
  $file = $null
  while (-not $file) {
    Start-Sleep -Seconds 2
    $file = Get-RunLogs | Where-Object { -not $known[$_.FullName] -and $_.LastWriteTime -gt $since } | Select-Object -Last 1
  }
  Write-Host "Following $($file.Name)." -ForegroundColor Cyan
  $procId = Get-LogPid $file.FullName
  $stream = [IO.File]::Open($file.FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete)
  $reader = [IO.StreamReader]::new($stream)
  $quietFor = 0
  try {
    while ($true) {
      $line = $reader.ReadLine()
      if ($null -ne $line) {
        $quietFor = 0
        $m = $fpsLine.Match($line)
        if ($m.Success) { Write-Host ("  {0,5} fps  {1,6} ms a frame  {2,6} ms preparing" -f $m.Groups['fps'].Value, $m.Groups['ms'].Value, $m.Groups['cpu'].Value) }
        continue
      }
      Start-Sleep -Seconds 1
      $quietFor++
      $alive = $procId -and (Get-Process -Id $procId -ErrorAction SilentlyContinue)
      if (-not $alive -and $quietFor -ge 5) { break }
    }
  } finally { $reader.Dispose() }
  Write-Host 'The game has closed.' -ForegroundColor Cyan
  $file.FullName
}

# The frame-rate line (`victory_gpu::host`, every 5 seconds).
$fpsLine = [regex]::new('^(?<t>\S+)\s+INFO\s+(?:darner|victory)_gpu::host: (?<fps>[\d.]+) fps, (?<ms>[\d.]+) ms/frame \((?<cpu>[\d.]+) preparing: copies (?<copy>[\d.]+) ms [\d.]+ MB, textures (?<tex>[\d.]+) ms [\d.]+ MB; (?<gpu>[\d.]+) on the GPU; [\d.]+ copying back [\d.]+ MB\), (?<draws>[\d.]+) draws/frame, dropped (?<dropped>[\d.]+) (?:without a host pipeline|draws or dispatches) \((?<making>\d+) being made\)')

# The switches the run had: the log's first line ("# console=... build=... switches: K=V K=V ...").
# Values with a path in them (\, / or :) are left out, so no folder or user name leaves the PC.
function Read-Header([string]$first) {
  $h = [ordered]@{ console = ''; switches = [ordered]@{} }
  if ($first -match 'console=(\S+)') { $h.console = $Matches[1] }
  foreach ($m in [regex]::Matches($first, '((?:VICTORY|DARNER)_[A-Z0-9_]+)=(.*?)(?= (?:VICTORY|DARNER)_[A-Z0-9_]+=|$)')) {
    $v = $m.Groups[2].Value.Trim()
    if ($v -match '[\\/:]') { continue }
    # Darner's DARNER_ names are kept under the VICTORY_ names the report pages and the relay know.
    $h.switches[($m.Groups[1].Value -replace '^DARNER_', 'VICTORY_')] = $v
  }
  if ($first -match 'version=(\S+)') { $h.switches['VICTORY_BUILD'] = "winning-darner-$($Matches[1])" }
  $h.switches['VICTORY_ENGINE'] = 'darner'
  $h
}

function Get-Quantile([double[]]$sorted, [double]$q) {
  if (-not $sorted.Count) { return $null }
  $i = [Math]::Min($sorted.Count - 1, [Math]::Max(0, [int][Math]::Floor($q * ($sorted.Count - 1) + 0.5)))
  [Math]::Round($sorted[$i], 1)
}

function Read-Run([string]$path) {
  $lines = [IO.File]::ReadAllLines($path)
  $header = Read-Header ($lines | Where-Object { $_ -like '# console=*' } | Select-Object -First 1)
  $windows = [string](($lines | Where-Object { $_ -match '^# windows build (\S+)' } | Select-Object -First 1) -replace '^# windows build ', '')
  if (-not $windows) { $windows = [string][Environment]::OSVersion.Version.Build }
  $samples = foreach ($l in $lines) {
    $m = $fpsLine.Match($l)
    if (-not $m.Success) { continue }
    $g = $m.Groups
    [pscustomobject]@{
      At = [DateTimeOffset]::Parse($g['t'].Value, $inv); Fps = [double]::Parse($g['fps'].Value, $inv); Ms = [double]::Parse($g['ms'].Value, $inv)
      Cpu = [double]::Parse($g['cpu'].Value, $inv); Copy = [double]::Parse($g['copy'].Value, $inv); Tex = [double]::Parse($g['tex'].Value, $inv)
      Gpu = [double]::Parse($g['gpu'].Value, $inv); Draws = [double]::Parse($g['draws'].Value, $inv)
      Dropped = [double]::Parse($g['dropped'].Value, $inv); Making = [int]$g['making'].Value
    }
  }
  [pscustomobject]@{ Header = $header; Windows = $windows; Samples = @($samples) }
}

# ---- this PC ----
function Get-Machine {
  $m = [ordered]@{ kind = 'desktop'; gpu = 'unknown'; vram_gb = 0; driver = ''; cpu = 'unknown'; cores = 0; threads = 0; ram_gb = 0 }
  try {
    $cards = @(Get-CimInstance Win32_VideoController -ErrorAction Stop | Where-Object { $_.Name -notmatch 'Basic Display|Remote|Virtual|Parsec|Meta' })
    $card = $cards | Where-Object { $_.Name -match 'NVIDIA' } | Select-Object -First 1
    if (-not $card) { $card = $cards | Select-Object -First 1 }
    if ($card) { $m.gpu = $card.Name.Trim(); $m.driver = [string]$card.DriverVersion }
  } catch {}
  try {
    $smi = Get-Command nvidia-smi -ErrorAction SilentlyContinue
    if ($smi) {
      $line = (& $smi.Source --query-gpu=name,memory.total,driver_version --format=csv,noheader,nounits 2>$null | Select-Object -First 1)
      if ($line -match '^(.+?),\s*(\d+),\s*(\S+)') { $m.gpu = $Matches[1].Trim(); $m.vram_gb = [Math]::Round([int]$Matches[2] / 1024); $m.driver = $Matches[3] }
    }
  } catch {}
  try {
    $p = Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object -First 1
    $m.cpu = ($p.Name -replace '\s+', ' ').Trim(); $m.cores = [int]$p.NumberOfCores; $m.threads = [int]$p.NumberOfLogicalProcessors
  } catch {}
  try { $m.ram_gb = [Math]::Round((Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).TotalPhysicalMemory / 1GB) } catch {}
  # Laptop or desktop, by the case Windows reports (portable, laptop, notebook, sub-notebook, ...).
  try {
    $types = @((Get-CimInstance Win32_SystemEnclosure -ErrorAction Stop | Select-Object -First 1).ChassisTypes)
    if ($types | Where-Object { $_ -in 8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32 }) { $m.kind = 'laptop' }
  } catch {}
  $m
}

# ---- the report ----
# The build this logger came with: the release's README.txt (beside it, or in the folder above
# it in a release's app folder) names it on its first line, "(nvidia-rt 89d5373)". As
# "nvidia-rt-89d5373", the release's tag; empty when no README says.
function Get-BuildName {
  foreach ($dir in @($PSScriptRoot, (Split-Path $PSScriptRoot -Parent))) {
    $readme = [IO.Path]::Combine($dir, 'README.txt')
    if (-not (Test-Path -LiteralPath $readme)) { continue }
    $first = [string](Get-Content -LiteralPath $readme -TotalCount 1)
    if ($first -match '\((nvidia-rt|amd|darner) ([0-9a-f]{7,12})\)') { return "$($Matches[1])-$($Matches[2])" }
  }
  ''
}

function New-Report($run, [string]$note) {
  $all = $run.Samples
  if ($all.Count -lt 2) { throw 'the log has fewer than two frame-rate lines (the game ran under 10 seconds, or the log is not a play log)' }
  $start = $all[0].At
  $kept = @($all | Where-Object { ($_.At - $start).TotalSeconds -ge $SkipSeconds })
  $skipped = $SkipSeconds
  if ($kept.Count -lt 2) { $kept = $all; $skipped = 0 }
  $sorted = { param($name) [double[]]@($kept | ForEach-Object { $_.$name } | Sort-Object) }
  $fps = & $sorted 'Fps'
  $sw = $run.Header.switches
  # Which build ran (the report pages show it): kept with the switches, which the relay takes as they are.
  $build = Get-BuildName
  if ($build -and -not $sw.Contains('VICTORY_BUILD')) { $sw['VICTORY_BUILD'] = $build }
  $fg = 1; if ($sw['VICTORY_FRAMEGEN'] -eq '1' -and $sw['VICTORY_FRAMEGEN_X'] -match '^\d+$') { $fg = [int]$sw['VICTORY_FRAMEGEN_X'] }
  $name = $Preset
  if (-not $name -and $sw['VICTORY_DISCORD_STATE'] -match '^(.+?) preset') { $name = $Matches[1] }
  if (-not $name) { $name = 'custom' }
  $median = Get-Quantile $fps 0.5
  [ordered]@{
    schema = 1
    when = $start.UtcDateTime.ToString('yyyy-MM-ddTHH:mm:ssZ', $inv)
    note = $note
    machine = Get-Machine
    windows_build = $run.Windows
    run = [ordered]@{
      preset = $name
      console = $run.Header.console
      resolution = $sw['VICTORY_MENU_RES']
      dlss = if ($sw['VICTORY_DLSS'] -eq '1') { $sw['VICTORY_DLSS_MODE'] } else { 'off' }
      frame_generation = $fg
      fps_cap = $sw['VICTORY_MENU_FPS']
      switches = $sw
    }
    measured = [ordered]@{
      seconds = [Math]::Round(($kept[-1].At - $kept[0].At).TotalSeconds)
      lines = $kept.Count
      first_seconds_left_out = $skipped
      fps_median = $median
      fps_slowest_tenth = Get-Quantile $fps 0.1
      fps_fastest_tenth = Get-Quantile $fps 0.9
      shown_fps_median = if ($fg -gt 1) { [Math]::Round($median * $fg, 1) } else { $median }
      ms_per_frame_median = Get-Quantile (& $sorted 'Ms') 0.5
      preparing_ms_median = Get-Quantile (& $sorted 'Cpu') 0.5
      copies_ms_median = Get-Quantile (& $sorted 'Copy') 0.5
      textures_ms_median = Get-Quantile (& $sorted 'Tex') 0.5
      gpu_ms_median = Get-Quantile (& $sorted 'Gpu') 0.5
      draws_median = Get-Quantile (& $sorted 'Draws') 0.5
      dropped_draws_mean = [Math]::Round((($kept | Measure-Object Dropped -Average).Average), 1)
      pipelines_being_made_at_end = $kept[-1].Making
    }
    # Every line kept: seconds from the first, fps, ms a frame, ms preparing.
    samples = @($kept | ForEach-Object { , @([Math]::Round(($_.At - $kept[0].At).TotalSeconds), $_.Fps, $_.Ms, $_.Cpu) })
  }
}

function Show-Report($r) {
  $m = $r.measured
  Write-Host ''
  Write-Host "  $($r.run.preset) on $($r.machine.gpu), $($r.machine.cpu), $($r.machine.ram_gb) GB" -ForegroundColor Green
  Write-Host "  $($r.run.console), $($r.run.resolution), DLSS $($r.run.dlss), frame generation $($r.run.frame_generation)x$(if ($r.note) { "; at: $($r.note)" })"
  Write-Host "  $($m.seconds) s measured (the first $($m.first_seconds_left_out) s left out)"
  Write-Host "  rendered fps: median $($m.fps_median), slowest tenth $($m.fps_slowest_tenth), fastest tenth $($m.fps_fastest_tenth); shown about $($m.shown_fps_median)"
  Write-Host "  a frame: $($m.ms_per_frame_median) ms, of it $($m.preparing_ms_median) ms preparing (copies $($m.copies_ms_median), textures $($m.textures_ms_median)); $($m.draws_median) draws"
  Write-Host ''
}

function Find-Gh {
  $c = Get-Command gh -ErrorAction SilentlyContinue
  if ($c) { return $c.Source }
  foreach ($p in "$env:ProgramFiles\GitHub CLI\gh.exe", "$env:LOCALAPPDATA\Programs\GitHub CLI\gh.exe") { if (Test-Path -LiteralPath $p) { return $p } }
  $null
}

function Send-Report([string]$json, [string]$fileName) {
  if ($Relay) {
    try {
      [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
      $answer = Invoke-RestMethod -Method Post -Uri "$Relay/report" -ContentType 'application/json' -UserAgent 'victory-perf-logger' `
        -Body ([Text.UTF8Encoding]::new($false).GetBytes($json)) -TimeoutSec 60
      Write-Host "  Uploaded: $($answer.stored)" -ForegroundColor Green
      Set-Result 'uploaded'
    } catch {
      $why = $_.ErrorDetails.Message; if (-not $why) { $why = $_.Exception.Message }
      Write-Host "  Not uploaded: $why" -ForegroundColor Yellow
      Set-Result "not uploaded: $why"
    }
    return
  }
  $gh = Find-Gh
  if (-not $gh) { Write-Host '  Not uploaded: the GitHub CLI is not installed (https://cli.github.com, then `gh auth login`).' -ForegroundColor Yellow; Set-Result 'not uploaded: no relay and no GitHub CLI'; return }
  $ErrorActionPreference = 'Continue'
  & $gh auth status *> $null
  if ($LASTEXITCODE -ne 0) { Write-Host '  Not uploaded: the GitHub CLI is not signed in (run `gh auth login`).' -ForegroundColor Yellow; Set-Result 'not uploaded: the GitHub CLI is not signed in'; return }
  $body = [ordered]@{ message = "perf: $fileName"; branch = $Branch; content = [Convert]::ToBase64String([Text.UTF8Encoding]::new($false).GetBytes($json)) } | ConvertTo-Json -Compress
  $tmp = [IO.Path]::GetTempFileName()
  try {
    [IO.File]::WriteAllText($tmp, $body, [Text.UTF8Encoding]::new($false))
    $out = & $gh api -X PUT "repos/$Repo/contents/reports/$fileName" --input $tmp 2>&1
    if ($LASTEXITCODE -eq 0) { Write-Host "  Uploaded: $Repo, branch $Branch, reports/$fileName" -ForegroundColor Green; Set-Result 'uploaded' }
    else { Write-Host "  Not uploaded: $(($out | Out-String).Trim())" -ForegroundColor Yellow; Set-Result "not uploaded: $(($out | Out-String).Trim())" }
  } finally { Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue }
}

# ---- main ----
if ($Send) {
  $report = Get-Content -LiteralPath $Send -Raw | ConvertFrom-Json
  if ($Note) { $report.note = $Note.Trim() }
  $json = $report | ConvertTo-Json -Depth 6
  [IO.File]::WriteAllText($Send, $json, [Text.UTF8Encoding]::new($false))
  Send-Report $json ([IO.Path]::GetFileName($Send))
  exit 0
}
$path = if ($Log) { (Resolve-Path -LiteralPath $Log).Path }
        elseif ($Latest) { $f = Get-RunLogs | Select-Object -Last 1; if (-not $f) { throw "no run logs in $logs" }; $f.FullName }
        else { Watch-NextRun }
$note = ''
if (-not $Quiet) { $note = ([string](Read-Host 'Where did you play (e.g. prison window, city drive)? Enter skips')).Trim() }
$report = New-Report (Read-Run $path) $note
Show-Report $report
$json = $report | ConvertTo-Json -Depth 6
$label = { param($s) (($s -replace '[^A-Za-z0-9]+', '-').Trim('-')).ToLowerInvariant() }
$fileName = "{0}_{1}_{2}.json" -f ([DateTime]::Parse($report.when, $inv).ToUniversalTime().ToString('yyyy-MM-dd_HHmm', $inv)), (& $label "$($report.machine.kind)-$($report.machine.gpu -replace 'NVIDIA|GeForce', '')"), (& $label $report.run.preset)
New-Item -ItemType Directory -Force -Path $perf | Out-Null
[IO.File]::WriteAllText([IO.Path]::Combine($perf, $fileName), $json, [Text.UTF8Encoding]::new($false))
Write-Host "  Kept on this PC: $([IO.Path]::Combine($perf, $fileName))"
Set-Result 'kept on this PC (not uploaded)'
if (-not $NoUpload) {
  $ok = [IO.Path]::Combine($perf, 'upload-ok.txt')
  $go = Test-Path -LiteralPath $ok
  if (-not $go) {
    Write-Host ''
    Write-Host 'This is what would be uploaded (only this time it is shown first):' -ForegroundColor Cyan
    Write-Host $json
    $where = if ($Relay) { "the Winning - HxG Build performance reports ($Relay)" } else { "$Repo, branch $Branch" }
    $go = (Read-Host "Upload it to $where? From now on reports upload without asking [y/N]") -match '^[yY]'
    if ($go) { Set-Content -LiteralPath $ok -Value 'yes' }
  }
  if ($go) { Send-Report $json $fileName } else { Write-Host '  Not uploaded.'; Set-Result 'not uploaded: you said no' }
}
if (-not $Quiet -and -not $NoPause) { Read-Host 'Enter to close' | Out-Null }
