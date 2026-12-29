# Removes the PC Monitor helper. Run as administrator.
$task = 'PC Monitor helper'
Stop-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue
Unregister-ScheduledTask -TaskName $task -Confirm:$false -ErrorAction SilentlyContinue
Stop-ScheduledTask -TaskName 'PC Monitor notices' -ErrorAction SilentlyContinue
Unregister-ScheduledTask -TaskName 'PC Monitor notices' -Confirm:$false -ErrorAction SilentlyContinue
Remove-Item (Join-Path ([Environment]::GetFolderPath('CommonDesktopDirectory')) 'PC Monitor settings.url') -ErrorAction SilentlyContinue
Get-NetFirewallRule -DisplayName 'PC Monitor helper' -ErrorAction SilentlyContinue | Remove-NetFirewallRule
# Only a port setting that install.ps1 made is removed.
foreach ($port in 8088, 8098, 8108) {
    if ((& netsh.exe http show sslcert "ipport=0.0.0.0:$port" | Out-String) -like '*{7c1f1d0a-3d0e-4c55-9a0e-16d5a1f0c165}*') { & netsh.exe http delete sslcert "ipport=0.0.0.0:$port" | Out-Null }
}
Get-ChildItem Cert:\LocalMachine\My | Where-Object { $_.Subject -eq 'CN=PC Monitor helper' } | ForEach-Object { Remove-Item "Cert:\LocalMachine\My\$($_.Thumbprint)" -DeleteKey -Force }
# The folder of every version, with phones, settings and history. The helper needs a moment to let go of its files.
$dir = Join-Path $env:ProgramFiles 'PCMonitorHelper'
for ($i = 0; $i -lt 20 -and (Test-Path $dir); $i++) { Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue; if (Test-Path $dir) { Start-Sleep -Milliseconds 500 } }
if (Test-Path $dir) { Write-Host "Restart the PC, then delete this folder: $dir" } else { Write-Host 'PC Monitor helper removed.' }
