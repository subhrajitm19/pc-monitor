# PC Monitor helper: sends the process list and sensor readings, and on request ends, pauses or
# resumes processes and puts the PC to sleep, restarts it or shuts it down.
# Runs under Windows PowerShell 5.1 as SYSTEM. Every control action is written to kill.log.
# Phones use an encrypted port. Each phone has its own key and signs every request with it. A phone is added
# only after the person at the PC clicks Yes, or once, by itself, when an older app is updated.
$ErrorActionPreference = 'Stop'
$Version = '19.0'
# Each version is installed in a folder of its own, app-..., so that an update can go back. What must be kept is beside it.
$Root = $PSScriptRoot
$Data = $(if ((Split-Path $Root -Leaf) -like 'app-*') { Split-Path $Root } else { $Root })
. (Join-Path $Root 'readers.ps1')
$Port = 8086              # the settings page, and for a limited time apps older than 16.5
$SecureDir = Join-Path $Data 'secure'
. (Join-Path $Root 'trends.ps1')
$PhoneFile = Join-Path $SecureDir 'phones.json'
$MaxPhones = 10
$KeyFile = Join-Path $Data 'key.txt'     # the key that older apps shared
$MoveFile = Join-Path $Data 'move.txt'   # "open <end time>", "closed" or "none"
# install.ps1 writes which port is encrypted and the fingerprint of its certificate.
$TlsPort = 0; $TlsPrint = ''; $script:tlsFault = 'Not set up'
try {
    $t = Get-Content -Path (Join-Path $Data 'https.json') -Raw | ConvertFrom-Json
    if ([string]$t.print -match '^[0-9a-f]{64}$' -and [int]$t.port -gt 0) { $TlsPort = [int]$t.port; $TlsPrint = [string]$t.print; $script:tlsFault = '' }
    elseif ($t.fault) { $script:tlsFault = [string]$t.fault }
} catch { }
# Older apps are accepted only until this time. 0 means never.
$OldKey = ''; $script:oldUntil = [long]0
try {
    if ((Get-Content -Path $MoveFile -Raw).Trim() -match '^open (\d{9,11})$') {
        $script:oldUntil = [long]$Matches[1]
        $OldKey = (Get-Content -Path $KeyFile -Raw).Trim()
    }
} catch { }
if ($OldKey.Length -lt 12) { $OldKey = ''; $script:oldUntil = [long]0 }
$script:cache = $null                       # the program list as Windows gave it
$script:listMs = 0                          # how long the last one took
$script:ownMemory = [long]0
$script:cacheAt = [datetime]::MinValue      # set back whenever something was changed, so that the next answer is new
$script:nonces = @{}
$SampleSeconds = 30
$MaxSamples = 2880   # 24 hours
$script:samples = New-Object System.Collections.ArrayList
$script:events = New-Object System.Collections.ArrayList
$script:streak = @{}
$script:lastFired = @{}
$HistoryFile = Join-Path $Data 'history.json'
$KillLog = Join-Path $Data 'kill.log'
$Started = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
$script:paused = @{}
$script:power = $null     # the power action that is counting down
$script:gpuProbe = New-Object System.Collections.ArrayList
$script:watch = @{}
$script:nudge = $null
$Config = @{ gpuTemp = 85; cpuTemp = 85; ramPercent = 92; diskPercent = 92; telegramToken = ''; telegramChatId = ''; digestHour = 21; notify = $true; allowEnd = $true; allowPower = $true; games = 'on'
    smart = $true; smartAmount = 'normal'; onHeat = $true; onDisk = $true; onProgram = $true; onFan = $true; onLife = $true; quiet = $true; quietFrom = 23; quietTo = 8; week = $true
    laterNetwork = $false; laterDriver = $false }
try {
    $user = Get-Content -Path (Join-Path $Data 'config.json') -Raw | ConvertFrom-Json
    foreach ($n in @($Config.Keys)) { if ($null -ne $user.$n) { $Config[$n] = $user.$n } }
} catch { }
# Version 17 asked first. Its other values mean that nobody chose, so noticing games starts on, once, with this version.
if (@('off', 'never') -cnotcontains $Config.games) { $Config.games = 'on' }

function Test-Allowed($ip) {
    if ($ip.IsIPv4MappedToIPv6) { $ip = $ip.MapToIPv4() }
    if ([System.Net.IPAddress]::IsLoopback($ip)) { return $true }
    $b = $ip.GetAddressBytes()
    if ($b.Length -ne 4) { return $false }
    return ($b[0] -eq 10) -or ($b[0] -eq 192 -and $b[1] -eq 168) -or
           ($b[0] -eq 172 -and $b[1] -ge 16 -and $b[1] -le 31) -or
           ($b[0] -eq 100 -and $b[1] -ge 64 -and $b[1] -le 127)
}

function Get-Mac([byte[]]$secret, [string]$text) {
    $h = New-Object System.Security.Cryptography.HMACSHA256
    $h.Key = $secret
    return -join ($h.ComputeHash([Text.Encoding]::UTF8.GetBytes($text)) | ForEach-Object { $_.ToString('x2') })
}

# Compares without stopping at the first difference.
function Test-Same([string]$a, [string]$b) {
    if ($a.Length -ne $b.Length) { return $false }
    $diff = 0
    for ($i = 0; $i -lt $a.Length; $i++) { $diff = $diff -bor ([int]$a[$i] -bxor [int]$b[$i]) }
    return ($diff -eq 0)
}

function Test-OldOpen { return ($OldKey -and [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() -lt $script:oldUntil) }

# Returns '' when the signature is right, fresh and new, and otherwise the reason.
function Test-Signed([byte[]]$secret, [string]$text, $time, $nonce, $sig) {
    if ([string]$time -notmatch '^\d{9,11}$' -or [string]$nonce -cnotmatch '^[0-9a-f]{32}$' -or -not $sig) { return 'signature' }
    if (-not (Test-Same (Get-Mac $secret "$text`n$time`n$nonce") ([string]$sig))) { return 'signature' }
    $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    if ([math]::Abs($now - [long]$time) -gt 120) { return 'clock' }
    foreach ($old in @($script:nonces.Keys)) { if ($now - $script:nonces[$old] -gt 240) { $script:nonces.Remove($old) } }
    if ($script:nonces.ContainsKey($nonce)) { return 'repeat' }
    $script:nonces[$nonce] = $now
    return ''
}

function Write-KillLog([string]$text) {
    try {
        if ((Test-Path $KillLog) -and (Get-Item $KillLog).Length -gt 1MB) { Move-Item $KillLog "$KillLog.old" -Force }
        Add-Content -Path $KillLog -Encoding UTF8 -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' ' + $text)
    } catch { }
}

# targets is "pid-startms,pid-startms". The start time stops a reused PID from ending the wrong process.
# It is checked on the same process object that is then killed, one target at a time.
function Stop-Targets([string]$targets, [string]$from, [string]$action = 'end') {
    $count = 0
    foreach ($t in $targets.Split(',')) {
        if ($t -notmatch '^(\d{1,9})-(\d{1,15})$') { continue }
        $id = [int]$Matches[1]; $start = [long]$Matches[2]
        $count++
        if ($count -gt 300) { @{ pid = $id; name = ''; ok = $false; error = 'Over the limit of 300 at once' }; continue }
        $name = ''; $err = ''; $proc = $null
        if ($id -eq $PID) { $err = 'This is the monitor helper' }
        else {
            $w = Get-CimInstance Win32_Process -Filter "ProcessId=$id" -Property ProcessId, Name, CreationDate
            $proc = Get-Process -Id $id -ErrorAction SilentlyContinue
            if (-not $w -or -not $proc) { $err = 'Already closed' }
            else {
                $name = $w.Name -replace '\.exe$', ''
                try {
                    # Holding a handle keeps the PID from being given to another process.
                    $null = $proc.Handle
                    $live = ([DateTimeOffset]$proc.StartTime).ToUnixTimeMilliseconds()
                } catch { $live = Get-StartMs $w }
                if ([math]::Abs($live - $start) -gt 1000) { $err = 'PID now belongs to another process' }
            }
        }
        if (-not $err) {
            # Written first, so there is a record even if ending it takes Windows down.
            Write-KillLog "from=$from pid=$id name=$name $action requested"
            try {
                $key = "$id-$start"
                if ($action -eq 'end') {
                    $proc.Kill()
                    if (-not $proc.WaitForExit(2000)) { $err = 'Still running' } else { $script:paused.Remove($key) }
                }
                elseif ($action -eq 'low') { if ($proc.PriorityClass -ne 'Idle') { $proc.PriorityClass = 'BelowNormal' } }
                elseif ($action -eq 'normal') { $proc.PriorityClass = 'Normal' }
                elseif ($action -eq 'watch') { $script:watch[$key] = $name }
                elseif ($action -eq 'unwatch') { $script:watch.Remove($key) }
                elseif ($action -eq 'suspend') {
                    # Windows counts suspends, so pausing twice would need resuming twice.
                    if (-not $script:paused[$key]) {
                        Initialize-Nt
                        if ([Pcm.Nt]::NtSuspendProcess($proc.Handle) -ne 0) { $err = 'Windows refused' } else { $script:paused[$key] = $true }
                    }
                }
                else {
                    Initialize-Nt
                    if ([Pcm.Nt]::NtResumeProcess($proc.Handle) -ne 0) { $err = 'Windows refused' } else { $script:paused.Remove($key) }
                }
            }
            catch { $err = $(if (Get-Process -Id $id -ErrorAction SilentlyContinue) { 'Windows refused' } else { '' }) }
        }
        Write-KillLog ("from=$from pid=$id name=$name " + $(if ($err) { "$action failed: $err" } else { "$action done" }))
        @{ pid = $id; name = $name; ok = (-not $err); error = $err }
    }
}

function Initialize-Nt {
    if ('Pcm.Nt' -as [type]) { return }
    Add-Type -Namespace Pcm -Name Nt -MemberDefinition '[DllImport("ntdll.dll")] public static extern int NtSuspendProcess(IntPtr h); [DllImport("ntdll.dll")] public static extern int NtResumeProcess(IntPtr h);'
}

function Get-State {
    $p = $null
    if ($script:power) { $p = @{ a = $script:power.a; in = [int][math]::Max(0, ($script:power.at - (Get-Date)).TotalSeconds) } }
    return @{ power = $p }
}

function Set-Power([string]$a, [string]$from, [string]$by = '') {
    if ($a -eq 'cancel') { $script:power = $null }
    elseif (@('sleep', 'restart', 'shutdown') -notcontains $a) { return $false }
    else { $script:power = @{ a = $a; at = (Get-Date).AddSeconds(30); by = $by } }
    Write-KillLog "from=$from power=$a"
    return $true
}

function Invoke-Power([string]$a) {
    Write-KillLog "power=$a running"
    if ($a -ne 'sleep') { try { Stop-Game } catch { } }
    Save-History
    if ($a -eq 'sleep') {
        Add-Type -AssemblyName System.Windows.Forms
        [void][System.Windows.Forms.Application]::SetSuspendState([System.Windows.Forms.PowerState]::Suspend, $false, $false)
    }
    elseif ($a -eq 'restart') { & shutdown.exe /r /f /t 0 }
    elseif ($a -eq 'shutdown') { & shutdown.exe /s /f /t 0 }
}

# Some routers and phones forget a quiet PC, and then the first request after a break is lost. For a while after a phone
# was here, one empty message goes to it now and then. Nothing listens for it and nothing is answered.
function Send-Nudge {
    $now = Get-Seconds
    foreach ($x in $script:phones.Values) {
        if (-not $x.ip -or -not $x.live -or $now - $x.seen -lt 15 -or $now - $x.seen -gt 600) { continue }
        try {
            if (-not $script:nudge) { $script:nudge = New-Object Net.Sockets.UdpClient }
            [void]$script:nudge.Send([byte[]]@(0), 1, $x.ip, 9)
        } catch { }
    }
}

# Raises an event, and so a notification, when a watched process closes.
function Test-Watched {
    foreach ($key in @($script:watch.Keys)) {
        $id, $start = $key.Split('-')
        $proc = Get-Process -Id $id -ErrorAction SilentlyContinue
        $same = $false
        if ($proc) {
            try { $same = [math]::Abs(([DateTimeOffset]$proc.StartTime).ToUnixTimeMilliseconds() - [long]$start) -le 1000 }
            catch { $same = $true }
        }
        if (-not $same) {
            $name = $script:watch[$key]
            $script:watch.Remove($key)
            # One alert per app, when the last watched process of that name has gone.
            if (@($script:watch.Values) -notcontains $name) { Add-Event 'ok' "$name has finished" }
        }
    }
}

# --- Work beside the main loop. Each lane does one thing at a time in a thread of its own, with the functions of
# readers.ps1, and its answer is picked up by the main loop. ---
$ReadersText = [IO.File]::ReadAllText((Join-Path $Root 'readers.ps1'))
$script:lanes = @{}
function Open-Lane([string]$name) {
    $space = [RunspaceFactory]::CreateRunspace()
    $space.ThreadOptions = 'ReuseThread'
    $space.Open()
    $space.SessionStateProxy.SetVariable('Root', $Root)
    $ps = [PowerShell]::Create()
    $ps.Runspace = $space
    [void]$ps.AddScript("`$ErrorActionPreference = 'Stop'`n$ReadersText", $false)
    $script:lanes[$name] = @{ ps = $ps; run = $ps.BeginInvoke(); job = $null; since = (Get-Date); opened = (Get-Date); queue = (New-Object System.Collections.ArrayList) }
}

# $done is run in the main loop with the answer, or with nothing when it failed. Work that is already waiting is not
# added twice, unless $each says that every one counts.
function Start-Work([string]$lane, [string]$command, [hashtable]$with, [scriptblock]$done, [switch]$each) {
    $l = $script:lanes[$lane]
    if (-not $each -and (($l.job -and $l.job.command -eq $command) -or @($l.queue | Where-Object { $_.command -eq $command }).Count)) { return }
    if ($l.queue.Count -ge 40) { $l.queue.RemoveAt(0) }
    [void]$l.queue.Add(@{ command = $command; with = $with; done = $done })
    if (-not $l.run) { Step-Lane $l }
}

function Step-Lane($l) {
    if ($l.run -or -not $l.queue.Count) { return }
    $l.job = $l.queue[0]
    $l.queue.RemoveAt(0)
    $l.ps.Commands.Clear(); $l.ps.Streams.ClearStreams()
    [void]$l.ps.AddCommand($l.job.command)
    if ($l.job.with.Count) { [void]$l.ps.AddParameters($l.job.with) }
    $l.since = Get-Date
    $l.run = $l.ps.BeginInvoke()
}

function Step-Lanes {
    foreach ($name in @($script:lanes.Keys)) {
        $l = $script:lanes[$name]
        if ($l.run -and $l.run.IsCompleted) {
            $answer = $null; $job = $l.job; $run = $l.run
            $l.run = $null; $l.job = $null
            try { $all = $l.ps.EndInvoke($run); if ($all.Count) { $answer = $all[$all.Count - 1] } } catch { $l.fault = $_.Exception.GetBaseException().Message }
            Step-Lane $l
            if ($job) { & $job.done $answer }
        }
        elseif ($l.run -and $name -ne 'sensors' -and ((Get-Date) - $l.since).TotalSeconds -gt 90 -and ((Get-Date) - $l.opened).TotalMinutes -gt 10) {
            # Windows never answered. That thread is left behind, and at most one every ten minutes. The sensor library must
            # not be opened twice, so its lane only waits.
            $job = $l.job; $queue = $l.queue
            try { [void]$l.ps.BeginStop($null, $null) } catch { }
            Open-Lane $name
            $script:lanes[$name].queue = $queue
            if ($job) { & $job.done $null }
        }
    }
}

# --- Sensors and programs: answered from memory when that is new enough, and otherwise as soon as the lane is done. ---
$EmptyReadings = @{ cpu = $null; cpuTemp = $null; gpu = $null; gpuTemp = $null; ram = $null; disk = $null; hot = $null; cpuPow = $null; gpuPow = $null; vram = $null; down = $null; up = $null; rd = $null; wr = $null; fans = @(); life = @() }
$script:readings = $EmptyReadings
$script:sensorBytes = $null
$script:sensorAt = Get-Date
$script:probeDue = $false
$script:parked = New-Object System.Collections.ArrayList   # requests that wait: @{ ctx; what; at }

function Start-Sensors {
    Start-Work 'sensors' 'Read-All' @{} {
        param($answer)
        if ($answer) { $script:sensorBytes = $answer.bytes; $script:readings = $answer.readings }
        else { $script:readings = $EmptyReadings }
        $script:sensorAt = Get-Date
        Send-Parked 'sensors'
        if ($script:probeDue) { $script:probeDue = $false; Step-Probe }
    }
}

function Get-Latest {
    # A reading that hangs must not go on as if nothing changed.
    if (((Get-Date) - $script:sensorAt).TotalSeconds -gt 20) { return $EmptyReadings }
    return $script:readings
}

function Test-Working([string]$lane, [string]$command) {
    $l = $script:lanes[$lane]
    return ($l.job -and $l.job.command -eq $command) -or @($l.queue | Where-Object { $_.command -eq $command }).Count -gt 0
}

$Asked = ([datetime]::MinValue).AddTicks(1)
function Start-Programs {
    if (Test-Working 'queries' 'Read-Programs') { return }
    $script:cacheAt = $Asked
    Start-Work 'queries' 'Read-Programs' @{ watch = $script:watch.Clone(); paused = $script:paused.Clone() } {
        param($answer)
        # Something was ended or paused while Windows was counting: that answer is already old.
        if ($script:cacheAt -eq [datetime]::MinValue -and $script:parked.Count) { Start-Programs; return }
        if ($answer) { $script:cache = $answer.text; $script:listMs = $answer.ms; $script:ownMemory = $answer.memory; $script:cacheAt = Get-Date }
        Send-Parked 'programs'
    }
}

function Get-ProgramText([bool]$brief) {
    $state = Get-State
    return '{"gaming":' + (ConvertTo-Json -InputObject (Get-Gaming) -Depth 4 -Compress) + ',"power":' + $(if ($state.power) { ConvertTo-Json -InputObject $state.power -Compress } else { 'null' }) + ',"alerts":' + $(if ($brief) { ConvertTo-Json -InputObject (Get-AlertBrief) -Depth 4 -Compress } else { 'null' }) + ',' + $script:cache.Substring(1)
}

function Send-Sensors($ctx) {
    $age = ((Get-Date) - $script:sensorAt).TotalMilliseconds
    if ($age -gt 1200 -or -not $script:sensorBytes) { Start-Sensors }
    if ($script:sensorBytes -and $age -lt 3000) { Send-Reply $ctx 200 $script:sensorBytes; return }
    [void]$script:parked.Add(@{ ctx = $ctx; what = 'sensors'; at = (Get-Date) })
}

# $brief: with the alerts that are going on. Only for a paired phone and the page on this PC.
function Send-Programs($ctx, [bool]$brief) {
    if ($script:cache -and ((Get-Date) - $script:cacheAt).TotalMilliseconds -lt 1500) { Send-Text $ctx 200 (Get-ProgramText $brief); return }
    [void]$script:parked.Add(@{ ctx = $ctx; what = 'programs'; at = (Get-Date); brief = $brief })
    Start-Programs
}

# Right after a start Windows can need longer for its first answer than a phone waits. That is not an error yet.
$Begun = [Diagnostics.Stopwatch]::StartNew()
function Send-Nothing($ctx) { if ($Begun.Elapsed.TotalSeconds -lt 20) { Send-Text $ctx 503 '{"why":"starting"}' } else { Send-Text $ctx 502 '{}' } }

function Send-Parked([string]$what) {
    $mine = @($script:parked | Where-Object { $_.what -eq $what })
    foreach ($x in $mine) {
        $script:parked.Remove($x)
        try {
            if ($what -eq 'sensors') { if ($script:sensorBytes) { Send-Reply $x.ctx 200 $script:sensorBytes } else { Send-Nothing $x.ctx } }
            elseif ($script:cache) { Send-Text $x.ctx 200 (Get-ProgramText $x.brief) } else { Send-Nothing $x.ctx }
        } catch { }
    }
}

# Nobody waits longer than the phone does: the last answer is better than none.
function Test-Parked {
    if ($script:parked.Count -and ((Get-Date) - $script:parked[0].at).TotalSeconds -gt 5) { Send-Parked $script:parked[0].what }
}

# $alert is the number of the smart alert that this event is about.
function Add-Event([string]$level, [string]$text, [long]$alert = 0) {
    $e = @{ t = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds(); level = $level; text = $text }
    if ($alert) { $e.a = $alert }
    [void]$script:events.Add($e)
    while ($script:events.Count -gt 100) { $script:events.RemoveAt(0) }
    if ($Config.telegramToken -and $Config.telegramChatId) { Start-Work 'slow' 'Send-Telegram' @{ token = [string]$Config.telegramToken; chat = [string]$Config.telegramChatId; text = $text } { } -each }
}

# Once a day, one message saying what happened.
function Test-Digest {
    $now = Get-Date
    $today = $now.ToString('yyyy-MM-dd')
    $file = Join-Path $Data 'digest.txt'
    if ($now.Hour -lt [int]$Config.digestHour -or (Get-Content $file -ErrorAction SilentlyContinue) -eq $today) { return }
    Set-Content -Path $file -Value $today -Encoding ASCII
    $since = ([DateTimeOffset]$now.Date).ToUnixTimeSeconds()
    $events = @($script:events | Where-Object { $_.t -ge $since })
    $problems = @($events | Where-Object { $_.level -eq 'warn' -or $_.level -eq 'hot' }).Count
    if (-not $events.Count) { return }
    Add-Event 'ok' ("Today: {0} alert(s)" -f $problems)
    Save-History
}

# An alert needs two samples in a row and then stays quiet for 30 minutes.
function Test-Rule([string]$name, [bool]$bad, [string]$level, [string]$text) {
    if (-not $bad) { $script:streak[$name] = 0; [void](Set-LimitAlert $name $false); return }
    $script:streak[$name] = 1 + [int]$script:streak[$name]
    if ($script:streak[$name] -lt 2) { return }
    if ($script:lastFired[$name] -and ((Get-Date) - $script:lastFired[$name]).TotalMinutes -lt 30) { return }
    $script:lastFired[$name] = Get-Date
    $id = Set-LimitAlert $name $true $text
    Add-Event $level $text $(if ($id) { $id } else { 0 })
}

# Each sample is kept as the text that is sent, because writing a whole day again for every request is slow.
$SampleKeys = 'cpu', 'cpuTemp', 'gpu', 'gpuTemp', 'ram', 'hot', 'cpuPow', 'gpuPow', 'vram', 'down', 'up', 'rd', 'wr'
function New-Sample([long]$t, $r) {
    $ci = [Globalization.CultureInfo]::InvariantCulture
    $parts = foreach ($k in $SampleKeys) { if ($null -ne $r.$k) { '"' + $k + '":' + ([math]::Round([double]$r.$k, 1)).ToString($ci) } }
    return @{ t = $t; text = '{' + ((@('"t":' + $t) + @($parts)) -join ',') + '}' }
}

function Get-HistoryText([long]$since = 0) { return '[' + (@(foreach ($x in $script:samples) { if ($x.t -gt $since) { $x.text } }) -join ',') + ']' }
function Get-EventText { return (ConvertTo-Json -InputObject @($script:events) -Depth 4 -Compress) }
function Get-SessionText { return (ConvertTo-Json -InputObject @($script:sessions) -Depth 4 -Compress) }
function Get-Have($req) { if ([string]$req.QueryString['v'] -match '^\d{1,11}$') { return [long]$Matches[0] }; return [long]-1 }
function Get-Since($req) { if ([string]$req.QueryString['since'] -match '^\d{1,11}$') { return [long]$Matches[0] }; return [long]0 }

function Add-Sample($r) {
    [void]$script:samples.Add((New-Sample ([DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) $r))
    while ($script:samples.Count -gt $MaxSamples -or ($script:samples.Count -gt 0 -and [long]$script:samples[0].t -lt ([DateTimeOffset]::UtcNow.ToUnixTimeSeconds() - 86400))) { $script:samples.RemoveAt(0) }
    # A game can have its own temperature levels. They count only while it runs.
    $at = Get-TempLevels
    Test-Rule 'gpuTemp' ($r.gpuTemp -ge $at.gpu) 'hot' "Graphics card is at $($r.gpuTemp) C"
    Test-Rule 'cpuTemp' ($r.cpuTemp -ge $at.cpu) 'hot' "Processor is at $($r.cpuTemp) C"
    Test-Rule 'ram' ($r.ram -ge $Config.ramPercent) 'hot' "Memory is $($r.ram)% full"
    Test-Rule 'disk' ($r.disk -ge $Config.diskPercent) 'warn' "A drive is $($r.disk)% full"
    Add-Trend ([DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) $r
}

# The new text is on the disk before it replaces the good copy, so a power cut leaves the one or the other.
function Write-Whole([string]$path, [string]$text, [string]$temp = "$path.tmp") {
    $bytes = (New-Object Text.UTF8Encoding($false)).GetBytes($text)
    $file = [IO.File]::Create($temp)
    try { $file.Write($bytes, 0, $bytes.Length); $file.Flush($true) } finally { $file.Dispose() }
    if ([IO.File]::Exists($path)) { [IO.File]::Replace($temp, $path, [NullString]::Value) } else { [IO.File]::Move($temp, $path) }
}

function Save-History {
    try { Write-Whole $HistoryFile ('{"samples":' + (Get-HistoryText) + ',"events":' + (Get-EventText) + '}') } catch { }
    Save-Trends
}

# --- Phones: each has its own key. The whole folder is locked, so a file being saved is never readable either. ---
$script:phones = @{}      # by id
$script:oldPhones = @{}   # apps older than 16.5, by name, since this run
$script:phonesSaved = [long]0

function Open-PhoneStore {
    if (-not (Test-Path $SecureDir)) {
        New-Item -ItemType Directory -Path $SecureDir | Out-Null
        & icacls.exe $SecureDir /inheritance:r /grant '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' | Out-Null
    }
    if (-not (Test-Path $PhoneFile)) { return }
    $saved = Get-Content -Path $PhoneFile -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($x in @($saved.phones)) {
        if (-not $x -or [string]$x.id -cnotmatch '^[0-9a-f]{16}$') { continue }
        $script:phones[[string]$x.id] = @{ id = [string]$x.id; name = [string]$x.name; key = [string]$x.key; paired = [long]$x.paired; seen = [long]$x.seen; via = [string]$x.via; ip = ''; live = $false; confirmed = [bool]$x.confirmed }
    }
}

function Save-Phones {
    $list = @($script:phones.Values | ForEach-Object { @{ id = $_.id; name = $_.name; key = $_.key; paired = $_.paired; seen = $_.seen; via = $_.via; confirmed = $_.confirmed } })
    $temp = "$PhoneFile.tmp"
    $bytes = [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject @{ version = 1; phones = $list } -Depth 4))
    # On the disk before it replaces the good copy, so that a power cut cannot leave an empty list.
    $file = [IO.File]::Create($temp)
    try { $file.Write($bytes, 0, $bytes.Length); $file.Flush($true) } finally { $file.Dispose() }
    if (Test-Path $PhoneFile) { [IO.File]::Replace($temp, $PhoneFile, [NullString]::Value) } else { [IO.File]::Move($temp, $PhoneFile) }
    $script:phonesSaved = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
}

function Add-Phone([string]$id, [string]$name, [string]$key, $ip) {
    $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $script:phones[$id] = @{ id = $id; name = $name; key = $key; paired = $now; seen = $now; via = (Get-Via $ip); ip = $ip.ToString(); live = $false; confirmed = $false }
    # Not in the list unless it is also on disk.
    try { Save-Phones } catch { $script:phones.Remove($id); throw }
}

# Ends the time in which older apps, which share one key, are still accepted. This cannot be undone.
function Close-Old {
    $script:OldKey = ''
    $script:oldUntil = [long]0
    $script:oldPhones = @{}
    Set-Content -Path $MoveFile -Value 'closed' -Encoding ASCII
    Remove-Item -Path $KeyFile -Force -ErrorAction SilentlyContinue
    try { Get-NetFirewallRule -DisplayName 'PC Monitor helper' -ErrorAction Stop | Where-Object { ($_ | Get-NetFirewallPortFilter).LocalPort -eq "$Port" } | Remove-NetFirewallRule } catch { }
}

# A removed phone must not come back with the old shared key, so that key goes too.
function Remove-Phone([string]$id) {
    $gone = $script:phones[$id]
    if (-not $gone) { return $false }
    if ($OldKey) { Close-Old }
    if ($script:power -and $script:power.by -eq $id) { $script:power = $null }
    $script:phones.Remove($id)
    # Still in the list if it could not be saved, so that Remove can be tried again.
    try { Save-Phones } catch { $script:phones[$id] = $gone; throw }
    Add-Event 'warn' "$($gone.name) was removed on this PC"
    return $true
}

function Test-Phones {
    $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    # A phone that was approved but never connected.
    $never = @($script:phones.Values | Where-Object { -not $_.confirmed -and $now - $_.paired -gt 600 })
    if ($never.Count) { foreach ($x in $never) { $script:phones.Remove($x.id) }; Save-Phones }
    if ($OldKey -and $now -ge $script:oldUntil) { Close-Old; Add-Event 'warn' 'Apps older than 16.5 can no longer connect. Update them and pair once. Check Phones for any you do not recognise.' }
}

# --- Pairing: the phone makes its own key and sends it only after both sides confirm the same code ---
$script:pair = $null
$script:pairAfter = [datetime]::MinValue

function Get-TextHash([string]$text) { return Get-Sha256Hex ([Text.Encoding]::UTF8.GetBytes($text)) }

function Get-TailscaleAddress {
    foreach ($nic in [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
        if ($nic.Name -notlike 'Tailscale*') { continue }
        foreach ($a in $nic.GetIPProperties().UnicastAddresses) {
            $b = $a.Address.GetAddressBytes()
            if ($b.Length -eq 4 -and $b[0] -eq 100 -and $b[1] -ge 64 -and $b[1] -le 127) { return $a.Address.ToString() }
        }
    }
    return ''
}

# Open while a phone may find this PC over Tailscale. Only administrators can write to this folder.
$PairWindow = Join-Path $Data 'pair-until.txt'

# Shows a Yes/No box on the signed-in person's screen (No is the default) without holding up the helper.
function Test-OwnAddress($ip) {
    if ($ip.IsIPv4MappedToIPv6) { $ip = $ip.MapToIPv4() }
    if ([System.Net.IPAddress]::IsLoopback($ip)) { return $true }
    foreach ($nic in [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
        foreach ($a in $nic.GetIPProperties().UnicastAddresses) { if ($a.Address.Equals($ip)) { return $true } }
    }
    return $false
}

$script:prompts = New-Object System.Collections.ArrayList
$script:starts = New-Object System.Collections.ArrayList
function Start-PairPrompt([string]$text) {
    $ps = [PowerShell]::Create()
    [void]$ps.AddScript({
        param($text)
        Add-Type -Namespace Pcm -Name Wts -MemberDefinition @"
[DllImport("kernel32.dll")] public static extern int WTSGetActiveConsoleSessionId();
[DllImport("wtsapi32.dll", CharSet = CharSet.Unicode, SetLastError = true)] public static extern bool WTSSendMessage(IntPtr server, int session, string title, int titleBytes, string message, int messageBytes, int style, int timeoutSeconds, out int response, bool wait);
"@
        $title = 'PC Monitor'
        $answer = 0
        $style = 0x4 -bor 0x30 -bor 0x100 -bor 0x1000
        $shown = [Pcm.Wts]::WTSSendMessage([IntPtr]::Zero, [Pcm.Wts]::WTSGetActiveConsoleSessionId(), $title, $title.Length * 2, $text, $text.Length * 2, $style, 60, [ref]$answer, $true)
        if (-not $shown) { return 'noprompt' }
        if ($answer -eq 6) { return 'yes' }
        if ($answer -eq 32000) { return 'timeout' }
        return 'no'
    }).AddArgument($text)
    return @{ ps = $ps; run = $ps.BeginInvoke() }
}

# For apps older than 16.5. The proof is tied to the address the phone dialled, so it cannot be passed off as
# coming from elsewhere. The second proof tells an updated app where the encrypted port is and what to expect there.
function Get-Hello([string]$n, $local) {
    if ($local.IsIPv4MappedToIPv6) { $local = $local.MapToIPv4() }
    $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $secret = [Text.Encoding]::UTF8.GetBytes($OldKey)
    $p = $(if ($script:tlsFault) { 0 } else { $TlsPort })
    return ConvertTo-Json -InputObject @{ proof = (Get-Mac $secret "hello`n$n`n$local"); time = $now; name = [Environment]::MachineName; tlsPort = "$p"; tlsPrint = $TlsPrint; tlsProof = (Get-Mac $secret "tls`n$n`n$local`n$p`n$TlsPrint") } -Compress
}

# An updated app swaps the old shared key for one of its own. It proves the old key inside the encrypted
# connection, tied to the certificate it sees. Sending the same swap again is harmless.
function Invoke-Move($ctx) {
    $req = $ctx.Request
    $id = [string]$req.Headers['X-Phone']; $name = [string]$req.Headers['X-Device']; $new = [string]$req.Headers['X-Key']
    if (-not (Test-OldOpen)) { Send-Text $ctx 401 '{"why":"unknown-phone"}'; return }
    if ($id -cnotmatch '^[0-9a-f]{16}$' -or $name -cnotmatch '^[A-Za-z0-9 ._+-]{1,40}$' -or $new -cnotmatch '^[A-Za-z0-9+/]{43}=$') { Send-Text $ctx 400 '{}'; return }
    $why = Test-Signed ([Text.Encoding]::UTF8.GetBytes($OldKey)) "MOVE`n$id`n$name`n$new`n$TlsPrint" $req.Headers['X-Time'] $req.Headers['X-Nonce'] $req.Headers['X-Sig']
    if ($why) { Send-Text $ctx 401 ('{"why":"' + $why + '"}'); return }
    $have = $script:phones[$id]
    if ($have) {
        if (Test-Same $have.key $new) { Send-Text $ctx 200 '{}' } else { Send-Text $ctx 403 '{}' }
        return
    }
    if ($script:phones.Count -ge $MaxPhones) { Send-Text $ctx 409 '{}'; return }
    Add-Phone $id $name $new (Get-From $req)
    $script:oldPhones.Remove($name)
    $text = "$name now uses an encrypted connection"
    Add-Event 'ok' $text
    $script:notice = @{ id = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds(); title = 'PC Monitor'; text = "$text. If you don't know this phone, remove it on the settings page." }
    Send-Text $ctx 200 '{}'
}

function Invoke-Pair($ctx) {
    $req = $ctx.Request
    $address = Get-From $req
    $from = $address.ToString()
    # A web page sends an Origin header; the phone app never does.
    if ($req.Headers['Origin']) { Send-Text $ctx 403 '{}'; return }
    # A program on this PC could otherwise pair itself and use the helper's SYSTEM rights.
    if (Test-OwnAddress $address) { Send-Text $ctx 403 '{}'; return }
    $p = $script:pair
    switch ("$($req.HttpMethod) $($req.Url.AbsolutePath)") {
        # The phone promises its values (a hash) before it sees this PC's random number, so nobody in between
        # can pick values that lead to a matching code.
        'POST /pair/start' {
            $commit = [string]$req.QueryString['c']
            if ($commit -cnotmatch '^[0-9a-f]{64}$') { Send-Text $ctx 404 '{}'; return }
            if ($script:phones.Count -ge $MaxPhones) { Send-Text $ctx 409 '{}'; return }
            if (($p -and $p.prompt -and -not $p.prompt.run.IsCompleted) -or (Get-Date) -lt $script:pairAfter) { Send-Text $ctx 429 '{}'; return }
            # another device cannot push aside a pairing that has just begun
            if ($p -and $p.from -ne $from -and ((Get-Date) - $p.at).TotalSeconds -lt 15) { Send-Text $ctx 429 '{}'; return }
            # Every start gives a new code. Without a limit, someone in between could keep starting until the
            # PC's code matched the phone's. Counted for all devices together, because an address is easy to
            # change. Pairing a phone does not reset it; Start pairing on this PC does.
            $cut = (Get-Date).AddMinutes(-10)
            while ($script:starts.Count -and $script:starts[0] -lt $cut) { $script:starts.RemoveAt(0) }
            if ($script:starts.Count -ge 6) { Send-Text $ctx 429 '{}'; return }
            [void]$script:starts.Add((Get-Date))
            if ($p -and $p.prompt) { try { $p.prompt.ps.Dispose() } catch { } }
            $random = New-Object byte[] 32
            [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($random)
            $script:pair = @{ commit = $commit; pc = (ConvertTo-Hex $random); prompt = $null; yes = $null; done = $null; from = $from; at = (Get-Date); code = ''; id = ''; name = ''; hash = '' }
            Send-Text $ctx 200 ('{"pc":"' + $script:pair.pc + '"}')
        }
        # The phone shows what it promised, except the key itself, of which it sends only a hash.
        'POST /pair/show' {
            $random = [string]$req.Headers['X-Random']; $id = [string]$req.Headers['X-Phone']
            $name = [string]$req.Headers['X-Device']; $hash = [string]$req.Headers['X-Key-Hash']
            if (-not $p -or $p.done -or $p.prompt -or $p.from -ne $from -or $random -cnotmatch '^[0-9a-f]{64}$' -or $id -cnotmatch '^[0-9a-f]{16}$' -or
                $hash -cnotmatch '^[0-9a-f]{64}$' -or $name -cnotmatch '^[A-Za-z0-9 ._+-]{1,40}$' -or $script:phones.ContainsKey($id)) { Send-Text $ctx 404 '{}'; return }
            $values = "$random`n$id`n$name`n$hash"
            if ((Get-TextHash "pcmonitor-promise-1`n$values") -cne $p.commit) { $script:pair = $null; Send-Text $ctx 403 '{}'; return }
            # A device that keeps asking cannot keep putting boxes on the screen.
            $cut = (Get-Date).AddMinutes(-10)
            while ($script:prompts.Count -and $script:prompts[0].at -lt $cut) { $script:prompts.RemoveAt(0) }
            if (@($script:prompts | Where-Object { $_.from -eq $from }).Count -ge 3 -or $script:prompts.Count -ge 6) { $script:pair = $null; Send-Text $ctx 429 '{}'; return }
            [void]$script:prompts.Add(@{ at = (Get-Date); from = $from })
            $p.id = $id; $p.name = $name; $p.hash = $hash
            # The certificate is part of the code, so a connection through someone else's gives different digits.
            $h = Get-TextHash "pcmonitor-code-1`n$values`n$($p.pc)`n$TlsPrint"
            $p.code = '{0:000 000}' -f ([Convert]::ToInt64($h.Substring(0, 12), 16) % 1000000)
            $p.prompt = Start-PairPrompt "$name at $from wants to control this PC: see and end programs, sleep, restart and shut down.`n`nCode: $($p.code)`n`nClick Yes ONLY if your phone shows the same code."
            Send-Text $ctx 200 '{}'
        }
        'GET /pair/result' {
            if (-not $p -or [string]$req.QueryString['c'] -cne $p.commit -or -not $p.prompt) { Send-Text $ctx 404 '{}'; return }
            if ($p.yes) { Send-Text $ctx 200 '{"state":"yes"}'; return }
            if (-not $p.prompt.run.IsCompleted) { Send-Text $ctx 200 '{"state":"waiting"}'; return }
            $answer = 'noprompt'
            try { $answer = [string](@($p.prompt.ps.EndInvoke($p.prompt.run))[-1]) } catch { }
            $p.prompt.ps.Dispose()
            if ($answer -eq 'yes') { $p.yes = Get-Date; Send-Text $ctx 200 '{"state":"yes"}'; return }
            $script:pair = $null
            $state = @{ no = 'denied'; timeout = 'timeout' }[$answer]
            if (-not $state) { $state = 'noprompt' }
            if ($state -eq 'noprompt' -and $script:prompts.Count) { $script:prompts.RemoveAt($script:prompts.Count - 1) }
            # only a real No makes the phone wait, so a missed or hidden box can be retried at once
            if ($state -eq 'denied') { $script:pairAfter = (Get-Date).AddSeconds(60) }
            Add-Event 'warn' "Pairing not completed for $from ($state)"
            Send-Text $ctx 200 ('{"state":"' + $state + '"}')
        }
        # Sent only after Yes here and "Codes match" on the phone. A lost reply can be fetched again.
        'POST /pair/key' {
            $new = [string]$req.Headers['X-Key']
            if (-not $p -or -not $p.yes -or $p.from -ne $from -or ((Get-Date) - $p.yes).TotalSeconds -gt 90 -or $new -cnotmatch '^[A-Za-z0-9+/]{43}=$') { Send-Text $ctx 404 '{}'; return }
            if ((Get-Sha256Hex ([Convert]::FromBase64String($new))) -cne $p.hash) { $script:pair = $null; Send-Text $ctx 403 '{}'; return }
            if (-not $p.done) {
                Add-Phone $p.id $p.name $new $address
                Add-Event 'ok' "Paired $($p.name) ($from)"
                # the window closes only once a phone is actually paired
                Remove-Item -Path $PairWindow -Force -ErrorAction SilentlyContinue
                Set-Content -Path (Join-Path $Data 'paired.txt') -Value $from -Encoding ASCII
                $script:prompts.Clear()
                $p.done = '{"state":"ok","ts":"' + (Get-TailscaleAddress) + '","lan":"' + (@(Get-LanAddresses) + '')[0] + '"}'
            }
            Send-Text $ctx 200 $p.done
        }
        default { Send-Text $ctx 404 '{}' }
    }
}

# --- Settings shared by the page on this PC and the app ---
$ConfigFile = Join-Path $Data 'config.json'
$script:notice = @{ id = 0; title = ''; text = '' }
$WebToken = [guid]::NewGuid().ToString('N')
$Limits = @{ gpuTemp = @(40, 110); cpuTemp = @(40, 110); ramPercent = @(50, 100); diskPercent = @(50, 100); digestHour = @(0, 23); quietFrom = @(0, 23); quietTo = @(0, 23) }

function Get-Via($ip) {
    if ($ip.IsIPv4MappedToIPv6) { $ip = $ip.MapToIPv4() }
    $b = $ip.GetAddressBytes()
    if ($b.Length -eq 4 -and $b[0] -eq 100 -and $b[1] -ge 64 -and $b[1] -le 127) { return 'Tailscale' }
    return 'Home Wi-Fi'
}

function Get-From($req) { return $req.RemoteEndPoint.Address }
function Test-Secure($req) { return $req.IsSecureConnection }

# Remembers who is connected, and raises one notice when a phone arrives. Switching route is silent.
# $phone is empty for an app older than 16.5, which is known only by the name it gives.
function Set-Phone($req, $phone) {
    $ip = Get-From $req
    if ([System.Net.IPAddress]::IsLoopback($ip)) { return }
    $via = Get-Via $ip
    $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    if ($phone) {
        $name = $phone.name
        $last = $(if ($phone.live) { $phone.seen } else { 0 })
        $phone.seen = $now; $phone.via = $via; $phone.ip = $ip.ToString(); $phone.live = $true
        if (-not $phone.confirmed) { $phone.confirmed = $true; Save-Phones }
        elseif ($now - $script:phonesSaved -gt 3600) { Save-Phones }
    } else {
        $name = ([string]$req.Headers['X-Device']) -replace '[^A-Za-z0-9 ._+-]', ''
        if ($name.Length -gt 40) { $name = $name.Substring(0, 40) }
        if (-not $name) { $name = 'Phone' }
        $was = $script:oldPhones[$name]
        if (-not $was -and $script:oldPhones.Count -ge 10) { return }
        $last = $(if ($was) { $was.seen } else { 0 })
        $script:oldPhones[$name] = @{ name = $name; via = $via; ip = $ip.ToString(); seen = $now }
    }
    if ($now - $last -lt 1800) { return }
    $text = "$name connected through $via"
    Add-Event 'ok' $text
    if ($Config.notify) { $script:notice = @{ id = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds(); title = 'PC Monitor'; text = $text } }
}

function Save-Config {
    $all = @{}
    foreach ($n in @($Config.Keys)) { $all[$n] = $Config[$n] }
    # It can hold a Telegram token, so the new copy is written in the locked folder. Windows keeps the old file's rights.
    Write-Whole $ConfigFile (ConvertTo-Json -InputObject $all) (Join-Path $SecureDir 'config.json.tmp')
}

# $get returns the new value for a name, or nothing. Only the listed names can be changed.
function Update-Settings($get, [bool]$atThisPc) {
    $switches = @('notify') + $SmartKinds
    if ($atThisPc) { $switches += 'allowEnd', 'allowPower' }   # a phone cannot lift its own restrictions
    foreach ($n in $switches) {
        $v = [string](& $get $n)
        if ($v -eq '1' -or $v -eq 'True') { $Config[$n] = $true } elseif ($v -eq '0' -or $v -eq 'False') { $Config[$n] = $false }
    }
    foreach ($n in @($Limits.Keys)) {
        $v = [string](& $get $n)
        if ($v -match '^\d{1,3}$') { $Config[$n] = [math]::Min($Limits[$n][1], [math]::Max($Limits[$n][0], [int]$v)) }
    }
    $v = [string](& $get 'smartAmount')
    if (@('few', 'normal', 'more') -ccontains $v) { $Config.smartAmount = $v }
    Save-Config
    # The date a drive reaches its limit moves with the limit, and what was switched off has nothing left to end.
    $script:forecastAt = [long]0
    foreach ($a in @($script:alerts | Where-Object { -not $_.end })) {
        $kind = @{ heat = 'onHeat'; disk = 'onDisk'; mem = 'onProgram'; busy = 'onProgram'; fan = 'onFan'; life = 'onLife' }[$a.k]
        if ($kind -and (-not $Config.smart -or -not $Config[$kind])) { Close-Alert $a }
    }
    # The phones and the page read both again, with what changed.
    Step-Alerts; Step-Trends
}

function Get-Settings {
    $s = @{ smartAmount = $Config.smartAmount }
    foreach ($n in @('notify', 'allowEnd', 'allowPower') + $SmartKinds + @($Limits.Keys)) { $s[$n] = $Config[$n] }
    return $s
}

# --- Games. On unless someone turns it off. This only watches: nothing on the PC is changed, and no file of a game is
# opened. A game is noticed by the folder it runs from, or because someone marked the program as a game. ---
# $Config.games: 'on', 'off' switched off on a phone, 'never' switched off here, which a phone cannot change.
$GameFile = Join-Path $SecureDir 'games.json'   # in the locked folder: what someone plays is private
$MaxGames = 100
$GameWait = 60       # seconds before a program counts as a game when Windows reports no graphics use
$GameEnd = 30        # seconds without the program before the session ends, so that a restart does not split it
$MinSession = 60     # shorter runs are not kept
$script:games = @{}      # by program name: @{ exe; name; gpuTemp; cpuTemp; ignore; last }
$script:sessions = New-Object System.Collections.ArrayList
$script:game = $null     # the game that is running now
$script:skip = New-Object System.Collections.ArrayList    # game folders that someone said are not games
$script:asked = New-Object System.Collections.ArrayList   # programs that were asked about, each once
$script:ask = $null      # @{ exe; name }: busy with the graphics card, but not in a known game folder
$script:gpuUse = $null   # what Windows last said about the graphics card, and when
$script:gpuUseAt = [datetime]::MinValue
$script:busySince = @{}  # by program name: since when it keeps the graphics card busy
$script:askNext = [datetime]::MinValue
$AskAfter = 120          # seconds of heavy graphics use before asking
$AskLoad = 40            # percent
$script:gamePaths = @{}  # "pid|name" -> path, so that each program is looked up once
$script:gameFirst = @{}  # "pid|name" -> when it was first seen as a possible game
$script:gameNext = [datetime]::MinValue
$script:gameChecked = [long]0
$script:gameFrom = [long]0   # no session starts before this
$script:gameIdle = @{}   # "pid|name" -> when to look again at a program that hardly uses the graphics card
$GameFolders = '\\(?:steamapps\\common|XboxGames|Epic Games|GOG Galaxy\\Games|GOG Games|EA Games|Riot Games|Ubisoft Game Launcher\\games)\\([^\\]+)\\'
$NotGames = '^(steam|steamservice|steamerrorreporter.*|wallpaper(32|64)|webwallpaper.*|epicgameslauncher|epicwebhelper|galaxyclient.*|vrserver|vrmonitor|vrcompositor|beservice.*)$|crash_?(report|handler|pad|dump|send)|redist|setup|unins|webhelper|anticheat|battleye'
$NeverAsk = '^(chrome|msedge|firefox|brave|opera|vivaldi|msedgewebview2|vlc|mpv|mpc-hc64|obs64|sunshine|parsecd|discord|teams|ms-teams|zoom|spotify|radeonsoftware|amdrsserv|nvcontainer|nvidia.*|photos|video\.ui|applicationframehost|searchhost|taskmgr|librehardwaremonitor)$'

function Test-GamesOn { return ($Config.games -eq 'on') }

function Get-Seconds { return [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() }

function Open-Games {
    if (-not (Test-Path $GameFile)) { return }
    $saved = Get-Content -Path $GameFile -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($x in @($saved.games)) {
        if (-not $x -or -not (Test-ProgramName ([string]$x.exe))) { continue }
        $script:games[[string]$x.exe] = @{ exe = [string]$x.exe; name = (Get-GameName $x.name $x.exe); gpuTemp = (Get-GameLevel $x.gpuTemp); cpuTemp = (Get-GameLevel $x.cpuTemp); ignore = [bool]$x.ignore; last = [long]$x.last; folder = [string]$x.folder }
    }
    foreach ($x in @($saved.sessions)) { if ($x) { [void]$script:sessions.Add(@{ exe = [string]$x.exe; name = (Get-GameName $x.name $x.exe); start = [long]$x.start; end = [long]$x.end; gpuMax = $x.gpuMax; cpuMax = $x.cpuMax }) } }
    foreach ($x in @($saved.skip)) { if ($x) { [void]$script:skip.Add([string]$x) } }
    foreach ($x in @($saved.asked)) { if ($x) { [void]$script:asked.Add([string]$x) } }
    if ($saved.ask -and (Test-ProgramName ([string]$saved.ask.exe))) { $script:ask = @{ exe = [string]$saved.ask.exe; name = (Get-GameName $saved.ask.name $saved.ask.exe) } }
}

function Save-Games {
    Write-Whole $GameFile (ConvertTo-Json -InputObject @{ v = 1; games = @($script:games.Values); sessions = @($script:sessions); skip = @($script:skip); asked = @($script:asked); ask = $script:ask } -Depth 4)
}

function Test-ProgramName([string]$exe) { return ($exe -match '^[^\\/:*?"<>|\x00-\x1f]{1,80}$') }

function Get-GameName($name, $exe) {
    $n = (([string]$name) -replace '[\x00-\x1f\x7f-\x9f]', '').Trim()
    if ($n.Length -gt 60) { $n = $n.Substring(0, 60).Trim() }
    if ($n) { return $n }
    return [string]$exe
}

# 40 to 110, or nothing for the PC's normal level.
function Get-GameLevel($v) {
    if ([string]$v -notmatch '^\d{1,3}$') { return $null }
    return [math]::Min($Limits.gpuTemp[1], [math]::Max($Limits.gpuTemp[0], [int]$v))
}

function Get-TempLevels {
    $at = @{ gpu = $Config.gpuTemp; cpu = $Config.cpuTemp }
    $own = $(if ($script:game) { $script:games[$script:game.exe] })
    if ($own) {
        if ($null -ne $own.gpuTemp) { $at.gpu = $own.gpuTemp }
        if ($null -ne $own.cpuTemp) { $at.cpu = $own.cpuTemp }
    }
    return $at
}

# Asks for the least access that works, because games with anti-cheat refuse more.
function Get-ProgramPath($process) {
    try {
        if (-not ('Pcm.Image' -as [type])) {
            Add-Type -Namespace Pcm -Name Image -MemberDefinition @"
[DllImport("kernel32.dll")] static extern IntPtr OpenProcess(int access, bool inherit, int id);
[DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
[DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool QueryFullProcessImageName(IntPtr h, int flags, System.Text.StringBuilder path, ref int size);
public static string Path(int id) {
    IntPtr h = OpenProcess(0x1000, false, id);
    if (h == IntPtr.Zero) return "";
    try { int size = 1024; var b = new System.Text.StringBuilder(size); return QueryFullProcessImageName(h, 0, b, ref size) ? b.ToString() : ""; }
    finally { CloseHandle(h); }
}
"@
        }
        return [Pcm.Image]::Path($process.Id)
    } catch { try { return [string]$process.Path } catch { return '' } }
}

# Says whether $script:gpuUse is new. If not, Windows is asked beside the main loop, and the check for games runs again
# with the answer.
function Test-GpuUse {
    if (((Get-Date) - $script:gpuUseAt).TotalSeconds -lt 4) { return $true }
    Start-Work 'queries' 'Read-GpuUse' @{} {
        param($answer)
        $script:gpuUse = $answer; $script:gpuUseAt = Get-Date
        $script:gameNext = [datetime]::MinValue
        Test-Games (Get-Latest)
    }
    return $false
}

# Starts, follows and ends the session. Runs with the 5 second check, and less often if it takes long.
function Test-Games($readings) {
    if (-not (Test-GamesOn)) { if ($script:game) { Stop-Game }; return }
    if ((Get-Date) -lt $script:gameNext) { return }
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $now = Get-Seconds
    # The PC slept: the session ended at the last check before that.
    if ($script:gameChecked -and $now - $script:gameChecked -gt 120) { Stop-Game; $script:gameFrom = $now; $script:gameFirst = @{} }
    $script:gameChecked = $now
    $paths = @{}; $firsts = @{}; $found = @()
    foreach ($p in [Diagnostics.Process]::GetProcesses()) {
        try {
            $exe = $p.ProcessName
            if ($p.Id -le 4 -or $p.Id -eq $PID) { continue }
            $key = "$($p.Id)|$exe"
            $path = $script:gamePaths[$key]
            if ($null -eq $path) { $path = Get-ProgramPath $p }
            $paths[$key] = $path
            $known = $script:games[$exe]
            $folder = ''
            if ($known) { if ($known.ignore) { continue } }
            else {
                if ($exe -match $NotGames -or $path.Replace('/', '\') -notmatch $GameFolders -or $Matches[1] -match $NotGameFolders) { continue }
                $folder = $Matches[1]
                if ($script:skip -contains $folder) { continue }
            }
            $first = $script:gameFirst[$key]
            if (-not $first) { $first = $now }
            $firsts[$key] = $first
            $since = $first
            try { $since = [math]::Min($now, ([DateTimeOffset]$p.StartTime).ToUnixTimeSeconds()) } catch { }
            $found += @{ key = $key; id = $p.Id; exe = $exe; name = $(if ($known) { $known.name } else { Get-GameName $folder $exe }); known = [bool]$known; folder = $folder; first = $first; since = [math]::Max($since, $script:gameFrom) }
        } catch { } finally { $p.Dispose() }
    }
    $script:gamePaths = $paths; $script:gameFirst = $firsts
    foreach ($k in @($script:gameIdle.Keys)) { if (-not $firsts.ContainsKey($k)) { $script:gameIdle.Remove($k) } }
    if ($script:game) {
        if (@($found | Where-Object { $_.exe -eq $script:game.exe }).Count) { $script:game.seen = $now }
        elseif ($now - $script:game.seen -ge $GameEnd) { Stop-Game }
    }
    if (-not $script:game) {
        # Seen in two checks, so that something that only flashes by does not count.
        $best = $null; $bestLoad = -1
        $due = @($found | Where-Object { $_.first -lt $now -and ($_.known -or $now -ge [long]$script:gameIdle[$_.key]) })
        # Asking Windows about the graphics card is slow: once for all programs, and only if it decides something.
        $all = $null
        if ($due.Count -gt 1 -or @($due | Where-Object { -not $_.known }).Count) {
            if (-not (Test-GpuUse)) { return }
            $all = $script:gpuUse
        }
        foreach ($f in $due) {
            $use = $(if ($all) { $all[[string]$f.id] })
            $load = $(if ($use) { $use.load } else { 0 })
            if (-not $f.known) {
                if ($all) {
                    if ($load -lt 20 -and (-not $use -or $use.memory -lt 500MB)) {
                        # A tool that runs all day is looked at once a minute; something just started, every time.
                        if ($now - $f.first -gt 120) { $script:gameIdle[$f.key] = $now + 60 }
                        continue
                    }
                }
                elseif ($now - $f.first -lt $GameWait) { continue }
            }
            if ($load -gt $bestLoad) { $best = $f; $bestLoad = $load }
        }
        if ($best) {
            $script:game = @{ exe = $best.exe; name = $best.name; since = $best.since; seen = $now; gpuMax = $null; cpuMax = $null }
            Set-Played $best.exe $best.name $now $best.folder
        }
    }
    if ($script:game -and $script:game.seen -eq $now) {
        if ($null -ne $readings.gpuTemp -and ($null -eq $script:game.gpuMax -or $readings.gpuTemp -gt $script:game.gpuMax)) { $script:game.gpuMax = $readings.gpuTemp }
        if ($null -ne $readings.cpuTemp -and ($null -eq $script:game.cpuMax -or $readings.cpuTemp -gt $script:game.cpuMax)) { $script:game.cpuMax = $readings.cpuTemp }
    }
    Test-Unknown $readings $now
    # The helper does one thing at a time, so a slow PC gets fewer checks.
    if ($clock.ElapsedMilliseconds -gt 150) { $script:gameNext = (Get-Date).AddSeconds(14) }
}

# Something else keeps the graphics card busy for a while and no game runs: ask once whether it is a game.
function Test-Unknown($readings, [long]$now) {
    if ($script:game -or $script:ask -or $null -eq $readings.gpu -or $readings.gpu -lt $AskLoad) { $script:busySince = @{}; return }
    if ((Get-Date) -lt $script:askNext) { return }
    if (-not (Test-GpuUse)) { return }
    $script:askNext = (Get-Date).AddSeconds(15)
    $all = $script:gpuUse
    if (-not $all) { return }
    $busy = @{}
    foreach ($id in $all.Keys) {
        if ($all[$id].load -lt $AskLoad -or [int]$id -eq $PID) { continue }
        $exe = ''; $path = ''
        try { $p = [Diagnostics.Process]::GetProcessById([int]$id); $exe = $p.ProcessName; $path = Get-ProgramPath $p; $p.Dispose() } catch { continue }
        if ($script:games.ContainsKey($exe) -or $script:asked -contains $exe -or $exe -match $NeverAsk -or $exe -match $NotGames -or $exe -match $WindowsPrograms -or -not (Test-ProgramName $exe)) { continue }
        if ($env:windir -and $path.StartsWith($env:windir, [StringComparison]::OrdinalIgnoreCase)) { continue }
        $since = $(if ($script:busySince[$exe]) { $script:busySince[$exe] } else { $now })
        $busy[$exe] = $since
        if ($now - $since -lt $AskAfter) { continue }
        $script:ask = @{ exe = $exe; name = $exe }
        [void]$script:asked.Add($exe)
        while ($script:asked.Count -gt 200) { $script:asked.RemoveAt(0) }
        $script:cacheAt = [datetime]::MinValue
        Save-Games
        break
    }
    $script:busySince = $busy
}

# Read beside the main loop, because a drive that sleeps needs seconds to answer.
$script:installed = @()
$script:installedAt = [datetime]::MinValue
function Get-Installed {
    if (((Get-Date) - $script:installedAt).TotalMinutes -ge 10) {
        $script:installedAt = Get-Date
        Start-Work 'slow' 'Read-Installed' @{} { param($answer) $script:installed = @($answer.names) }
    }
    return $script:installed
}

# Makes room by forgetting the game played longest ago that nobody changed.
function Test-GameRoom([string]$exe) {
    if ($script:games.ContainsKey($exe) -or $script:games.Count -lt $MaxGames) { return $true }
    $old = @($script:games.Values | Where-Object { -not $_.ignore -and $null -eq $_.gpuTemp -and $null -eq $_.cpuTemp } | Sort-Object { $_.last })
    if (-not $old.Count) { return $false }
    $script:games.Remove($old[0].exe)
    return $true
}

function Set-Played([string]$exe, [string]$name, [long]$when, [string]$folder = '') {
    if (-not (Test-GameRoom $exe)) { return }
    if ($script:games.ContainsKey($exe)) { $script:games[$exe].last = $when }
    else { $script:games[$exe] = @{ exe = $exe; name = $name; gpuTemp = $null; cpuTemp = $null; ignore = $false; last = $when; folder = $folder } }
    Save-Games
}

function Stop-Game([bool]$keep = $true) {
    $g = $script:game
    if (-not $g) { return }
    $script:game = $null
    $script:cacheAt = [datetime]::MinValue
    if (-not $keep -or $g.seen - $g.since -lt $MinSession) { return }
    [void]$script:sessions.Add(@{ exe = $g.exe; name = $g.name; start = $g.since; end = $g.seen; gpuMax = $g.gpuMax; cpuMax = $g.cpuMax })
    while ($script:sessions.Count -gt 20) { $script:sessions.RemoveAt(0) }
    Add-Play @{ exe = $g.exe; name = $g.name; start = $g.since; end = $g.seen; gpuMax = $g.gpuMax; cpuMax = $g.cpuMax }
    Set-Played $g.exe $g.name $g.seen
    Save-Games
}

# What the phone needs all the time.
function Get-Gaming {
    $on = Test-GamesOn
    $r = @{ on = $on; locked = ($Config.games -eq 'never'); gpuTemp = $Config.gpuTemp; cpuTemp = $Config.cpuTemp; now = $null; last = $null; ask = $null }
    if (-not $on) { return $r }
    if (-not $script:game) { $r.ask = $script:ask }
    if ($script:game) {
        $g = $script:game; $own = $script:games[$g.exe]
        $r.now = @{ exe = $g.exe; name = $g.name; since = $g.since; secs = [math]::Max([long]0, (Get-Seconds) - $g.since); gpuMax = $g.gpuMax; cpuMax = $g.cpuMax; gpuTemp = $(if ($own) { $own.gpuTemp }); cpuTemp = $(if ($own) { $own.cpuTemp }) }
    }
    if ($script:sessions.Count) { $r.last = $script:sessions[$script:sessions.Count - 1] }
    return $r
}

function Get-GameList {
    $r = Get-Gaming
    $r.games = @($script:games.Values | Sort-Object { $_.last } -Descending)
    $r.installed = @()
    if ($r.on) {
        # Version 17 kept the folder only as the name of the game.
        $seen = @($script:games.Values | ForEach-Object { $(if ($_.folder) { $_.folder } else { $_.name }) })
        $r.installed = @(Get-Installed | Where-Object { $seen -notcontains $_ } | ForEach-Object { @{ name = $_; skip = ($script:skip -contains $_) } })
    }
    return $r
}

# Read from the address itself: Windows PowerShell would decode letters such as an accented e wrongly.
function Get-Query($req) {
    $q = @{}
    $at = $req.RawUrl.IndexOf('?')
    if ($at -lt 0) { return $q }
    foreach ($part in $req.RawUrl.Substring($at + 1).Split('&')) {
        $n, $v = $part.Split([char[]]'=', 2)
        $q[[Uri]::UnescapeDataString($n)] = [Uri]::UnescapeDataString(([string]$v).Replace('+', ' '))
    }
    return $q
}

function Set-GamesMode([string]$mode) {
    if ($mode -eq $Config.games) { return }
    $was = Test-GamesOn; $old = $Config.games
    $Config.games = $mode
    # Not changed unless it is also on disk, so that a second try really tries again.
    try { Save-Config } catch { $Config.games = $old; throw }
    if (-not (Test-GamesOn)) { Stop-Game }
    elseif (-not $was) { $script:gameFrom = Get-Seconds; $script:gameChecked = 0; $script:gameFirst = @{}; $script:gameNext = [datetime]::MinValue }
}

# Returns the HTTP status. Changes only names, temperature levels and whether games are noticed.
function Set-Games($req, $phone, [bool]$atThisPc) {
    if (-not $atThisPc -and -not $phone) { return 403 }
    $q = Get-Query $req
    $a = [string]$q['a']
    if ($a -eq 'on' -or $a -eq 'off') {
        if (-not $atThisPc -and $Config.games -eq 'never') { return $(if ($a -eq 'on') { 403 } else { 200 }) }
        Set-GamesMode $(if ($a -eq 'on') { 'on' } elseif ($atThisPc) { 'never' } else { 'off' })
        return 200
    }
    if (-not $atThisPc -and $Config.games -eq 'never') { return 403 }
    if ($a -eq 'folder') {
        $folder = [string]$q['name']
        if (@(Get-Installed) -notcontains $folder) { return 404 }
        if ($q['on'] -eq '1') { while ($script:skip -contains $folder) { $script:skip.Remove($folder) } }
        elseif ($script:skip -notcontains $folder) { [void]$script:skip.Add($folder) }
        Save-Games
        return 200
    }
    $exe = [string]$q['exe']
    if (-not (Test-ProgramName $exe)) { return 400 }
    # The answer to "Is it a game?", and taking the answer back.
    if ($a -eq 'answer') {
        if (-not $script:ask -or $script:ask.exe -ne $exe) { return 404 }
        if ($q['yes'] -eq '1') {
            if (-not (Test-GameRoom $exe)) { return 409 }
            $script:games[$exe] = @{ exe = $exe; name = $script:ask.name; gpuTemp = $null; cpuTemp = $null; ignore = $false; last = [long]0; folder = '' }
        }
        $script:ask = $null
        Save-Games
        return 200
    }
    if ($a -eq 'again') {
        if ($script:asked -notcontains $exe) { return 404 }
        if ($script:game -and $script:game.exe -eq $exe) { Stop-Game $false }
        $script:games.Remove($exe)
        $script:ask = @{ exe = $exe; name = $exe }
        Save-Games
        return 200
    }
    if ($a -eq 'remove') {
        if (-not $script:games.ContainsKey($exe)) { return 404 }
        if ($script:game -and $script:game.exe -eq $exe) { Stop-Game }
        $script:games.Remove($exe)
        Save-Games
        return 200
    }
    if ($a -ne 'set') { return 404 }
    if ($exe -match $WindowsPrograms) { return 409 }
    foreach ($n in 'gpuTemp', 'cpuTemp') { if ([string]$q[$n] -and $null -eq (Get-GameLevel $q[$n])) { return 400 } }
    if (-not (Test-GameRoom $exe)) { return 409 }
    $g = $script:games[$exe]
    if (-not $g) { $g = @{ exe = $exe; name = $exe; gpuTemp = $null; cpuTemp = $null; ignore = $false; last = [long]0; folder = '' }; $script:games[$exe] = $g }
    if ($script:ask -and $script:ask.exe -eq $exe) { $script:ask = $null }
    if ($q.ContainsKey('name')) { $g.name = Get-GameName $q['name'] $exe }
    foreach ($n in 'gpuTemp', 'cpuTemp') { if ($q.ContainsKey($n)) { $g[$n] = Get-GameLevel $q[$n] } }
    if ($q.ContainsKey('ignore')) { $g.ignore = ($q['ignore'] -eq '1') }
    if ($script:game -and $script:game.exe -eq $exe) { if ($g.ignore) { Stop-Game $false } else { $script:game.name = $g.name } }
    Save-Games
    return 200
}

function Get-LanAddresses {
    foreach ($nic in [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
        if ($nic.OperationalStatus -ne 'Up' -or $nic.Name -like 'Tailscale*' -or $nic.Name -like 'vEthernet*') { continue }
        if (-not @($nic.GetIPProperties().GatewayAddresses).Count) { continue }
        foreach ($a in $nic.GetIPProperties().UnicastAddresses) {
            if ($a.Address.AddressFamily -eq 'InterNetwork' -and (Test-Allowed $a.Address) -and -not [System.Net.IPAddress]::IsLoopback($a.Address)) { $a.Address.ToString() }
        }
    }
}

function Remove-AllPhones {
    Close-Old
    $script:power = $null
    $all = $script:phones
    $script:phones = @{}
    try { Save-Phones } catch { $script:phones = $all; throw }
    # a pairing that was in progress must not add a phone afterwards
    if ($script:pair -and $script:pair.prompt -and $script:pair.prompt.run.IsCompleted) { try { $script:pair.prompt.ps.Dispose() } catch { } }
    $script:pair = $null
    Remove-Item -Path $PairWindow, (Join-Path $Data 'paired.txt') -Force -ErrorAction SilentlyContinue
}

# Facts about this PC and its drives, and what usually stops a phone from connecting. Read beside the main loop.
$script:system = @{ os = ''; cpu = ''; gpu = ''; memory = 0; ram = ''; boot = 0 }
$script:drives = @()
$script:health = @()
$script:checks = $null
$script:drivesNext = [datetime]::MinValue
$script:checksNext = [datetime]::MinValue
$script:systemNext = [datetime]::MinValue
function Start-Facts {
    $now = Get-Date
    if ($now -ge $script:systemNext) {
        # Once, and again while Windows is still starting and cannot answer.
        $script:systemNext = $now.AddMinutes(2)
        Start-Work 'slow' 'Read-SystemInfo' @{} { param($answer) if ($answer) { $script:system = $answer; if ($answer.os -and $answer.cpu) { $script:systemNext = [datetime]::MaxValue } } }
    }
    if ($now -ge $script:drivesNext) {
        $script:drivesNext = $now.AddSeconds(60)
        Start-Work 'slow' 'Read-Drives' @{} { param($answer) if ($answer) { $script:drives = @($answer.drives) } }
    }
    if ($now -ge $script:checksNext) {
        $script:checksNext = $now.AddSeconds(60)
        Start-Work 'slow' 'Read-Health' @{ port = $(if ($script:tlsFault) { 0 } else { $TlsPort }); print = $TlsPrint } { param($answer) $script:checks = $answer }
    }
}

function Get-Health($readings) {
    $list = New-Object System.Collections.ArrayList
    function Add-Check($name, [bool]$ok, $fix, $setup = '') { [void]$list.Add(@{ name = $name; ok = $ok; fix = $(if ($ok) { '' } else { $fix }); setup = $(if ($ok) { '' } else { $setup }) }) }
    $c = $script:checks
    if (-not $c) { return @() }
    $fault = $(if ($script:tlsFault) { $script:tlsFault } else { $c.tls })
    Add-Check 'Encrypted connection' (-not $fault) "Not ready. Run Install.bat again. ($fault)"
    Add-Check 'Sensor readings' ($null -ne $readings.cpu -or $null -ne $readings.gpu) 'Run Install.bat again to download the sensor library.'
    if ($c.driver) { Add-Check 'Processor temperature' ($null -ne $readings.cpuTemp) 'PawnIO is installed. Restart the PC to see it.' }
    else { Add-Check 'Processor temperature' ($null -ne $readings.cpuTemp) 'Needs PawnIO, a separate open source driver.' 'driver' }
    if ($null -ne $c.public) { Add-Check 'Home network marked Private' (-not $c.public) "Windows treats '$(if ($c.network) { $c.network.name })' as a public network." 'network' }
    if ($null -ne $c.firewall) { Add-Check 'Firewall allows your phone' $c.firewall 'Run Install.bat again.' }
    return @($list)
}

# The addresses rarely change, and asking for them takes longer than the rest of the page's answer.
$script:addresses = $null
$script:addressesAt = [datetime]::MinValue
function Get-Addresses {
    if (((Get-Date) - $script:addressesAt).TotalSeconds -gt 15) {
        $script:addresses = @{ lan = @(Get-LanAddresses); ts = [string](Get-TailscaleAddress) }
        $script:addressesAt = Get-Date
    }
    return $script:addresses
}

# --- Finish setting up: what the installer leaves to the person. Each needs a click on the page and then a question that
# Windows itself asks. The helper never installs anything: the tray program does, as the signed-in person. ---
$script:setup = @{ what = ''; state = ''; at = (Get-Date); prompt = $null; network = $null }
$script:driverAt = [datetime]::MinValue   # when the question for PawnIO was started last
$script:job = $null         # for the tray program: @{ id; do; session; at; taken }. "do" is one of two fixed words.
$script:traySeen = [datetime]::MinValue
$OpenFile = Join-Path $Data 'open-page.txt'   # install.ps1 asks for the page. Gone as soon as the page was opened.
function Set-Setup([string]$what, [string]$state) { $script:setup = @{ what = $what; state = $state; at = (Get-Date); prompt = $null; network = $null } }

function Add-Job([string]$do) {
    $script:job = @{ id = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds(); do = $do; session = $null; at = (Get-Date); taken = $false }
    # With several people signed in, the one at the screen.
    Start-Work 'queries' 'Read-Session' @{} { param($answer) if ($script:job) { $script:job.session = [int]$answer } }
    if (((Get-Date) - $script:traySeen).TotalSeconds -gt 10) { Start-Work 'slow' 'Start-Tray' @{} { } }
}

function Start-Setup($ctx, $q) {
    $busy = @('waiting', 'working', 'installed') -contains $script:setup.state
    if ($q['a'] -ceq 'later') {
        if ($q['k'] -ceq 'network') { $Config.laterNetwork = $true } elseif ($q['k'] -ceq 'driver') { $Config.laterDriver = $true } else { Send-Text $ctx 404 '{}'; return }
        Save-Config
    }
    elseif ($q['a'] -ceq 'network') {
        $n = $(if ($script:checks) { $script:checks.network })
        if (-not $n) { Send-Text $ctx 404 '{}'; return }
        if ($busy -or ($script:pageAsk -and -not $script:pageAsk.prompt.run.IsCompleted)) { Send-Text $ctx 429 '{}'; return }
        Set-Setup 'network' 'waiting'
        $script:setup.network = $n
        $script:setup.prompt = Start-PairPrompt "Mark '$($n.name)' as a private network?`n`nOnly for your own home network. Your phone can then reach this PC."
    }
    elseif ($q['a'] -ceq 'driver') {
        # Any program on this PC can press this button, so the question cannot come back at once.
        if ($busy -or $script:job -or [Math]::Abs(((Get-Date) - $script:driverAt).TotalSeconds) -lt 20) { Send-Text $ctx 429 '{}'; return }
        $script:driverAt = Get-Date
        Set-Setup 'driver' 'waiting'
        Add-Job 'pawnio'
    }
    else { Send-Text $ctx 404 '{}'; return }
    Send-Text $ctx 200 '{}'
}

# What the tray program is told and tells. It is asked without a key, so nothing here can start anything.
function Get-NoticeText($q) {
    $script:traySeen = Get-Date
    $j = $script:job
    if ($j -and [string]$q['take'] -ceq "$($j.id)") { $j.taken = $true; $j.at = Get-Date }
    if ($j -and $j.taken -and [string]$q['end'] -ceq "$($j.id)" -and $j.do -ceq 'pawnio') { $script:job = $null; Complete-Driver ($q['how'] -ceq 'nowinget') }
    $n = $script:notice.Clone()
    $n.version = $Version; $n.app = (Split-Path $Root -Leaf)
    $j = $script:job
    # The session is not known at once, and with Remote Desktop it can be one without a person: then any tray may take it.
    if ($j -and -not $j.taken -and ($null -ne $j.session -or ((Get-Date) - $j.at).TotalSeconds -gt 8)) {
        $n.job = @{ id = $j.id; do = $j.do; at = [string]$j.where; session = $(if (((Get-Date) - $j.at).TotalSeconds -gt 8) { -1 } else { $j.session }) }
    }
    return (ConvertTo-Json -InputObject $n -Depth 3 -Compress)
}

function Complete-Driver([bool]$noWinget) {
    if (Test-PawnIO) {
        Set-Setup 'driver' 'installed'
        $script:checksNext = [datetime]::MinValue
        Start-Work 'sensors' 'Reset-Sensors' @{} { }
        Add-Event 'ok' 'PawnIO was installed on this PC'
    }
    else { Set-Setup 'driver' $(if ($noWinget) { 'manual' } else { 'no' }) }
}

function Step-Setup {
    $s = $script:setup; $age = ((Get-Date) - $s.at).TotalSeconds
    if ($s.what -eq 'network' -and $s.prompt -and $s.prompt.run.IsCompleted) {
        $answer = 'noprompt'
        try { $answer = [string](@($s.prompt.ps.EndInvoke($s.prompt.run))[-1]) } catch { }
        $s.prompt.ps.Dispose()
        $n = $s.network
        if ($answer -eq 'yes') {
            Set-Setup 'network' 'working'
            Start-Work 'slow' 'Set-NetworkPrivate' @{ network = $n } {
                param($answer)
                Set-Setup 'network' $(if ($answer) { [string]$answer.state } else { 'refused' })
                if ($script:setup.state -eq 'done') { Add-Event 'ok' 'The home network was marked as private on this PC' }
                $script:checksNext = [datetime]::MinValue
            }
        }
        else { Set-Setup 'network' $(if (@('no', 'timeout') -contains $answer) { 'no' } else { 'noprompt' }) }
    }
    elseif ($s.what -eq 'network' -and $s.state -eq 'working' -and $age -gt 100) { Set-Setup 'network' 'refused' }
    elseif ($s.state -eq 'installed') {
        if ($null -ne $script:readings.cpuTemp -and $age -gt 6) { Set-Setup 'driver' 'done' } elseif ($age -gt 30) { Set-Setup 'driver' 'restart' }
    }
    $j = $script:job
    if ($j) {
        $wait = ((Get-Date) - $j.at).TotalSeconds
        if ($j.do -ceq 'pawnio' -and -not $j.taken -and $wait -gt 25) { $script:job = $null; Set-Setup 'driver' 'manual' }
        elseif ($j.taken -and $wait -gt 1200) { $script:job = $null; Complete-Driver $false }
        elseif ($j.do -ceq 'open' -and $wait -gt 60) { $script:job = $null }
    }
}

function Get-SetupState {
    $c = $script:checks; $r = Get-Latest
    return @{
        network = $(if ($c -and $c.network) { [string]$c.network.name } else { '' }); driver = [bool]($c -and -not $c.driver -and $script:sensorBytes -and $null -eq $r.cpuTemp)
        laterNetwork = [bool]$Config.laterNetwork; laterDriver = [bool]$Config.laterDriver; what = $script:setup.what; state = $script:setup.state; at = [DateTimeOffset]::new($script:setup.at).ToUnixTimeMilliseconds()
    }
}

# What the helper itself uses: processor time over the last hour, one mark a minute.
$script:marks = New-Object System.Collections.ArrayList
function Add-Mark {
    $own = [Diagnostics.Process]::GetCurrentProcess()
    [void]$script:marks.Add(@{ t = $Begun.Elapsed.TotalSeconds; cpu = $own.TotalProcessorTime.TotalSeconds })
    $own.Dispose()
    while ($script:marks.Count -gt 61) { $script:marks.RemoveAt(0) }
}
function Get-Use {
    $u = @{ cpu = $null; mins = 0; memory = $script:ownMemory; list = $script:listMs }
    if ($script:marks.Count -gt 1) {
        $a = $script:marks[0]; $b = $script:marks[$script:marks.Count - 1]
        $u.cpu = [math]::Round(100 * ($b.cpu - $a.cpu) / ($b.t - $a.t) / [Environment]::ProcessorCount, 1); $u.mins = [int][math]::Round(($b.t - $a.t) / 60)
    }
    return $u
}

# --- The settings page. It answers this PC only: never the network. ---
# Any program on this PC could open the page, and the helper may do more than that program. So before the helper ends or
# pauses something for the page, Windows shows its own Yes/No box.
# Without a box, only programs on someone's desktop can be changed, never services.
$script:pageAsk = $null
$script:pageDone = @{ state = 'none' }
function Start-PageAction($ctx, [string]$action, [string]$targets) {
    if (@('end', 'suspend', 'resume', 'low', 'normal', 'watch', 'unwatch') -cnotcontains $action) { Send-Text $ctx 404 '{}'; return }
    $list = @($targets.Split(',') | Where-Object { $_ -match '^\d{1,9}-\d{1,15}$' } | Select-Object -Unique)
    if (-not $list.Count -or $list.Count -gt 300) { Send-Text $ctx 400 '{}'; return }
    $names = @{}
    foreach ($t in $list) {
        $id = [int]$t.Split('-')[0]
        $p = Get-Process -Id $id -ErrorAction SilentlyContinue
        if (-not $p) { continue }
        if ($id -eq $PID -or ((Test-WindowsPart $p.ProcessName) -and $action -notlike '*watch')) { Send-Text $ctx 409 '{}'; return }
        if (@('resume', 'low', 'normal') -ccontains $action -and $p.SessionId -eq 0) { Send-Text $ctx 409 '{}'; return }
        $names[$p.ProcessName] = 1 + [int]$names[$p.ProcessName]
    }
    if (-not $names.Count) { Send-Text $ctx 404 '{}'; return }
    if (@('end', 'suspend') -cnotcontains $action) { Send-Text $ctx 200 (Complete-PageAction $action $list); return }
    if (($script:pageAsk -and -not $script:pageAsk.prompt.run.IsCompleted) -or $script:setup.prompt) { Send-Text $ctx 429 '{}'; return }
    $what = @($names.Keys | Sort-Object | Select-Object -First 5 | ForEach-Object { $_ + $(if ($names[$_] -gt 1) { " ($($names[$_]) processes)" } else { '' }) }) -join ', '
    if ($names.Count -gt 5) { $what += " and $($names.Count - 5) more" }
    $text = $(if ($action -eq 'end') { "End ${what}?`n`nAnything not saved in it will be lost." } else { "Pause ${what}?`n`nIt freezes until you resume it." })
    $script:pageAsk = @{ prompt = (Start-PairPrompt $text); action = $action; list = $list }
    $script:pageDone = @{ state = 'waiting' }
    Send-Text $ctx 200 '{"state":"waiting"}'
}

function Complete-PageAction([string]$action, $list) {
    $done = @(Stop-Targets ($list -join ',') 'the page on this PC' $action)
    $script:cacheAt = [datetime]::MinValue
    $ok = @($done | Where-Object { $_.ok })
    if ($ok.Count -and $action -notlike '*watch') {
        $verb = @{ end = 'Ended'; suspend = 'Paused'; resume = 'Resumed'; low = 'Set low priority'; normal = 'Set normal priority' }[$action]
        Add-Event 'kill' "$verb $(@($ok | ForEach-Object { $_.name } | Select-Object -Unique) -join ', ') on this PC"
    }
    return (ConvertTo-Json -InputObject @{ state = 'done'; results = $done } -Depth 3 -Compress)
}

# Carried out as soon as the person answered, also when the page was closed meanwhile.
function Test-PageAction {
    $a = $script:pageAsk
    if (-not $a -or -not $a.prompt.run.IsCompleted) { return }
    $script:pageAsk = $null
    $answer = 'noprompt'
    try { $answer = [string](@($a.prompt.ps.EndInvoke($a.prompt.run))[-1]) } catch { }
    $a.prompt.ps.Dispose()
    if ($answer -eq 'yes') { $script:pageDone = @{ state = 'done'; text = (Complete-PageAction $a.action $a.list) } }
    else { $script:pageDone = @{ state = $(if (@('no', 'timeout') -contains $answer) { 'no' } else { 'noprompt' }) } }
}

function Test-Local($req) {
    return [System.Net.IPAddress]::IsLoopback($req.RemoteEndPoint.Address) -and
        (@("localhost:$Port", "127.0.0.1:$Port") -contains $req.UserHostName)   # stops other names that point here
}

function Invoke-Web($ctx) {
    $req = $ctx.Request
    $path = $req.Url.AbsolutePath
    $empty = [Text.Encoding]::UTF8.GetBytes('{}')
    $ctx.Response.Headers['X-Content-Type-Options'] = 'nosniff'
    $ctx.Response.Headers['Cache-Control'] = 'no-store'
    if ($path -eq '/' -and $req.HttpMethod -eq 'GET') {
        # Kept ready: making it again each time left megabytes behind.
        if (-not $script:page) { $script:page = [Text.Encoding]::UTF8.GetBytes([IO.File]::ReadAllText((Join-Path $Root 'web.html'), [Text.Encoding]::UTF8).Replace('__TOKEN__', $WebToken)) }
        if ([IO.File]::Exists($OpenFile)) { Remove-Item -Path $OpenFile -Force -ErrorAction SilentlyContinue }
        if ($script:job -and $script:job.do -ceq 'open') { $script:job = $null }
        $ctx.Response.Headers['Content-Security-Policy'] = "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; font-src data:; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'"
        Send-Reply $ctx 200 $script:page 'text/html; charset=utf-8'
        return
    }
    if ($path -eq '/local/notice' -and $req.HttpMethod -eq 'GET' -and -not $req.Headers['Origin']) {
        Send-Text $ctx 200 (Get-NoticeText (Get-Query $req))
        return
    }
    # Only the page served above knows the token, and other sites cannot read that page.
    $origin = [string]$req.Headers['Origin']
    if ($req.Headers['X-Web'] -cne $WebToken -or ($origin -and @("http://localhost:$Port", "http://127.0.0.1:$Port") -notcontains $origin)) { Send-Reply $ctx 403 $empty; return }
    switch ("$($req.HttpMethod) $path") {
        'GET /local/state' {
            $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
            $left = 0
            try { $left = [int][math]::Max(0, [long]((Get-Content -Path $PairWindow -Raw).Trim() -split ' ')[0] - $now) } catch { }
            $phones = @($script:phones.Values | ForEach-Object { @{ id = $_.id; name = $_.name; via = $_.via; ip = $_.ip; ago = $now - $_.seen; old = $false } }) +
                @($script:oldPhones.Values | ForEach-Object { @{ id = ''; name = $_.name; via = $_.via; ip = $_.ip; ago = $now - $_.seen; old = $true } })
            $oldLeft = $(if (Test-OldOpen) { [int]($script:oldUntil - $now) } else { 0 })
            $events = @($script:events | Select-Object -Last 15)
            $readings = Get-Latest
            $places = Get-Addresses
            $state = @{ system = $script:system; drives = $script:drives; now = $readings; up = [long]($now - $Started); health = @(Get-Health $readings); pc = [Environment]::MachineName; lan = @($places.lan); ts = $places.ts; asking = [string]$(if ($script:pair -and $script:pair.prompt -and -not $script:pair.prompt.run.IsCompleted) { $script:pair.code }); phones = $phones; settings = Get-Settings; alerts = (Get-AlertBrief); events = $events; gaming = (Get-GameList); pairLeft = $left; oldLeft = $oldLeft; tls = $(if ($script:tlsFault) { 0 } else { $TlsPort }); setup = (Get-SetupState); use = (Get-Use); version = $Version }
            Send-Reply $ctx 200 ([Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $state -Depth 4 -Compress)))
        }
        'POST /local/setup' { Start-Setup $ctx (Get-Query $req) }
        'GET /local/processes' { Send-Programs $ctx $true }
        'GET /local/trends' { Send-Text $ctx 200 (Get-TrendText (Get-Have $req)) }
        'GET /local/alerts' { Send-Text $ctx 200 (Get-AlertText (Get-Have $req)) }
        'POST /local/alerts' { Send-Text $ctx (Set-Fewer (Get-Query $req)) '{}' }
        'POST /local/proc' { Start-PageAction $ctx ([string]$req.QueryString['a']) ([string]$req.QueryString['t']) }
        'GET /local/proc' { Test-PageAction; Send-Text $ctx 200 $(if ($script:pageDone.text) { $script:pageDone.text } else { '{"state":"' + $script:pageDone.state + '"}' }) }
        'GET /local/sensors' { Send-Sensors $ctx }
        'GET /local/history' {
            Send-Text $ctx 200 ('{"samples":' + (Get-HistoryText (Get-Since $req)) + ',"events":' + (Get-EventText) + ',"sessions":' + (Get-SessionText) + '}')
        }
        'POST /local/test' {
            $script:notice = @{ id = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds(); title = 'PC Monitor'; text = 'Test notice: notices are working.' }
            Send-Reply $ctx 200 $empty
        }
        'POST /local/games' { Send-Reply $ctx (Set-Games $req $null $true) $empty; Step-Trends; $script:cacheAt = [datetime]::MinValue }
        'POST /local/clear' { $script:events.Clear(); $script:samples.Clear(); $script:sessions.Clear(); Save-Games; Clear-Trends; Save-History; Send-Reply $ctx 200 $empty }
        'POST /local/settings' { Update-Settings { param($n) $req.QueryString[$n] } $true; Send-Reply $ctx 200 $empty }
        'POST /local/pair' {
            # Lets phones find this PC over Tailscale. The Yes/No box still appears.
            Set-Content -Path $PairWindow -Value "$([DateTimeOffset]::UtcNow.ToUnixTimeSeconds() + 600) ask" -Encoding ASCII
            $script:pairAfter = [datetime]::MinValue
            $script:prompts.Clear()
            $script:starts.Clear()
            Send-Reply $ctx 200 $empty
        }
        'POST /local/unpair' { Remove-AllPhones; Add-Event 'warn' 'All phones were removed on this PC'; Send-Reply $ctx 200 $empty }
        'POST /local/remove' { Send-Reply $ctx $(if (Remove-Phone ([string]$req.QueryString['id'])) { 200 } else { 404 }) $empty }
        'POST /local/rename' {
            $phone = $script:phones[[string]$req.QueryString['id']]
            $name = (([string]$req.QueryString['name']) -replace '[^A-Za-z0-9 ._+-]', '').Trim()
            if ($name.Length -gt 40) { $name = $name.Substring(0, 40) }
            if (-not $phone -or -not $name) { Send-Reply $ctx 404 $empty; return }
            $phone.name = $name
            Save-Phones
            Send-Reply $ctx 200 $empty
        }
        'POST /local/finish' { if ($OldKey) { Close-Old; Add-Event 'ok' 'Only encrypted connections are accepted now' }; Send-Reply $ctx 200 $empty }
        default { Send-Reply $ctx 404 $empty }
    }
}

function Send-Text($ctx, [int]$code, [string]$text) { Send-Reply $ctx $code ([Text.Encoding]::UTF8.GetBytes($text)) }

function Send-Reply($ctx, [int]$code, [byte[]]$bytes, [string]$type = 'application/json; charset=utf-8') {
    $ctx.Response.StatusCode = $code
    $ctx.Response.ContentType = $type
    # Sensor and process lists shrink to a fraction of their size, which matters on mobile data.
    if ($bytes.Length -gt 1400 -and [string]$ctx.Request.Headers['Accept-Encoding'] -match 'gzip') {
        $packed = New-Object System.IO.MemoryStream
        $zip = New-Object System.IO.Compression.GZipStream($packed, [System.IO.Compression.CompressionLevel]::Fastest, $true)
        $zip.Write($bytes, 0, $bytes.Length)
        $zip.Dispose()
        $bytes = $packed.ToArray()
        $ctx.Response.Headers['Content-Encoding'] = 'gzip'
    }
    # Sent in the background: a phone that walked away must not hold up the others.
    $ctx.Response.Close($bytes, $false)
}

$before = @()
try {
    $saved = Get-Content -Path $HistoryFile -Raw -Encoding UTF8 | ConvertFrom-Json
    $before = @($saved.samples | Where-Object { $_ -and $_.t })
    foreach ($x in $before) { [void]$script:samples.Add((New-Sample ([long]$x.t) $x)) }
    foreach ($x in @($saved.events)) { if ($x) { [void]$script:events.Add($x) } }
} catch { }

# Tailscale is optional. A phone cannot list Tailscale devices, so while the pairing window is open this PC
# calls the Android phones on the tailnet, and an app that is searching hears it.
$TailscaleExe = Join-Path ([string]$env:ProgramFiles) 'Tailscale\tailscale.exe'
$Announce = {
    param($window, $exe, $name)
    while ($true) {
        Start-Sleep -Seconds 3
        try {
            if ([DateTimeOffset]::UtcNow.ToUnixTimeSeconds() -ge [long]((Get-Content -Path $window -Raw -ErrorAction Stop).Trim() -split ' ')[0]) { return }
            $status = (& $exe status --json | Out-String) | ConvertFrom-Json
            foreach ($peer in @($status.Peer.PSObject.Properties | ForEach-Object { $_.Value })) {
                if ($peer.OS -ne 'android' -or -not $peer.Online) { continue }
                $ip = @($peer.TailscaleIPs | Where-Object { $_ -like '100.*' })[0]
                if (-not $ip) { continue }
                $client = New-Object System.Net.Sockets.TcpClient
                try {
                    if ($client.ConnectAsync($ip, 8087).Wait(1500)) {
                        $bytes = [Text.Encoding]::UTF8.GetBytes("PCMONITOR $name`n")
                        $client.GetStream().Write($bytes, 0, $bytes.Length)
                    }
                } catch { } finally { $client.Close() }
            }
        } catch { if (-not (Test-Path $window)) { return } }
    }
}
$script:announcer = $null
function Step-Announcer {
    if ($script:announcer -and $script:announcer.run.IsCompleted) { $script:announcer.ps.Dispose(); $script:announcer = $null }
    if ($script:announcer -or -not [IO.File]::Exists($PairWindow) -or -not [IO.File]::Exists($TailscaleExe)) { return }
    try { if ((Get-Seconds) -ge [long]([IO.File]::ReadAllText($PairWindow).Trim() -split ' ')[0]) { return } } catch { return }
    $ps = [PowerShell]::Create()
    [void]$ps.AddScript($Announce).AddArgument($PairWindow).AddArgument($TailscaleExe).AddArgument([Environment]::MachineName)
    $script:announcer = @{ ps = $ps; run = $ps.BeginInvoke() }
}

try { Open-PhoneStore } catch {
    # A damaged list must not stop the helper. The file is kept aside and the phones pair again.
    $script:phones = @{}
    try { Move-Item -Path $PhoneFile -Destination "$PhoneFile.bad" -Force } catch { }
    Add-Event 'warn' 'The list of phones could not be read. Pair your phones again.'
}
try { Test-Phones } catch { Add-Event 'warn' "The list of phones could not be saved: $($_.Exception.Message)" }
try { $known = Open-Trends } catch { $known = $true }
try { Open-Games } catch { try { Move-Item -Path $GameFile -Destination "$GameFile.bad" -Force } catch { } }
# The first start of version 18: it learns from what version 17 kept.
if (-not $known) {
    foreach ($x in $before) { try { Add-Trend ([long]$x.t) $x $true } catch { } }
    foreach ($x in $script:sessions) { Add-Play $x }
}
$before = $null
# The settings page never needs the network. Port 8086 is open to it only while older apps are still accepted.
function Start-Listener([bool]$encrypted) {
    $l = New-Object System.Net.HttpListener
    if (Test-OldOpen) { $l.Prefixes.Add("http://+:$Port/") }
    else { $l.Prefixes.Add("http://localhost:$Port/"); $l.Prefixes.Add("http://127.0.0.1:$Port/") }
    if ($encrypted) { $l.Prefixes.Add("https://+:$TlsPort/") }
    $l.Start()
    return $l
}
$listener = $null
if (-not $script:tlsFault) {
    # Right after Windows starts, its web service may need a moment.
    for ($i = 0; $i -lt 5 -and -not $listener; $i++) {
        try { $listener = Start-Listener $true } catch { $fault = $_.Exception.GetBaseException().Message; Start-Sleep -Seconds 3 }
    }
    # Pairing is never offered without encryption, but the settings page still opens and says what is wrong.
    if (-not $listener) { $script:tlsFault = $fault }
}
if (-not $listener) { $listener = Start-Listener $false }
if ($script:tlsFault) { Add-Event 'warn' "The encrypted connection is not ready: $($script:tlsFault)" }
$utf8 = New-Object System.Text.UTF8Encoding($false)
# Everything after the helper has started.
function Step-Probe {
    $probe = Get-Latest
    if ($null -ne $probe.gpu) { [void]$script:gpuProbe.Add([double]$probe.gpu) }
    if ((Get-Date) -ge $script:nextSample) {
        $script:nextSample = (Get-Date).AddSeconds($SampleSeconds)
        $r = $probe.Clone()
        if ($script:gpuProbe.Count) { $r.gpu = [math]::Round(($script:gpuProbe | Measure-Object -Average).Average, 1); $script:gpuProbe.Clear() }
        Add-Sample $r
    }
    Test-Games $probe
}

function Invoke-Request($ctx) {
    $req = $ctx.Request
    if (-not (Test-Allowed (Get-From $req))) { Send-Reply $ctx 403 ($utf8.GetBytes('{}')); return }
    if ((Test-Local $req) -and ($req.Url.AbsolutePath -eq '/' -or $req.Url.AbsolutePath -like '/local/*')) {
        try { Invoke-Web $ctx } catch { Send-Reply $ctx 502 ($utf8.GetBytes('{}')) }
        return
    }
    $path = $req.Url.AbsolutePath
    $phone = $null
    $signedText = "$($req.HttpMethod)`n$($req.RawUrl)"
    $isKill = $req.HttpMethod -eq 'POST' -and @('/kill', '/proc', '/power', '/settings', '/forget', '/games', '/alerts') -contains $path
    if (Test-Secure $req) {
        if ($path -eq '/hello' -and $req.HttpMethod -eq 'GET') {
            if ($req.Headers['Origin']) { Send-Text $ctx 404 '{}' }
            else { Send-Text $ctx 200 (ConvertTo-Json -InputObject @{ app = 'pcmonitor'; name = [Environment]::MachineName } -Compress) }
            return
        }
        if ($path -like '/pair/*' -or ($path -eq '/move' -and $req.HttpMethod -eq 'POST')) {
            try { if ($path -eq '/move') { Invoke-Move $ctx } else { Invoke-Pair $ctx } } catch { Send-Text $ctx 502 '{}' }
            return
        }
        if ($req.HttpMethod -ne 'GET' -and -not $isKill) { Send-Text $ctx 405 '{}'; return }
        $id = [string]$req.Headers['X-Phone']
        $phone = $script:phones[$id]
        if (-not $phone) { Send-Text $ctx 401 '{"why":"unknown-phone"}'; return }
        $why = Test-Signed ([Convert]::FromBase64String($phone.key)) "$signedText`n$id" $req.Headers['X-Time'] $req.Headers['X-Nonce'] $req.Headers['X-Sig']
        if ($why) { Send-Text $ctx 401 ('{"why":"' + $why + '"}'); return }
    } else {
        # Not encrypted: only apps older than 16.5, only for a limited time, and never to add a phone.
        if (-not (Test-OldOpen)) { Send-Text $ctx 403 '{}'; return }
        if ($path -eq '/hello') {
            $n = [string]$req.QueryString['n']
            if ($n -cnotmatch '^[0-9a-f]{32}$' -or $req.Headers['Origin']) { Send-Text $ctx 404 '{}' }
            else { Send-Text $ctx 200 (Get-Hello $n $req.LocalEndPoint.Address) }
            return
        }
        if ($path -like '/pair/*' -or $path -eq '/forget') { Send-Text $ctx 404 '{}'; return }
        if ($req.HttpMethod -ne 'GET' -and -not $isKill) { Send-Text $ctx 405 '{}'; return }
        if (Test-Signed ([Text.Encoding]::UTF8.GetBytes($OldKey)) $signedText $req.Headers['X-Time'] $req.Headers['X-Nonce'] $req.Headers['X-Sig']) { Send-Text $ctx 401 '{}'; return }
    }
    # The list of used nonces is lost on restart, so refuse control requests signed before this run.
    if ($isKill -and [long]$req.Headers['X-Time'] -lt $Started) { Send-Text $ctx 401 '{"why":"repeat"}'; return }
    # Who asked: the name for people to read, and in kill.log also the id and address.
    $from = (Get-From $req).ToString()
    $who = $(if ($phone) { $phone.name } else { $from })
    if ($phone) { $from = "$from phone=$($phone.id) ($($phone.name))" }
    try {
        Set-Phone $req $phone
        switch ($req.Url.AbsolutePath) {
            '/settings'  {
                if ($isKill) { Update-Settings { param($n) $req.QueryString[$n] } $false }
                Send-Reply $ctx 200 ($utf8.GetBytes((ConvertTo-Json -InputObject (Get-Settings) -Compress)))
            }
            '/processes' { Send-Programs $ctx ([bool]$phone) }
            # What is in here says when someone is at home and what they play, so only for a paired phone.
            '/trends'    { if ($phone) { Send-Text $ctx 200 (Get-TrendText (Get-Have $req)) } else { Send-Text $ctx 403 '{}' } }
            '/alerts'    {
                if (-not $phone) { Send-Text $ctx 403 '{}' }
                elseif ($isKill) { Send-Text $ctx (Set-Fewer (Get-Query $req)) '{}' }
                else { Send-Text $ctx 200 (Get-AlertText (Get-Have $req)) }
            }
            '/sensors'   { Send-Sensors $ctx }
            '/summary'   {
                $last = 'null'
                if ($script:samples.Count) { $last = $script:samples[$script:samples.Count - 1].text }
                $recent = ConvertTo-Json -InputObject @($script:events | Select-Object -Last 20) -Depth 4 -Compress
                Send-Text $ctx 200 ('{"sample":' + $last + ',"events":' + $recent + '}')
            }
            '/history'   {
                # Play times go only to a paired phone, never over the old connection without encryption.
                $played = $(if ($phone -and (Test-GamesOn)) { Get-SessionText } else { '[]' })
                Send-Text $ctx 200 ('{"every":' + $SampleSeconds + ',"alerts":' + $(if ($Config.telegramToken) { 'true' } else { 'false' }) + ',"samples":' + (Get-HistoryText (Get-Since $req)) + ',"events":' + (Get-EventText) + ',"sessions":' + $played + '}')
            }
            { $_ -eq '/kill' -or $_ -eq '/proc' } {
                if (-not $isKill) { Send-Reply $ctx 405 ($utf8.GetBytes('{}')); break }
                $action = 'end'
                if ($_ -eq '/proc') { $action = [string]$req.QueryString['a'] }
                if (@('end', 'suspend', 'resume', 'low', 'normal', 'watch', 'unwatch') -notcontains $action) { Send-Reply $ctx 404 ($utf8.GetBytes('{}')); break }
                if (-not $Config.allowEnd -and $action -notlike '*watch') { Send-Reply $ctx 403 ($utf8.GetBytes('{}')); break }
                $done = @(Stop-Targets $req.QueryString['t'] $from $action)
                $script:cacheAt = [datetime]::MinValue
                Send-Reply $ctx 200 ($utf8.GetBytes((ConvertTo-Json -InputObject @{ results = $done } -Depth 3 -Compress)))
                $ok = @($done | Where-Object { $_.ok })
                if ($ok.Count -and $action -notlike '*watch') {
                    $names = ($ok | Group-Object { $_.name } | ForEach-Object { $_.Name + $(if ($_.Count -gt 1) { " x$($_.Count)" } else { '' }) }) -join ', '
                    $verb = @{ end = 'Ended'; suspend = 'Paused'; resume = 'Resumed'; low = 'Set low priority'; normal = 'Set normal priority' }[$action]
                    Add-Event 'kill' "$verb from phone ($who): $names"
                    Save-History
                }
            }
            '/games'     {
                if (-not $isKill) {
                    if ($phone) { Send-Text $ctx 200 (ConvertTo-Json -InputObject (Get-GameList) -Depth 4 -Compress) } else { Send-Text $ctx 403 '{}' }
                    break
                }
                Send-Text $ctx (Set-Games $req $phone $false) '{}'
                Step-Trends
                $script:cacheAt = [datetime]::MinValue
            }
            '/power'     {
                if (-not $isKill) { Send-Reply $ctx 405 ($utf8.GetBytes('{}')); break }
                if (-not $Config.allowPower -and $req.QueryString['a'] -ne 'cancel') { Send-Reply $ctx 403 ($utf8.GetBytes('{}')); break }
                if ($req.QueryString['when'] -eq 'render') { Send-Reply $ctx 404 ($utf8.GetBytes('{}')); break }
                $ok = Set-Power $req.QueryString['a'] $from $(if ($phone) { $phone.id } else { '' })
                $script:cacheAt = [datetime]::MinValue
                Send-Reply $ctx $(if ($ok) { 200 } else { 404 }) ($utf8.GetBytes('{}'))
            }
            '/forget'    {
                if (-not $isKill) { Send-Text $ctx 405 '{}'; break }
                $script:phones.Remove($phone.id)
                if ($script:power -and $script:power.by -eq $phone.id) { $script:power = $null }
                Save-Phones
                Add-Event 'warn' "$who was disconnected on the phone"
                Send-Text $ctx 200 '{}'
            }
            default      { Send-Reply $ctx 404 ($utf8.GetBytes('{}')) }
        }
    } catch {
        Send-Reply $ctx 502 ($utf8.GetBytes('{}'))
    }
}

foreach ($name in 'sensors', 'queries', 'slow') { Open-Lane $name }
Start-Programs   # so that the first phone does not wait for Windows
try {
    $where = ([IO.File]::ReadAllText($OpenFile)).Trim()
    if (((Get-Date) - (Get-Item $OpenFile).LastWriteTime).TotalMinutes -lt 3) { Add-Job 'open'; $script:job.where = $where }
} catch { }
Add-Mark
$nextMark = (Get-Date).AddMinutes(1)
$tidyAt = (Get-Date).AddMinutes(1)
$pending = $null
$script:nextSample = Get-Date
$nextSave = (Get-Date).AddMinutes(5)
$nextProbe = Get-Date
$nextNudge = Get-Date
$nextUsage = (Get-Date).AddSeconds(5)
$lastFault = ''
while ($listener.IsListening) {
    try {
        if ($script:power -and (Get-Date) -ge $script:power.at) {
            $a = $script:power.a
            $script:power = $null
            Invoke-Power $a
        }
        Step-Lanes
        Test-Parked
        Test-PageAction
        Step-Setup
        # Graphics load swings from second to second, so each 30 s sample is the average of several readings.
        if ((Get-Date) -ge $nextProbe) {
            $nextProbe = (Get-Date).AddSeconds(5)
            Test-Watched
            Test-Phones
            Test-Digest
            Start-Facts
            Step-Announcer
            if ((Get-Date) -ge $nextNudge) { $nextNudge = (Get-Date).AddSeconds(20); Send-Nudge }
            # Steps on with the answer. A reading that hangs still leaves a gap in the graphs instead of stopping them.
            if ($script:probeDue -and ((Get-Date) - $script:sensorAt).TotalSeconds -gt 20) { Step-Probe }
            $script:probeDue = $true
            Start-Sensors
        }
        if ((Get-Date) -ge $nextUsage) { $nextUsage = (Get-Date).AddSeconds(60); Start-Work 'queries' 'Read-Usage' @{} { param($answer) Add-Usage $answer } }
        if ((Get-Date) -ge $nextMark) { $nextMark = (Get-Date).AddMinutes(1); Add-Mark }
        if ((Get-Date) -ge $tidyAt) {
            # Once: reading the history and compiling left much behind that is never needed again.
            $tidyAt = [datetime]::MaxValue
            [Runtime.GCSettings]::LargeObjectHeapCompactionMode = 'CompactOnce'
            [GC]::Collect()
        }
        if ($script:saveDue) { Save-Trends }
        if ((Get-Date) -ge $nextSave) { $nextSave = (Get-Date).AddMinutes(5); Save-History }
    } catch {
        # Reported once per message. The waiting request is left alone.
        if ($_.Exception.Message -ne $lastFault) { $lastFault = $_.Exception.Message; Add-Event 'warn' "Background task failed: $lastFault" }
    }
    try {
        if (-not $pending) { $pending = $listener.GetContextAsync() }
        # Wakes for a request and for an answer from a lane, whichever comes first.
        $wait = @(([IAsyncResult]$pending).AsyncWaitHandle) + @(foreach ($l in $script:lanes.Values) { if ($l.run) { $l.run.AsyncWaitHandle } })
        if (-not $pending.IsCompleted) { [void][Threading.WaitHandle]::WaitAny([Threading.WaitHandle[]]$wait, 1000) }
        if ($pending.IsCompleted) {
            $ctx = $pending.Result
            $pending = $null
            Invoke-Request $ctx
        }
    } catch {
        if ($pending -and $pending.IsCompleted) { $pending = $null }
        Start-Sleep -Milliseconds 200
    }
}
