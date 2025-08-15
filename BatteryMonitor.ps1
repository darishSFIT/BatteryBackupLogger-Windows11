<#
.SYNOPSIS
Battery Backup Timer for Windows 11
.DESCRIPTION
Monitors battery percentage, shows notifications, and tracks battery backup duration
#>

# Configuration
$FullBatteryThreshold = 97
$LowBatteryThreshold = 10
$PauseRangeMin = 20
$PauseRangeMax = 89
$DisconnectNotificationThreshold = 90
$LogPath = "$env:USERPROFILE\Documents\BatteryBackup"
$RecordsFile = "$LogPath\battery_backup_records.csv"
$AverageFile = "$LogPath\battery_backup_average.txt"

# Ensure log directory exists
if (-not (Test-Path $LogPath)) {
    New-Item -Path $LogPath -ItemType Directory -Force
}

# Functions
function Get-BatteryStatus {
    $battery = Get-WmiObject -Class Win32_Battery
    if ($battery) {
        return @{
            Percentage = $battery.EstimatedChargeRemaining
            IsCharging = ($battery.BatteryStatus -eq 2)
        }
    }
    return $null
}

function Show-ToastNotification {
    param(
        [string]$Title,
        [string]$Message,
        [switch]$WithSound
    )
    
    $toastXml = @"
<toast>
    <visual>
        <binding template="ToastGeneric">
            <text>$Title</text>
            <text>$Message</text>
        </binding>
    </visual>
    $(if ($WithSound) { '<audio src="ms-winsoundevent:Notification.Default" />' })
</toast>
"@
    
    try {
        [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
        [Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] | Out-Null
        
        $xml = New-Object Windows.Data.Xml.Dom.XmlDocument
        $xml.LoadXml($toastXml)
        
        $toast = [Windows.UI.Notifications.ToastNotification]::new($xml)
        $notifier = [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier("PowerShell")
        $notifier.Show($toast)
    }
    catch {
        # Fallback to balloon tip
        Add-Type -AssemblyName System.Windows.Forms
        $balloon = New-Object System.Windows.Forms.NotifyIcon
        $balloon.Icon = [System.Drawing.SystemIcons]::Information
        $balloon.BalloonTipIcon = "Info"
        $balloon.BalloonTipTitle = $Title
        $balloon.BalloonTipText = $Message
        $balloon.Visible = $true
        $balloon.ShowBalloonTip(5000)
        
        if ($WithSound) {
            [System.Media.SystemSounds]::Asterisk.Play()
        }
        
        Start-Sleep -Seconds 6
        $balloon.Dispose()
    }
}

function Save-BatteryRecord {
    param([TimeSpan]$Duration)
    
    # Read existing records
    $records = @()
    if (Test-Path $RecordsFile) {
        $records = Import-Csv $RecordsFile
    }
    
    # Create new record
    $newRecord = [PSCustomObject]@{
        'Sr no' = ($records.Count + 1)
        'Date/Time of Saving' = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
        'Battery Backup (Duration)' = "{0:dd}d {0:hh}h {0:mm}m {0:ss}s" -f $Duration
    }
    
    # Add to records
    $records += $newRecord
    
    # Save records
    $records | Export-Csv -Path $RecordsFile -NoTypeInformation
    
    # Calculate and save average
    $totalSeconds = 0
    $count = 0
    foreach ($record in $records) {
        if ($record.'Battery Backup (Duration)' -match '(\d+)d (\d+)h (\d+)m (\d+)s') {
            $days = [int]$Matches[1]
            $hours = [int]$Matches[2]
            $minutes = [int]$Matches[3]
            $seconds = [int]$Matches[4]
            $totalSeconds += ($days * 86400) + ($hours * 3600) + ($minutes * 60) + $seconds
            $count++
        }
    }
    
    if ($count -gt 0) {
        $avgSeconds = $totalSeconds / $count
        $avgTimeSpan = [TimeSpan]::FromSeconds($avgSeconds)
        $avgText = "Average Battery Backup Duration: {0:dd}d {0:hh}h {0:mm}m {0:ss}s" -f $avgTimeSpan
        Set-Content -Path $AverageFile -Value $avgText
    }
}

# Main monitoring loop
Write-Host "Battery Backup Monitor Started - Press Ctrl+C to stop"
Write-Host "Log files will be saved to: $LogPath"

$timerRunning = $false
$startTime = $null
$pausedDuration = [TimeSpan]::Zero
$previousBatteryPercentage = $null
$timerResetThreshold = 90

while ($true) {
    $battery = Get-BatteryStatus
    
    if ($battery -eq $null) {
        Write-Host "No battery detected. Waiting..."
        Start-Sleep -Seconds 30
        continue
    }
    
    Write-Host "Battery: $($battery.Percentage)% | Charging: $($battery.IsCharging) | Timer: $timerRunning | Previous: $($previousBatteryPercentage)%"
    
    # Check if battery is above disconnect threshold and charging
    if ($battery.Percentage -ge $DisconnectNotificationThreshold -and $battery.IsCharging) {
        if (-not $timerRunning) {
            Show-ToastNotification -Title "Battery Above 90%" -Message "Please disconnect the charger to start battery backup timer" -WithSound
            Write-Host "Waiting for charger disconnect above $DisconnectNotificationThreshold%..."
        }
    }
    
    # Start timer when unplugged from 97% or above
    if ($battery.Percentage -ge $FullBatteryThreshold -and -not $battery.IsCharging -and -not $timerRunning) {
        $timerRunning = $true
        $startTime = Get-Date
        $pausedDuration = [TimeSpan]::Zero
        $previousBatteryPercentage = $battery.Percentage
        Show-ToastNotification -Title "Timer Started" -Message "Battery backup timer has started at $($battery.Percentage)%!"
        Write-Host "Timer started at $(Get-Date -Format 'HH:mm:ss') at $($battery.Percentage)%"
    }
    
    # Pause timer when charging in 20-89% range
    if ($timerRunning -and $battery.IsCharging -and $battery.Percentage -ge $PauseRangeMin -and $battery.Percentage -le $PauseRangeMax) {
        if ($startTime -ne $null) {
            $pausedDuration += (Get-Date) - $startTime
            $startTime = $null
        }
        Show-ToastNotification -Title "Timer Paused" -Message "Timer paused while charging ($($battery.Percentage)%)" -WithSound
        Write-Host "Timer paused - charging at $($battery.Percentage)%"
    }
    
    # Resume timer when unplugged in 20-89% range, but only after draining to previous percentage
    if ($timerRunning -and -not $battery.IsCharging -and $battery.Percentage -ge $PauseRangeMin -and $battery.Percentage -le $PauseRangeMax -and $startTime -eq $null) {
        # Only resume if battery has drained to or below the previous percentage
        if ($previousBatteryPercentage -eq $null -or $battery.Percentage -le $previousBatteryPercentage) {
            $startTime = Get-Date
            $previousBatteryPercentage = $battery.Percentage
            Show-ToastNotification -Title "Timer Resumed" -Message "Timer resumed - unplugged at $($battery.Percentage)%"
            Write-Host "Timer resumed at $(Get-Date -Format 'HH:mm:ss') at $($battery.Percentage)%"
        } else {
            Write-Host "Waiting for battery to drain to $($previousBatteryPercentage)% or below before resuming..."
        }
    }
    
    # Reset timer if charging above reset threshold
    if ($timerRunning -and $battery.IsCharging -and $battery.Percentage -ge $timerResetThreshold) {
        Show-ToastNotification -Title "Timer Reset" -Message "Timer reset - charging above $timerResetThreshold%" -WithSound
        Write-Host "Timer reset - charging above $timerResetThreshold%"
        $timerRunning = $false
        $startTime = $null
        $pausedDuration = [TimeSpan]::Zero
        $previousBatteryPercentage = $null
    }
    
    # Stop timer and save when charging below 10%
    if ($timerRunning -and $battery.IsCharging -and $battery.Percentage -lt $LowBatteryThreshold) {
        # Calculate total duration
        $totalDuration = $pausedDuration
        if ($startTime -ne $null) {
            $totalDuration += (Get-Date) - $startTime
        }
        
        # Save record
        Save-BatteryRecord -Duration $totalDuration
        
        Show-ToastNotification -Title "Timer Stopped" -Message "Battery backup duration: $($totalDuration.ToString('dd\d\ hh\h\ mm\m\ ss\s'))" -WithSound
        Write-Host "Timer stopped. Duration: $($totalDuration.ToString('dd\d\ hh\h\ mm\m\ ss\s'))"
        Write-Host "Record saved to $RecordsFile"
        
        # Reset variables
        $timerRunning = $false
        $startTime = $null
        $pausedDuration = [TimeSpan]::Zero
        $previousBatteryPercentage = $null
    }
    
    # Display current duration if timer is running
    if ($timerRunning) {
        $currentDuration = $pausedDuration
        if ($startTime -ne $null) {
            $currentDuration += (Get-Date) - $startTime
        }
        Write-Host "Current backup duration: $($currentDuration.ToString('dd\d\ hh\h\ mm\m\ ss\s'))"
    }
    
    Start-Sleep -Seconds 10
}
