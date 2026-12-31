# auto-sleep.ps1 -- Sue nightly idle-check sleep (scheduled task "Sue-AutoSleep", daily 23:50).
# 2026-12-31 v2: no dialog, no click -- just watch. When the user has been idle
# (no mouse/keyboard input) for IdleMinutes, sleep (S3). No upper limit: if he keeps
# working, the script keeps waiting (his autonomy).
# Demo (no real sleep): powershell -NoProfile -ExecutionPolicy Bypass -File auto-sleep.ps1 -Demo -IdleSeconds 5
param([int]$IdleMinutes = 5, [int]$IdleSeconds = 0, [switch]$Demo)
$ErrorActionPreference = 'Stop'

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class SueIdle {
    [StructLayout(LayoutKind.Sequential)]
    public struct LASTINPUTINFO { public uint cbSize; public uint dwTime; }
    [DllImport("user32.dll")]
    public static extern bool GetLastInputInfo(ref LASTINPUTINFO plii);
    [DllImport("powrprof.dll", SetLastError = true)]
    public static extern bool SetSuspendState(bool hibernate, bool forceCritical, bool disableWakeEvent);
    public static uint IdleMs() {
        LASTINPUTINFO lii = new LASTINPUTINFO();
        lii.cbSize = (uint)Marshal.SizeOf(typeof(LASTINPUTINFO));
        if (!GetLastInputInfo(ref lii)) return 0;
        uint now = unchecked((uint)Environment.TickCount);
        return unchecked(now - lii.dwTime);
    }
}
"@

$logDir = 'I:\PJ sue\memory\tmp'
if (-not (Test-Path -LiteralPath $logDir)) { New-Item -ItemType Directory -Path $logDir | Out-Null }
$logFile = Join-Path $logDir 'sleep-idle.log'
function Write-Log([string]$m) {
    try { Add-Content -LiteralPath $logFile -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' ' + $m) -Encoding UTF8 } catch {}
}

if ($IdleSeconds -gt 0) { $thresholdMs = $IdleSeconds * 1000 } else { $thresholdMs = $IdleMinutes * 60 * 1000 }
$thrText = if ($IdleSeconds -gt 0) { "$IdleSeconds s (override)" } else { "$IdleMinutes min" }
Write-Log ("start: idle threshold " + $thrText + $(if ($Demo) { ", demo (no real sleep)" } else { "" }))

while ($true) {
    $idle = [SueIdle]::IdleMs()
    if ($idle -ge $thresholdMs) {
        $what = if ($Demo) { 'would sleep (demo)' } else { 'sleep' }
        Write-Log ("idle " + [math]::Round($idle / 1000.0, 1) + "s >= " + $thrText + " -> " + $what)
        if (-not $Demo) { [void][SueIdle]::SetSuspendState($false, $false, $false) }
        break
    }
    Start-Sleep -Seconds 5
}
