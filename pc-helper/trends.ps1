# Trends and smart alerts. agent.ps1 loads this file and calls Add-Trend with every sample, twice a minute.
# Nothing here asks Windows anything: it only counts, compares and remembers.
#
# Kept: a line for each hour (90 days), each day (400 days) and each game played, and the last alerts. Two small files in
# the locked folder: "trends" holds what is finished and is written once an hour, "trends-now" holds the open hour and
# day, the alerts and what was learned. Everything is found again after a restart, and a damaged line costs only itself.

$TrendFile = Join-Path $SecureDir 'trends.txt'
$NowFile = Join-Path $SecureDir 'trends-now.json'
$KeepHours = 2160
$KeepDays = 400
$KeepPlays = 1000
$KeepAlerts = 60
$LearnDays = 7           # days with at least an hour, before anything is called unusual
$Measures = 'cpu', 'gpu', 'ram', 'cpuTemp', 'gpuTemp', 'hot'
$SmartKinds = 'smart', 'onHeat', 'onDisk', 'onProgram', 'onFan', 'onLife', 'quiet', 'week'
$Culture = [Globalization.CultureInfo]::InvariantCulture
$Degree = "$([char]0xB0)C"
# Parts of Windows and installers, besides the list in readers.ps1, and this helper itself. Nobody should be told to close them.
$WindowsWork = '^(tiworker|trustedinstaller|msiexec|wmiprvse|search(indexer|host|app|protocolhost|filterhost|ui)|vmmem\w*|vmwp|vmcompute|audiodg|runtimebroker|backgroundtaskhost|applicationframehost|shellexperiencehost|startmenuexperiencehost|textinputhost|taskhostw?|taskhostex|taskeng|dllhost|conhost|spoolsv|svchost|ctfmon|userinit|wuauclt|usoclient|mousocoreworker|musnotification\w*|compattelrunner|dism(host)?|cleanmgr|defrag|vssvc|sppsvc|ngen|mscorsvw|nissrv|mpcmdrun|mpdefendercoreservice|securityhealth\w*|wudfhost|unsecapp|lockapp|powershell\w*|pwsh|.*(setup|install|unins\d).*)$'
$OwnProcess = [Diagnostics.Process]::GetCurrentProcess().ProcessName

$script:hours = New-Object 'System.Collections.Generic.SortedDictionary[long,object]'   # by the second the hour starts
$script:days = New-Object 'System.Collections.Generic.SortedDictionary[int,object]'     # by date, as 20261228
$script:plays = New-Object System.Collections.ArrayList
$script:alerts = New-Object System.Collections.ArrayList   # oldest first
$script:fewer = @{}      # "kind|item" -> @{ k; i; n; name }: 1 is only when clearly stronger, 2 is never
$script:fans = @{}       # by sensor: how often it was looked at while hot, and how often it turned
$script:lastEnd = @{}    # "kind|item" -> when it was last over, also after that alert has left the list
$script:lifeTold = @{}   # by drive: the remaining life when someone was last told
$script:weekDone = 0     # the day of the last summary
$script:quietHeld = $false
$script:lastTrend = [long]0
$script:five = New-Object System.Collections.ArrayList     # the last ten samples: five minutes
$script:hotSince = @{}
$script:coolSince = @{}
$script:goneSince = @{}  # since when there is no reading to say whether an alert is over
$script:usage = New-Object System.Collections.ArrayList    # a look at every program each minute, for about three hours
$script:usageTop = ''
$script:busyFor = @{}
$script:forecasts = @{}
$script:forecastAt = [long]0
$script:trendVersion = [long]0
$script:alertVersion = [long]0
$script:alertState = ''

function Get-Now { return Get-Date }

function Format-Num($v, [int]$digits = 1) {
    if ($null -eq $v) { return 'null' }
    return ([math]::Round([double]$v, $digits)).ToString($Culture)
}

function Format-Span([double]$secs) {
    $m = [int][math]::Floor($secs / 60)
    if ($m -lt 60) { return $(if ($m -eq 1) { '1 minute' } else { "$m minutes" }) }
    $h = [int][math]::Floor($m / 60); $m = $m % 60
    if ($m) { return "$h h $m min" }
    return $(if ($h -eq 1) { '1 hour' } else { "$h hours" })
}

function Format-Memory([double]$mb) {
    if ($mb -ge 1000) { return ([math]::Round($mb / 1024, 1)).ToString($Culture) + ' GB' }
    return ([math]::Round($mb)).ToString($Culture) + ' MB'
}

function Get-LocalTime([long]$t) { return [DateTimeOffset]::FromUnixTimeSeconds($t).ToLocalTime() }
function Get-DayKey($date) { return $date.Year * 10000 + $date.Month * 100 + $date.Day }

function New-Tally { return @{ on = [double]0; wh = [double]0; n = [double[]]::new(6); s = [double[]]::new(6); x = [double[]]::new(6) } }
function New-Hour([long]$t) { $r = New-Tally; $r.t = $t; return $r }
function New-Day([int]$d) {
    $r = New-Tally
    $r.d = $d
    # Temperature at five levels of load: how often, the sum, and the sum of squares, for the graphics card and the processor.
    $r.bins = @{ gpu = [double[]]::new(15); cpu = [double[]]::new(15) }
    $r.p = @{}; $r.u = @{}; $r.f = @{}
    return $r
}

function Get-OpenHour([long]$t) {
    $local = Get-LocalTime $t
    $key = $t - $local.Minute * 60 - $local.Second
    if (-not $script:hours.ContainsKey($key)) {
        $script:hours[$key] = New-Hour $key
        while ($script:hours.Count -gt $KeepHours) { foreach ($k in $script:hours.Keys) { break }; [void]$script:hours.Remove($k) }
        $script:closeDue = $true
    }
    return $script:hours[$key]
}

function Get-OpenDay([long]$t) {
    $key = Get-DayKey (Get-LocalTime $t)
    if (-not $script:days.ContainsKey($key)) {
        foreach ($d in $script:days.Values) { Limit-Programs $d }
        $script:days[$key] = New-Day $key
        while ($script:days.Count -gt $KeepDays) { foreach ($k in $script:days.Keys) { break }; [void]$script:days.Remove($k) }
    }
    return $script:days[$key]
}

function Limit-Programs($day) {
    if ($day.p.get_Count() -le 12) { return }
    $keep = @{}
    foreach ($n in @($day.p.get_Keys() | Sort-Object { -$day.p[$_] } | Select-Object -First 12)) { $keep[$n] = $day.p[$n] }
    $day.p = $keep
    $day.text = $null
}

# --- Counting ---

function Add-Trend([long]$t, $r, [bool]$past = $false) {
    $dt = $t - $script:lastTrend
    # The PC was off or asleep, or its clock was set. That time is a gap, not a zero.
    if ($dt -le 0 -or $dt -gt 90) { $dt = 30; $script:five.Clear(); $script:hotSince = @{}; $script:coolSince = @{}; $script:goneSince = @{} }
    $script:lastTrend = $t
    $hour = Get-OpenHour $t; $day = Get-OpenDay $t
    # An hour that is full came before: the clock was set back. It is counted on when the clock gets to a new hour.
    $full = $hour.on -ge 3600
    $dt = [math]::Min([double]$dt, 3600 - $hour.on)
    $watt = [double]$r.cpuPow + [double]$r.gpuPow
    foreach ($to in $(if (-not $full) { $hour, $day })) {
        $to.text = $null; $to.line = $null; $to.busy = $null
        $to.on += $dt
        $to.wh += $watt * $dt / 3600
        for ($i = 0; $i -lt 6; $i++) {
            $v = $r.($Measures[$i])
            if ($null -eq $v) { continue }
            if (-not $to.n[$i] -or $v -gt $to.x[$i]) { $to.x[$i] = $v }
            $to.n[$i]++; $to.s[$i] += $v
        }
    }
    if ($null -ne $r.cpuPow -or $null -ne $r.gpuPow) { $day.pow = $true; $hour.pow = $true }
    # A temperature follows the load with some delay, so the two are compared over five minutes.
    [void]$script:five.Add($r)
    while ($script:five.Count -gt 10) { $script:five.RemoveAt(0) }
    $script:fiveCount = 1 + [int]$script:fiveCount
    if (-not $full -and $script:five.Count -eq 10 -and $script:fiveCount % 10 -eq 0) {
        foreach ($part in 'gpu', 'cpu') {
            $now = Get-Five $part
            if (-not $now) { continue }
            $at = 3 * [int][math]::Min([double]4, [math]::Floor($now.load / 20)); $b = $day.bins[$part]
            $b[$at]++; $b[$at + 1] += $now.temp; $b[$at + 2] += $now.temp * $now.temp
        }
    }
    Step-Trends $t
    if ($past) { return }
    foreach ($d in $script:drives) {
        $letter = ([string]$d.name).Substring(0, 1)
        if ($d.total -gt 0) { $day.u[$letter] = @([math]::Round(($d.total - $d.free) / 1GB, 1), [math]::Round($d.total / 1GB, 1)) }
    }
    foreach ($x in $r.life) { $day.f[[string]$x.id] = $x.v }
    Test-Smart $t $r
}

# A new version, so that the phones and the page read again. It never goes back, also when the clock does.
function Step-Trends([long]$t = (Get-Seconds)) { $script:trendReply = $null; $script:trendVersion = [math]::Max($script:trendVersion + 1, $t) }
function Step-Alerts { $script:alertVersion = [math]::Max($script:alertVersion + 1, (Get-Seconds)); $script:saveDue = $true }

# What else is in the reply about alerts: the switch, how far learning is, and whether there are fans.
function Test-AlertState {
    $now = "$([bool]$Config.smart)|$($script:lastTrend)|$([bool]$script:fans.Count)|$($script:days.Count)"
    if ($now -eq $script:alertSeen) { return }
    $script:alertSeen = $now
    $state = "$([bool]$Config.smart)|$(Get-LearnText)|$([bool]$script:fans.Count)"
    if ($state -eq $script:alertState) { return }
    $script:alertState = $state
    Step-Alerts
}

function Get-Five([string]$part) {
    $load = 0; $temp = 0; $n = 0
    foreach ($x in $script:five) { if ($null -ne $x.$part -and $null -ne $x."${part}Temp") { $load += $x.$part; $temp += $x."${part}Temp"; $n++ } }
    if ($n -lt 8) { return $null }
    return @{ load = $load / $n; temp = $temp / $n }
}

# What every program used since the last look, about a minute ago.
function Add-Usage($seen) {
    if (-not $seen -or $seen.took -le 0 -or $seen.took -gt 300) { $script:usage.Clear(); return }
    $day = Get-OpenDay (Get-Seconds)
    $day.text = $null
    $look = @{ t = (Get-Seconds); p = @{} }
    $best = 0; $script:usageTop = ''
    foreach ($n in @($seen.by.get_Keys())) {
        $x = $seen.by[$n]
        $share = 100 * $x.secs / $seen.took / $seen.cores
        if ($x.secs -gt 0.5) { $day.p[$n] = [double]$day.p[$n] + $x.secs }
        if ($x.mem -ge 200 -or $share -ge 5) { $look.p[$n] = @([math]::Round($x.mem), [math]::Round($share, 1)) }
        if ($share -gt $best -and $n -notmatch $WindowsPrograms) { $best = $share; $script:usageTop = $n }
    }
    # Hundreds of small programs a day would only fill the memory.
    if ($day.p.get_Count() -gt 150) { foreach ($n in @($day.p.get_Keys() | Sort-Object { -$day.p[$_] } | Select-Object -Skip 60)) { $day.p.Remove($n) } }
    [void]$script:usage.Add($look)
    while ($script:usage.Count -gt 190) { $script:usage.RemoveAt(0) }
    Test-Programs
}

function Add-Play($g) {
    [void]$script:plays.Add(@{ exe = [string]$g.exe; name = [string]$g.name; start = [long]$g.start; end = [long]$g.end; gpuMax = $g.gpuMax; cpuMax = $g.cpuMax })
    while ($script:plays.Count -gt $KeepPlays) { $script:plays.RemoveAt(0) }
    $script:closeDue = $true
}

# --- What is normal ---

function Get-LearnedDays { $n = 0; foreach ($d in $script:days.Values) { if ($d.on -ge 3600) { $n++ } }; return $n }

# The usual temperature at five levels of load, over the last 30 days without today. Worked out once an hour.
function Get-Normal([string]$part) {
    $hour = [math]::Floor($script:lastTrend / 3600)
    if (-not $script:normal -or $script:normalAt -ne $hour) {
        $script:normalAt = $hour; $script:normal = @{}
        $from = Get-DayKey (Get-LocalTime ($script:lastTrend - 31 * 86400)); $today = Get-DayKey (Get-LocalTime $script:lastTrend)
        foreach ($p in 'gpu', 'cpu') {
            $all = [double[]]::new(15)
            foreach ($d in $script:days.Values) { if ($d.d -ge $from -and $d.d -lt $today) { for ($i = 0; $i -lt 15; $i++) { $all[$i] += $d.bins[$p][$i] } } }
            $script:normal[$p] = @(for ($i = 0; $i -lt 15; $i += 3) {
                if ($all[$i] -lt 6) { , $null; continue }
                $mean = $all[$i + 1] / $all[$i]
                , @($mean, [math]::Sqrt([math]::Max([double]0, $all[$i + 2] / $all[$i] - $mean * $mean)))
            })
        }
    }
    return $script:normal[$part]
}

# The range that is normal at this load, or nothing when this load is new. Between two levels it is in between.
function Get-Range([string]$part, [double]$load) {
    $n = Get-Normal $part
    $at = [math]::Min([double]4, [math]::Floor($load / 20))
    $here = $n[$at]
    if (-not $here) { return $null }
    $mean = $here[0]; $sd = $here[1]
    $next = $at + $(if ($load -ge $at * 20 + 10) { 1 } else { -1 })
    if ($next -ge 0 -and $next -le 4 -and $n[$next]) {
        $w = [math]::Abs($load - ($at * 20 + 10)) / 20
        $mean = $mean * (1 - $w) + $n[$next][0] * $w; $sd = $sd * (1 - $w) + $n[$next][1] * $w
    }
    $half = [math]::Max([double]3, 1.5 * $sd)
    return @{ low = $mean - $half; high = $mean + $half }
}

# --- Alerts ---

function Get-Amount([double]$more, [double]$normal, [double]$few) {
    if ($Config.smartAmount -eq 'more') { return $more }
    if ($Config.smartAmount -eq 'few') { return $few }
    return $normal
}
function Get-Fewer([string]$kind, [string]$item) { $f = $script:fewer["$kind|$item"]; if ($f) { return [int]$f.n }; return 0 }
function Test-Quiet {
    if (-not $Config.quiet) { return $false }
    $h = (Get-Now).Hour; $from = [int]$Config.quietFrom; $to = [int]$Config.quietTo
    if ($from -le $to) { return ($h -ge $from -and $h -lt $to) }
    return ($h -ge $from -or $h -lt $to)
}
function Get-OpenAlert([string]$kind, [string]$item) {
    for ($i = $script:alerts.Count - 1; $i -ge 0; $i--) { $a = $script:alerts[$i]; if ($a.k -eq $kind -and $a.i -eq $item -and -not $a.end -and $a.lv -ne 'ok') { return $a } }
    return $null
}

# One path for everything that is told: the list, the phones, Telegram and the notice on this PC.
function Send-Alert($a, [bool]$urgent = $false) {
    Step-Alerts
    if (-not $urgent -and (Test-Quiet)) { return }
    $a.told = $true
    $text = $a.title + $(if ($a.title -match '[.?!]$') { ' ' } else { '. ' }) + $a.text
    Add-Event $(if ($a.lv -eq 'warn') { 'warn' } else { 'ok' }) $text.Trim() $a.id
    $script:notice = @{ id = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds(); title = $a.title; text = $a.text; alert = $a.id }
}

function Add-Alert([hashtable]$a) {
    $id = Get-Seconds
    if ($script:alerts.Count) { $id = [math]::Max($id, $script:alerts[$script:alerts.Count - 1].id + 1) }
    $a.id = [long]$id; $a.at = Get-Seconds
    if (-not $a.ContainsKey('end')) { $a.end = [long]0 }
    [void]$script:alerts.Add($a)
    if ($a.end) { Set-LastEnd $a }
    # The oldest goes, but what is still going on stays as long as anything else can go.
    while ($script:alerts.Count -gt $KeepAlerts) {
        $at = 0
        for ($i = 0; $i -lt $script:alerts.Count - 1; $i++) { if ($script:alerts[$i].end) { $at = $i; break } }
        $script:alerts.RemoveAt($at)
    }
    Step-Alerts
    return $a
}

function Set-LastEnd($a) {
    if ($a.k -eq 'limit' -or $a.k -eq 'week') { return }
    $script:lastEnd["$($a.k)|$($a.i)"] = [long]$a.end
    if ($script:lastEnd.Count -gt 200) { $old = (Get-Seconds) - 14 * 86400; foreach ($n in @($script:lastEnd.Keys)) { if ($script:lastEnd[$n] -lt $old) { $script:lastEnd.Remove($n) } } }
}

# $title and $text describe the end. Without them it ends silently.
function Close-Alert($a, [string]$title = '', [string]$text = '', [string]$why = '') {
    $a.end = Get-Seconds
    Set-LastEnd $a; Step-Alerts
    if (-not $title) { return }
    Send-Alert (Add-Alert @{ k = $a.k; i = $a.i; name = $a.name; lv = 'ok'; title = $title; text = $text; why = $why; end = (Get-Seconds); of = $a.id }) (-not (Test-Quiet) -or $a.k -eq 'fan')
}

# What a program is called in an alert: the name of the game, or its own name with a capital.
function Get-ProgramName([string]$exe) {
    $g = $script:games[$exe]
    if ($g -and $g.name) { return [string]$g.name }
    if ($exe.Length -lt 2) { return $exe.ToUpper() }
    return $exe.Substring(0, 1).ToUpper() + $exe.Substring(1)
}

function Get-Running([string]$part) {
    $r = $script:readings; $s = ''
    if ($script:game) { $s = $script:game.name } elseif ($script:usageTop) { $s = Get-ProgramName $script:usageTop }
    if ($s -and $null -ne $r.$part) { $s += '. The ' + $part.ToUpper() + ' was at ' + [math]::Round($r.$part) + '%.' }
    return $s
}

function Test-Smart([long]$t, $r) {
    if ($Config.smart -and (Get-LearnedDays) -ge $LearnDays) {
        if ($Config.onHeat) { foreach ($part in 'gpu', 'cpu') { Test-Heat $t $part } }
        if ($Config.onFan) { Test-Fans $t $r $true }
        if ($t - $script:forecastAt -ge 3600 -or $t -lt $script:forecastAt) {
            Update-Forecasts $t
            if ($Config.onDisk) { Test-Disks }
            if ($Config.onLife) { Test-Life }
        }
    } else {
        Test-Fans $t $r $false
        if ($t - $script:forecastAt -ge 3600 -or $t -lt $script:forecastAt) { Update-Forecasts $t }
    }
    if ($Config.smart) {
        if ($Config.week) { Test-Week }
        # Morning: once, what started in the quiet hours and is still going on.
        if (Test-Quiet) { $script:quietHeld = $true }
        elseif ($script:quietHeld) { $script:quietHeld = $false; Send-Morning }
    }
}

function Send-Morning {
    $open = @($script:alerts | Where-Object { -not $_.end -and -not $_.told -and $_.lv -ne 'ok' -and $_.k -ne 'limit' })
    if (-not $open.Count) { return }
    foreach ($a in $open) { $a.told = $true }
    if ($open.Count -eq 1) { Send-Alert $open[0]; return }
    $short = @($open | ForEach-Object { $_.short })
    $list = (@($short | Select-Object -First ($short.Count - 1)) -join ', ') + ' and ' + $short[-1]
    $title = "$($open.Count) things are not normal"
    Add-Event 'warn' "$title. $list." $open[0].id
    $script:notice = @{ id = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds(); title = $title; text = "$list."; alert = $open[0].id }
}

function Test-Heat([long]$t, [string]$part) {
    $now = Get-Five $part
    $name = $part.ToUpper()
    $a = Get-OpenAlert 'heat' $part
    if (-not $now) {
        # Without readings nobody can say that it is over. After half an hour it ends without a word.
        if (-not $a) { return }
        if (-not $script:goneSince[$part]) { $script:goneSince[$part] = $t }
        elseif ($t - $script:goneSince[$part] -ge 1800) { $script:goneSince[$part] = $null; Close-Alert $a }
        return
    }
    $script:goneSince[$part] = $null
    $range = Get-Range $part $now.load
    if ($a) {
        if ($now.temp -gt $a.top) { $a.top = [math]::Round($now.temp) }
        # Below 50 degrees it is over, also at a load that is new.
        if ($now.temp -ge 50 -and (-not $range -or $now.temp -gt $range.high + 1)) { $script:coolSince[$part] = $null; return }
        if (-not $script:coolSince[$part]) { $script:coolSince[$part] = $t }
        if ($t - $script:coolSince[$part] -lt 300) { return }
        $script:coolSince[$part] = $null
        $long = $script:lastTrend - $a.since
        Close-Alert $a "$name temperature is back to normal" "It was high for $(Format-Span $long), up to $($a.top) $Degree." "The $name was above its normal range from $((Get-LocalTime $a.since).ToString('HH:mm')) to $((Get-LocalTime $t).ToString('HH:mm'))."
        return
    }
    if (-not $range) { return }
    $few = Get-Fewer 'heat' $part
    $over = Get-Amount 2 4 4
    $strong = $now.temp -gt $range.high + $over + 4
    # Above the fixed limit the fixed alert speaks. Below 50 degrees nothing is wrong, however unusual.
    if ($few -ge 2 -or $now.temp -lt 50 -or $now.temp -le $range.high + $over -or $now.temp -ge (Get-TempLevels).$part) { $script:hotSince[$part] = $null; return }
    if (-not $script:hotSince[$part]) { $script:hotSince[$part] = $t }
    $wait = 60 * (Get-Amount 10 15 30)
    if ($few -and -not $strong) { $wait *= 2 }
    if ($t - $script:hotSince[$part] -lt $wait) { return }
    if (Test-Recent 'heat' $part 7200) { return }
    $since = $script:hotSince[$part] - 300
    $script:hotSince[$part] = $null
    $low = [math]::Round($range.low); $high = [math]::Round($range.high)
    $limit = (Get-TempLevels).$part
    Send-Alert (Add-Alert @{
        k = 'heat'; i = $part; name = $name; lv = 'warn'; short = "$name temperature"; since = $since; top = [math]::Round($now.temp)
        title = "$name is hotter than usual"; text = "$([math]::Round($now.temp)) $Degree. At this load it is normally $low to $high $Degree."
        why = "It has been above its normal range for $(Format-Span ($t - $since)). It is still below your $limit $Degree limit, so nothing is wrong yet."
        run = (Get-Running $part)
        help = $(if ($part -eq 'gpu') { "Check the vents and fans for dust`nGive the case more room for air" } else { "Check the processor cooler for dust`nSee if a program keeps the processor busy" })
        d = (Get-HeatChart $part $t)
    })
}

# The last 24 hours: when, the average temperature, and what is normal at the load of that hour.
function Get-HeatChart([string]$part, [long]$t) {
    $li = [array]::IndexOf($Measures, $part); $ti = [array]::IndexOf($Measures, "${part}Temp")
    return (@(foreach ($h in $script:hours.Values) {
        if ($h.t -le $t - 86400 -or -not $h.n[$ti]) { continue }
        $range = $(if ($h.n[$li]) { Get-Range $part ($h.s[$li] / $h.n[$li]) })
        "$($h.t),$(Format-Num ($h.s[$ti] / $h.n[$ti])),$(if ($range) { Format-Num $range.low 0 }),$(if ($range) { Format-Num $range.high 0 })"
    }) -join ';')
}

# The same problem is not told again soon after it was over.
function Test-Recent([string]$kind, [string]$item, [long]$secs) {
    $now = Get-Seconds
    $end = $script:lastEnd["$kind|$item"]
    if ($end -and $now - $end -lt $secs) { return $true }
    foreach ($a in $script:alerts) { if ($a.k -eq $kind -and $a.i -eq $item -and $a.end -and $now - $a.end -lt $secs) { return $true } }
    return $false
}

function Get-FanName([string]$name) { return ($name -replace '#\s*', '').Trim() }

function Test-Fans([long]$t, $r, [bool]$tell) {
    foreach ($f in $r.fans) {
        $id = [string]$f.id
        $gpu = $id -like '/gpu*'
        $temp = $(if ($gpu) { $r.gpuTemp } else { [math]::Max([double]$r.cpuTemp, [double]$r.gpuTemp) })
        $part = $(if ($gpu -or [double]$r.gpuTemp -gt [double]$r.cpuTemp) { 'GPU' } else { 'CPU' })
        $s = $script:fans[$id]
        if (-not $s) { if ($script:fans.Count -ge 40) { continue }; $s = @{ n = 0; on = 0; still = 0 }; $script:fans[$id] = $s }
        $a = $(if ($tell) { Get-OpenAlert 'fan' $id })
        if ($f.v -gt 0) {
            $s.still = 0
            if ($temp -ge 70) { $s.n++; $s.on++ }
            if ($a) { Close-Alert $a "$(Get-FanName $f.name) is turning again" "It stood still for $(Format-Span ($t - $a.at))." }
            continue
        }
        if ([double]$temp -lt 70) { $s.still = 0; continue }
        $s.still++
        # Only a fan that always turned at this temperature is missed: half an hour of it at least.
        $normal = $s.n -ge 60 -and $s.on / $s.n -ge 0.98
        if (-not $normal) { $s.n++; continue }
        if (-not $tell -or $a -or $s.still -lt 4 -or (Get-Fewer 'fan' $id) -ge 2 -or (Test-Recent 'fan' $id 1800)) { continue }
        $name = Get-FanName $f.name
        Send-Alert (Add-Alert @{
            k = 'fan'; i = $id; name = $name; lv = 'warn'; short = $name
            title = "$name has stopped"; text = "The $part is $([math]::Round($temp)) $Degree and this fan normally turns."
            why = 'It reports 0 RPM for 2 minutes while the PC is hot.'; run = (Get-Running $part.ToLower())
            help = "Look if the fan turns and nothing blocks it`nClose heavy programs until it turns again"
        }) $true
    }
}

function Get-Usual([string]$name) {
    # Days of the last two weeks on which this program worked for an hour or more.
    $n = 0; $i = 0
    foreach ($d in @($script:days.Values | Select-Object -Last 15)) { if ([double]$d.p[$name] -ge 3600) { $n++ } }
    return $n
}

function Test-Programs {
    $now = Get-Seconds
    $last = $script:usage[$script:usage.Count - 1]
    $on = $Config.smart -and $Config.onProgram -and (Get-LearnedDays) -ge $LearnDays
    foreach ($a in @($script:alerts | Where-Object { -not $_.end -and ($_.k -eq 'mem' -or $_.k -eq 'busy') })) {
        $x = $last.p[$a.i]
        if ($a.k -eq 'mem') {
            $mem = $(if ($x) { $x[0] } else { 0 })
            if ($mem -gt $a.top) { $a.top = $mem; $a.topAt = $now }
            if ($mem -lt $a.top * 0.75) { Close-Alert $a "$($a.name) memory is back to normal" "It went up to $(Format-Memory $a.top)." }
            elseif ($now - [long]$a.topAt -gt 7200) { Close-Alert $a "$($a.name) memory has stopped growing" "It stays at $(Format-Memory $mem)." }
        }
        else {
            if ($x -and $x[1] -ge 10) { $a.lastAt = $now }
            elseif ($now - [long]$a.lastAt -gt 600) { Close-Alert $a "$($a.name) is back to normal" "It was busy for $(Format-Span ([long]$a.lastAt - $a.since))." }
        }
    }
    # How long each program has been busy without a break of more than three minutes.
    $busy = @{}
    foreach ($n in @($last.p.get_Keys())) {
        $was = $script:busyFor[$n]
        if ($last.p[$n][1] -ge 20) { $busy[$n] = @{ since = $(if ($was) { $was.since } else { $now }); at = $now; sum = $last.p[$n][1] + $(if ($was) { $was.sum } else { 0 }); n = 1 + $(if ($was) { $was.n } else { 0 }) } }
        elseif ($was -and $now - $was.at -lt 180) { $busy[$n] = $was }
    }
    $script:busyFor = $busy
    if (-not $on) { return }
    foreach ($n in @($busy.get_Keys())) {
        $few = Get-Fewer 'busy' $n
        $wait = 3600 * (Get-Amount 1 2 4) * $(if ($few) { 2 } else { 1 })
        if ($few -ge 2 -or $busy[$n].at - $busy[$n].since -lt $wait -or (Test-NotYours $n) -or (Test-IsGame $n) -or (Get-OpenAlert 'busy' $n) -or (Test-Recent 'busy' $n 43200)) { continue }
        if ((Get-Usual $n) -ge 3) { continue }
        $share = [math]::Round($busy[$n].sum / $busy[$n].n); $title = Get-ProgramName $n
        Send-Alert (Add-Alert @{
            k = 'busy'; i = $n; name = $title; lv = 'warn'; short = "$title processor use"; since = $busy[$n].since; lastAt = $now
            title = "$title has been busy for $(Format-Span $wait)"; text = "It uses $share% of the CPU."
            why = 'It does not usually work this long on this PC.'; run = (Get-Running 'cpu'); help = "If you did not start this work, close $title and open it again"
        })
    }
    if ($script:usage.Count -lt 150 -or $now - $script:usage[0].t -lt 10200) { return }
    $first = $script:usage[0]
    foreach ($n in @($last.p.get_Keys())) {
        if (-not $first.p[$n]) { continue }
        $from = $first.p[$n][0]; $to = $last.p[$n][0]; $few = Get-Fewer 'mem' $n
        $need = [math]::Max((Get-Amount 400 700 1500), $from * (Get-Amount 0.3 0.5 1)) * $(if ($few) { 2 } else { 1 })
        if ($few -ge 2 -or $to - $from -lt $need -or (Test-NotYours $n) -or (Test-IsGame $n) -or (Get-OpenAlert 'mem' $n) -or (Test-Recent 'mem' $n 43200)) { continue }
        # Growing means in each of six parts of the time, and never clearly back down.
        $top = [double]0; $steady = $true; $line = New-Object System.Collections.ArrayList; $count = $script:usage.Count
        for ($i = 0; $i -lt $count -and $steady; $i++) {
            $x = $script:usage[$i].p[$n]
            if (-not $x) { $steady = $false; break }
            if ($x[0] -lt $top * 0.85) { $steady = $false }
            $top = [math]::Max($top, $x[0])
            if ($i % 5 -eq 0 -or $i -eq $count - 1) { [void]$line.Add("$($script:usage[$i].t),$(Format-Num $x[0] 0)") }
        }
        $up = 0
        for ($i = 1; $i -le 6; $i++) { if ($script:usage[[math]::Min($count - 1, [int]($count * $i / 6))].p[$n][0] -gt $script:usage[[int]($count * ($i - 1) / 6)].p[$n][0]) { $up++ } }
        if (-not $steady -or $up -lt 5) { continue }
        $title = Get-ProgramName $n
        $ram = $(if ($null -ne $script:readings.ram) { "RAM is at $([math]::Round($script:readings.ram))%" + $(if ($script:readings.ram -lt 80) { ', so there is still room.' } else { '.' }) })
        $span = Format-Span (3600 * [math]::Max([double]1, [math]::Round(($now - $first.t) / 3600)))
        Send-Alert (Add-Alert @{
            k = 'mem'; i = $n; name = $title; lv = 'warn'; short = "$title memory"; top = $to; topAt = $now
            title = "$title keeps using more memory"; text = "$(Format-Memory $from) to $(Format-Memory $to) in $span."
            why = "$title has grown for $span without going down again. $ram".Trim(); run = ''
            help = "Save your work, then close $title and open it again"; d = ($line -join ';')
        })
    }
}

# Parts of Windows, installers and this helper: they take what they need, and closing them can do damage.
function Test-NotYours([string]$exe) { return ($exe -match $WindowsPrograms -or $exe -match $WindowsWork -or $exe -eq $OwnProcess) }
function Test-IsGame([string]$exe) { $g = $script:games[$exe]; return ($g -and -not $g.ignore) }

# When each drive could reach its limit: the middle of all slopes between two days, which one big download hardly moves.
function Update-Forecasts([long]$t) {
    $script:forecastAt = $t
    $all = @{}
    $list = @($script:days.Values | Select-Object -Last 30)
    $first = Get-DayKey (Get-LocalTime ($t - 30 * 86400))
    $epoch = [datetime]::new(2020, 1, 1)
    foreach ($letter in @($script:drives | ForEach-Object { ([string]$_.name).Substring(0, 1) })) {
        $x = New-Object System.Collections.ArrayList
        foreach ($d in $list) {
            if ($d.d -lt $first -or -not $d.u[$letter]) { continue }
            $date = [datetime]::new([int][math]::Floor($d.d / 10000), [int]([math]::Floor($d.d / 100) % 100), $d.d % 100)
            [void]$x.Add(@(($date - $epoch).TotalDays, [double]$d.u[$letter][0], [double]$d.u[$letter][1]))
        }
        if (-not $x.Count) { continue }
        # Days on which another disk had this letter say nothing about this one.
        $total = $x[$x.Count - 1][2]
        $x = @($x | Where-Object { [math]::Abs($_[2] - $total) -le $total * 0.02 })
        $used = $x[$x.Count - 1][1]; $limit = $total * $Config.diskPercent / 100
        $f = @{ l = $letter; used = $used; total = $total; pct = $Config.diskPercent; n = $x.Count; state = 'steady'; week = 0; days = $null; low = $null; high = $null }
        $all[$letter] = $f
        if ($used -ge $limit) { $f.state = 'above'; continue }
        if ($x.Count -lt 14) { $f.state = 'learning'; continue }
        $slopes = New-Object System.Collections.ArrayList; $up = 0
        for ($i = 0; $i -lt $x.Count; $i++) { for ($j = $i + 1; $j -lt $x.Count; $j++) {
            $s = ($x[$j][1] - $x[$i][1]) / [math]::Max([double]1, $x[$j][0] - $x[$i][0])
            [void]$slopes.Add($s); if ($s -gt 0) { $up++ }
        } }
        $slopes.Sort()
        $mid = $slopes[[int]($slopes.Count / 2)]
        $f.week = [math]::Round($mid * 7, 1)
        # Steady growth: later is fuller in at least three of four pairs of days, and it adds up to something.
        if ($mid -le 0 -or $up / $slopes.Count -lt 0.75 -or $used - $x[0][1] -lt [math]::Max([double]2, $total * 0.01)) { continue }
        $left = ($limit - $used) / $mid
        if ($left -gt 183) { continue }
        $f.state = 'filling'; $f.days = [math]::Round($left)
        $f.low = [math]::Round(($limit - $used) / [math]::Max($mid, $slopes[[int]($slopes.Count * 0.75)]))
        $slow = $slopes[[int]($slopes.Count * 0.25)]
        $f.high = [math]::Round($(if ($slow -gt 0) { [math]::Min([double]365, ($limit - $used) / $slow) } else { [math]::Min([double]365, 2 * $left) }))
        $f.from = $x[0][1]; $f.over = [math]::Round($x[$x.Count - 1][0] - $x[0][0])
    }
    $script:forecasts = $all
}

function Format-Weeks([double]$days) {
    $w = [math]::Round($days / 7)
    if ($days -lt 7) { return 'less than a week' }
    return $(if ($w -eq 1) { 'about 1 week' } else { "about $w weeks" })
}

function Get-DiskTitle($f) { return "$($f.l): could be $($f.pct)% full in $(Format-Weeks $f.days)" }
function Get-DiskText($f) { return "It fills by about $([math]::Round($f.week)) GB a week." }

# Blue, and orange when the date is within two weeks.
function Test-Disks {
    foreach ($l in @($script:forecasts.Keys)) {
        $f = $script:forecasts[$l]; $a = Get-OpenAlert 'disk' $l; $few = Get-Fewer 'disk' $l
        if ($a) {
            if ($f.state -eq 'steady' -or ($f.state -eq 'filling' -and $f.days -gt 90)) { if ($Config.smartAmount -eq 'few' -and $a.lv -ne 'warn') { Close-Alert $a; continue }; Close-Alert $a "${l}: is no longer filling up" "$([math]::Round($f.total - $f.used)) GB is free." }
            elseif ($f.state -eq 'above') { Close-Alert $a }
            elseif ($f.days -le 14 -and $a.lv -ne 'warn') {
                # Now it is close: orange, and told once more.
                $a.lv = 'warn'; $a.title = Get-DiskTitle $f; $a.text = Get-DiskText $f; Step-Alerts
                if (-not $a.near) { $a.near = $true; $a.told = $false; if ($few -lt 2) { Send-Alert $a } }
            }
            elseif ($f.days -gt 21 -and $a.lv -eq 'warn') { $a.lv = 'info'; $a.title = Get-DiskTitle $f; $a.text = Get-DiskText $f; Step-Alerts }
            continue
        }
        if ($f.state -ne 'filling' -or $few -ge 2 -or $f.days -gt (Get-Amount 84 56 14) / $(if ($few) { 2 } else { 1 }) -or (Test-Recent 'disk' $l (14 * 86400))) { continue }
        Send-Alert (Add-Alert @{
            k = 'disk'; i = $l; name = "${l}:"; lv = $(if ($f.days -le 14) { 'warn' } else { 'info' }); near = ($f.days -le 14); short = "drive ${l}:"
            title = (Get-DiskTitle $f); text = (Get-DiskText $f)
            why = "${l}: went from $([math]::Round($f.from)) GB to $([math]::Round($f.used)) GB in $($f.over) days. The date is an estimate and moves with what you install."; run = ''
            help = "Remove games and programs you no longer use`nEmpty the recycle bin and the downloads folder"
        })
    }
}

function Test-Life {
    $names = @{}
    foreach ($x in $script:readings.life) {
        $id = [string]$x.id; $v = [double]$x.v
        $letters = @($script:drives | Where-Object { $_.disk -and [string]$_.disk -eq ([string]$x.name).Trim() } | ForEach-Object { ([string]$_.name).Substring(0, 2) })
        $name = $(if ($letters.Count) { 'Drive ' + ($letters -join ' and ') } else { ([string]$x.name).Trim() })
        $told = $script:lifeTold[$id]
        if ($null -eq $told -or $v -gt $told.v) { $script:lifeTold[$id] = @{ v = $v; t = (Get-Seconds) }; continue }
        if ((Get-Fewer 'life' $id) -ge 2) { continue }
        $step = (Get-Amount 2 4 4) * $(if (Get-Fewer 'life' $id) { 2 } else { 1 })
        if ($told.v - $v -lt $step -and -not ($v -lt 10 -and $told.v -ge 10)) { continue }
        $took = [math]::Max([double]1, [math]::Round(((Get-Seconds) - $told.t) / 86400))
        $span = $(if ($took -ge 25 -and $took -le 35) { 'a month' } elseif ($took -eq 1) { '1 day' } else { "$took days" })
        $a = Get-OpenAlert 'life' $id
        if ($a) { Close-Alert $a }
        $script:lifeTold[$id] = @{ v = $v; t = (Get-Seconds) }
        Send-Alert (Add-Alert @{
            k = 'life'; i = $id; name = $name; lv = 'warn'; short = "$name health"; end = (Get-Seconds)
            title = "$name has less life left"; text = "It went from $([math]::Round($told.v))% to $([math]::Round($v))% in $span." + $(if ($v -lt 10) { ' Back up your files.' } else { '' })
            why = 'The drive reports how much of its expected life is left. This is wear from writing, not a fault.'; run = ''
            help = $(if ($v -lt 30) { "Back up your files`nPlan to replace this drive" } else { 'Keep a backup of your files' })
        })
    }
}

# Totals of some days, for the summary. The page and the app work their numbers out themselves.
function Get-Span([datetime]$from, [int]$count) {
    $n = 0; $temp = 0; $tn = 0
    for ($i = 0; $i -lt $count; $i++) {
        $key = Get-DayKey $from.AddDays($i)
        if (-not $script:days.ContainsKey($key)) { continue }
        $d = $script:days[$key]
        if ($d.on -lt 3600) { continue }
        $n++; $temp += $d.s[4]; $tn += $d.n[4]
    }
    $a = ([DateTimeOffset]$from).ToUnixTimeSeconds(); $b = ([DateTimeOffset]$from.AddDays($count)).ToUnixTimeSeconds(); $played = 0
    foreach ($p in $script:plays) { $played += [math]::Max([long]0, [math]::Min([long]$b, [long]$p.end) - [math]::Max([long]$a, [long]$p.start)) }
    return @{ days = $n; temp = $(if ($tn) { $temp / $tn }); played = $played }
}

function Test-Week {
    $now = Get-Now
    # Sunday from 19:00. A PC that was off then hears it on Monday.
    if (-not (($now.DayOfWeek -eq 'Sunday' -and $now.Hour -ge 19) -or $now.DayOfWeek -eq 'Monday') -or (Test-Quiet)) { return }
    $sunday = $now.Date.AddDays($(if ($now.DayOfWeek -eq 'Monday') { -1 } else { 0 }))
    $key = Get-DayKey $sunday
    if ($script:weekDone -eq $key) { return }
    $script:weekDone = $key; $script:saveDue = $true
    $this = Get-Span $sunday.AddDays(-6) 7; $before = Get-Span $sunday.AddDays(-13) 7
    if ($this.days -lt 3) { return }
    $from = ([DateTimeOffset]$sunday.AddDays(-6)).ToUnixTimeSeconds()
    $warned = @($script:alerts | Where-Object { $_.lv -eq 'warn' -and ($_.at -ge $from -or -not $_.end) }).Count
    $text = ''
    if ((Test-GamesOn) -and $this.played -ge 600) { $text = "$(Format-Span $this.played) played. " }
    if ($before.days -ge 3 -and $null -ne $this.temp -and $null -ne $before.temp -and [math]::Abs($this.temp - $before.temp) -ge 2) { $text += "GPU $(if ($this.temp -gt $before.temp) { 'warmer' } else { 'cooler' }) than the week before." }
    elseif ($warned) { $text += "$warned $(if ($warned -eq 1) { 'alert' } else { 'alerts' })." }
    elseif ($before.days -ge 3) { $text += 'Nothing unusual.' }
    else { $text += "$($this.days) of 7 days recorded." }
    Send-Alert (Add-Alert @{ k = 'week'; i = "$key"; name = 'Your week'; lv = 'info'; short = 'your week'; title = 'Your week is ready'; text = $text; why = ''; run = ''; end = (Get-Seconds) })
}

# The fixed limits work as they always did. The list of alerts only follows them.
function Set-LimitAlert([string]$name, [bool]$bad, [string]$text = '') {
    $a = Get-OpenAlert 'limit' $name
    if (-not $bad) { if ($a) { Close-Alert $a }; return }
    if ($a -or -not $text) { return }
    $level = $(switch ($name) { 'gpuTemp' { "$((Get-TempLevels).gpu) $Degree" } 'cpuTemp' { "$((Get-TempLevels).cpu) $Degree" } 'ram' { "$($Config.ramPercent)%" } 'disk' { "$($Config.diskPercent)%" } })
    $over = $(if ($level) { "It went over your $level limit." } else { '' })
    $a = Add-Alert @{ k = 'limit'; i = $name; name = $name; lv = 'warn'; short = $text; title = $text; text = $over; why = 'This is one of your fixed limits.'; run = (Get-Running $(if ($name -eq 'gpuTemp') { 'gpu' } else { 'cpu' })); told = $true }
    return $a.id
}

# "Fewer like this", and taking it back. Returns the HTTP status.
function Set-Fewer($q) {
    $a = $null
    $kind = [string]$q['k']; $item = [string]$q['i']
    if ([string]$q['id'] -match '^\d{1,11}$') {
        foreach ($x in $script:alerts) { if ($x.id -eq [long]$q['id']) { $a = $x } }
        if (-not $a) { return 404 }
        $kind = $a.k; $item = $a.i
    }
    $key = "$kind|$item"; $f = $script:fewer[$key]
    switch ([string]$q['a']) {
        'yes' { return 200 }
        'fewer' {
            if (-not $a -or $kind -eq 'limit' -or $kind -eq 'week') { return 409 }
            if (-not $f -and $script:fewer.Count -ge 100) { return 409 }
            $n = $(if ($f) { 2 } else { 1 })
            $script:fewer[$key] = @{ k = $kind; i = $item; name = $a.name; n = $n }
        }
        'undo' { if (-not $f) { return 404 }; if ($f.n -gt 1) { $f.n = 1 } else { $script:fewer.Remove($key) } }
        'reset' { if (-not $f) { return 404 }; $script:fewer.Remove($key) }
        default { return 404 }
    }
    Step-Alerts
    Save-Trends
    return 200
}

function Clear-Trends {
    $script:hours.Clear(); $script:days.Clear(); $script:plays.Clear(); $script:alerts.Clear(); $script:five.Clear(); $script:usage.Clear()
    $script:fans = @{}; $script:lifeTold = @{}; $script:lastEnd = @{}; $script:forecasts = @{}; $script:forecastAt = [long]0; $script:normal = $null
    $script:hotSince = @{}; $script:coolSince = @{}; $script:goneSince = @{}; $script:busyFor = @{}
    $script:lastTrend = [long]0
    Step-Trends; Step-Alerts
    foreach ($f in $TrendFile, $NowFile) { try { [IO.File]::Delete($f) } catch { } }
    $script:closeDue = $true
    Save-Trends
}

# --- The replies. A finished hour or day keeps its text, so a reply is mostly joined together. ---

function Get-TallyText($r) {
    return '"on":' + (Format-Num $r.on 0) + ',"wh":' + $(if ($r.pow) { Format-Num $r.wh 1 } else { 'null' }) + ',"m":[' + (@(for ($i = 0; $i -lt 6; $i++) {
        if ($r.n[$i]) { '[' + (Format-Num $r.n[$i] 0) + ',' + (Format-Num ($r.s[$i] / $r.n[$i]) 2) + ',' + (Format-Num $r.x[$i]) + ']' } else { 'null' }
    }) -join ',') + ']'
}
function Get-HourText($h) { if (-not $h.text) { $h.text = '{"t":' + $h.t + ',' + (Get-TallyText $h) + '}' }; return $h.text }
function Get-NumList($list, [int]$digits = 1) { return '[' + (@(foreach ($v in $list) { Format-Num $v $digits }) -join ',') + ']' }
function Get-DayText($d) {
    if ($d.text) { return $d.text }
    $top = @($d.p.get_Keys() | Where-Object { $d.p[$_] -ge 60 } | Sort-Object { -$d.p[$_] } | Select-Object -First 12)
    $d.text = '{"d":' + $d.d + ',' + (Get-TallyText $d) + ',"b":{"gpu":' + (Get-NumList $d.bins.gpu) + ',"cpu":' + (Get-NumList $d.bins.cpu) + '}' +
        ',"p":{' + (@(foreach ($n in $top) { (Get-JsonText $n) + ':' + (Format-Num $d.p[$n] 0) }) -join ',') + '}' +
        ',"u":{' + (@(foreach ($n in $d.u.Keys) { (Get-JsonText $n) + ':' + (Get-NumList $d.u[$n]) }) -join ',') + '}' +
        ',"f":{' + (@(foreach ($n in $d.f.Keys) { (Get-JsonText $n) + ':' + (Format-Num $d.f[$n]) }) -join ',') + '}}'
    return $d.text
}

# A day up to the time it is now, so that a period can be compared with one that ends at the same time of day.
function Get-CutText([datetime]$date, [long]$until) {
    $from = ([DateTimeOffset]$date).ToUnixTimeSeconds(); $sum = New-Tally
    foreach ($h in $script:hours.Values) {
        if ($h.t -lt $from -or $h.t -ge $until) { continue }
        # The hour in which it is cut counts for the part that is inside.
        $part = [math]::Min([double]1, ($until - $h.t) / 3600)
        $sum.on += $h.on * $part; $sum.wh += $h.wh * $part; if ($h.pow) { $sum.pow = $true }
        for ($i = 0; $i -lt 6; $i++) { if ($h.n[$i]) { $sum.n[$i] += [math]::Max([double]1, [math]::Round($h.n[$i] * $part)); $sum.s[$i] += $h.s[$i] / $h.n[$i] * [math]::Max([double]1, [math]::Round($h.n[$i] * $part)); $sum.x[$i] = [math]::Max($sum.x[$i], $h.x[$i]) } }
    }
    return '{"d":' + (Get-DayKey $date) + ',' + (Get-TallyText $sum) + '}'
}

function Get-LearnText {
    $have = Get-LearnedDays
    $today = 0; $key = Get-DayKey (Get-Now)
    if ($script:days.ContainsKey($key) -and $script:days[$key].on -ge 3600) { $today = 1 }
    return '{"have":' + $have + ',"need":' + $LearnDays + ',"today":' + $today + '}'
}

function Get-TrendText([long]$have = 0) {
    if ($have -and $have -eq $script:trendVersion) { return '{"same":true,"v":' + $have + '}' }
    $now = Get-Now; $t = ([DateTimeOffset]$now).ToUnixTimeSeconds()
    if ($script:trendReply -and $script:trendReply.v -eq $script:trendVersion -and [math]::Abs($t - $script:trendReply.t) -lt 60) { return $script:trendReply.text }
    $hours = New-Object System.Collections.ArrayList; $busy = New-Object System.Collections.ArrayList
    foreach ($h in $script:hours.Values) {
        if ($h.t -gt $t - 49 * 3600) { [void]$hours.Add((Get-HourText $h)) }
        if ($h.t -gt $t - 31 * 86400) {
            if (-not $h.busy) {
                $b = $null
                foreach ($i in 0, 1) { if ($h.n[$i]) { $v = $h.s[$i] / $h.n[$i]; if ($null -eq $b -or $v -gt $b) { $b = $v } } }
                $h.busy = '[' + $h.t + ',' + (Format-Num $b 0) + ',' + (Format-Num ($h.on / 60) 0) + ']'
            }
            [void]$busy.Add($h.busy)
        }
    }
    $from = Get-DayKey $now.Date.AddDays(-61)
    $days = @(foreach ($d in $script:days.Values) { if ($d.d -ge $from) { Get-DayText $d } })
    $cuts = @(foreach ($n in 7, 30) { Get-CutText $now.Date.AddDays(-$n) (([DateTimeOffset]$now.AddDays(-$n)).ToUnixTimeSeconds()) })
    $drives = @(foreach ($f in $script:forecasts.Values) { $f })
    foreach ($f in $drives) { foreach ($d in $script:drives) { if (([string]$d.name).Substring(0, 1) -eq $f.l -and $d.total -gt 0) { $f.used = [math]::Round(($d.total - $d.free) / 1GB, 1); $f.total = [math]::Round($d.total / 1GB, 1) } } }
    $on = Test-GamesOn; $since = $t - 61 * 86400
    $plays = @(if ($on) { foreach ($p in $script:plays) { if ($p.end -gt $since) { $p } } })
    $g = $script:game
    $playing = $(if ($on -and $g) { @{ exe = $g.exe; name = $g.name; start = $g.since; end = $g.seen; gpuMax = $g.gpuMax; cpuMax = $g.cpuMax } })
    $normal = @(foreach ($part in 'gpu', 'cpu') { '"' + $part + '":[' + (@(foreach ($x in (Get-Normal $part)) { if ($x) { Get-NumList $x } else { 'null' } }) -join ',') + ']' }) -join ','
    $text = '{"v":' + $script:trendVersion + ',"now":' + $t + ',"today":' + (Get-DayKey $now) + ',"zone":' + (Format-Num ([DateTimeOffset]$now).Offset.TotalMinutes 0) + ',"learn":' + (Get-LearnText) +
        ',"games":' + $(if ($on) { 'true' } else { 'false' }) + ',"hours":[' + ($hours -join ',') + '],"busy":[' + ($busy -join ',') + '],"days":[' + ($days -join ',') + '],"cut":[' + ($cuts -join ',') + ']' +
        ',"drives":' + (ConvertTo-Json -InputObject @($drives | Sort-Object { $_.l }) -Compress) + ',"plays":' + (ConvertTo-Json -InputObject $plays -Compress) + ',"playing":' + $(if ($playing) { ConvertTo-Json -InputObject $playing -Compress } else { 'null' }) +
        ',"normal":{' + $normal + '},"levels":' + (ConvertTo-Json -InputObject @{ gpuTemp = $Config.gpuTemp; cpuTemp = $Config.cpuTemp; ram = $Config.ramPercent; disk = $Config.diskPercent } -Compress) + '}'
    $script:trendReply = @{ v = $script:trendVersion; t = $t; text = $text }
    return $text
}

$AlertFields = 'id', 'k', 'i', 'name', 'lv', 'title', 'text', 'why', 'run', 'help', 'at', 'end', 'of', 'd'
function Get-AlertText([long]$have = -1) {
    Test-AlertState
    if ($have -eq $script:alertVersion) { return '{"same":true,"v":' + $have + '}' }
    $list = @(for ($i = $script:alerts.Count - 1; $i -ge 0; $i--) {
        $a = $script:alerts[$i]; $o = [ordered]@{}
        foreach ($n in $AlertFields) { if ($null -ne $a[$n] -and '' -ne "$($a[$n])") { $o[$n] = $a[$n] } }
        $o
    })
    return '{"v":' + $script:alertVersion + ',"now":' + (Get-Seconds) + ',"smart":' + $(if ($Config.smart) { 'true' } else { 'false' }) + ',"learn":' + (Get-LearnText) + ',"fans":' + $(if ($script:fans.Count) { 'true' } else { 'false' }) +
        ',"fewer":' + (ConvertTo-Json -InputObject @($script:fewer.Values) -Compress) + ',"alerts":' + (ConvertTo-Json -InputObject $list -Depth 5 -Compress) + '}'
}

# What the phone and the page need all the time: which alerts are going on, and the newest one.
function Get-AlertBrief {
    Test-AlertState
    $open = @(foreach ($a in $script:alerts) { if (-not $a.end -and $a.k -ne 'limit') { @{ id = $a.id; k = $a.k; i = $a.i; lv = $a.lv; title = $a.title; text = $a.text } } })
    $ids = @(foreach ($a in $script:alerts) { $a.id })
    return @{ v = $script:alertVersion; ids = $ids; open = $open }
}

# --- The files ---

$script:closeDue = $false; $script:saveDue = $false
function Save-Trends {
    if ($script:closeDue) {
        $script:closeDue = $false
        # Nothing from more than a day in the future stays: the clock was wrong then.
        $end = (Get-Seconds) + 86400; $endDay = Get-DayKey (Get-LocalTime $end)
        foreach ($k in @($script:hours.Keys)) { if ($k -gt $end) { [void]$script:hours.Remove($k) } }
        foreach ($k in @($script:days.Keys)) { if ($k -gt $endDay) { [void]$script:days.Remove($k) } }
        $text = New-Object Text.StringBuilder 262144
        [void]$text.Append("pcmonitor-trends 1`n")
        foreach ($h in $script:hours.Values) { [void]$text.Append((Get-HourLine $h)).Append("`n") }
        foreach ($d in $script:days.Values) { [void]$text.Append('d ').Append((Get-DayText $d)).Append("`n") }
        foreach ($p in $script:plays) { [void]$text.Append('p ').Append((ConvertTo-Json -InputObject $p -Compress)).Append("`n") }
        try { Write-Whole $TrendFile $text.ToString() } catch { $script:closeDue = $true }
    }
    Save-Now
}

function Get-HourLine($h) {
    if ($h.line) { return $h.line }
    $to = New-Object Text.StringBuilder 160
    [void]$to.Append('h ').Append($h.t).Append(' ').Append((Format-Num $h.on 0)).Append(' ').Append($(if ($h.pow) { Format-Num $h.wh 2 } else { '-' }))
    for ($i = 0; $i -lt 6; $i++) { [void]$to.Append(' ').Append((Format-Num $h.n[$i] 0)).Append(' ').Append((Format-Num $h.s[$i])).Append(' ').Append((Format-Num $h.x[$i])) }
    $h.line = $to.ToString()
    return $h.line
}

# The open hour and day are in here too, so at most a few minutes are lost when the power goes.
function Save-Now {
    $script:saveDue = $false
    $hour = ''; $day = $null
    foreach ($h in $script:hours.Values) { $last = $h }
    if ($script:hours.Count) { $hour = Get-HourLine $last }
    foreach ($d in $script:days.Values) { $day = $d }
    $text = '{"v":1,"hour":' + (Get-JsonText $hour) + ',"day":' + $(if ($day) { Get-DayText $day } else { 'null' }) + ',"last":' + $script:lastTrend + ',"week":' + $script:weekDone + ',"quiet":' + $(if ($script:quietHeld) { 'true' } else { 'false' }) +
        ',"fans":' + (ConvertTo-Json -InputObject $script:fans -Compress) + ',"life":' + (ConvertTo-Json -InputObject $script:lifeTold -Compress) +
        ',"ends":' + (ConvertTo-Json -InputObject $script:lastEnd -Compress) +
        ',"fewer":' + (ConvertTo-Json -InputObject @($script:fewer.Values) -Compress) + ',"alerts":' + (ConvertTo-Json -InputObject @($script:alerts) -Depth 5 -Compress) + '}'
    try { Write-Whole $NowFile $text } catch { }
}

function Read-HourLine([string]$line) {
    $p = $line.Split(' ')
    if ($p.Count -ne 22) { throw 'length' }
    $h = New-Hour ([long]$p[1])
    $h.on = [double]::Parse($p[2], $Culture)
    if ($p[3] -ne '-') { $h.wh = [double]::Parse($p[3], $Culture); $h.pow = $true }
    for ($i = 0; $i -lt 6; $i++) { $h.n[$i] = [double]::Parse($p[4 + 3 * $i], $Culture); $h.s[$i] = [double]::Parse($p[5 + 3 * $i], $Culture); $h.x[$i] = [double]::Parse($p[6 + 3 * $i], $Culture) }
    if ($h.t -lt 1e9 -or $h.t -gt 1e11) { throw 'time' }
    $h.line = $line
    $script:hours[$h.t] = $h
}

function Read-Day($x, $text = $null) {
    $d = New-Day ([int]$x.d)
    if ($d.d -lt 20200101 -or $d.d -gt 21001231) { throw 'date' }
    $d.on = [double]$x.on
    if ($null -ne $x.wh) { $d.wh = [double]$x.wh; $d.pow = $true }
    for ($i = 0; $i -lt 6; $i++) { $m = $x.m[$i]; if ($m) { $d.n[$i] = [double]$m[0]; $d.s[$i] = [double]$m[1] * [double]$m[0]; $d.x[$i] = [double]$m[2] } }
    foreach ($part in 'gpu', 'cpu') { $b = @($x.b.$part); if ($b.Count -eq 15) { $d.bins[$part] = [double[]]$b } }
    foreach ($n in 'p', 'u', 'f') { if ($x.$n) { foreach ($q in $x.$n.PSObject.Properties) { $d[$n][$q.Name] = $q.Value } } }
    $d.text = $text
    $script:days[$d.d] = $d
}

function ConvertTo-Table($x) { $t = @{}; if ($x) { foreach ($q in $x.PSObject.Properties) { $t[$q.Name] = $q.Value } }; return $t }

# Returns whether there was anything to read.
function Open-Trends {
    $found = $false; $bad = 0
    if ([IO.File]::Exists($TrendFile)) {
        $found = $true
        foreach ($line in [IO.File]::ReadAllLines($TrendFile)) {
            try {
                if ($line.StartsWith('h ')) { Read-HourLine $line }
                elseif ($line.StartsWith('d ')) { $text = $line.Substring(2); Read-Day ($text | ConvertFrom-Json) $text }
                elseif ($line.StartsWith('p ')) { $p = $line.Substring(2) | ConvertFrom-Json; [void]$script:plays.Add(@{ exe = [string]$p.exe; name = [string]$p.name; start = [long]$p.start; end = [long]$p.end; gpuMax = $p.gpuMax; cpuMax = $p.cpuMax }) }
                elseif ($line -and -not $line.StartsWith('pcmonitor-trends')) { $bad++ }
            } catch { $bad++ }
        }
        if ($bad) { try { [IO.File]::Copy($TrendFile, "$TrendFile.bad", $true) } catch { }; $script:closeDue = $true }
    }
    if ([IO.File]::Exists($NowFile)) {
        $found = $true
        # Each part on its own: a damaged hour must not cost the alerts or what was muted.
        $broken = $false; $x = $null
        try { $x = [IO.File]::ReadAllText($NowFile) | ConvertFrom-Json } catch { }
        if (-not $x -or -not $x.v) { $broken = $true }
        else {
            foreach ($part in @(
                { if ($x.hour) { Read-HourLine ([string]$x.hour) } }
                { if ($x.day) { Read-Day $x.day } }
                { $script:lastTrend = [long]$x.last; $script:weekDone = [int]$x.week; $script:quietHeld = [bool]$x.quiet }
                { if ($x.fans) { foreach ($q in $x.fans.PSObject.Properties) { $script:fans[$q.Name] = @{ n = [int]$q.Value.n; on = [int]$q.Value.on; still = 0 } } } }
                { if ($x.life) { foreach ($q in $x.life.PSObject.Properties) { $script:lifeTold[$q.Name] = @{ v = [double]$q.Value.v; t = [long]$q.Value.t } } } }
                { if ($x.ends) { foreach ($q in $x.ends.PSObject.Properties) { $script:lastEnd[$q.Name] = [long]$q.Value } } }
                { foreach ($f in @($x.fewer)) { if ($f) { $script:fewer["$($f.k)|$($f.i)"] = @{ k = [string]$f.k; i = [string]$f.i; name = [string]$f.name; n = [int]$f.n } } } }
                {
                    foreach ($a in @($x.alerts)) {
                        if (-not $a -or -not $a.id) { continue }
                        $a = ConvertTo-Table $a
                        $a.id = [long]$a.id; $a.at = [long]$a.at; $a.end = [long]$a.end
                        # What went on when the helper stopped may be over. If not, it is noticed again.
                        if (-not $a.end -and $a.k -ne 'disk') { $a.end = [math]::Max($a.at, $script:lastTrend) }
                        [void]$script:alerts.Add($a)
                    }
                }
            )) { try { . $part } catch { $broken = $true } }
        }
        if ($broken) { try { [IO.File]::Copy($NowFile, "$NowFile.bad", $true) } catch { } }
    }
    if ($script:alerts.Count) { $script:alertVersion = $script:alerts[$script:alerts.Count - 1].id }
    return $found
}
