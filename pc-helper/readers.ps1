# Everything that asks Windows something that can take long. agent.ps1 runs these functions beside its main loop, so that a
# phone or the page on this PC never waits behind them. The functions share nothing with the helper: they get what they
# need and return an answer. $Root is the helper's folder.

function ConvertTo-Hex([byte[]]$bytes) { return -join ($bytes | ForEach-Object { $_.ToString('x2') }) }
function Get-Sha256Hex([byte[]]$bytes) { return ConvertTo-Hex ([System.Security.Cryptography.SHA256]::Create().ComputeHash($bytes)) }

# Which script or scene a process is working on. Only the file name is sent, never the
# full command line, because command lines can hold passwords and API keys.
function Get-WorkFile([string]$commandLine) {
    # One quoted path, or one unbroken word, ending in .py. Nothing around it is kept.
    if ($commandLine -match '(?:"([^"]+\.py)"|(?<![^\s])([^\s"]+\.py)(?![^\s]))') {
        $path = if ($Matches[1]) { $Matches[1] } else { $Matches[2] }
        return ($path -split '[\\/=]')[-1]
    }
    return ''
}

function Get-StartMs($w) {
    if (-not $w.CreationDate) { return [long]0 }
    return ([DateTimeOffset]$w.CreationDate).ToUnixTimeMilliseconds()
}

$WindowsPrograms = '^(system|registry|secure system|memory compression|smss|csrss|wininit|winlogon|services|lsass|lsaiso|svchost|dwm|fontdrvhost|sihost|msmpeng|explorer|powershell)$'
# Parts of Windows that must keep running.
function Test-WindowsPart([string]$name) { return ($name -match $WindowsPrograms -and $name -ne 'powershell') }

# --- Programs ---

# native.cs asks Windows once for everything. It is compiled at the first list. When that or a call in it fails three times
# in a row, the helper stays with the slower questions below, as version 18 asked them.
$script:nativeFaults = 0
function Test-Native {
    if ($script:nativeFaults -ge 3) { return $false }
    if ('Pcm.Native' -as [type]) { return $true }
    try { Add-Type -Path (Join-Path $Root 'native.cs'); return $true } catch { $script:nativeFaults = 3; return $false }
}

# Open connections by process id. Nothing when Windows cannot tell.
function Get-Connections { try { if (Test-Native) { return [Pcm.Native]::Connections() } } catch { }; return $null }

# The Windows session of the person at the screen, or -1 when Windows cannot tell.
function Read-Session { try { if (Test-Native) { return [Pcm.Native]::ActiveSession() } } catch { }; return -1 }

# The programs as text, how long that took, and the helper's own memory.
function Read-Programs($watch, $paused) {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $text = $null; $memory = [long]0
    if (Test-Native) {
        try {
            [Pcm.Native]::Look()
            $use = [Pcm.Native]::Gpu()
            if (-not $use) { $use = Get-SlowGpu }
            $programs = [Pcm.Native]::Programs($WindowsPrograms, [string[]]@($watch.Keys), [string[]]@($paused.Keys), $use, (Get-Connections), $PID, [Environment]::ProcessorCount)
            $text = (ConvertTo-Json -InputObject (Get-PcFacts) -Compress).TrimEnd('}') + ',"processes":' + $programs + '}'
            $memory = [Pcm.Native]::Memory($PID)
            $script:nativeFaults = 0
        } catch { $text = $null; $script:nativeFaults++ }
    }
    if (-not $text) { $text = Read-ProcessJson $watch $paused }
    if (-not $memory) { $own = [Diagnostics.Process]::GetCurrentProcess(); $memory = $own.PrivateMemorySize64; $own.Dispose() }
    return @{ text = $text; ms = [long]$clock.ElapsedMilliseconds; memory = $memory }
}

# The same from Windows' own service, when native.cs cannot read the counters. Most often there are none.
$script:noGpu = $false
function Get-SlowGpu {
    if ($script:noGpu) { return $null }
    $slow = Read-GpuTable
    if (-not $slow) { $script:noGpu = $true; return $null }
    $use = New-Object 'System.Collections.Generic.Dictionary[int,double[]]'
    foreach ($id in $slow.Keys) { $use[[int]$id] = [double[]]@($slow[$id].load, $slow[$id].memory) }
    return $use
}

function Get-PcFacts {
    if (-not $script:osAt -or ((Get-Date) - $script:osAt).TotalMinutes -gt 10) {
        $o = Get-CimInstance Win32_OperatingSystem
        $script:osBoot = $o.LastBootUpTime; $script:osName = [string]$o.Caption; $script:osAt = Get-Date
    }
    return @{ host = $env:COMPUTERNAME; uptime = [long]((Get-Date) - $script:osBoot).TotalSeconds; os = $script:osName }
}

# The way of version 18: slow on most PCs, up to a second. Used only when native.cs does not work.
function Read-ProcessJson($watch, $paused) {
    $cores = [Environment]::ProcessorCount
    $gpu = @{}; $vram = @{}
    try {
        foreach ($e in Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine) {
            if ($e.Name -match '^pid_(\d+)_.*engtype_(.+)$') {
                $k = $Matches[1] + '|' + $Matches[2]
                $gpu[$k] += [double]$e.UtilizationPercentage
            }
        }
        foreach ($m in Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUProcessMemory) {
            if ($m.Name -match '^pid_(\d+)_') { $vram[$Matches[1]] += [double]$m.DedicatedUsage }
        }
    } catch { }
    $busy = @{}
    foreach ($k in $gpu.Keys) {
        $procId = $k.Split('|')[0]
        if ($gpu[$k] -gt [double]$busy[$procId]) { $busy[$procId] = $gpu[$k] }
    }
    $open = Get-Connections
    $info = @{}
    try { foreach ($w in Get-CimInstance Win32_Process -Property ProcessId, ParentProcessId, Name, CommandLine, CreationDate, Priority) { $info[[string]$w.ProcessId] = $w } } catch { }
    $list = foreach ($p in Get-CimInstance Win32_PerfFormattedData_PerfProc_Process) {
        if ($p.Name -eq '_Total' -or $p.Name -eq 'Idle') { continue }
        $id = [string]$p.IDProcess
        $w = $info[$id]
        $parent = ''
        if ($w -and $info[[string]$w.ParentProcessId]) { $parent = $info[[string]$w.ParentProcessId].Name -replace '\.exe$', '' }
        @{
            parent = $parent
            file = $(if ($w) { Get-WorkFile $w.CommandLine } else { '' })
            pid = [int]$p.IDProcess
            start = $(if ($w) { Get-StartMs $w } else { 0 })
            self = ([int]$p.IDProcess -eq $PID)
            ppid = $(if ($w) { [int]$w.ParentProcessId } else { 0 })
            low = $(if ($w) { $w.Priority -eq 6 } else { $false })
            watched = $(if ($w) { $watch.ContainsKey("$id-$(Get-StartMs $w)") } else { $false })
            paused = $(if ($w) { $paused.ContainsKey("$id-$(Get-StartMs $w)") } else { $false })
            name = ($p.Name -replace '#\d+$', '')
            cpu = [math]::Round([double]$p.PercentProcessorTime / $cores, 1)
            mem = [long]$p.WorkingSetPrivate
            threads = [int]$p.ThreadCount
            io = [long]$p.IODataBytesPersec
            up = [long]$p.ElapsedTime
            gpu = [math]::Round([math]::Min([double]100, [double]$busy[$id]), 1)
            vram = [long]$vram[$id]
            conn = $(if ($null -ne $open) { if ($open.ContainsKey([int]$p.IDProcess)) { $open[[int]$p.IDProcess] } else { 0 } })
            win = (Test-WindowsPart ($p.Name -replace '#\d+$', ''))
        }
    }
    $data = Get-PcFacts
    $data.processes = @($list)
    return (ConvertTo-Json -InputObject $data -Depth 4 -Compress)
}

# How busy each program keeps the graphics card, by process id. Nothing when Windows cannot tell.
function Read-GpuUse {
    try {
        if (Test-Native) {
            $fast = [Pcm.Native]::Gpu()
            if ($fast -and $fast.Count) {
                $use = @{}
                foreach ($id in $fast.Keys) { $use["$id"] = @{ load = $fast[$id][0]; memory = $fast[$id][1] } }
                return $use
            }
        }
    } catch { }
    return Read-GpuTable
}

function Read-GpuTable {
    try {
        $engines = @{}; $use = @{}
        foreach ($e in Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine -ErrorAction Stop) {
            if ($e.Name -match '^pid_(\d+)_.*engtype_(.+)$') { $engines[$Matches[1] + '|' + $Matches[2]] += [double]$e.UtilizationPercentage }
        }
        if (-not $engines.Count) { return $null }
        foreach ($k in $engines.Keys) {
            $id = $k.Split('|')[0]
            if (-not $use[$id]) { $use[$id] = @{ load = [double]0; memory = [double]0 } }
            if ($engines[$k] -gt $use[$id].load) { $use[$id].load = $engines[$k] }
        }
        foreach ($m in Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUProcessMemory -ErrorAction Stop) {
            if ($m.Name -match '^pid_(\d+)_' -and $use[$Matches[1]]) { $use[$Matches[1]].memory += [double]$m.DedicatedUsage }
        }
        return $use
    } catch { return $null }
}

# Processor time and memory by program since the last call. Nothing the first time.
$script:used = @{}       # by process id: @{ start or name; secs }
$script:usedAt = $null
$script:noTime = @{}     # Windows keeps the times of a few of its own programs to itself, and asking each time is slow
function Read-Usage {
    $now = [Diagnostics.Stopwatch]::GetTimestamp() / [Diagnostics.Stopwatch]::Frequency
    $was = $script:used; $next = @{}; $quiet = @{}; $by = @{}
    foreach ($p in [Diagnostics.Process]::GetProcesses()) {
        try {
            $name = $p.ProcessName; $id = $p.Id
            if ($id -le 4 -or $name -eq 'Idle') { continue }
            if (-not $by[$name]) { $by[$name] = @{ secs = [double]0; mem = [double]0 } }
            $by[$name].mem += $p.PrivateMemorySize64 / 1MB
            $key = "$id|$name"
            if ($script:noTime[$key]) { $quiet[$key] = $true; continue }
            try { $secs = $p.TotalProcessorTime.TotalSeconds } catch { $quiet[$key] = $true; continue }
            $next[$key] = $secs
            # A program that started since then: all of its time is new. A whole 0 here would round it to whole seconds.
            $by[$name].secs += [math]::Max([double]0, $secs - [double]$was[$key])
        } catch { } finally { $p.Dispose() }
    }
    $script:used = $next; $script:noTime = $quiet
    $took = $(if ($null -ne $script:usedAt) { $now - $script:usedAt } else { 0 })
    $script:usedAt = $now
    # Without an earlier look the times count from when each program started, which says nothing about now.
    if ($took -le 0) { foreach ($n in @($by.get_Keys())) { $by[$n].secs = [double]0 } }
    return @{ took = $took; by = $by; cores = [Environment]::ProcessorCount }
}

# --- Sensors, read with the library of LibreHardwareMonitor, which install.ps1 downloads ---

function Open-Sensors {
    # The library's own dependencies sit next to it; PowerShell needs help finding them.
    if (-not ('PcmResolve' -as [type])) { Add-Type -TypeDefinition @"
using System; using System.IO; using System.Reflection;
public static class PcmResolve {
    public static void Register(string dir) {
        AppDomain.CurrentDomain.AssemblyResolve += (sender, e) => {
            string path = Path.Combine(dir, new AssemblyName(e.Name).Name + ".dll");
            return File.Exists(path) ? Assembly.LoadFrom(path) : null;
        };
    }
}
"@ }
    if (-not $script:resolving) { [PcmResolve]::Register((Join-Path $Root 'lhm')); $script:resolving = $true }
    Add-Type -Path (Join-Path $Root 'lhm/LibreHardwareMonitorLib.dll')
    $c = New-Object LibreHardwareMonitor.Hardware.Computer
    foreach ($part in 'Cpu', 'Gpu', 'Memory', 'Motherboard', 'Controller', 'Storage', 'Network') { $c."Is${part}Enabled" = $true }
    $c.Open()
    return $c
}

# The library looks for the PawnIO driver only when it opens.
function Reset-Sensors {
    try { if ($script:computer) { $script:computer.Close() } } catch { }
    $script:computer = $null; $script:leaves = @{}; $script:slowPart = @{}
}

# The units and digits that Libre's own web page uses, because the app reads that form.
$ReadingForm = @{
    Voltage = '{0:0.000} V'; Current = '{0:0.0} A'; Power = '{0:0.0} W'; Clock = '{0:0.0} MHz'; Temperature = "{0:0.0} $([char]0xB0)C"; Load = '{0:0.0} %'
    Frequency = '{0:0.0} Hz'; Fan = '{0:0} RPM'; Flow = '{0:0.0} L/h'; Control = '{0:0.0} %'; Level = '{0:0.0} %'; Data = '{0:0.0} GB'
    SmallData = '{0:0.0} MB'; Energy = '{0:0.0} mWh'; Humidity = '{0:0.0} %'; Noise = '{0:0.0} dBA'
}
$Invariant = [Globalization.CultureInfo]::InvariantCulture
function Format-Reading($type, $value) {
    if ($null -eq $value) { return '' }
    if ($type -eq 'Throughput') {
        if ($value -lt 1048576) { return [string]::Format($Invariant, '{0:0.0} KB/s', [double]$value / 1024) }
        return [string]::Format($Invariant, '{0:0.0} MB/s', [double]$value / 1048576)
    }
    $form = $ReadingForm[$type]
    if (-not $form) { $form = '{0:0.0}' }
    return [string]::Format($Invariant, $form, [double]$value)
}

# The parts of this PC as a tree. A sensor's name and number never change, and its lowest and highest value rarely do, so
# only what changed is written again.
$script:computer = $null
$script:leaves = @{}     # by sensor: @{ node; min; max; minText; maxText }
$script:slowPart = @{}   # by part: when to read it again. Drives can take long, and their readings change slowly.
function Get-HardwareNode($hardware) {
    $id = "$($hardware.Identifier)"
    if (-not $script:slowPart[$id] -or (Get-Date) -ge $script:slowPart[$id]) {
        $clock = [Diagnostics.Stopwatch]::StartNew()
        $hardware.Update()
        if ($clock.ElapsedMilliseconds -gt 60) { $script:slowPart[$id] = (Get-Date).AddMilliseconds(4500) } else { $script:slowPart.Remove($id) }
    }
    $groups = [ordered]@{}
    foreach ($s in $hardware.Sensors) {
        $key = "$($s.Identifier)"
        $leaf = $script:leaves[$key]
        if (-not $leaf) {
            $type = "$($s.SensorType)"
            $leaf = @{ min = $null; max = $null; type = $type; node = @{ Text = $s.Name; Type = $type; SensorId = $key; Value = ''; Min = ''; Max = ''; Of = $hardware.Name } }
            $script:leaves[$key] = $leaf
        }
        $node = $leaf.node
        $node.Value = Format-Reading $leaf.type $s.Value
        $low = $s.Min; $high = $s.Max
        if ($low -ne $leaf.min) { $leaf.min = $low; $node.Min = Format-Reading $leaf.type $low }
        if ($high -ne $leaf.max) { $leaf.max = $high; $node.Max = Format-Reading $leaf.type $high }
        if (-not $groups.Contains($leaf.type)) { $groups[$leaf.type] = New-Object System.Collections.ArrayList }
        [void]$groups[$leaf.type].Add($node)
    }
    $children = New-Object System.Collections.ArrayList
    foreach ($type in $groups.Keys) { [void]$children.Add(@{ Text = $type; Children = $groups[$type] }) }
    foreach ($sub in $hardware.SubHardware) { [void]$children.Add((Get-HardwareNode $sub)) }
    return @{ Text = $hardware.Name; Children = $children }
}

function Read-Sensors {
    if (-not $script:computer) { $script:computer = Open-Sensors }
    $parts = @(foreach ($h in $script:computer.Hardware) { try { Get-HardwareNode $h } catch { } })
    return @{ Text = 'Sensor'; Children = @(@{ Text = [Environment]::MachineName; Children = $parts }) }
}

# ConvertTo-Json needs longer for this tree than reading the sensors does.
$script:jsonText = @{}
function Get-JsonText([string]$s) {
    $t = $script:jsonText[$s]
    if ($null -eq $t) {
        $t = $(if ($s -match '["\\\x00-\x1f<>&\u0027\u2028\u2029]') { ConvertTo-Json -InputObject $s -Compress } else { '"' + $s + '"' })
        if ($script:jsonText.Count -gt 5000) { $script:jsonText = @{} }
        $script:jsonText[$s] = $t
    }
    return $t
}

function Write-Tree($node, [Text.StringBuilder]$to) {
    [void]$to.Append('{"Text":').Append((Get-JsonText $node.Text))
    if ($node.SensorId) {
        [void]$to.Append(',"SensorId":').Append((Get-JsonText $node.SensorId)).Append(',"Type":').Append((Get-JsonText $node.Type))
        # Values are digits and a unit, so they need no escaping.
        [void]$to.Append(',"Value":"').Append($node.Value).Append('","Min":"').Append($node.Min).Append('","Max":"').Append($node.Max).Append('"')
    }
    [void]$to.Append(',"Children":[')
    $first = $true
    foreach ($c in $node.Children) {
        if (-not $c) { continue }
        if ($first) { $first = $false } else { [void]$to.Append(',') }
        Write-Tree $c $to
    }
    [void]$to.Append(']}')
}

function Read-All {
    $tree = Read-Sensors
    $text = New-Object Text.StringBuilder 65536
    Write-Tree $tree $text
    return @{ bytes = [Text.Encoding]::UTF8.GetBytes($text.ToString()); readings = (Get-Readings $tree) }
}

function Get-Number($text) {
    if ([string]$text -match '-?\d+([.,]\d+)?') { return [double]::Parse($Matches[0].Replace(',', '.'), [Globalization.CultureInfo]::InvariantCulture) }
    return $null
}

# Sizes and speeds as Format-Reading writes them, in megabytes, or kilobytes a second.
function Get-Scaled($text, [double]$kilo, [double]$mega, [double]$giga) {
    $v = Get-Number $text
    if ($null -eq $v) { return $null }
    if ([string]$text -match '\bK') { return $v * $kilo }
    if ([string]$text -match '\bG') { return $v * $giga }
    return $v * $mega
}

$OtherNetworks = 'tailscale|vethernet|virtual|loopback|vpn|wireguard|bluetooth'
# With two graphics cards the one with the most memory of its own counts, and with several network connections the one
# that moved the most data. The page and the app choose the same way.
function Get-Readings($root) {
    $r = @{ cpu = $null; cpuTemp = $null; gpu = $null; gpuTemp = $null; ram = $null; disk = $null; hot = $null; cpuPow = $null; gpuPow = $null; vram = $null; down = $null; up = $null; rd = $null; wr = $null; fans = @(); life = @() }
    try {
        $cards = @{}; $nets = @{}; $fans = New-Object System.Collections.ArrayList; $life = New-Object System.Collections.ArrayList
        $stack = New-Object System.Collections.Stack
        $stack.Push($root)
        while ($stack.Count -gt 0) {
            $n = $stack.Pop()
            foreach ($c in @($n.Children)) { if ($c) { $stack.Push($c) } }
            $sid = [string]$n.SensorId
            if (-not $sid) { continue }
            $v = Get-Number $n.Value
            $name = [string]$n.Text
            if ($sid -match '^/(amd|intel)cpu/.*/load/' -and $name -eq 'CPU Total') { $r.cpu = $v }
            elseif ($sid -match '^/(amd|intel)cpu/.*/temperature/' -and $name -match 'Tctl|Tdie|Package' -and $name -notmatch 'CCD|Distance') { $r.cpuTemp = $v }
            elseif ($sid -match '^/(amd|intel)cpu/.*/power/' -and $name -match 'Package') { $r.cpuPow = $v }
            elseif ($sid -match '^(/gpu.*)/(load|temperature|power|data|smalldata)/[^/]+$') {
                $id = $Matches[1]; $type = $Matches[2]
                if (-not $cards[$id]) { $cards[$id] = @{ total = [double]0 } }
                $g = $cards[$id]
                if ($type -eq 'load') { if ($name -eq 'GPU Core') { $g.gpu = $v } elseif ($name -eq 'D3D 3D' -and $null -eq $g.gpu) { $g.gpu = $v } }
                elseif ($type -eq 'temperature') { if ($name -eq 'GPU Core') { $g.gpuTemp = $v } elseif ($name -match 'Hot ?Spot' -and $null -eq $g.hot) { $g.hot = $v } }
                elseif ($type -eq 'power') { if ($name -match 'Package|Board|Total') { $g.gpuPow = $v } elseif ($name -match 'Core|PPT' -and $null -eq $g.gpuPow) { $g.gpuPow = $v } }
                elseif ($name -eq 'GPU Memory Used') { $g.vram = Get-Scaled $n.Value (1 / 1024) 1 1024 }
                elseif ($name -eq 'D3D Dedicated Memory Used' -and $null -eq $g.vram) { $g.vram = Get-Scaled $n.Value (1 / 1024) 1 1024 }
                elseif ($name -match '^(GPU|D3D Dedicated) Memory Total$') { $g.total = [math]::Max([double]$g.total, [double](Get-Scaled $n.Value (1 / 1024) 1 1024)) }
            }
            elseif ($sid -match '^/ram/load/' -and $name -eq 'Memory') { $r.ram = $v }
            elseif ($sid -match '^(/nic/.*)/(throughput|data)/[^/]+$') {
                $id = $Matches[1]
                if (-not $nets[$id]) { $nets[$id] = @{ moved = [double]0; other = ([Uri]::UnescapeDataString($id) -match $OtherNetworks) } }
                if ($name -eq 'Download Speed') { $nets[$id].down = Get-Scaled $n.Value 1 1024 1048576 }
                elseif ($name -eq 'Upload Speed') { $nets[$id].up = Get-Scaled $n.Value 1 1024 1048576 }
                elseif ($name -match '^Data (Down|Up)loaded$') { $nets[$id].moved += [double]$v }
            }
            elseif ($sid -match '/fan/\d+$') { if ($null -ne $v) { [void]$fans.Add(@{ id = $sid; name = $name; v = $v }) } }
            # How much of a solid state drive's life is left. Some report what is used instead.
            elseif ($sid -match '^(/(?:nvme|ssd|hdd|ata|storage).*)/level/\d+$' -and $name -match '^((Remaining )?Life( Left)?|Percentage Used)$') {
                if ($null -ne $v) { [void]$life.Add(@{ id = $Matches[1]; name = [string]$n.Of; v = $(if ($name -eq 'Percentage Used') { [math]::Max([double]0, 100 - $v) } else { $v }) }) }
            }
            elseif ($name -eq 'Read Rate') { $r.rd = [double]$r.rd + [double](Get-Scaled $n.Value 1 1024 1048576) }
            elseif ($name -eq 'Write Rate') { $r.wr = [double]$r.wr + [double](Get-Scaled $n.Value 1 1024 1048576) }
            elseif ($name -eq 'Used Space' -and $sid -match '/load/') { if ($null -eq $r.disk -or $v -gt $r.disk) { $r.disk = $v } }
        }
        $card = @($cards.Values | Sort-Object { $_.total } -Descending)[0]
        if ($card) { foreach ($k in 'gpu', 'gpuTemp', 'hot', 'gpuPow', 'vram') { $r[$k] = $card[$k] } }
        $net = @($nets.Values | Sort-Object { [int]$_.other }, { -$_.moved })[0]
        if ($net) { $r.down = $net.down; $r.up = $net.up }
        $r.fans = @($fans); $r.life = @($life)
    } catch { }
    return $r
}

# --- Facts about this PC ---

function Read-SystemInfo {
    $s = @{ os = ''; cpu = ''; gpu = ''; memory = 0; ram = ''; boot = 0 }
    try { $o = Get-CimInstance Win32_OperatingSystem; $s.os = [string]$o.Caption; $s.boot = ([DateTimeOffset]$o.LastBootUpTime).ToUnixTimeSeconds() } catch { }
    try { $s.cpu = ([string]@(Get-CimInstance Win32_Processor)[0].Name).Trim() } catch { }
    # Streaming programs add displays that Windows lists as graphics cards. A real card sits on the PCI bus.
    try {
        $all = @(Get-CimInstance Win32_VideoController)
        $real = @($all | Where-Object { [string]$_.PNPDeviceID -like 'PCI\*' } | Sort-Object { [long]$_.AdapterRAM } -Descending)
        $s.gpu = @($(if ($real.Count) { $real } else { $all }) | ForEach-Object { $_.Name }) -join ', '
    } catch { }
    try {
        $kind = [int]@(Get-CimInstance Win32_PhysicalMemory)[0].SMBIOSMemoryType
        $s.ram = [string]@{ 20 = 'DDR'; 21 = 'DDR2'; 24 = 'DDR3'; 26 = 'DDR4'; 27 = 'LPDDR'; 28 = 'LPDDR2'; 29 = 'LPDDR3'; 30 = 'LPDDR4'; 34 = 'DDR5'; 35 = 'LPDDR5' }[$kind]
    } catch { }
    try { $s.memory = [long](Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory } catch { }
    return $s
}

$script:disks = $null
function Get-DiskNames {
    if ($null -ne $script:disks) { return $script:disks }
    $script:disks = @{}
    try {
        $models = @{}
        foreach ($d in Get-CimInstance Win32_DiskDrive) { $models[[string]$d.Index] = ([string]$d.Model).Trim() }
        foreach ($x in Get-CimInstance Win32_LogicalDiskToPartition) {
            if ([string]$x.Antecedent -match 'Disk #(\d+)') {
                $model = $models[$Matches[1]]
                if ([string]$x.Dependent -match '([A-Z]):' -and $model) { $script:disks[$Matches[1]] = $model }
            }
        }
    } catch { }
    return $script:disks
}

function Read-Drives {
    $names = Get-DiskNames
    return @{ drives = @([IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady -and $_.TotalSize -gt 1GB } | Select-Object -First 8 | ForEach-Object {
        @{ name = $_.Name; label = [string]$_.VolumeLabel; total = [long]$_.TotalSize; free = [long]$_.AvailableFreeSpace; disk = [string]$names[$_.Name.Substring(0, 1)] }
    }) }
}

# One real encrypted connection to this PC itself. Windows can start listening even when the certificate is broken.
function Test-Tls([int]$TlsPort, [string]$TlsPrint) {
    $tcp = $null; $tls = $null
    try {
        $tcp = New-Object Net.Sockets.TcpClient('127.0.0.1', $TlsPort)
        $tcp.ReceiveTimeout = 3000; $tcp.SendTimeout = 3000
        $tls = New-Object Net.Security.SslStream($tcp.GetStream(), $false, ([Net.Security.RemoteCertificateValidationCallback] { $true }))
        $tls.AuthenticateAsClient('localhost', $null, [Security.Authentication.SslProtocols]::Tls12, $false)
        $raw = (New-Object Security.Cryptography.X509Certificates.X509Certificate2($tls.RemoteCertificate)).PublicKey.EncodedKeyValue.RawData
        # The fixed bytes in front are the same for every RSA 2048 key. Together this is the form the phone sees.
        $head = '30820122300d06092a864886f70d01010105000382010f00'
        $all = [byte[]](@(for ($i = 0; $i -lt $head.Length; $i += 2) { [Convert]::ToByte($head.Substring($i, 2), 16) }) + $raw)
        if ((Get-Sha256Hex $all) -cne $TlsPrint) { return 'Another certificate is on this port' }
        return ''
    } catch { return $_.Exception.GetBaseException().Message }
    finally { if ($tls) { $tls.Dispose() }; if ($tcp) { $tcp.Close() } }
}

# Networks that Windows treats as public and that lead somewhere. Adapters of virtual machines and VPNs have no gateway.
function Get-PublicNetworks {
    $real = @(foreach ($nic in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
        try {
            $about = $nic.GetIPProperties()
            if ($nic.Name -notlike 'Tailscale*' -and @($about.GatewayAddresses | Where-Object { $_.Address.AddressFamily -eq 'InterNetwork' }).Count) { $about.GetIPv4Properties().Index }
        } catch { }
    })
    foreach ($n in Get-NetConnectionProfile | Where-Object { "$($_.NetworkCategory)" -eq 'Public' -and $real -contains $_.InterfaceIndex }) {
        @{ id = [string]$n.InstanceID; index = [int]$n.InterfaceIndex; raw = [string]$n.Name; name = (Get-NetworkName $n.Name) }
    }
}

# The name comes from whoever set up that network, and is shown in a box of Windows.
function Get-NetworkName($name) {
    $n = (([string]$name) -replace '[\x00-\x1f\x7f-\x9f\u200b-\u200f\u2028-\u202e\u2066-\u2069]', ' ').Trim()
    if ($n.Length -gt 40) { $n = $n.Substring(0, 40).Trim() + '...' }
    if ($n) { return $n }
    return 'this network'
}

# After Yes: only the network that was named in the question, if this PC is still on it.
function Set-NetworkPrivate($network) {
    try {
        $now = @(Get-PublicNetworks | Where-Object { $_.id -ceq $network.id -and $_.index -eq $network.index -and $_.raw -ceq $network.raw })
        if ($now.Count -ne 1) { return @{ state = 'gone' } }
        Set-NetConnectionProfile -InterfaceIndex $network.index -NetworkCategory Private -ErrorAction Stop
        if (@(Get-PublicNetworks | Where-Object { $_.index -eq $network.index }).Count) { return @{ state = 'refused' } }
        return @{ state = 'done' }
    } catch { return @{ state = 'refused' } }
}

# CPU temperatures and fans need this driver. Graphics readings work without it.
function Test-PawnIO { try { return [bool](Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\PawnIO') } catch { return $false } }

function Start-Tray { try { Start-ScheduledTask -TaskName 'PC Monitor notices' -ErrorAction Stop } catch { } }

# What usually stops a phone from connecting. A check that Windows cannot answer is left out.
function Read-Health([int]$port, [string]$print) {
    $r = @{ tls = $(if ($port) { Test-Tls $port $print }); public = $null; network = $null; firewall = $null; driver = (Test-PawnIO) }
    try { $all = @(Get-PublicNetworks); $r.public = $all.Count; if ($all.Count) { $r.network = $all[0] } } catch { }
    try { $r.firewall = [bool](Get-NetFirewallRule -DisplayName 'PC Monitor helper' -ErrorAction SilentlyContinue) } catch { }
    return $r
}

$NotGameFolders = '^(Launcher|Riot Client|DirectXRedist|Steamworks Shared|SteamVR|wallpaper_engine)$'
# Where the known stores keep games. Only the names of the folders are read.
function Get-GameRoots {
    $roots = New-Object System.Collections.ArrayList
    try {
        $steam = [string](Get-ItemProperty -Path 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam' -ErrorAction Stop).InstallPath
        [void]$roots.Add((Join-Path $steam 'steamapps\common'))
        foreach ($line in Get-Content -Path (Join-Path $steam 'steamapps\libraryfolders.vdf') -Encoding UTF8 -ErrorAction Stop) {
            if ($line -match '"path"\s+"([^"]+)"') { [void]$roots.Add((Join-Path ($Matches[1].Replace('\\', '\')) 'steamapps\common')) }
        }
    } catch { }
    try {
        foreach ($d in [IO.DriveInfo]::GetDrives()) {
            if ($d.DriveType -ne 'Fixed' -or -not $d.IsReady) { continue }
            foreach ($f in 'SteamLibrary\steamapps\common', 'XboxGames', 'Epic Games', 'Program Files\Epic Games', 'GOG Games', 'Program Files (x86)\GOG Galaxy\Games', 'EA Games', 'Program Files\EA Games', 'Riot Games', 'Program Files (x86)\Ubisoft\Ubisoft Game Launcher\games') { [void]$roots.Add($d.Name + $f) }
        }
    } catch { }
    return @($roots | Select-Object -Unique)
}

function Read-Installed {
    $names = @(foreach ($root in Get-GameRoots) {
        try {
            if (-not [IO.Directory]::Exists($root)) { continue }
            foreach ($d in ([IO.DirectoryInfo]$root).GetDirectories()) {
                if ($d.Name -match $NotGameFolders -or $d.Name -match '^(GameSave|Steam Controller Configs)$|redist') { continue }
                # A store can leave an empty folder behind.
                if (@([IO.Directory]::EnumerateFileSystemEntries($d.FullName) | Select-Object -First 1).Count) { $d.Name }
            }
        } catch { }
    }) | Sort-Object -Unique | Select-Object -First 200
    return @{ names = @($names) }
}

# --- Messages ---

function Send-Telegram([string]$token, [string]$chat, [string]$text) {
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $body = @{ chat_id = $chat; text = "PC Monitor: $text" }
        Invoke-RestMethod -Method Post -Uri "https://api.telegram.org/bot$token/sendMessage" -Body $body -TimeoutSec 5 | Out-Null
    } catch { }
}
