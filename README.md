<p align="center">
  <img src="assets/usnt-icon.svg" width="112" alt="USNT Layout icon">
</p>

<h1 align="center">USNT Layout</h1>

<p align="center">
  <strong>An American (US) keyboard layout for Windows, built with ABNT2 as a reference.</strong><br>
  Right Alt (<code>AltGr</code>) brings back the missing Brazilian keys without leaving the US layout.
</p>

<p align="center">
  <a href="#install"><img src="https://img.shields.io/badge/Windows-10%20%2F%2011-0078D4" alt="Windows 10 and 11"></a>
  <img src="https://img.shields.io/badge/MSKLC-1.4-475569" alt="Built with MSKLC 1.4">
  <img src="https://img.shields.io/badge/Anti--Cheat-Native%20Win32-10B981" alt="Native Win32, no input hooks">
</p>

<p align="center">
  <a href="#features">Features</a> ·
  <a href="#install">Install</a> ·
  <a href="#how-it-works">How it works</a> ·
  <a href="#uninstall">Uninstall</a> ·
  <a href="#files">Files</a>
</p>

USNT is a custom keyboard layout created with **Microsoft Keyboard Layout Creator (MSKLC) 1.4**. It uses **ABNT2** as its reference while staying installed as a **US (`en-US`)** keyboard, using **Right Alt (`AltGr`)** for the missing keys and accents.

Because it is a native Windows layout DLL — not a background AutoHotkey or hook-based remapper — it has zero latency, no tray app running all day, and no conflicts with kernel anti-cheats (Riot Vanguard, EasyAntiCheat, Call of Duty, etc.).

## Features

- **Native US (`en-US`) base** with **ABNT2** reference mappings via **Right Alt (`AltGr`)**.
- **One-command setup after formatting Windows** — installs the MSI and locks your profile to USNT automatically.
- **No `wininit.exe - Bad Image` boot popups** — keeps the Welcome/Logon screen (`.DEFAULT`) on built-in `KBDUS.DLL`.
- **No duplicate `US` keyboard in the taskbar** — automatically unloads the fallback `0x04090409` layout at logon and unlock.
- **No accidental switching** — disables `Alt+Shift` / `Ctrl+Shift` layout-switch hotkeys.
- **Zero background processes & anti-cheat safe** — pure Win32 keyboard layout DLL.

## Install

Open **PowerShell as Administrator** and run:

```powershell
irm https://raw.githubusercontent.com/lucasvhol/usnt-layout/main/install.ps1 | iex
```

Or clone and run locally:

```powershell
git clone https://github.com/lucasvhol/usnt-layout.git
cd usnt-layout
.\install.ps1
```

That's it. Standard `US` is unloaded from the current session immediately, and future reboots will keep only **USNT** loaded.

### Optional flags

```powershell
.\install.ps1 -SkipMsi            # Reapply settings and task without running the MSI
.\install.ps1 -SkipSystemDefault  # Leave HKEY_USERS\.DEFAULT unchanged
```

## How it works

On Windows 11 with **HVCI / VBS** enabled, `wininit.exe` runs as a Windows-signed protected process and refuses to load unsigned MSKLC DLLs (`0xc0000428`, Code Integrity event `3033`). If a custom layout is set in `.DEFAULT`, every boot produces two harmless `wininit.exe - Bad Image` popups **and** Windows injects standard `US` (`0x04090409`) as a session fallback alongside `USNT` (`0xF0C00409`).

`install.ps1` solves both cleanly without touching system files or disabling Windows security:

| Step | What it does |
| --- | --- |
| **1. Layout install** | Runs `USNT_amd64.msi` silently (with its required `amd64/`, `wow64/`, `i386/`, `ia64/` DLL folders) if `a0000409` isn't registered yet. |
| **2. User profile** | Sets `en-US` → `0409:A0000409` as the sole language tip and pins `InputMethodOverride`. |
| **3. Welcome screen** | Keeps `.DEFAULT` on built-in `KBDUS.DLL` (`00000409`) so `wininit.exe` never fails on unsigned `USNT.dll` at boot. |
| **4. Hotkeys** | Disables `Alt+Shift` and `Ctrl+Shift` layout-switch hotkeys in `HKCU:\Keyboard Layout\Toggle`. |
| **5. Auto-unload task** | Installs `unload-us.ps1` to `%LOCALAPPDATA%\usnt-layout\` and registers a hidden per-user Scheduled Task (`USNT-UnloadUS`) triggered at **Logon** and **Workstation Unlock** to call `UnloadKeyboardLayout(0x04090409)`. |

> [!NOTE]
> `USNT.dll` is only blocked inside `wininit.exe`. Normal user apps, browsers, terminals, editors, and games load it normally — and keeping `.DEFAULT` on `KBDUS.DLL` also guarantees a working keyboard in recovery/UAC prompts.

> [!TIP]
> If you ever edit the layout in MSKLC, keep your `.klc` source file in this repo and rebuild `USNT_amd64.msi` + the four DLL folders before pushing.

## Uninstall

Run in **PowerShell as Administrator**:

```powershell
.\uninstall.ps1            # Removes the scheduled task, helper script, and hotkey overrides
.\uninstall.ps1 -RemoveMsi # Also restores standard US (0409:00000409) and uninstalls the MSI
```

## Files

```text
usnt-layout/
├── assets/
│   └── usnt-icon.svg       # Repo logo
├── amd64/USNT.dll          # Required by USNT_amd64.msi (external media)
├── wow64/USNT.dll
├── i386/USNT.dll
├── ia64/USNT.dll
├── USNT_amd64.msi          # MSKLC 1.4 installer (v1.0.3.40)
├── install.ps1             # One-command setup after formatting Windows
├── unload-us.ps1           # Calls UnloadKeyboardLayout(0x04090409)
├── uninstall.ps1           # Reverts task, settings, and optionally the MSI
└── README.md
```
