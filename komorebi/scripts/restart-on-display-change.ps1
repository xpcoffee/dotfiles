<#
.SYNOPSIS
  Restarts komorebi + whkd when the display layout has changed (e.g. you connected
  to or disconnected from this machine over Remote Desktop).

.DESCRIPTION
  komorebi enumerates monitors at startup. Over RDP the session exposes a different
  set of monitors (one virtual display sized to the client), and komorebi's own
  reconciliation can get stuck ("potential monitor removal detected (4 vs 1)" looping
  in %TEMP%\komorebi.log.*), leaving windows tiled to the wrong size. A clean restart
  re-enumerates the monitors.

  The script compares the current monitor layout against the one it saw last time and
  only restarts when it differs, so ordinary lock/unlock cycles don't disturb anything.

  Run it by hand, or register it so Windows runs it on RDP connect / console connect /
  unlock:

    .\restart-on-display-change.ps1 -Install     # register the scheduled task
    .\restart-on-display-change.ps1 -Uninstall   # remove it
    .\restart-on-display-change.ps1 -Force       # restart now, regardless of layout

  Log: %TEMP%\komorebi-display-restart.log
#>

[CmdletBinding()]
param(
    [switch]$Install,
    [switch]$Uninstall,
    [switch]$Force,
    [int]$SettleSeconds = 8
)

$TaskName = "komorebi-restart-on-display-change"
$SigFile  = Join-Path $env:LOCALAPPDATA "komorebi-display-layout.txt"
$LogFile  = Join-Path $env:TEMP "komorebi-display-restart.log"

function Write-Log {
    param([string]$Message)
    "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $Message" | Add-Content -Path $LogFile
}

# --- Register / unregister the scheduled task --------------------------------
if ($Uninstall) {
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue
    Write-Host "Removed scheduled task '$TaskName'."
    return
}

if ($Install) {
    $user   = "$env:USERDOMAIN\$env:USERNAME"
    $script = $MyInvocation.MyCommand.Path

    # Session-state triggers aren't exposed by New-ScheduledTaskTrigger, so build them
    # from the CIM class. StateChange: 1 = ConsoleConnect, 3 = RemoteConnect, 8 = SessionUnlock.
    $cls = Get-CimClass -ClassName MSFT_TaskSessionStateChangeTrigger `
                        -Namespace Root/Microsoft/Windows/TaskScheduler
    $triggers = foreach ($state in 1, 3, 8) {
        New-CimInstance -CimClass $cls -ClientOnly -Property @{
            StateChange = $state
            UserId      = $user
            Enabled     = $true
        }
    }

    # conhost --headless, not powershell -WindowStyle Hidden: with Windows Terminal as
    # the default console, "hidden" opens a real Terminal window and minimizes it,
    # which komorebi tiles onto the Coding workspace as a ghost.
    $action = New-ScheduledTaskAction -Execute "conhost.exe" -Argument (
        "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$script`"")
    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
        -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 2)
    # InteractiveToken: runs inside your desktop session, which komorebi needs to see the
    # right monitors and windows. No admin rights required.
    $principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited

    Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $triggers `
        -Settings $settings -Principal $principal -Force | Out-Null
    Write-Host "Registered scheduled task '$TaskName' (RDP connect, console connect, unlock)."
    return
}

# --- Main: restart komorebi if the layout changed ----------------------------
Start-Sleep -Seconds $SettleSeconds   # let Windows finish resizing the session's display

Add-Type -AssemblyName System.Windows.Forms
$layout = ([System.Windows.Forms.Screen]::AllScreens |
    Sort-Object { $_.Bounds.X }, { $_.Bounds.Y } |
    ForEach-Object { "$($_.Bounds.X),$($_.Bounds.Y),$($_.Bounds.Width)x$($_.Bounds.Height)" }) -join ";"

$previous = if (Test-Path $SigFile) { (Get-Content $SigFile -Raw).Trim() } else { "" }

if (-not $Force -and $layout -eq $previous) {
    Write-Log "layout unchanged ($layout), nothing to do"
    return
}

Write-Log "layout changed: '$previous' -> '$layout', restarting komorebi"
Set-Content -Path $SigFile -Value $layout

komorebic stop --whkd 2>&1 | ForEach-Object { Write-Log "stop: $_" }
Start-Sleep -Seconds 2

# A wedged komorebi may ignore a clean stop; kill it so the new instance can bind its socket.
if (Get-Process komorebi, whkd -ErrorAction SilentlyContinue) {
    Write-Log "komorebi/whkd still running after stop, killing"
    Get-Process komorebi, whkd -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Seconds 1
}
# A hard kill can leave a stale socket behind that blocks the next start (see README).
Remove-Item (Join-Path $env:LOCALAPPDATA "komorebi\komorebi.sock") -Force -ErrorAction SilentlyContinue

komorebic start --whkd 2>&1 | ForEach-Object { Write-Log "start: $_" }
Write-Log "done"
