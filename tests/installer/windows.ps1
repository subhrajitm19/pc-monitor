# Stand-ins for the parts of Windows that install.ps1 uses, so that the real install.ps1 can run on Linux with PowerShell 7.
# The scheduled tasks, certificate ports and firewall rules are kept in $env:FAKE/state.json. "Starting the task" really
# starts the agent.ps1 that the task names. $env:FAKE_FAIL names a step that must fail, $env:FAKE_KILL one where the
# setup is stopped dead. Nothing here can reach a real PC.
param([string]$Setup, [switch]$Library)
$env:ProgramFiles = Join-Path $env:FAKE 'Program Files'
$env:ProgramData = Join-Path $env:FAKE 'ProgramData'
. $Setup
$StartSeconds = 25   # a helper that never answers need not take the tests 90 seconds
$StateFile = Join-Path $env:FAKE 'state.json'
function Get-Fake { if (Test-Path $StateFile) { return Get-Content $StateFile -Raw | ConvertFrom-Json -AsHashtable }; return @{ tasks = @{}; ports = @{}; rules = @{} } }
function Set-Fake($s) { ConvertTo-Json $s -Depth 6 | Set-Content $StateFile }
function Write-Call([string]$what) {
    Add-Content (Join-Path $env:FAKE 'calls.log') $what
    if ($env:FAKE_KILL -and $what -like $env:FAKE_KILL) { [Diagnostics.Process]::GetCurrentProcess().Kill() }
    if ($env:FAKE_FAIL -and $what -like $env:FAKE_FAIL) {
        $once = Join-Path $env:FAKE 'failed-once'
        if ($env:FAKE_FAIL_ONCE -and (Test-Path $once)) { return }
        Set-Content $once ''
        throw "stand-in: $what fails"
    }
}
function Test-Admin { return $true }
function Disable-ClickFreeze { Write-Call 'quickedit' }
function Show-Box([string]$text, [string]$buttons = 'OK') {
    Add-Content (Join-Path $env:FAKE 'boxes.log') ("[$buttons] " + $text.Replace("`n", ' | '))
    $answers = @("$env:FAKE_ANSWERS".Split(',')); $env:FAKE_ANSWERS = ($answers | Select-Object -Skip 1) -join ','
    return $answers[0]
}
function Start-Sleep { param($Seconds, $Milliseconds) if ($Milliseconds) { [Threading.Thread]::Sleep($Milliseconds) } elseif ($Seconds -le 1) { [Threading.Thread]::Sleep(1000 * $Seconds) } else { Write-Call "sleep $Seconds" } }
function icacls.exe { $global:LASTEXITCODE = 0 }
function Get-ScheduledTask { [CmdletBinding()] param($TaskName) $t = (Get-Fake).tasks[$TaskName]; if ($t) { return [pscustomobject]@{ TaskName = $TaskName; State = 'Ready' } } }
function Export-ScheduledTask { [CmdletBinding()] param($TaskName) $t = (Get-Fake).tasks[$TaskName]; if (-not $t) { throw 'no such task' }; if ($env:FAKE_FAIL -eq 'export') { throw 'stand-in: export fails' }; return "<Task>$($t.file)</Task>" }
function New-ScheduledTaskAction { param($Execute, $Argument) return $Argument }
function New-ScheduledTaskTrigger { param([switch]$AtStartup, [switch]$AtLogOn) return 'trigger' }
function New-ScheduledTaskPrincipal { param($UserId, $LogonType, $RunLevel, $GroupId) return "$UserId$GroupId" }
function New-ScheduledTaskSettingsSet { param($ExecutionTimeLimit, $RestartCount, $RestartInterval, $Priority, [switch]$AllowStartIfOnBatteries, [switch]$DontStopIfGoingOnBatteries) return 'settings' }
function Register-ScheduledTask {
    [CmdletBinding()] param($TaskName, $Action, $Trigger, $Principal, $Settings, $Xml, [switch]$Force)
    Write-Call "register $TaskName"
    $file = $(if ($Xml) { $Xml -replace '</?Task>' } elseif ($Action -match '-File "(.+)"$') { $Matches[1] } else { throw "odd action: $Action" })
    $s = Get-Fake; $s.tasks[$TaskName] = @{ file = $file; who = $Principal }; Set-Fake $s
}
function Unregister-ScheduledTask { [CmdletBinding(SupportsShouldProcess)] param($TaskName) $s = Get-Fake; $s.tasks.Remove($TaskName); Set-Fake $s }
function Stop-ScheduledTask {
    [CmdletBinding()] param($TaskName)
    $file = Join-Path $env:FAKE "$TaskName.pid"
    if (Test-Path $file) { Stop-Process -Id ([int](Get-Content $file)) -Force -ErrorAction SilentlyContinue; Remove-Item $file }
    Write-Call "stopped $TaskName"
}
function Start-ScheduledTask {
    [CmdletBinding()] param($TaskName)
    Write-Call "start $TaskName"
    $script = (Get-Fake).tasks[$TaskName].file
    if ($TaskName -ne 'PC Monitor helper') { return }
    $p = Start-Process pwsh -PassThru -ArgumentList '-NoProfile', '-NonInteractive', '-File', "`"$script`"" -RedirectStandardOutput (Join-Path $env:FAKE 'agent.out') -RedirectStandardError (Join-Path $env:FAKE 'agent.err')
    Set-Content (Join-Path $env:FAKE "$TaskName.pid") $p.Id
}
function Get-NetTCPConnection { [CmdletBinding()] param($LocalPort, $State) $c = New-Object Net.Sockets.TcpClient; try { $c.Connect('127.0.0.1', $LocalPort); return 1 } catch { } finally { $c.Dispose() } }
function Get-HelperCert { Write-Call 'certificate'; return @{ Thumbprint = 'AB12' + '0' * 36 } }
function Get-Fingerprint { return ('ab' * 32) }
function Test-Encrypted { param($port) Write-Call "try port $port" }
function netsh.exe {
    $global:LASTEXITCODE = 0
    $s = Get-Fake; $port = ("$args" -replace '^.*ipport=0\.0\.0\.0:(\d+).*$', '$1')
    if ($args[1] -eq 'show') { return [string]$s.ports[$port] }
    if ($args[1] -eq 'add') { Write-Call "bind $port"; $s.ports[$port] = "$args" }
    if ($args[1] -eq 'delete') { $s.ports.Remove($port) }
    Set-Fake $s
}
function Get-NetFirewallRule { [CmdletBinding()] param($DisplayName) foreach ($id in (Get-Fake).rules.Keys) { [pscustomobject]@{ Id = $id } } }
function New-NetFirewallRule { param($DisplayName, $Direction, $Protocol, $LocalPort, $Profile, $RemoteAddress, $Action, $InterfaceAlias) Write-Call "rule $LocalPort"; $s = Get-Fake; $id = [guid]::NewGuid().ToString(); $s.rules[$id] = "$LocalPort $Profile $RemoteAddress"; Set-Fake $s; return [pscustomobject]@{ Id = $id } }
function Remove-NetFirewallRule { [CmdletBinding()] param([Parameter(ValueFromPipeline)]$Rule) process { if ($Rule) { $s = Get-Fake; $s.rules.Remove($Rule.Id); Set-Fake $s } } }
function Get-NetAdapter { [CmdletBinding()] param([switch]$IncludeHidden) }
function Test-PawnIO { return $env:FAKE_PAWNIO -eq '1' }
function Get-PublicNetworks { }
function Get-Download([string]$url, [string]$to) { Write-Call 'download'; if ($env:FAKE_ZIP) { Copy-Item $env:FAKE_ZIP $to } else { Set-Content $to 'not the file' } }
if (-not $Library) { Start-Setup }
