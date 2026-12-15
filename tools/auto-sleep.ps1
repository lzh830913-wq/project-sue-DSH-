# auto-sleep.ps1 -- Sue daily auto-sleep (23:55), scheduled task "Sue-AutoSleep".
# Sleep, not hibernate: SetSuspendState(hibernate=$false, ...).
# Written by 3080 for 老刘 2026-12-15. ASCII-only on purpose (PS 5.1 safe).
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class SueSuspend {
    [DllImport("powrprof.dll", SetLastError = true)]
    public static extern bool SetSuspendState(bool hibernate, bool forceCritical, bool disableWakeEvent);
}
"@
[SueSuspend]::SetSuspendState($false, $false, $false) | Out-Null
