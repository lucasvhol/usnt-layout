#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Installs the USNT keyboard layout and keeps it as the sole active layout.

.DESCRIPTION
    1. Installs USNT_amd64.msi silently if the a0000409 layout is not yet registered.
    2. Sets en-US -> 0409:A0000409 (USNT) as the only user layout and pins InputMethodOverride.
    3. Keeps the Welcome/Logon screen (.DEFAULT) on built-in US (KBDUS.DLL) so wininit.exe
       never throws unsigned-DLL "Bad Image" (0xc0000428) popups at boot.
    4. Disables Alt+Shift / Ctrl+Shift layout-switch hotkeys.
    5. Registers a hidden per-user scheduled task (USNT-UnloadUS) on Logon and Unlock to
       automatically unload the fallback 0x04090409 layout, and runs it immediately.

.PARAMETER SkipMsi
    Skip running USNT_amd64.msi even if the layout is not installed yet.

.PARAMETER SkipSystemDefault
    Do not touch HKEY_USERS\.DEFAULT (Welcome/Logon screen).
#>
[CmdletBinding()]
param(
    [switch]$SkipMsi,
    [switch]$SkipSystemDefault
)

$ErrorActionPreference = 'Stop'

$LayoutId   = 'a0000409'
$InputTip   = '0409:A0000409'
$LayoutKey  = "HKLM:\SYSTEM\CurrentControlSet\Control\Keyboard Layouts\$LayoutId"
$RepoDir    = $PSScriptRoot
$RepoZipUrl = 'https://github.com/lucasvhol/usnt-layout/archive/refs/heads/main.zip'

# Support running directly via: irm https://raw.githubusercontent.com/lucasvhol/usnt-layout/main/install.ps1 | iex
if (-not $RepoDir -or -not (Test-Path -LiteralPath (Join-Path $RepoDir 'unload-us.ps1'))) {
    $tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("usnt-layout-" + [Guid]::NewGuid().ToString('N'))
    $zipPath  = Join-Path $tempRoot 'usnt-layout.zip'
    try {
        New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null
        Write-Host 'Downloading usnt-layout from GitHub...' -ForegroundColor Cyan
        Invoke-WebRequest -Uri $RepoZipUrl -OutFile $zipPath -UseBasicParsing
        Expand-Archive -LiteralPath $zipPath -DestinationPath $tempRoot -Force
        $extracted = Join-Path $tempRoot 'usnt-layout-main'
        $forward = @{}
        if ($SkipMsi)           { $forward.SkipMsi = $true }
        if ($SkipSystemDefault) { $forward.SkipSystemDefault = $true }
        & (Join-Path $extracted 'install.ps1') @forward
        return
    } finally {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}

$MsiPath    = Join-Path $RepoDir 'USNT_amd64.msi'
$UnloadSrc  = Join-Path $RepoDir 'unload-us.ps1'
$InstallDir = Join-Path $env:LOCALAPPDATA 'usnt-layout'
$UnloadDst  = Join-Path $InstallDir 'unload-us.ps1'
$TaskName   = 'USNT-UnloadUS'

# 1. Install the MSKLC MSI if needed.
if (-not (Test-Path -LiteralPath $LayoutKey)) {
    if ($SkipMsi) {
        throw "USNT layout ($LayoutId) is not installed and -SkipMsi was specified."
    }
    if (-not (Test-Path -LiteralPath $MsiPath)) {
        throw "Missing installer: $MsiPath"
    }
    Write-Host 'Installing USNT_amd64.msi...' -ForegroundColor Cyan
    $proc = Start-Process -FilePath 'msiexec.exe' -ArgumentList @('/i', "`"$MsiPath`"", '/qn', '/norestart') -Wait -PassThru
    if ($proc.ExitCode -notin @(0, 3010)) {
        throw "msiexec failed with exit code $($proc.ExitCode)."
    }
    if (-not (Test-Path -LiteralPath $LayoutKey)) {
        throw "MSI finished, but $LayoutKey was not created."
    }
} else {
    Write-Host "USNT layout ($LayoutId) is already registered." -ForegroundColor DarkGray
}

# 2. Set USNT as the only input method in the current user profile.
# Use Windows PowerShell 5.1 for the International cmdlets so they work even if invoked from pwsh 7.
Write-Host 'Configuring user profile for USNT only...' -ForegroundColor Cyan
$intlCmd = @"
`$list = New-WinUserLanguageList en-US
`$list[0].InputMethodTips.Clear()
`$list[0].InputMethodTips.Add('$InputTip')
Set-WinUserLanguageList `$list -Force
Set-WinDefaultInputMethodOverride -InputTip '$InputTip'
"@
& powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command $intlCmd
if ($LASTEXITCODE -ne 0) {
    throw "Failed to update Windows user language list / input override (exit $LASTEXITCODE)."
}

# 3. Reset .DEFAULT (Welcome/Logon screen & SYSTEM) to built-in KBDUS.DLL so wininit.exe
#    does not emit "Bad Image" (0xc0000428) Code Integrity popups for unsigned USNT.dll at boot.
if (-not $SkipSystemDefault) {
    Write-Host 'Keeping Welcome/Logon screen (.DEFAULT) on built-in US to prevent boot popups...' -ForegroundColor Cyan
    $defaultPreload = 'Registry::HKEY_USERS\.DEFAULT\Keyboard Layout\Preload'
    $defaultSubs    = 'Registry::HKEY_USERS\.DEFAULT\Keyboard Layout\Substitutes'
    $defaultProfile = 'Registry::HKEY_USERS\.DEFAULT\Control Panel\International\User Profile\en-US'

    if (Test-Path -LiteralPath $defaultPreload) {
        $p = Get-ItemProperty -LiteralPath $defaultPreload
        foreach ($prop in $p.PSObject.Properties) {
            if ($prop.Name -notmatch '^PS' -and $prop.Name -ne '1') {
                Remove-ItemProperty -LiteralPath $defaultPreload -Name $prop.Name -ErrorAction SilentlyContinue
            }
        }
        Set-ItemProperty -LiteralPath $defaultPreload -Name '1' -Value '00000409'
    }

    if (Test-Path -LiteralPath $defaultSubs) {
        $s = Get-ItemProperty -LiteralPath $defaultSubs
        foreach ($prop in $s.PSObject.Properties) {
            if ($prop.Name -notmatch '^PS' -and $prop.Value -eq $LayoutId) {
                Remove-ItemProperty -LiteralPath $defaultSubs -Name $prop.Name -ErrorAction SilentlyContinue
            }
        }
    }

    if (Test-Path -LiteralPath $defaultProfile) {
        $u = Get-ItemProperty -LiteralPath $defaultProfile
        foreach ($prop in $u.PSObject.Properties) {
            if ($prop.Name -match '^0409:' -and $prop.Name -ne '0409:00000409') {
                Remove-ItemProperty -LiteralPath $defaultProfile -Name $prop.Name -ErrorAction SilentlyContinue
            }
        }
        Set-ItemProperty -LiteralPath $defaultProfile -Name '0409:00000409' -Value 1 -Type DWord
    }
}

# 4. Disable accidental layout-switching hotkeys (Alt+Shift / Ctrl+Shift).
Write-Host 'Disabling layout-switch hotkeys...' -ForegroundColor Cyan
$toggleKey = 'HKCU:\Keyboard Layout\Toggle'
if (-not (Test-Path -LiteralPath $toggleKey)) {
    New-Item -Path $toggleKey -Force | Out-Null
}
Set-ItemProperty -LiteralPath $toggleKey -Name 'Hotkey' -Value '3'
Set-ItemProperty -LiteralPath $toggleKey -Name 'Language Hotkey' -Value '3'
Set-ItemProperty -LiteralPath $toggleKey -Name 'Layout Hotkey' -Value '3'

# 5. Copy helper script and register hidden Logon + Unlock task to unload fallback 0x04090409.
Write-Host "Installing scheduled task '$TaskName'..." -ForegroundColor Cyan
New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
Copy-Item -LiteralPath $UnloadSrc -Destination $UnloadDst -Force

$userId = "$env:USERDOMAIN\$env:USERNAME"
$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$UnloadDst`""

$logonTrigger = New-ScheduledTaskTrigger -AtLogOn -User $userId
$unlockClass  = Get-CimClass -ClassName 'MSFT_TaskSessionStateChangeTrigger' -Namespace 'Root/Microsoft/Windows/TaskScheduler'
$unlockTrigger = New-CimInstance -CimClass $unlockClass -ClientOnly
$unlockTrigger.Enabled     = $true
$unlockTrigger.StateChange = 8  # TASK_SESSION_UNLOCK
$unlockTrigger.UserId      = $userId

$principal = New-ScheduledTaskPrincipal -UserId $userId -LogonType Interactive -RunLevel Limited
$settings  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 1)

Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger @($logonTrigger, $unlockTrigger) -Principal $principal -Settings $settings -Force | Out-Null

# 6. Run immediately so the current session drops standard US right away.
Write-Host 'Unloading fallback US layout (0x04090409) from the current session...' -ForegroundColor Cyan
& $UnloadDst

Write-Host ''
Write-Host 'Done! USNT is installed and set as your sole active layout.' -ForegroundColor Green
Write-Host 'Log off and back on (or reboot) once to confirm zero wininit.exe popups and only USNT in the taskbar.' -ForegroundColor DarkGray
