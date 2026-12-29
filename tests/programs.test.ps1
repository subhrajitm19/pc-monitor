# The fast list of programs (native.cs) against the slower one of version 18, and what the tray program can be made to do.
# Windows is not here: the fast way reads a made-up answer of Windows from memory, in the form that 64-bit Windows uses, and
# the slower way gets the same programs through a made-up Get-CimInstance. The real calls are not tested here.
# pwsh -NoProfile -File tests/programs.test.ps1
$ErrorActionPreference = 'Stop'
$helper = Join-Path $PSScriptRoot '../pc-helper'
. (Join-Path $helper 'readers.ps1')
$script:bad = 0; $script:good = 0
function Check([string]$what, [bool]$ok, $seen = '') { if ($ok) { $script:good++ } else { $script:bad++; Write-Host "FAILED: $what $seen" -ForegroundColor Red } }
# Windows PowerShell 5.1 compiles C# 5.
Add-Type -Path (Join-Path $helper 'native.cs') -CompilerOptions '/langversion:5'

# --- The programs: @{ id; name; parent; cmd; started seconds ago; cpu percent of one core; ... } ---
$now = [datetime]::UtcNow; $cores = [Environment]::ProcessorCount; $seconds = 5.0
function Add-One($id, $name, $parent, $cmd, $age, $load, $mem, $threads, $io, $prio) { @{ id = $id; name = $name; parent = $parent; cmd = $cmd; born = $now.AddSeconds(-$age); load = $load; mem = [long]$mem; threads = $threads; io = [long]$io; prio = $prio } }
$all = @(
    (Add-One 4 'System' 0 '' 90000 100 131072 200 40960 8)
    (Add-One 700 'svchost.exe' 4 '' 89990 10 5242880 12 0 8)
    (Add-One 5120 'explorer.exe' 9999 'C:\Windows\Explorer.EXE' 80000 0 99614720 90 0 8)
    (Add-One 6100 'python.exe' 5120 '"C:\Py thon\python.exe" "D:\my work\Train Model.py" --key SECRET123' 600 (40 * $cores) 734003200 40 1048576 6)
    (Add-One 6101 'python.exe' 6100 'python tool.py' 60 20 20971520 4 0 8)
    (Add-One 6200 'Game "x" & Co.exe' 5120 'game.exe -token=abc' 1000 30 2147483648 60 52428800 8)
    (Add-One 6300 "Caf$([char]0xE9) <b>.exe" 5120 '' 1000 0 1048576 1 0 4)
    (Add-One 6400 'no.extension' 5120 'x --file=C:\a\b.py' 1000 5 1048576 1 0 8)
)
# More programs than ever, to compare the time.
$many = $all + @(for ($i = 0; $i -lt 292; $i++) { Add-One (10000 + $i * 4) "program$($i % 90).exe" 5120 "C:\Programs\program$i.exe --some long --command line" (100 + $i) ($i % 7) (1000000 * $i) 9 ($i * 1000) 8 })

function New-Buffer($list, [double]$part) {
    # $part: which share of the last seconds has passed. The first look has 0, the second 1.
    $size = $list.Count * 256 + 65536; $data = [Runtime.InteropServices.Marshal]::AllocHGlobal($size); $m = [Runtime.InteropServices.Marshal]
    $m::Copy((New-Object byte[] $size), 0, $data, $size)
    $text = $list.Count * 256
    for ($i = 0; $i -lt $list.Count; $i++) {
        $x = $list[$i]; $p = [IntPtr]::new($data.ToInt64() + $i * 256); $name = [Text.Encoding]::Unicode.GetBytes($x.name)
        $m::WriteInt32($p, 0, $(if ($i -eq $list.Count - 1) { 0 } else { 256 })); $m::WriteInt32($p, 4, $x.threads); $m::WriteInt64($p, 8, $x.mem)
        $m::WriteInt64($p, 32, $x.born.ToFileTimeUtc())
        $ticks = [long](1e9 + $x.load / 100 * $seconds * $part * 1e7); $m::WriteInt64($p, 40, $ticks - 400); $m::WriteInt64($p, 48, 400)
        $m::WriteInt16($p, 56, [int16]$name.Length); $m::WriteInt16($p, 58, [int16]$name.Length)
        $m::WriteInt64($p, 64, $data.ToInt64() + $text); $m::Copy($name, 0, [IntPtr]::new($data.ToInt64() + $text), $name.Length); $text += $name.Length
        $m::WriteInt32($p, 72, $x.prio); $m::WriteInt64($p, 80, $x.id); $m::WriteInt64($p, 88, $x.parent)
        $bytes = [long](5000 + $x.io * $seconds * $part); $m::WriteInt64($p, 232, $bytes - 1000); $m::WriteInt64($p, 240, 1000); $m::WriteInt64($p, 248, 777777)
    }
    return @{ data = $data; size = $size }
}
$fakeLoads = @{ 6200 = @('3D', 40.24), @('3D', 20), @('Copy', 5), @('VideoDecode', 70.5); 6100 = @(, @('Compute_0', 99.96)) }; $fakeMemory = @{ 6200 = 1GB, 512MB; 6100 = @(3GB) }
function Get-CimInstance([string]$ClassName, [string[]]$Property) {
    switch ($ClassName) {
        'Win32_OperatingSystem' { [pscustomobject]@{ LastBootUpTime = (Get-Date).AddHours(-1); Caption = 'Test' } }
        'Win32_Process' { foreach ($x in $script:list) { [pscustomobject]@{ ProcessId = [uint32]$x.id; ParentProcessId = [uint32]$x.parent; Name = $x.name; CommandLine = $x.cmd; CreationDate = $x.born.ToLocalTime(); Priority = [uint32]$x.prio } } }
        'Win32_PerfFormattedData_PerfProc_Process' {
            [pscustomobject]@{ Name = 'Idle'; IDProcess = 0 }; $seen = @{}
            foreach ($x in $script:list) {
                $n = $x.name -replace '\.exe$', ''; $seen[$n] = 1 + [int]$seen[$n]
                [pscustomobject]@{ Name = $n + $(if ($seen[$n] -gt 1) { "#$($seen[$n] - 1)" }); IDProcess = [uint32]$x.id; PercentProcessorTime = [uint64]$x.load; WorkingSetPrivate = [uint64]$x.mem; ThreadCount = [uint32]$x.threads; IODataBytesPersec = [uint64]$x.io; ElapsedTime = [uint64][math]::Floor(($now - $x.born).TotalSeconds) }
            }
            [pscustomobject]@{ Name = '_Total'; IDProcess = 0 }
        }
        'Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine' { foreach ($id in $fakeLoads.Keys) { $i = 0; foreach ($e in $fakeLoads[$id]) { [pscustomobject]@{ Name = "pid_${id}_luid_0x0_0xB2F1_phys_0_eng_$($i)_engtype_$($e[0])"; UtilizationPercentage = $e[1] }; $i++ } } }
        'Win32_PerfFormattedData_GPUPerformanceCounters_GPUProcessMemory' { foreach ($id in $fakeMemory.Keys) { foreach ($v in $fakeMemory[$id]) { [pscustomobject]@{ Name = "pid_${id}_luid_0x0_0xB2F1_phys_0"; DedicatedUsage = $v } } } }
    }
}
function Get-Connections { return $null }
function New-Pairs { return , (New-Object 'System.Collections.Generic.List[System.Collections.Generic.KeyValuePair[string,double]]') }
$a = New-Pairs; $b = New-Pairs
foreach ($e in Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine) { $a.Add([Collections.Generic.KeyValuePair[string, double]]::new($e.Name, $e.UtilizationPercentage)) }
foreach ($e in Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUProcessMemory) { $b.Add([Collections.Generic.KeyValuePair[string, double]]::new($e.Name, $e.DedicatedUsage)) }
$a.Add([Collections.Generic.KeyValuePair[string, double]]::new('pid_x_engtype_3D', 9)); $a.Add([Collections.Generic.KeyValuePair[string, double]]::new('_Total', 9))
$gpu = [Pcm.Native]::Sum($a, $b)

function Get-Start($x) { return ([DateTimeOffset]$x.born).ToUnixTimeMilliseconds() }
$watched = @{ "6100-$(Get-Start $all[3])" = 'python' }; $paused = @{ "6200-$(Get-Start $all[5])" = $true }
function Get-Fast($list) {
    $one = New-Buffer $list 0; $two = New-Buffer $list 1
    try {
        $old = New-Object 'System.Collections.Generic.Dictionary[string,long[]]'; $work = New-Object 'System.Collections.Generic.Dictionary[string,string]'
        foreach ($p in [Pcm.Native]::Parse($one.data, $one.size)) { $old["$($p.Id)-$($p.Created)"] = [long[]]@($p.Cpu, $p.Io); $work["$($p.Id)-$($p.Created)"] = [Pcm.Native]::WorkFile(($list | Where-Object { $_.id -eq $p.Id }).cmd) }
        $clock = [Diagnostics.Stopwatch]::StartNew()
        for ($i = 0; $i -lt 5; $i++) { $text = [Pcm.Native]::Write([Pcm.Native]::Parse($two.data, $two.size), $old, $seconds, $now.ToFileTimeUtc(), $work, $WindowsPrograms, [string[]]@($watched.Keys), [string[]]@($paused.Keys), $gpu, $null, 6400, $cores) }
        return @{ list = @($text | ConvertFrom-Json); ms = $clock.Elapsed.TotalMilliseconds / 5 }
    } finally { [Runtime.InteropServices.Marshal]::FreeHGlobal($one.data); [Runtime.InteropServices.Marshal]::FreeHGlobal($two.data) }
}
function Get-Slow($list) {
    $script:list = $list; $clock = [Diagnostics.Stopwatch]::StartNew()
    for ($i = 0; $i -lt 5; $i++) { $text = Read-ProcessJson $watched $paused }
    return @{ list = @(($text | ConvertFrom-Json).processes); ms = $clock.Elapsed.TotalMilliseconds / 5 }
}
$fast = Get-Fast $all; $slow = Get-Slow $all
Check 'as many programs' ($fast.list.Count -eq $all.Count -and $slow.list.Count -eq $all.Count) "$($fast.list.Count) $($slow.list.Count)"
foreach ($s in $slow.list) {
    $f = @($fast.list | Where-Object { $_.pid -eq $s.pid })[0]
    Check "the same fields for $($s.name)" ((@($s.PSObject.Properties.Name | Sort-Object) -join ' ') -eq (@($f.PSObject.Properties.Name | Sort-Object) -join ' '))
    foreach ($n in $s.PSObject.Properties.Name) {
        if ($n -eq 'self') { continue }   # the made-up list does not hold this test
        $same = $(if ($n -in 'cpu', 'io', 'up', 'gpu') { [math]::Abs($s.$n - $f.$n) -le [math]::Max(0.11, 0.001 * $s.$n) } else { "$($s.$n)" -ceq "$($f.$n)" })
        Check "$($s.name): $n" $same "18 says '$($s.$n)', 19 says '$($f.$n)'"
    }
}
Check 'itself is marked' (@($fast.list | Where-Object { $_.self }).pid -eq 6400)
Check 'watched, paused, low' ($fast.list[3].watched -and $fast.list[5].paused -and $fast.list[3].low -and -not $fast.list[0].watched)
Check 'nothing of a command line but the script' (($fast.list | ConvertTo-Json) -notmatch 'SECRET|token|--' -and $fast.list[3].file -ceq 'Train Model.py')
foreach ($c in '"a b.py"', 'x "C:\q\a b.PY" y', 'python a.py b.py', 'a.pyc', 'x=a.py', '/x/y=z.py k', 'x"a.py', '', '"open.py', "tab`ta.py") { Check "script in <$c>" ([Pcm.Native]::WorkFile($c) -ceq (Get-WorkFile $c)) "$([Pcm.Native]::WorkFile($c)) | $(Get-WorkFile $c)" }
$cut = New-Buffer $all 0
try { $said = ''; try { [void][Pcm.Native]::Parse($cut.data, 300) } catch { $said = 'refused' }; Check 'a cut-off list is refused' ($said -eq 'refused') } finally { [Runtime.InteropServices.Marshal]::FreeHGlobal($cut.data) }
# Here the calls themselves do not exist, so the slower way must answer, and after three faults it stays with that.
$script:list = $all; $Root = (Resolve-Path $helper).Path
foreach ($i in 1..4) { $r = Read-Programs $watched $paused; Check "fallback $i" (@(($r.text | ConvertFrom-Json).processes).Count -eq $all.Count -and $r.memory -gt 0) }
Check 'stays with the slower way' ($script:nativeFaults -eq 3 -and -not (Test-Native))
$f = Get-Fast $many; $s = Get-Slow $many
Write-Host ("  300 programs, only the work after Windows has answered (simulated, PowerShell 7 on Linux): 18 {0:n0} ms, 19 {1:n1} ms" -f $s.ms, $f.ms)

# --- The tray program: its functions as they are, with the commands caught ---
$tray = [Management.Automation.Language.Parser]::ParseFile((Join-Path $helper 'notify.ps1'), [ref]$null, [ref]$null)
foreach ($x in $tray.FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] }, $true)) { . ([scriptblock]::Create($x.Extent.Text)) }
. ([scriptblock]::Create($tray.Find({ param($n) $n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$Places' }, $true).Extent.Text))
$script:ran = @(); function Start-Process([string]$FilePath, $ArgumentList, $WindowStyle, [switch]$PassThru) { $script:ran += "$FilePath|$ArgumentList"; if ($script:noWinget -and $FilePath -eq 'winget') { throw 'not found' }; return @{ HasExited = $false } }
$page = 'http://localhost:8086/'; $OwnSession = 1; $script:did = [long]0
function Send-Job($job) { $script:ran = @(); $script:install = $null; $script:said = ''; try { $null = Start-Asked $job } catch { }; return , $script:ran }
$winget = 'winget|install --exact --id namazso.PawnIO --source winget --accept-package-agreements --accept-source-agreements'
$r = Send-Job ([pscustomobject]@{ id = 1; do = 'pawnio'; at = '; calc'; session = 1; package = 'Evil.App' }); Check 'PawnIO with one fixed command' ($r.Count -eq 1 -and $r[0] -ceq $winget -and $script:said -eq '?take=1') "$r"
$r = Send-Job ([pscustomobject]@{ id = 1; do = 'pawnio'; session = 1 }); Check 'once for each question' ($r.Count -eq 0)
foreach ($do in 'PawnIO', 'pawnio ; calc', 'pawnio2', 'install Evil.App', 'cmd', '', 'open ', $null, @('pawnio', 'x')) { $r = Send-Job ([pscustomobject]@{ id = 99; do = $do; at = 'overview'; session = 1 }); Check "refused: <$do>" ($r.Count -eq 0) "$r" }
foreach ($id in '1; calc', -5, 0, '') { $r = Send-Job ([pscustomobject]@{ id = $id; do = 'pawnio'; session = 1 }); Check "refused id: <$id>" ($r.Count -eq 0) "$r" }
$r = Send-Job ([pscustomobject]@{ id = 5; do = 'pawnio'; session = 2 }); Check 'for another signed-in person' ($r.Count -eq 0)
$r = Send-Job ([pscustomobject]@{ id = 6; do = 'open'; at = 'troubleshoot'; session = -1 }); Check 'the page' ($r[0] -ceq 'http://localhost:8086/#options-troubleshoot|') "$r"
$r = Send-Job ([pscustomobject]@{ id = 7; do = 'open'; at = '../../x & calc'; session = 1 }); Check 'only known places' ($r[0] -ceq 'http://localhost:8086/|') "$r"
$script:noWinget = $true; $r = Send-Job ([pscustomobject]@{ id = 8; do = 'pawnio'; session = 1 }); Check 'no winget is said' ($script:said -ceq '?take=8&end=8&how=nowinget') $script:said
$text = [IO.File]::ReadAllText((Join-Path $helper 'notify.ps1')); Check 'no other way to run something' (([regex]::Matches($text, 'Start-Process').Count -eq 5) -and $text -notmatch 'Invoke-Expression|\biex\b|\[scriptblock\]|cmd\.exe|&\s*\$')

# --- Networks: the name comes from outside ---
Check 'a name without control characters, cut' ((Get-NetworkName "Home`r`nClick Yes$([char]0x202E)x") -ceq 'Home  Click Yes x' -and (Get-NetworkName ('a' * 99)).Length -eq 43 -and (Get-NetworkName "`n") -eq 'this network')
$script:net = @(@{ id = 'A'; index = 3; raw = 'Home'; name = 'Home' }); $script:set = @()
function Get-PublicNetworks { return $script:net }
function Set-NetConnectionProfile { [CmdletBinding()] param($InterfaceIndex, $NetworkCategory) $script:set += "$InterfaceIndex $NetworkCategory"; if ($script:policy) { throw 'policy' }; $script:net = @() }
Check 'the network that was named' ((Set-NetworkPrivate @{ id = 'A'; index = 3; raw = 'Home' }).state -eq 'done' -and "$script:set" -eq '3 Private')
$script:net = @(@{ id = 'B'; index = 3; raw = 'Cafe'; name = 'Cafe' }); $script:set = @()
Check 'not another one on the same adapter' ((Set-NetworkPrivate @{ id = 'A'; index = 3; raw = 'Home' }).state -eq 'gone' -and $script:set.Count -eq 0)
$script:policy = $true; Check 'refused by Windows' ((Set-NetworkPrivate @{ id = 'B'; index = 3; raw = 'Cafe' }).state -eq 'refused')
Write-Host "$script:good passed, $script:bad failed"
if ($script:bad) { exit 1 }
