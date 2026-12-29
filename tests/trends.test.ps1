# Tests the counting, the forecasts and the smart alerts of trends.ps1 with made-up readings and a made-up clock.
# Usage: pwsh -NoProfile -File tests/trends.test.ps1      Takes about a minute. Nothing outside a temporary folder is touched.
param([string]$Only = '.')
$ErrorActionPreference = 'Stop'
$helper = Join-Path $PSScriptRoot '../pc-helper'
$Root = Join-Path ([IO.Path]::GetTempPath()) ('pcm-trends-' + [guid]::NewGuid().ToString('N'))
$SecureDir = Join-Path $Root 'secure'
[void][IO.Directory]::CreateDirectory($SecureDir)
. (Join-Path $helper 'readers.ps1')
. (Join-Path $helper 'trends.ps1')
# The parts of agent.ps1 that trends.ps1 leans on, unchanged.
$ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $helper 'agent.ps1'), [ref]$null, [ref]$null)
foreach ($n in 'Write-Whole', 'Add-Event', 'Test-Rule', 'Get-TempLevels', 'Test-GamesOn') {
    . ([scriptblock]::Create($ast.Find({ param($x) $x -is [Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq $n }, $true).Extent.Text))
}
function Start-Work { }
$script:clock = [long]0
function Get-Seconds { return $script:clock }
function Get-Now { return [DateTimeOffset]::FromUnixTimeSeconds($script:clock).LocalDateTime }

$script:failed = 0; $script:passed = 0
function Test([string]$name, [scriptblock]$body) {
    if ($name -notmatch $Only) { return }
    Reset
    $clock = [Diagnostics.Stopwatch]::StartNew()
    try { & $body; $script:passed++; "ok    $name ($($clock.ElapsedMilliseconds) ms)" }
    catch { $script:failed++; "FAIL  $name`n      $($_.Exception.Message)`n      $($_.ScriptStackTrace -replace "`n", "`n      ")" }
}
function Same($got, $want, [string]$what = '') { if ("$got" -cne "$want") { throw "$what got '$got' instead of '$want'" } }
function Like($got, $want) { if ("$got" -notmatch $want) { throw "got '$got' instead of something like '$want'" } }
function Reset {
    $script:Config = @{ gpuTemp = 85; cpuTemp = 85; ramPercent = 92; diskPercent = 92; telegramToken = ''; telegramChatId = ''; games = 'on'
        smart = $true; smartAmount = 'normal'; onHeat = $true; onDisk = $true; onProgram = $true; onFan = $true; onLife = $true; quiet = $true; quietFrom = 23; quietTo = 8; week = $true }
    $script:events = New-Object System.Collections.ArrayList; $script:sessions = New-Object System.Collections.ArrayList
    $script:streak = @{}; $script:lastFired = @{}; $script:game = $null; $script:games = @{}; $script:notice = $null; $script:drives = @(); $script:readings = @{}
    $script:hours.Clear(); $script:days.Clear(); $script:plays.Clear(); $script:alerts.Clear(); $script:five.Clear(); $script:usage.Clear()
    $script:fewer = @{}; $script:fans = @{}; $script:lifeTold = @{}; $script:forecasts = @{}; $script:forecastAt = [long]0; $script:normal = $null
    $script:hotSince = @{}; $script:coolSince = @{}; $script:busyFor = @{}; $script:lastTrend = [long]0; $script:weekDone = 0; $script:quietHeld = $false; $script:fiveCount = 0; $script:lastEnd = @{}; $script:goneSince = @{}
    $script:trendReply = $null; $script:closeDue = $false; $script:saveDue = $false; $script:usageTop = ''
    Get-ChildItem $SecureDir | Remove-Item -Force
}
function At([string]$when) { $script:clock = ([DateTimeOffset][datetime]::Parse($when)).ToUnixTimeSeconds() }
function Reading($gpu, $gpuTemp) { return @{ cpu = 20; cpuTemp = 50; gpu = $gpu; gpuTemp = $gpuTemp; ram = 40; hot = $null; cpuPow = 40; gpuPow = 60; fans = @(); life = @() } }
# Minutes of samples, two a minute.
function Run([int]$minutes, [scriptblock]$make) {
    for ($k = 0; $k -lt $minutes * 2; $k++) { $script:clock += 30; $r = & $make $k; $script:readings = $r; Add-Trend $script:clock $r }
}
# Finished days, put there directly: 4 hours a day, the graphics card at 90% and 65 degrees, and idle at 40.
function Past([int]$count, [scriptblock]$change = {}) {
    $today = (Get-Now).Date
    for ($n = $count; $n -ge 1; $n--) {
        $date = $today.AddDays(-$n); $d = New-Day (Get-DayKey $date)
        $d.on = 14400; $d.wh = 400; $d.pow = $true
        for ($i = 0; $i -lt 5; $i++) { $d.n[$i] = 480; $d.s[$i] = 480 * @(20, 45, 40, 50, 55)[$i]; $d.x[$i] = @(80, 98, 60, 65, 72)[$i] }
        $d.bins.gpu = [double[]]@(24, 960, 38424, 0, 0, 0, 0, 0, 0, 0, 0, 0, 24, 1560, 101424)
        $d.bins.cpu = [double[]]@(0, 0, 0, 48, 2400, 120048, 0, 0, 0, 0, 0, 0, 0, 0, 0)
        & $change $d $n $date
        $script:days[$d.d] = $d
        for ($h = 18; $h -lt 22; $h++) { $t = ([DateTimeOffset]$date.AddHours($h)).ToUnixTimeSeconds(); $x = New-Hour $t; $x.on = 3600; $x.wh = 100; $x.pow = $true; for ($i = 0; $i -lt 5; $i++) { $x.n[$i] = 120; $x.s[$i] = $d.s[$i] / 4; $x.x[$i] = $d.x[$i] }; $script:hours[$t] = $x }
    }
}
function Titles { return @($script:alerts | ForEach-Object { $_.title }) -join ' | ' }
function Told { return @($script:events | ForEach-Object { $_.text }) -join ' | ' }

Test 'Counting: an hour and a day have the average, the highest, the time on and the energy, and time off is a gap' {
    At '2026-12-09 10:00:00'
    Run 60 { param($k) Reading 50 $(if ($k -eq 5) { 77 } else { 60 }) }
    $script:clock += 3 * 3600   # off for three hours
    Run 30 { Reading 10 40 }
    Same $script:hours.Count 3
    $first = @($script:hours.Values)[0]
    Same ([math]::Round($first.s[4] / $first.n[4], 1)) 60.1; Same $first.x[4] 77; Same ([math]::Round($first.wh)) 99
    $d = @($script:days.Values)[0]
    Same ([math]::Round($d.on / 60)) 90 'minutes on'; Same (Get-LearnedDays) 1
    $x = Get-TrendText | ConvertFrom-Json
    Same $x.days.Count 1; Same $x.hours.Count 3; Same ($null -eq $x.days[0].m[5]) True 'no hot spot is no reading, never 0'; Same $x.learn.have 1; Same $x.learn.need 7
}

Test 'Counting: a clock that is set back or far ahead does no harm' {
    At '2026-12-09 10:00:00'; Run 10 { Reading 50 60 }
    At '2030-01-01 10:00:00'; Run 2 { Reading 50 60 }
    At '2026-12-09 09:00:00'; Run 10 { Reading 50 60 }
    Save-Trends
    Same (@($script:days.Keys) -join ',') 20261209 'the day in the future is gone'; Same ([math]::Round(@($script:days.Values)[0].on / 60)) 20
}

Test 'Files: everything is found again, a damaged line costs only itself, and a damaged second file nothing but itself' {
    At '2026-12-09 10:00:00'; Past 40 { param($d) $d.p['chrome'] = 5000; $d.p['Pok\u00e9 "x"'] = 100; $d.u['C'] = @(500, 1000) }
    Add-Play @{ exe = 'a'; name = 'Game "A"'; start = $script:clock - 9000; end = $script:clock - 100; gpuMax = 70; cpuMax = $null }
    Run 65 { Reading 50 60 }; $script:fewer['mem|chrome'] = @{ k = 'mem'; i = 'chrome'; name = 'chrome'; n = 1 }
    [void](Add-Alert @{ k = 'heat'; i = 'gpu'; name = 'GPU'; lv = 'warn'; title = 'T'; text = 'B'; since = 1; top = 70 })
    Save-Trends; $before = Get-TrendText; $alerts = Get-AlertText
    $size = (Get-Item $TrendFile).Length + (Get-Item $NowFile).Length
    function Again { $c = $script:clock; $f = @(Get-ChildItem $SecureDir | ForEach-Object { , @($_.FullName, [IO.File]::ReadAllBytes($_.FullName)) }); Reset; $script:clock = $c; foreach ($x in $f) { [IO.File]::WriteAllBytes($x[0], $x[1]) }; return Open-Trends }
    Same (Again) True
    $script:normal = $null; $script:trendVersion = $script:lastTrend
    $x = $before | ConvertFrom-Json; $y = Get-TrendText | ConvertFrom-Json
    foreach ($n in 'days', 'hours', 'busy', 'plays', 'cut') { Same (ConvertTo-Json $y.$n -Depth 6 -Compress) (ConvertTo-Json $x.$n -Depth 6 -Compress) $n }
    Same $script:fewer['mem|chrome'].n 1; Same $script:alerts.Count 1; Same ([bool]$script:alerts[0].end) True 'what went on is closed silently'; Same $script:events.Count 0
    $lines = [IO.File]::ReadAllLines($TrendFile); $lines[3] = 'h 12 x'; $lines[-2] = 'd {broken'; [IO.File]::WriteAllLines($TrendFile, $lines)
    [IO.File]::WriteAllText($NowFile, '{"v":1,"ho')
    Same (Again) True
    if ($script:days.Count -lt 39 -or $script:hours.Count -lt 150) { throw "lost too much: $($script:days.Count) days, $($script:hours.Count) hours" }
    Same (Test-Path "$TrendFile.bad") True; Same (Test-Path "$NowFile.bad") True
}

Test 'Files: a full store stays small and answers quickly' {
    At '2026-12-09 10:00:00'
    Past 420 { param($d) for ($i = 0; $i -lt 12; $i++) { $d.p["program$i"] = 1000 + $i }; $d.u['C'] = @(500, 1000); $d.u['D'] = @(100, 2000) }
    for ($t = $script:clock - 95 * 86400; $t -lt $script:clock; $t += 3600) { $h = New-Hour $t; $h.on = 3600; for ($i = 0; $i -lt 5; $i++) { $h.n[$i] = 120; $h.s[$i] = 5000; $h.x[$i] = 60 }; $script:hours[$t] = $h }
    Run 61 { Reading 50 60 }
    if ($script:hours.Count -gt 2160 -or $script:days.Count -gt 400) { throw "$($script:hours.Count) hours, $($script:days.Count) days" }
    [void](Get-TrendText); $script:trendReply = $null
    $w = [Diagnostics.Stopwatch]::StartNew(); $text = Get-TrendText; $ms = $w.ElapsedMilliseconds
    Save-Trends; Run 61 { Reading 50 60 }; $w.Restart(); $script:closeDue = $true; Save-Trends; $save = $w.ElapsedMilliseconds
    $w.Restart(); $script:hours.Clear(); $script:days.Clear(); [void](Open-Trends); $open = $w.ElapsedMilliseconds
    $w.Restart(); for ($i = 0; $i -lt 100; $i++) { $script:clock += 30; Add-Trend $script:clock (Reading 50 60) }; $each = $w.ElapsedMilliseconds / 100
    "      reply $ms ms, $([math]::Round($text.Length / 1KB)) KB; save $save ms, $([math]::Round((Get-Item $TrendFile).Length / 1KB)) KB; open $open ms; one sample $each ms"
    if ($ms -gt 100) { throw "A reply took $ms ms" }
}

Test 'Learning: nothing is called unusual before seven days, and the fixed limits already work' {
    At '2026-12-09 12:00:00'; Past 5
    Run 60 { Reading 90 80 }
    Same $script:alerts.Count 0
    foreach ($i in 1..2) { Test-Rule 'gpuTemp' $true 'hot' 'Graphics card is at 90 C' }
    Same (Told) 'Graphics card is at 90 C'; Same (Titles) 'Graphics card is at 90 C'; Same $script:events[0].level 'hot'
    Test-Rule 'gpuTemp' $false 'hot' ''; Same ([bool]$script:alerts[0].end) True; Same $script:events.Count 1 'no word about the end, as before'
}

Test 'Heat: one alert when it is hotter at the same load, and one when it is over' {
    At '2026-12-09 12:00:00'; Past 14
    Run 60 { Reading 90 66 }; Same $script:alerts.Count 0 'normal'
    Run 60 { Reading 10 62 }; $a = Titles; if ($a -notmatch 'GPU is hotter') { throw "idle but hot: $a" }
    Reset; At '2026-12-09 12:00:00'; Past 14
    $script:game = @{ name = 'Sleeping Dogs'; exe = 'sd' }
    Run 15 { Reading 90 75 }; Same $script:alerts.Count 0 'not yet'
    Run 60 { Reading 90 75 }
    Same (Told) "GPU is hotter than usual. 75 $Degree. At this load it is normally 62 to 68 $Degree."
    Same $script:events[0].level 'warn'; Same $script:events[0].a $script:alerts[0].id; Same $script:notice.alert $script:alerts[0].id
    Like $script:alerts[0].run '^Sleeping Dogs\. The GPU was at 90%\.$'; Like $script:alerts[0].why '20 minutes|21 minutes|19 minutes'; Like $script:alerts[0].d '^\d+,\d'
    Run 15 { Reading 90 65 }
    Like (Titles) 'GPU is hotter than usual \| GPU temperature is back to normal'; Like $script:alerts[1].text "^It was high for 1 h \d+ min, up to 75 $Degree\.$"
    Same $script:alerts[1].lv 'ok'; Same ([bool]$script:alerts[0].end) True
    Run 60 { Reading 90 75 }; Same $script:alerts.Count 2 'not again right after it was over'
}

Test 'Heat: above the fixed limit only the fixed alert speaks, and a load that is new says nothing' {
    At '2026-12-09 12:00:00'; Past 14; Run 60 { Reading 90 88 }; Same (Titles) ''
    Run 60 { Reading 50 80 }; Same (Titles) ''
}

Test 'Heat: few waits twice as long, and fewer like this needs it clearly stronger or longer, then never' {
    At '2026-12-09 12:00:00'; Past 14; $script:Config.smartAmount = 'few'
    Run 30 { Reading 90 75 }; Same (Titles) ''; Run 10 { Reading 90 75 }; Like (Titles) 'hotter'
    Reset; At '2026-12-09 12:00:00'; Past 14; $script:fewer['heat|gpu'] = @{ k = 'heat'; i = 'gpu'; name = 'GPU'; n = 1 }
    Run 30 { Reading 90 75 }; Same (Titles) ''; Run 10 { Reading 90 75 }; Like (Titles) 'hotter'
    Reset; At '2026-12-09 12:00:00'; Past 14; $script:fewer['heat|gpu'] = @{ k = 'heat'; i = 'gpu'; name = 'GPU'; n = 2 }
    Run 90 { Reading 90 80 }; Same (Titles) ''
}

Test 'Quiet hours: listed without a word, and one notice in the morning for what still goes on' {
    At '2026-12-09 23:30:00'; Past 14; Run 60 { Reading 90 75 }
    Same $script:alerts.Count 1; Same $script:events.Count 0; Same $script:notice $null
    [void](Add-Alert @{ k = 'mem'; i = 'chrome'; name = 'chrome'; lv = 'warn'; short = 'chrome memory'; title = 'chrome keeps using more memory'; text = 'x' })
    At '2026-12-10 07:55:00'; Run 10 { Reading 90 75 }
    Same (Told) '2 things are not normal. GPU temperature and chrome memory.'; Same $script:notice.title '2 things are not normal'
    Run 20 { Reading 90 75 }; Same $script:events.Count 1 'once'
}

Test 'Fans: only a fan that normally turns is missed, also at night' {
    At '2026-12-09 01:00:00'; Past 14
    $make = { param($k) $r = Reading 90 72; $r.fans = @(@{ id = '/lpc/0/fan/0'; name = 'Fan #1'; v = $script:rpm }, @{ id = '/lpc/0/fan/1'; name = 'Fan #2'; v = 0 }); $r }
    $script:rpm = 1200; Run 40 $make; Same $script:alerts.Count 0
    $script:rpm = 0; Run 1 $make; Same $script:alerts.Count 0; Run 2 $make
    Same (Told) "Fan 1 has stopped. The GPU is 72 $Degree and this fan normally turns."
    $script:rpm = 900; Run 1 $make; Like (Told) 'Fan 1 is turning again'
    $script:rpm = 0; Run 10 { $r = Reading 5 40; $r.fans = @(@{ id = '/lpc/0/fan/0'; name = 'Fan #1'; v = 0 }); $r }; Same $script:alerts.Count 2 'a cool PC may stop its fans'
}

Test 'Drives: a forecast needs 14 days and steady growth, and the alert ends when it stops' {
    At '2026-12-09 12:00:00'
    $script:drives = @(@{ name = 'C:\'; total = 1000GB; free = 320GB; disk = 'Disk' }, @{ name = 'D:\'; total = 2000GB; free = 1500GB; disk = '' })
    Past 30 { param($d, $n) $d.u['C'] = @((680 - 4.9 * $n), 1000); $d.u['D'] = @((500 + 5 * ($n % 3)), 2000) }
    Run 2 { Reading 10 40 }
    $f = $script:forecasts['C']; Same $f.state 'filling'; Same $f.days 49; Like $f.week '^34'; Same $script:forecasts['D'].state 'steady'
    Same (Told) 'C: could be 92% full in about 7 weeks. It fills by about 34 GB a week.'; Same $script:events[0].level 'ok'
    Run 130 { Reading 10 40 }; Same $script:alerts.Count 1 'told once'
    foreach ($d in $script:days.Values) { $d.u['C'] = @(600, 1000) }; $script:drives[0].free = 400GB
    Run 70 { Reading 10 40 }; Like (Titles) 'C: is no longer filling up'
    Reset; At '2026-12-09 12:00:00'; $script:drives = @(@{ name = 'C:\'; total = 1000GB; free = 320GB; disk = '' }); Past 10 { param($d, $n) $d.u['C'] = @((680 - 4.9 * $n), 1000) }
    Run 2 { Reading 10 40 }; Same $script:forecasts['C'].state 'learning'; Same (Titles) ''
    $script:drives[0].free = 50GB; $script:forecastAt = [long]0; Run 1 { Reading 10 40 }; Same $script:forecasts['C'].state 'above'
}

Test 'Drives: less life left is told, with the letters of the drive' {
    At '2026-12-09 12:00:00'; Past 14; $script:drives = @(@{ name = 'C:\'; total = 1000GB; free = 500GB; disk = 'Fast SSD' }); $script:life = 84
    $make = { $r = Reading 10 40; $r.life = @(@{ id = '/nvme/0'; name = 'Fast SSD'; v = $script:life }); $r }
    Run 1 $make; Same (Titles) ''; $script:clock += 30 * 86400; Past 14; $script:life = 80; $script:forecastAt = [long]0; Run 1 $make
    Same (Told) 'Drive C: has less life left. It went from 84% to 80% in a month.'
    $script:life = 9; $script:clock += 86400; Past 14; Run 1 $make; Like (Told) 'Back up your files\.$'
}

function Look([int]$minutes, [scriptblock]$make) {
    for ($k = 0; $k -lt $minutes; $k++) {
        $script:clock += 60; $by = @{}; $x = & $make $k
        foreach ($n in @($x.get_Keys())) { $by[$n] = @{ mem = [double]$x[$n][0]; secs = [double]$x[$n][1] * 60 * 8 / 100 } }
        Add-Usage @{ took = 60; by = $by; cores = 8 }
    }
}
Test 'Programs: memory that keeps growing is told, and what goes up and down is not' {
    At '2026-12-09 10:00:00'; Past 14; $script:readings = Reading 10 40; $script:readings.ram = 56; $script:games['game'] = @{ exe = 'game' }
    Look 185 { param($k) @{ chrome = @((1126 + $k * 6.8), 3); steady = @((3000 + ($k % 7) * 20), 1); wave = @((1000 + ($k % 60) * 40), 1); game = @((1000 + $k * 20), 5) } }
    Like (Told) '^Chrome keeps using more memory\. 1\.1 GB to 2\.\d GB in 3 hours\.$'; Same $script:alerts.Count 1
    Like $script:alerts[0].why 'RAM is at 56%, so there is still room'; Like $script:alerts[0].d '^\d+,1126;'
    Look 5 { @{ chrome = @(500, 1) } }; Like (Titles) 'Chrome memory is back to normal'
}

Test 'Programs: a long busy spell is told once, unless it is usual or a game' {
    At '2026-12-09 10:00:00'; Past 14 { param($d) $d.p['usual'] = 7200 }; $script:games['game'] = @{ exe = 'game' }
    Look 130 { @{ chrome = @(300, 45); usual = @(300, 30); game = @(300, 40) } }
    Same (Told) 'Chrome has been busy for 2 hours. It uses 45% of the CPU.'
    Look 15 { @{ chrome = @(300, 1) } }; Like (Titles) 'Chrome is back to normal'
    $x = Get-TrendText | ConvertFrom-Json; Same ([math]::Round($x.days[-1].p.chrome / 3600)) 8 'hours of processor time'
}

Test 'Week: Sunday at 19:00, once, and a PC that was off hears it on Monday' {
    At '2026-12-27 18:50:00'; Past 14 { param($d, $n) if ($n -gt 6) { $d.s[4] = 480 * 50 } }
    Add-Play @{ exe = 'a'; name = 'A'; start = $script:clock - 86400; end = $script:clock - 86400 + 59100; gpuMax = 70; cpuMax = 60 }
    Run 5 { Reading 10 40 }; Same (Titles) ''; Run 10 { Reading 10 40 }
    Same (Told) 'Your week is ready. 16 h 25 min played. GPU warmer than the week before.'
    Run 60 { Reading 10 40 }; Same $script:alerts.Count 1
    Reset; At '2026-12-28 09:00:00'; Past 14; Run 2 { Reading 10 40 }; Like (Titles) 'Your week is ready'
}

Test 'Switches: off means nothing smart, and every kind has its own' {
    At '2026-12-09 12:00:00'; Past 14; $script:Config.smart = $false; Run 60 { Reading 90 75 }; Same (Titles) ''
    $script:Config.smart = $true; $script:Config.onHeat = $false; Run 60 { Reading 90 75 }; Same (Titles) ''
}

Test 'Fewer like this: twice is never, undo goes one step back, and reset forgets it' {
    At '2026-12-09 12:00:00'; $a = Add-Alert @{ k = 'mem'; i = 'chrome'; name = 'chrome'; lv = 'warn'; title = 'T'; text = 'B' }
    Same (Set-Fewer @{ a = 'fewer'; id = "$($a.id)" }) 200; Same (Get-Fewer 'mem' 'chrome') 1; Same (Set-Fewer @{ a = 'fewer'; id = "$($a.id)" }) 200; Same (Get-Fewer 'mem' 'chrome') 2
    Same (Set-Fewer @{ a = 'undo'; k = 'mem'; i = 'chrome' }) 200; Same (Get-Fewer 'mem' 'chrome') 1; Same (Set-Fewer @{ a = 'reset'; k = 'mem'; i = 'chrome' }) 200; Same (Get-Fewer 'mem' 'chrome') 0
    Same (Set-Fewer @{ a = 'undo'; k = 'mem'; i = 'chrome' }) 404; Same (Set-Fewer @{ a = 'fewer'; id = '5' }) 404; Same (Set-Fewer @{ a = 'x' }) 404
    $x = Get-AlertText | ConvertFrom-Json; Same $x.alerts.Count 1; Same (Get-AlertText $x.v) "{`"same`":true,`"v`":$($x.v)}"
}

# --- What the test of version 18 found ---

Test 'Rounding: no whole number next to Max or Min, which would round the other one, in any file' {
    foreach ($f in Get-ChildItem $helper -Filter *.ps1) {
        $at = 0
        foreach ($line in [IO.File]::ReadAllLines($f.FullName)) {
            $at++
            if ($line -match '\[math\]::(Max|Min)\(-?\d+(\.\d+)?\s*,' -and $line -notmatch '\[int\]\[math\]::(Max|Min)\(-?\d+\s*,') { throw "$($f.Name):$at $line" }
        }
        foreach ($b in [IO.File]::ReadAllBytes($f.FullName)) { if ($b -gt 127) { throw "$($f.Name) is not plain ASCII" } }
    }
}

Test 'Programs: parts of a second of processor time count' {
    [void](Read-Usage); $me = [Diagnostics.Process]::GetCurrentProcess(); $from = $me.TotalProcessorTime.TotalSeconds
    do { $me.Refresh(); for ($i = 0; $i -lt 2000; $i++) { } } while ($me.TotalProcessorTime.TotalSeconds - $from -lt 0.4)
    $secs = (Read-Usage).by[$me.ProcessName].secs
    if ($secs -lt 0.35 -or $secs -eq [math]::Floor($secs)) { throw "0.4 seconds counted as $secs" }
}

Test 'Programs: nobody is told to close a part of Windows, an installer or this helper' {
    $names = 'svchost', 'TiWorker', 'TrustedInstaller', 'msiexec', 'WmiPrvSE', 'SearchIndexer', 'vmmem', 'vmmemWSL', 'audiodg', 'RuntimeBroker', 'taskhostw', 'spoolsv', 'powershell', 'MyGame_Setup', $OwnProcess
    At '2026-12-09 10:00:00'; Past 14; $script:readings = Reading 10 40
    Look 185 { param($k) $x = @{ chrome = @((1126 + $k * 10), 45) }; foreach ($n in $names) { $x[$n] = @((1126 + $k * 10), 45) }; $x }
    Same (Titles) 'Chrome has been busy for 2 hours | Chrome keeps using more memory'
}

Test 'Alerts: a new version when the switch, the learning or the fans change' {
    At '2026-12-09 12:00:00'; Past 5; $v = (Get-AlertText | ConvertFrom-Json).v
    Like (Get-AlertText $v) 'same'
    $script:Config.smart = $false; $x = Get-AlertText $v | ConvertFrom-Json; Same $x.smart False; $v = $x.v; Like (Get-AlertText $v) 'same'
    $script:Config.smart = $true; $v = (Get-AlertText $v | ConvertFrom-Json).v
    Run 61 { Reading 10 40 }; $x = Get-AlertText $v | ConvertFrom-Json; Same $x.learn.have 6; Same (Get-AlertBrief).v $x.v; $v = $x.v
    $script:fans['a'] = @{ n = 1; on = 1; still = 0 }; Run 1 { Reading 10 40 }; Same (Get-AlertText $v | ConvertFrom-Json).fans True
}

Test 'Comparison: the hour in which the earlier period is cut counts for its part' {
    At '2026-12-09 12:45:00'; $h = New-Hour ($script:clock - 45 * 60 - 7 * 86400); $h.on = 3600; $h.wh = 100; $h.pow = $true; $script:hours[$h.t] = $h
    $x = Get-CutText (Get-Now).Date.AddDays(-7) ($script:clock - 7 * 86400) | ConvertFrom-Json; Same $x.on 2700; Same $x.wh 75
}

Test 'Alerts: after 60 newer ones, what goes on is still there, and a silence still holds' {
    At '2026-12-09 12:00:00'; $open = Add-Alert @{ k = 'disk'; i = 'C'; name = 'C:'; lv = 'info'; title = 'C'; text = '' }
    $gone = Add-Alert @{ k = 'mem'; i = 'chrome'; name = 'chrome'; lv = 'warn'; title = 'M'; text = '' }; Close-Alert $gone
    for ($i = 0; $i -lt 70; $i++) { $script:clock += 60; $a = Add-Alert @{ k = 'limit'; i = 'ram'; name = 'ram'; lv = 'warn'; title = 'L'; text = '' }; Close-Alert $a }
    Same $script:alerts.Count 60; Same (Get-OpenAlert 'disk' 'C').id $open.id; Same (Test-Recent 'mem' 'chrome' 43200) True; Same (Test-Recent 'mem' 'other' 43200) False
    Save-Now; $script:lastEnd = @{}; $script:alerts.Clear(); [void](Open-Trends); Same (Test-Recent 'mem' 'chrome' 43200) True 'after a restart'
}

Test 'Drives: blue, orange within two weeks, and only then with few' {
    $fill = { param($perDay) $script:drives = @(@{ name = 'C:\'; total = 1000GB; free = $script:left * 1GB; disk = '' }); Past 30 { param($d, $n) $d.u['C'] = @((1000 - $script:left - 5 * $n), 1000) } }
    At '2026-12-09 12:00:00'; $script:left = 230; & $fill; Run 2 { Reading 10 40 }; Same $script:alerts[0].lv 'info'; Same $script:events.Count 1
    $script:left = 140; & $fill; Run 61 { Reading 10 40 }; Same $script:alerts.Count 1; Same $script:alerts[0].lv 'warn'; Like $script:alerts[0].title 'about 2 weeks'; Same $script:events.Count 2; Same $script:events[1].level 'warn'
    Run 130 { Reading 10 40 }; Same $script:events.Count 2 'told once'; Same @((Get-AlertBrief).open)[0].lv 'warn'
    Reset; At '2026-12-09 12:00:00'; $script:Config.smartAmount = 'few'; $script:left = 200; & $fill; Run 2 { Reading 10 40 }; Same (Titles) ''
    $script:left = 140; & $fill; Run 61 { Reading 10 40 }; Same $script:alerts[0].lv 'warn'; Same $script:events.Count 1
}

Test 'Heat: it ends below 50 degrees at a load that is new, and silently without readings' {
    At '2026-12-09 12:00:00'; Past 14; Run 30 { Reading 90 75 }; Same $script:alerts.Count 1
    Run 12 { Reading 50 45 }; Like (Titles) 'GPU temperature is back to normal'
    Reset; At '2026-12-09 12:00:00'; Past 14; Run 30 { Reading 90 75 }; $told = $script:events.Count
    Run 20 { Reading 20 $null }; Same $script:alerts[0].end 0; Run 20 { Reading 20 $null }; Same ([bool]$script:alerts[0].end) True; Same $script:alerts.Count 1; Same $script:events.Count $told
}

Test 'Week: nothing unusual is not said in a week with alerts' {
    At '2026-12-27 18:50:00'; Past 14; Run 20 { Reading 10 40 }; Like (Told) 'Nothing unusual\.$'
    Reset; At '2026-12-27 18:50:00'; Past 14; [void](Add-Alert @{ k = 'mem'; i = 'a'; name = 'a'; lv = 'warn'; title = 'T'; text = '' }); Run 20 { Reading 10 40 }; Like (Told) 'Your week is ready\. 1 alert\.$'
}

Test 'Drives: another disk with the same letter starts its own forecast' {
    At '2026-12-09 12:00:00'; $script:drives = @(@{ name = 'E:\'; total = 1000GB; free = 380GB; disk = '' })
    Past 28 { param($d, $n) $d.u['E'] = $(if ($n -gt 14) { @((100 + (28 - $n)), 250) } else { @((615 - $n), 1000) }) }; Run 2 { Reading 10 40 }
    Same $script:forecasts['E'].n 15; $f = $script:forecasts['E']; if ($f.state -eq 'filling' -and $f.from -lt 600) { throw "from $($f.from)" }
}

Test 'Counting: an hour that comes again after the clock was set back is not counted twice' {
    At '2026-12-09 10:00:00'; Run 110 { Reading 50 60 }; $script:clock -= 3600; Run 60 { Reading 50 60 }
    foreach ($h in $script:hours.Values) { if ($h.on -gt 3600) { throw "an hour of $($h.on) seconds" } }
    Same ([math]::Round(@($script:days.Values)[0].on / 60)) 120
}

Test 'Files: an empty, zeroed or null second file is kept aside, and one damaged part costs only itself' {
    foreach ($text in '', ([string][char]0 * 50), 'null', '{}') {
        [IO.File]::WriteAllText($NowFile, $text); [IO.File]::Delete("$NowFile.bad"); [void](Open-Trends); Same (Test-Path "$NowFile.bad") True "'$text'"
    }
    [IO.File]::Delete("$NowFile.bad")
    [IO.File]::WriteAllText($NowFile, '{"v":1,"hour":"h 12 x","last":5,"fewer":[{"k":"mem","i":"chrome","name":"c","n":2}],"alerts":[{"id":7,"k":"mem","i":"a","at":3,"end":4,"title":"T"}]}')
    [void](Open-Trends); Same (Get-Fewer 'mem' 'chrome') 2; Same $script:alerts.Count 1; Same (Test-Path "$NowFile.bad") True
}

Test 'Games: gone from the reply as soon as they are switched off' {
    At '2026-12-09 12:00:00'; Run 2 { Reading 10 40 }; $x = Get-TrendText | ConvertFrom-Json; Same $x.games True
    $script:Config.games = 'off'; Step-Trends; Same (Get-TrendText $x.v | ConvertFrom-Json).games False
}

Test 'Programs: one that is called Keys, Values or Count is only a name' {
    At '2026-12-09 10:00:00'; Past 14
    Look 20 { @{ Keys = @(300, 45); Count = @(300, 30); Values = @(300, 20); chrome = @(300, 10) } }
    $p = (Get-TrendText | ConvertFrom-Json).days[-1].p; Same (@($p.PSObject.Properties | ForEach-Object { $_.Name }) -join ',') 'Keys,Count,Values,chrome'
}

Test 'Clear: all of it is gone, in memory and on the disk, and what was chosen stays' {
    At '2026-12-09 12:00:00'; Past 14; Run 5 { Reading 90 75 }; $script:fewer['mem|chrome'] = @{ k = 'mem'; i = 'chrome'; name = 'chrome'; n = 1 }; Save-Trends
    Clear-Trends; $x = Get-TrendText | ConvertFrom-Json; Same $x.days.Count 0; Same $x.hours.Count 0; Same $x.learn.have 0; Same (Get-Fewer 'mem' 'chrome') 1
    if ([IO.File]::ReadAllText($TrendFile) -match "`nh ") { throw 'hours are still on the disk' }
}

Remove-Item $Root -Recurse -Force
"$script:passed passed, $script:failed failed"
exit $script:failed
