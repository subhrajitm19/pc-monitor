# Runs as the signed-in person: a tray icon that shows the helper's notices and opens its settings page.
$ErrorActionPreference = 'Stop'
$once = New-Object System.Threading.Mutex($false, 'Local\PCMonitorNotify')
# After an update the icon before this one may still be closing, or was stopped while it held the lock.
try { if (-not $once.WaitOne(15000)) { return } } catch [System.Threading.AbandonedMutexException] { }
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$page = 'http://localhost:8086/'
$icon = New-Object System.Windows.Forms.NotifyIcon
$icon.Icon = [System.Drawing.SystemIcons]::Information
$icon.Text = 'PC Monitor'
$menu = New-Object System.Windows.Forms.ContextMenuStrip
[void]$menu.Items.Add('Open settings', $null, { Start-Process $page })
[void]$menu.Items.Add('Close this icon', $null, { $icon.Visible = $false; [System.Windows.Forms.Application]::Exit() })
$icon.ContextMenuStrip = $menu
$icon.add_DoubleClick({ Start-Process $page })
# A notice about an alert opens that alert.
$script:open = ''
$icon.add_BalloonTipClicked({ Start-Process ($page + $script:open) })
$icon.Visible = $true
$script:last = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() - 60000

# The helper can ask for two things and nothing else: the page, and PawnIO. The commands are written here. Nothing that
# arrives becomes part of one, because any program on this PC could pretend to be the helper.
$Places = @{ overview = ''; troubleshoot = '#options-troubleshoot' }
function Start-Asked($job) {
    $id = [long]$job.id; $session = [int]$job.session
    if ($job.do -isnot [string] -or $id -le 0 -or $id -eq $script:did -or ($session -ge 0 -and $session -ne $OwnSession)) { return }
    if ($job.do -ceq 'open') { $script:did = $id; $script:said = "?take=$id"; Start-Process ($page + $Places[[string]$job.at]) }
    elseif ($job.do -ceq 'pawnio' -and -not $script:install) {
        $script:did = $id
        $script:said = "?take=$id"
        try { $script:install = @{ id = $id; process = (Start-Winget) } } catch { $script:said = "?take=$id&end=$id&how=nowinget" }
    }
}
# Windows asks its administrator question by itself.
function Start-Winget {
    return Start-Process winget -ArgumentList 'install --exact --id namazso.PawnIO --source winget --accept-package-agreements --accept-source-agreements' -WindowStyle Hidden -PassThru
}
$OwnSession = [Diagnostics.Process]::GetCurrentProcess().SessionId
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 4000
$script:did = [long]0
$script:install = $null   # winget, while it runs
$script:said = ''         # what the helper has to know at the next look
$timer.add_Tick({
    try {
        if ($script:install -and $script:install.process.HasExited) { $script:said = "?take=$($script:install.id)&end=$($script:install.id)"; $script:install = $null }
        $n = Invoke-RestMethod -UseBasicParsing -Uri "http://127.0.0.1:8086/local/notice$($script:said)" -TimeoutSec 2
        $script:said = ''
        if ($n.job) { Start-Asked $n.job }
        if ([long]$n.id -gt $script:last) { $script:last = [long]$n.id; $script:open = $(if ([long]$n.alert -gt 0) { "#alerts/$([long]$n.alert)" } else { '' }); $icon.ShowBalloonTip(5000, $n.title, $n.text, 'Info') }
    } catch { }
})
$timer.Start()
[System.Windows.Forms.Application]::Run()
