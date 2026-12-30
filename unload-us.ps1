# Unloads the standard US keyboard layout (0x04090409) from the current session
# so only USNT (0xF0C00409) remains loaded and visible in the taskbar switcher.

$ErrorActionPreference = 'SilentlyContinue'

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;

public static class UsntKeyboard {
    [DllImport("user32.dll")]
    public static extern bool UnloadKeyboardLayout(IntPtr hkl);

    [DllImport("user32.dll")]
    public static extern int GetKeyboardLayoutList(int nBuff, [Out] IntPtr[] lpList);
}
"@

$usHkl = [IntPtr]0x04090409
[void][UsntKeyboard]::UnloadKeyboardLayout($usHkl)
