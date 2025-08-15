# Test Battery Monitor Functions
# This script tests the core functions without running the full monitor

Write-Host "Testing Battery Monitor Functions..." -ForegroundColor Green
Write-Host "=====================================" -ForegroundColor Green

# Test 1: Check if battery is detected
Write-Host "`n1. Testing Battery Detection..." -ForegroundColor Cyan
try {
    $battery = Get-WmiObject -Class Win32_Battery
    if ($battery) {
        Write-Host "[OK] Battery detected!" -ForegroundColor Green
        Write-Host "  - Estimated Charge: $($battery.EstimatedChargeRemaining)%" -ForegroundColor Yellow
        Write-Host "  - Battery Status: $($battery.BatteryStatus)" -ForegroundColor Yellow
        Write-Host "  - Is Charging: $(if ($battery.BatteryStatus -eq 2) { 'Yes' } else { 'No' })" -ForegroundColor Yellow
    } else {
        Write-Host "[ERR] No battery detected" -ForegroundColor Red
    }
} catch {
    Write-Host "[ERR] Error detecting battery: $($_.Exception.Message)" -ForegroundColor Red
}

# Test 2: Check log directory creation
Write-Host "`n2. Testing Log Directory..." -ForegroundColor Cyan
$LogPath = "$env:USERPROFILE\Documents\BatteryBackup"
try {
    if (-not (Test-Path $LogPath)) {
        New-Item -Path $LogPath -ItemType Directory -Force | Out-Null
        Write-Host "[OK] Log directory created: $LogPath" -ForegroundColor Green
    } else {
        Write-Host "[OK] Log directory exists: $LogPath" -ForegroundColor Green
    }
} catch {
    Write-Host "[ERR] Error creating log directory: $($_.Exception.Message)" -ForegroundColor Red
}

# Test 3: Test notification system
Write-Host "`n3. Testing Notification System..." -ForegroundColor Cyan
try {
    # Test toast notification
    Write-Host "  Testing Toast Notification..." -ForegroundColor Yellow
    $toastXml = @'
<toast>
    <visual>
        <binding template="ToastGeneric">
            <text>Test Notification</text>
            <text>Battery Monitor is working!</text>
        </binding>
    </visual>
    <audio src="ms-winsoundevent:Notification.Default" />
</toast>
'@
    
    [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
    [Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] | Out-Null
    
    $xml = New-Object Windows.Data.Xml.Dom.XmlDocument
    $xml.LoadXml($toastXml)
    
    $toast = [Windows.UI.Notifications.ToastNotification]::new($xml)
    $notifier = [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier('PowerShell')
    $notifier.Show($toast)
    
    Write-Host "[OK] Toast notification sent successfully!" -ForegroundColor Green
    Write-Host "  (You should see a Windows notification)" -ForegroundColor Yellow
    
} catch {
    Write-Host "[ERR] Toast notification failed, testing fallback..." -ForegroundColor Yellow
    try {
        Add-Type -AssemblyName System.Windows.Forms
        $balloon = New-Object System.Windows.Forms.NotifyIcon
        $balloon.Icon = [System.Drawing.SystemIcons]::Information
        $balloon.BalloonTipIcon = "Info"
        $balloon.BalloonTipTitle = "Test Notification"
        $balloon.BalloonTipText = "Battery Monitor is working!"
        $balloon.Visible = $true
        $balloon.ShowBalloonTip(3000)
        Start-Sleep -Seconds 4
        $balloon.Dispose()
        Write-Host "[OK] Fallback notification (balloon tip) working!" -ForegroundColor Green
    } catch {
        Write-Host "[ERR] Both notification methods failed: $($_.Exception.Message)" -ForegroundColor Red
    }
}

# Test 4: Check PowerShell execution policy
Write-Host "`n4. Testing PowerShell Execution Policy..." -ForegroundColor Cyan
$executionPolicy = Get-ExecutionPolicy
Write-Host "  Current Execution Policy: $executionPolicy" -ForegroundColor Yellow
if ($executionPolicy -eq "Restricted") {
    Write-Host "[WARN] Execution Policy is Restricted" -ForegroundColor Red
    Write-Host "  You may need to run: Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser" -ForegroundColor Yellow
} else {
    Write-Host "[OK] Execution Policy allows script execution" -ForegroundColor Green
}

# Test 5: Verify script file
Write-Host "`n5. Testing Script File..." -ForegroundColor Cyan
$scriptPath = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) "BatteryMonitor.ps1"
if (Test-Path $scriptPath) {
    Write-Host "[OK] Main script found: $scriptPath" -ForegroundColor Green
    
    # Test script syntax
    try {
        $null = [System.Management.Automation.PSParser]::Tokenize((Get-Content $scriptPath -Raw), [ref]$null)
        Write-Host "[OK] Script syntax is valid" -ForegroundColor Green
    } catch {
        Write-Host "[ERR] Script syntax error: $($_.Exception.Message)" -ForegroundColor Red
    }
} else {
    Write-Host "[ERR] Main script not found at: $scriptPath" -ForegroundColor Red
}

Write-Host "`n=====================================" -ForegroundColor Green
Write-Host "Testing Complete!" -ForegroundColor Green
Write-Host "`nTo start the battery monitor manually:" -ForegroundColor Yellow
Write-Host "1. Run: .\BatteryMonitor.ps1" -ForegroundColor White
Write-Host "2. Or double-click: RunBatteryMonitor.bat" -ForegroundColor White
Write-Host "`nTo set up auto-start:" -ForegroundColor Yellow
Write-Host "1. Run SetupAutoStart.ps1 as Administrator" -ForegroundColor White
Write-Host "`nPress any key to exit..." -ForegroundColor Cyan
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
