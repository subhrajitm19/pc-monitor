# Installs or updates the PC Monitor helper. Install.bat starts it with -Ask, which asks Windows for administrator rights
# and runs this file again with them. Nothing here waits for a key or an answer.
#
# The new version is made complete in a folder of its own first. Only then is the helper that runs now stopped, and the
# scheduled task is pointed at the new folder. So the task always names one complete version, also when the power fails,
# and going back means naming the old one again. Settings, phones, history and the certificate are beside those folders.
param([switch]$Ask)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot 'readers.ps1')
$NewVersion = '19.0'
$Task = 'PC Monitor helper'
$Tray = 'PC Monitor notices'
$Files = 'agent.ps1', 'readers.ps1', 'trends.ps1', 'notify.ps1', 'native.cs', 'web.html', 'Inter-OFL.txt'
$Dir = Join-Path $env:ProgramFiles 'PCMonitorHelper'
$Log = Join-Path $Dir 'install.log'
$Blocked = 'Windows stopped the setup before it began. Security software or a company rule may block scripts.'
# The sensor library (LibreHardwareMonitor, MPL 2.0) comes from its official release and is checked before use.
$LhmHash = '086D9F1B5A99E643EDC2CFAAAC16051685B551E4C5AC0B32A57C58C0E529C001'
$LhmUrl = 'https://github.com/LibreHardwareMonitor/LibreHardwareMonitor/releases/download/v0.9.6/LibreHardwareMonitor.zip'
$AppId = '{7c1f1d0a-3d0e-4c55-9a0e-16d5a1f0c165}'
$CertName = 'PC Monitor helper'
$StartSeconds = 90   # how long the helper may take to answer

# --- What the person sees ---
function Write-Note([string]$text) { try { Add-Content -Path $Log -Encoding UTF8 -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' ' + $text) } catch { } }
function Show-Step([string]$text) { Write-Host "  $text"; Write-Note $text }

# A box of Windows in front of everything. $buttons: OK or RetryCancel. Without it the text stays in the window.
function Show-Box([string]$text, [string]$buttons = 'OK') {
    try {
        Add-Type -AssemblyName System.Windows.Forms
        $front = New-Object System.Windows.Forms.Form -Property @{ TopMost = $true }
        try { return "$([System.Windows.Forms.MessageBox]::Show($front, $text, 'PC Monitor', $buttons, 'Warning'))" } finally { $front.Dispose() }
    } catch { Write-Host "`n$text" -ForegroundColor Yellow; Start-Sleep -Seconds 600; return 'Cancel' }
}

# A click in a console window freezes what runs in it until a key is pressed. This window needs no clicks.
function Disable-ClickFreeze {
    try {
        Add-Type -Namespace Pcm -Name Console -MemberDefinition '[DllImport("kernel32.dll")] public static extern IntPtr GetStdHandle(int n); [DllImport("kernel32.dll")] public static extern bool GetConsoleMode(IntPtr h, out uint mode); [DllImport("kernel32.dll")] public static extern bool SetConsoleMode(IntPtr h, uint mode);'
        $h = [Pcm.Console]::GetStdHandle(-10); $mode = [uint32]0
        # 0x40 is QuickEdit. 0x80 says that this flag is meant.
        if ([Pcm.Console]::GetConsoleMode($h, [ref]$mode)) { [void][Pcm.Console]::SetConsoleMode($h, [uint32](($mode -band (-bnot 0x40)) -bor 0x80)) }
    } catch { }
}

# A failure whose words are meant for the person.
function New-Fault([string]$text) { $e = New-Object InvalidOperationException $text; $e.Data['say'] = $text; return $e }

# --- Without administrator rights: ask, and see that it really begins ---
function Start-Asked {
    $console = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    try { $p = Start-Process $console -Verb RunAs -PassThru -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File "' + $PSCommandPath + '"') }
    catch {
        # Refused by a rule or by security software. Start-Process often keeps only the words of the error, not its number.
        $fault = $_.Exception
        foreach ($code in 1260, 225, 577, 4551) {
            if ($fault.GetBaseException().NativeErrorCode -eq $code -or $fault.Message.Contains((New-Object ComponentModel.Win32Exception $code).Message)) { [void](Show-Box $Blocked); return }
        }
        Write-Host 'Nothing was changed. To install, open Install.bat again and choose Yes.'
        Start-Sleep -Seconds 15
        return
    }
    # Everything that install.ps1 itself reports ends with 0. Another number so soon means that it never ran.
    $died = $false
    try { $null = $p.Handle; $died = $p.WaitForExit(5000) -and $null -ne $p.ExitCode -and $p.ExitCode -ne 0 } catch { }
    if ($died) { [void](Show-Box $Blocked) }
}

# --- The new version, complete in its own folder, while the old one still runs ---
function Test-Admin {
    $me = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    return $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Copy-Version([string]$to) {
    New-Item -ItemType Directory -Force -Path $to | Out-Null
    foreach ($f in $Files) { Copy-Item -LiteralPath (Join-Path $PSScriptRoot $f) -Destination $to -Force }
    foreach ($f in $Files | Where-Object { $_ -like '*.ps1' }) {
        $faults = $null
        [void][Management.Automation.Language.Parser]::ParseFile((Join-Path $to $f), [ref]$null, [ref]$faults)
        if ($faults) { throw "$f is damaged: $($faults[0].Message)" }
    }
}

function Get-LibraryList {
    foreach ($line in [IO.File]::ReadAllLines((Join-Path $PSScriptRoot 'lhm-files.txt'))) {
        if ($line -match '^([0-9a-f]{64})\s+([\w.\-]+\.dll)$') { @{ hash = $Matches[1]; name = $Matches[2] } }
    }
}
function Get-Sha([string]$file) { return (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLower() }
function Test-Library([string]$from) {
    foreach ($f in Get-LibraryList) {
        $file = Join-Path $from $f.name
        if (-not (Test-Path -LiteralPath $file) -or (Get-Sha $file) -ne $f.hash) { return $false }
    }
    return $true
}

# Its own time limit, because Windows' own can wait for minutes. Ends when nothing arrives for 30 seconds.
function Get-Download([string]$url, [string]$to) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $ask = [Net.WebRequest]::Create($url)
    $ask.Timeout = 30000; $ask.ReadWriteTimeout = 30000; $ask.UserAgent = 'PCMonitorSetup'
    $answer = $ask.GetResponse(); $in = $null; $out = $null
    try {
        $in = $answer.GetResponseStream(); $out = [IO.File]::Create($to)
        $bytes = New-Object byte[] 65536; $all = [long]0
        while (($n = $in.Read($bytes, 0, $bytes.Length)) -gt 0) { $out.Write($bytes, 0, $n); $all += $n }
        if ($answer.ContentLength -gt 0 -and $all -ne $answer.ContentLength) { throw "cut off after $all of $($answer.ContentLength) bytes" }
    } finally { if ($out) { $out.Dispose() }; if ($in) { $in.Dispose() }; $answer.Dispose() }
}

# Only the listed files are ever copied, and they are checked where they will be used.
function Copy-Library([string]$to) {
    New-Item -ItemType Directory -Force -Path $to | Out-Null
    $places = @(Join-Path $Dir 'lhm') + @(Get-ChildItem -Path $Dir -Directory -Filter 'app-*' | ForEach-Object { Join-Path $_.FullName 'lhm' })
    foreach ($from in $places) {
        if ($from -eq $to -or -not (Test-Library $from)) { continue }
        foreach ($f in Get-LibraryList) { Copy-Item -LiteralPath (Join-Path $from $f.name) -Destination $to -Force }
        if (Test-Library $to) { return }
    }
    $zip = Join-Path $to 'lhm.zip'
    $local = Join-Path $PSScriptRoot 'LibreHardwareMonitor.zip'
    $wrong = New-Fault 'The download was not the expected file and was not used. Try again later.'
    if (Test-Path -LiteralPath $local) { Copy-Item -LiteralPath $local -Destination $zip -Force; if ((Get-Sha $zip) -ne $LhmHash) { throw $wrong } }
    else {
        Show-Step 'Downloading the sensor library'
        for ($i = 1; ; $i++) {
            $whole = $false
            try { Get-Download $LhmUrl $zip; $whole = $true; if ((Get-Sha $zip) -ne $LhmHash) { throw 'not the expected file' }; break }
            catch {
                Write-Note "Try $i failed: $($_.Exception.GetBaseException().Message)"
                if ($i -ge 3 -and $whole) { throw $wrong }
                if ($i -ge 3) { throw (New-Fault 'The sensor library could not be downloaded. Check the internet connection, then try again.') }
                Start-Sleep -Seconds 2
            }
        }
    }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $names = @(Get-LibraryList | ForEach-Object { $_.name })
    $open = [IO.Compression.ZipFile]::OpenRead($zip)
    try { foreach ($e in $open.Entries) { if ($names -contains $e.FullName) { [IO.Compression.ZipFileExtensions]::ExtractToFile($e, (Join-Path $to $e.FullName), $true) } } } finally { $open.Dispose() }
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-Library $to)) { throw $wrong }
}

# --- What is kept: made when it is missing, never replaced ---
# Apps older than 16.5 share one key and do not encrypt. After an update they keep working for 30 days, so that
# each phone can move to a key of its own. A new install never allows this, and running this again never extends it.
function Get-Move([bool]$hadKey) {
    $moveFile = Join-Path $Dir 'move.txt'
    $move = ''
    if (Test-Path $moveFile) { $move = ([string](Get-Content -Path $moveFile -Raw)).Trim() }
    if ($move -notmatch '^(open \d{9,11}|closed|none)$') {
        $move = $(if ($hadKey) { "open $([DateTimeOffset]::UtcNow.ToUnixTimeSeconds() + 30 * 86400)" } else { 'none' })
        Set-Content -Path $moveFile -Value $move -Encoding ASCII
    }
    return ($hadKey -and $move -match '^open (\d+)$' -and [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() -lt [long]$Matches[1])
}

function Initialize-Data {
    # The phones' own keys. The folder is locked before anything goes in.
    $secure = Join-Path $Dir 'secure'
    if (-not (Test-Path $secure)) { New-Item -ItemType Directory -Path $secure | Out-Null }
    icacls.exe $secure /inheritance:r /grant '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Could not protect the folder for the phones.' }
    $configFile = Join-Path $Dir 'config.json'
    if (Test-Path $configFile) { return }
    New-Item -ItemType File -Path $configFile | Out-Null
    icacls.exe $configFile /inheritance:r /grant '*S-1-5-18:F' '*S-1-5-32-544:F' | Out-Null
    Set-Content -Path $configFile -Encoding ASCII -Value @'
{
  "gpuTemp": 85,
  "cpuTemp": 85,
  "ramPercent": 92,
  "diskPercent": 92,
  "telegramToken": "",
  "telegramChatId": "",
  "digestHour": 21
}
'@
}

# --- Encryption: Windows itself encrypts the connection, with a certificate made on this PC. Phones remember its
# fingerprint when they pair. Its private key cannot be exported, and a reinstall keeps the same certificate. ---
function Get-Fingerprint($cert) {
    # SHA-256 of the public key in its standard form. The fixed bytes in front are the same for every RSA 2048 key.
    $raw = $cert.PublicKey.EncodedKeyValue.RawData
    if ($raw.Length -ne 270) { throw 'The certificate does not have the expected RSA 2048 key.' }
    $head = '30820122300d06092a864886f70d01010105000382010f00'
    $all = [byte[]](@(for ($i = 0; $i -lt $head.Length; $i += 2) { [Convert]::ToByte($head.Substring($i, 2), 16) }) + $raw)
    return Get-Sha256Hex $all
}
function Get-Binding($port) { return (& netsh.exe http show sslcert "ipport=0.0.0.0:$port" | Out-String) }
# The certificate each of our ports has now, as @{ port = hash }.
function Get-OurPorts {
    $ours = @{}
    foreach ($port in 8088, 8098, 8108) { $b = Get-Binding $port; if ($b -like "*$AppId*") { $ours[$port] = $(if ($b -match '\b[0-9a-fA-F]{40}\b') { $Matches[0] } else { '' }) } }
    return $ours
}
# Gives back what this try took, and takes back what it gave away.
function Restore-Ports($before) {
    $now = Get-OurPorts
    foreach ($port in 8088, 8098, 8108) {
        if ($now[$port] -eq $before[$port]) { continue }
        if ($now.ContainsKey($port)) { & netsh.exe http delete sslcert "ipport=0.0.0.0:$port" | Out-Null }
        if ($before[$port]) { & netsh.exe http add sslcert "ipport=0.0.0.0:$port" "certhash=$($before[$port])" "appid=$AppId" certstorename=MY | Out-Null }
    }
}
function Test-Encrypted($port, $print) {
    $web = New-Object Net.HttpListener
    $web.Prefixes.Add("https://+:$port/")
    try {
        $web.Start()
        $fault = Test-Tls $port $print
        if ($fault) { throw $fault }
    } finally { $web.Close() }
}
function Get-HelperCert {
    $cert = @(Get-ChildItem Cert:\LocalMachine\My | Where-Object { $_.Subject -eq "CN=$CertName" -and $_.HasPrivateKey } | Sort-Object NotAfter -Descending)[0]
    if ($cert) { return $cert }
    return New-SelfSignedCertificate -Type SSLServerAuthentication -Subject "CN=$CertName" -FriendlyName $CertName -CertStoreLocation 'Cert:\LocalMachine\My' `
        -KeyAlgorithm RSA -KeyLength 2048 -HashAlgorithm SHA256 -KeyExportPolicy NonExportable -NotAfter (Get-Date).AddYears(20)
}

# The port that already works, so that an update need not touch it, or 0.
function Get-WorkingPort($cert, [string]$print) {
    try {
        $was = Get-Content -Path (Join-Path $Dir 'https.json') -Raw | ConvertFrom-Json
        $bound = Get-Binding ([int]$was.port)
        if ([int]$was.port -gt 0 -and $was.print -ceq $print -and $bound -like "*$AppId*" -and $bound -like "*$($cert.Thumbprint)*") { return [int]$was.port }
    } catch { }
    return 0
}

# Needs the helper to be stopped, because it tries each port. Returns @{ port; faults }.
# The phone tries the same three ports. One that belongs to another program is left alone. A port this helper
# already has comes first, so that a reinstall does not move.
function Set-Encryption($cert, [string]$print) {
    $faults = @(); $ours = @{}
    foreach ($port in 8088, 8098, 8108) { $ours[$port] = (Get-Binding $port) -like "*$AppId*" }
    foreach ($port in @(8088, 8098, 8108 | Sort-Object { -not $ours[$_] }, { $_ })) {
        $made = $false
        try {
            if (Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue) { throw 'another program is using it' }
            if ($ours[$port] -and (Get-Binding $port) -notlike "*$($cert.Thumbprint)*") { & netsh.exe http delete sslcert "ipport=0.0.0.0:$port" | Out-Null; $ours[$port] = $false }
            if (-not $ours[$port]) {
                $said = & netsh.exe http add sslcert "ipport=0.0.0.0:$port" "certhash=$($cert.Thumbprint)" "appid=$AppId" certstorename=MY | Out-String
                if ($LASTEXITCODE -ne 0) { throw "Windows refused the certificate. $($said.Trim())" }
                $made = $true
            }
            Test-Encrypted $port $print
            return @{ port = $port; faults = $faults }
        } catch {
            $faults += "Port ${port}: $($_.Exception.GetBaseException().Message)"
            if ($made) { & netsh.exe http delete sslcert "ipport=0.0.0.0:$port" | Out-Null }
        }
    }
    return @{ port = 0; faults = $faults }
}

# --- Firewall: the home network rule applies only to networks marked Private, the Tailscale rule only to that adapter ---
function Get-Rules { return @(Get-NetFirewallRule -DisplayName $CertName -ErrorAction SilentlyContinue) }
# Each new rule goes into $made at once, so that also half of them can be taken away again.
function Add-Rules([int[]]$ports, $made) {
    foreach ($port in $ports) { [void]$made.Add((New-NetFirewallRule -DisplayName $CertName -Direction Inbound -Protocol TCP -LocalPort $port -Profile Private -RemoteAddress LocalSubnet -Action Allow)) }
    foreach ($adapter in @(Get-NetAdapter -IncludeHidden -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'Tailscale*' })) {
        foreach ($port in $ports) { [void]$made.Add((New-NetFirewallRule -DisplayName $CertName -Direction Inbound -Protocol TCP -LocalPort $port -InterfaceAlias $adapter.Name -RemoteAddress '100.64.0.0/10' -Action Allow)) }
    }
}

# --- The scheduled tasks ---
function Get-TaskText([string]$name) { try { return [string](Export-ScheduledTask -TaskName $name -ErrorAction Stop) } catch { return '' } }
function New-Action([string]$script) {
    return New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$script`""
}
function New-Settings { return New-ScheduledTaskSettingsSet -ExecutionTimeLimit 0 -RestartCount 5 -RestartInterval (New-TimeSpan -Minutes 1) -Priority 4 -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries }
function Register-Helper([string]$app) {
    $who = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
    Register-ScheduledTask -TaskName $Task -Action (New-Action (Join-Path $app 'agent.ps1')) -Trigger (New-ScheduledTaskTrigger -AtStartup) -Principal $who -Settings (New-Settings) -Force | Out-Null
}
# The tray icon and notices run as whoever is signed in, without administrator rights.
function Register-Tray([string]$app) {
    $who = New-ScheduledTaskPrincipal -GroupId 'S-1-5-32-545'
    Register-ScheduledTask -TaskName $Tray -Action (New-Action (Join-Path $app 'notify.ps1')) -Trigger (New-ScheduledTaskTrigger -AtLogOn) -Principal $who -Settings (New-Settings) -Force | Out-Null
}
function Stop-Helper {
    if (-not (Get-ScheduledTask -TaskName $Task -ErrorAction SilentlyContinue)) { return }
    Stop-ScheduledTask -TaskName $Task -ErrorAction SilentlyContinue
    for ($i = 0; $i -lt 40; $i++) {
        if (-not (Get-NetTCPConnection -LocalPort 8086 -State Listen -ErrorAction SilentlyContinue)) { return }
        Start-Sleep -Milliseconds 250
    }
}
# $app is the name of the folder that must answer, or nothing for a version before 19, which does not say it.
function Test-Answers([string]$app, [int]$seconds) {
    $begin = Get-Date; $told = $false
    while (((Get-Date) - $begin).TotalSeconds -lt $seconds) {
        if (-not $told -and ((Get-Date) - $begin).TotalSeconds -ge 20) { $told = $true; Show-Step 'Still starting. This can take a minute.' }
        try {
            $n = Invoke-RestMethod -UseBasicParsing -Uri 'http://127.0.0.1:8086/local/notice' -TimeoutSec 3
            if (-not $app -or $n.app -eq $app) { return $true }
        } catch { }
        Start-Sleep -Milliseconds 400
    }
    return $false
}

# --- One try. Throws when it fails, after putting everything back. ---
function Install-Version {
    $app = Join-Path $Dir "app-$NewVersion-$(Get-Date -Format 'yyyyMMddHHmmss')"
    $oldHelper = Get-TaskText $Task
    # Without its text the old task could not be put back, so nothing is touched.
    if (-not $oldHelper -and (Get-ScheduledTask -TaskName $Task -ErrorAction SilentlyContinue)) {
        Write-Note 'Failed: the task of the running version could not be read.'
        $e = New-Object InvalidOperationException 'The task of the running version could not be read.'; $e.Data['back'] = 'untouched'; throw $e
    }
    $httpsFile = Join-Path $Dir 'https.json'
    $oldHttps = $(if (Test-Path $httpsFile) { [IO.File]::ReadAllText($httpsFile) })
    $oldPort = 0
    try { if ($oldHelper -and $oldHttps) { $oldPort = [int](ConvertFrom-Json $oldHttps).port } } catch { }
    $oldRules = @(); $newRules = New-Object Collections.ArrayList; $switched = $false; $oldPorts = $null
    try {
        Show-Step 'Preparing files'
        Copy-Version $app
        Copy-Library (Join-Path $app 'lhm')
        $hadKey = Test-Path (Join-Path $Dir 'key.txt')
        $oldOpen = Get-Move $hadKey
        Initialize-Data
        Show-Step 'Securing the connection'
        $faults = @(); $port = 0; $print = ''; $cert = $null
        try { $cert = Get-HelperCert; $print = Get-Fingerprint $cert; $port = Get-WorkingPort $cert $print } catch { $faults += $_.Exception.GetBaseException().Message; $cert = $null }
        $oldRules = Get-Rules
        # From here on phones have to wait. Everything slow is done, unless there is no working port yet.
        if ($cert -and -not $port) {
            $oldPorts = Get-OurPorts
            $switched = $true
            Stop-Helper
            try { $e = Set-Encryption $cert $print; $port = $e.port; $faults += $e.faults } catch { $faults += $_.Exception.GetBaseException().Message }
        }
        # Phones could connect before and could not any more: then the earlier version is better.
        if ($oldPort -and -not $port) { throw "Encryption worked on port $oldPort and cannot be set up now. $($faults -join ' ')" }
        $ports = @(); if ($port) { $ports += $port }; if ($oldOpen) { $ports += 8086 }
        if ($ports.Count) { Add-Rules $ports $newRules }
        # A new install waits up to 10 minutes for a phone. Every pairing is approved with Yes on this PC.
        # An update from an older version has a key but may have no paired.txt, so the key counts too.
        $phoneFile = Join-Path $Dir 'secure\phones.json'; $until = Join-Path $Dir 'pair-until.txt'
        $paired = $oldOpen -or (Test-Path (Join-Path $Dir 'paired.txt')) -or ((Test-Path $phoneFile) -and (Get-Content -Path $phoneFile -Raw) -match '"id"')
        Show-Step 'Starting the helper'
        $switched = $true
        Stop-Helper
        ConvertTo-Json -InputObject @{ port = $port; print = $print; fault = $(if ($port) { '' } else { $faults -join ' ' }) } | Set-Content -Path $httpsFile -Encoding ASCII
        if ($paired) { Remove-Item -Path $until -Force -ErrorAction SilentlyContinue }
        else { Set-Content -Path $until -Value "$([DateTimeOffset]::UtcNow.ToUnixTimeSeconds() + 600) ask" -Encoding ASCII }
        # The page opens at the end of every setup and update.
        $place = $(if (-not $port) { 'troubleshoot' } else { 'overview' })
        $openFile = Join-Path $Dir 'open-page.txt'
        Remove-Item -Path $openFile -Force -ErrorAction SilentlyContinue
        Set-Content -Path $openFile -Value $place -Encoding ASCII
        Register-Helper $app
        Start-ScheduledTask -TaskName $Task
        if (-not (Test-Answers (Split-Path $app -Leaf) $StartSeconds)) { throw (New-Fault 'The helper did not start. Restart the PC, then try again.') }
    } catch {
        $first = $_
        Write-Note "Failed: $($first.Exception.GetBaseException().Message) $($first.InvocationInfo.PositionMessage)"
        $back = Restore-Old $app $oldHelper $oldHttps $newRules $switched $oldPorts
        $first.Exception.Data['back'] = $back
        throw $first
    }
    # The new version works. What follows cannot undo that any more, so a fault here is only written down.
    try { $oldRules | Remove-NetFirewallRule } catch { Write-Note "Old firewall rules: $($_.Exception.Message)" }
    $icon = $true; $trayMoved = $false
    try { Stop-ScheduledTask -TaskName $Tray -ErrorAction SilentlyContinue } catch { Write-Note "Old tray: $($_.Exception.Message)" }
    try { Register-Tray $app; $trayMoved = $true } catch { $icon = $false; Write-Note "Tray: $($_.Exception.Message)" }
    try { Start-ScheduledTask -TaskName $Tray } catch { $icon = $false; Write-Note "Tray start: $($_.Exception.Message)" }
    # While the tray task still names the old files, they stay: it needs them at the next sign-in.
    if ($trayMoved) { try { Remove-Old $app } catch { Write-Note "Old files: $($_.Exception.Message)" } }
    try { Set-Content -Path (Join-Path ([Environment]::GetFolderPath('CommonDesktopDirectory')) 'PC Monitor settings.url') -Value "[InternetShortcut]`r`nURL=http://localhost:8086/" -Encoding ASCII } catch { Write-Note "Desktop icon: $($_.Exception.Message)" }
    if ($hadKey -and -not $oldOpen) { Remove-Item (Join-Path $Dir 'key.txt') -Force -ErrorAction SilentlyContinue }
    foreach ($f in $faults) { Write-Note "Encryption: $f" }
    Write-Note "Version $NewVersion runs. Encrypted port: $port"
    return @{ update = [bool]$oldHelper; port = $port; icon = $icon }
}

# Puts the earlier version back. Says whether it answers.
function Restore-Old([string]$app, [string]$oldHelper, $oldHttps, $newRules, [bool]$switched, $oldPorts) {
    try { $newRules | Remove-NetFirewallRule } catch { }
    $runs = $true
    if ($switched) {
        try { Stop-ScheduledTask -TaskName $Task -ErrorAction SilentlyContinue } catch { }
        try {
            if ($null -ne $oldHttps) { [IO.File]::WriteAllText((Join-Path $Dir 'https.json'), $oldHttps) }
            Remove-Item -Path (Join-Path $Dir 'open-page.txt') -Force -ErrorAction SilentlyContinue
            if ($oldPorts) { try { Restore-Ports $oldPorts } catch { Write-Note "Ports: $($_.Exception.Message)" } }
            if ($oldHelper) {
                Register-ScheduledTask -TaskName $Task -Xml $oldHelper -Force | Out-Null
                Stop-Helper
                Start-ScheduledTask -TaskName $Task
                $runs = Test-Answers '' $StartSeconds
            }
            else { Unregister-ScheduledTask -TaskName $Task -Confirm:$false -ErrorAction SilentlyContinue }
        } catch { Write-Note "Going back failed: $($_.Exception.Message)"; $runs = $false }
    }
    # Never the folder that the task names.
    $named = Get-TaskText $Task
    if ($named -notlike "*$(Split-Path $app -Leaf)*" -and ($named -or -not (Get-ScheduledTask -TaskName $Task -ErrorAction SilentlyContinue))) { Remove-Item -LiteralPath $app -Recurse -Force -ErrorAction SilentlyContinue }
    return $runs
}

# Only the version that runs stays. What cannot be removed now goes at the next update.
function Remove-Old([string]$app) {
    foreach ($x in @(Get-ChildItem -Path $Dir -Directory -Filter 'app-*' | Where-Object { $_.FullName -ne $app })) { Remove-Item -LiteralPath $x.FullName -Recurse -Force -ErrorAction SilentlyContinue }
    foreach ($f in $Files + 'lhm', 'lhm.zip', 'blender_progress.py') { Remove-Item -LiteralPath (Join-Path $Dir $f) -Recurse -Force -ErrorAction SilentlyContinue }
    Remove-Item (Join-Path $env:ProgramData 'PCMonitorHelper') -Recurse -Force -ErrorAction SilentlyContinue
}

# --- From the start to the last word ---
function Start-Setup {
    if (-not (Test-Admin)) { throw 'Please run this as administrator.' }
    Disable-ClickFreeze
    $once = New-Object Threading.Mutex($false, 'Global\PCMonitorSetup')
    try { $free = $once.WaitOne(0) } catch [Threading.AbandonedMutexException] { $free = $true }
    if (-not $free) { Write-Host 'PC Monitor is already being set up.'; Start-Sleep -Seconds 4; return }
    try {
        # Program Files is writable by administrators only, so nobody else can swap the scripts.
        New-Item -ItemType Directory -Force -Path $Dir | Out-Null
        if ((Test-Path $Log) -and (Get-Item $Log).Length -gt 200KB) { Remove-Item $Log -Force }
        $update = [bool](Get-ScheduledTask -TaskName $Task -ErrorAction SilentlyContinue)
        Write-Host "`n$(if ($update) { 'Updating' } else { 'Setting up' }) PC Monitor" -ForegroundColor Cyan
        Write-Host "You do not have to do anything. This window closes by itself.`n"
        Write-Note "--- $(if ($update) { 'Update' } else { 'Setup' }) to $NewVersion, Windows $([Environment]::OSVersion.Version)"
        while ($true) {
            try { $done = Install-Version; break }
            catch {
                $e = $_.Exception.GetBaseException()
                $say = $(if ($e.Data['say']) { $e.Data['say'] } elseif ($_.Exception.Data['say']) { $_.Exception.Data['say'] } else { 'Something unexpected stopped the setup. Send the log file to ask for help.' })
                $what = $(if (-not $update) { 'PC Monitor was not installed.' } elseif ('untouched' -eq $_.Exception.Data['back']) { 'The update did not work. Your earlier version is still running.' } elseif ($_.Exception.Data['back']) { 'The update did not work. Your earlier version is running again.' } else { 'The update did not work, and your earlier version did not start again. Restart the PC.' })
                if ((Show-Box "$what`n`n$say`n`nDetails: $Log" 'RetryCancel') -ne 'Retry') { return }
                Write-Host ''
            }
        }
        Show-End $done
    } finally { $once.ReleaseMutex(); $once.Dispose() }
}

function Show-End($done) {
    Write-Host ''
    if (-not $done.port) { [void](Show-Box 'PC Monitor is installed, but phones cannot connect yet. Its page shows why.'); return }
    if ($done.update) { Write-Host 'PC Monitor is up to date. Your phones and settings were kept.' -ForegroundColor Green; Write-Host 'Update the app on your phone too.' }
    else { Write-Host "PC Monitor is ready.$(if ($done.icon) { ' Opening its page...' })" -ForegroundColor Green }
    if ($done.update -and $done.icon) { Write-Host 'Opening its page...' }
    if (-not $done.icon) {
        # Without the tray program nothing can open the page.
        Write-Host 'Open it with the PC Monitor settings icon on your desktop.'
        Write-Host 'The icon near the clock could not be started. Sign out of Windows and in again.' -ForegroundColor Yellow
        Start-Sleep -Seconds 10
        return
    }
    # The tray program opens the page as the signed-in person. The helper removes this file when the page was asked for.
    $openFile = Join-Path $Dir 'open-page.txt'
    for ($i = 0; $i -lt 40 -and (Test-Path $openFile); $i++) { Start-Sleep -Milliseconds 250 }
    if (Test-Path $openFile) { Write-Host 'Open it with the PC Monitor settings icon on your desktop.'; Start-Sleep -Seconds 10 }
    else { Start-Sleep -Seconds $(if ($done.update) { 5 } else { 3 }) }
}

# The tests load this file with a dot in front, which only defines the functions.
if ($MyInvocation.InvocationName -ne '.') {
    if ($Ask) { Start-Asked } else {
        # A window that closes at once would hide a fault that nobody thought of.
        try { Start-Setup } catch { [void](Show-Box "Something unexpected stopped the setup. Send the log file to ask for help.`n`n$($_.Exception.Message)`n`nDetails: $Log") }
    }
    exit 0
}
