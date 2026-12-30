#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Removes the USNT helper task and restores standard US keyboard defaults.

.PARAMETER RemoveMsi
    Also uninstall the USNT keyboard layout MSI package.
#>
[CmdletBinding()]
param(
    [switch]$RemoveMsi
)

$ErrorActionPreference = 'Stop'

$TaskName    = 'USNT-UnloadUS'
$InstallDir  = Join-Path $env:LOCALAPPDATA 'usnt-layout'
$ProductCode = '{F62A2376-C85C-49EA-8484-AC3A8E404D84}'

if (Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue) {
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
    Write-Host "Removed scheduled task '$TaskName'." -ForegroundColor Cyan
}

if (Test-Path -LiteralPath $InstallDir) {
    Remove-Item -LiteralPath $InstallDir -Recurse -Force
    Write-Host "Removed $InstallDir." -ForegroundColor Cyan
}

# Re-enable default layout toggle behavior.
$toggleKey = 'HKCU:\Keyboard Layout\Toggle'
if (Test-Path -LiteralPath $toggleKey) {
    foreach ($name in @('Hotkey', 'Language Hotkey', 'Layout Hotkey')) {
        Remove-ItemProperty -LiteralPath $toggleKey -Name $name -ErrorAction SilentlyContinue
    }
}

# Restore standard US layout if removing the MSI.
if ($RemoveMsi) {
    Write-Host 'Restoring standard US (0409:00000409)...' -ForegroundColor Cyan
    $restoreCmd = @"
`$list = New-WinUserLanguageList en-US
`$list[0].InputMethodTips.Clear()
`$list[0].InputMethodTips.Add('0409:00000409')
Set-WinUserLanguageList `$list -Force
Set-WinDefaultInputMethodOverride
"@
    & powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command $restoreCmd

    Write-Host 'Uninstalling USNT MSI...' -ForegroundColor Cyan
    $proc = Start-Process -FilePath 'msiexec.exe' -ArgumentList @('/x', $ProductCode, '/qn', '/norestart') -Wait -PassThru
    if ($proc.ExitCode -notin @(0, 1605, 3010)) {
        throw "msiexec uninstall failed with exit code $($proc.ExitCode)."
    }
}

Write-Host 'Done.' -ForegroundColor Green
