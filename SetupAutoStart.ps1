# Setup Auto-Start for Battery Monitor
# Run this script as Administrator

Write-Host "Setting up Battery Monitor to run automatically on startup..." -ForegroundColor Green

# Check if running as Administrator
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole] "Administrator")
if (-not $isAdmin) {
    Write-Host "ERROR: This script must be run as Administrator!" -ForegroundColor Red
    Write-Host "Right-click on this script and select 'Run as Administrator'" -ForegroundColor Yellow
    Write-Host "Press any key to exit..." -ForegroundColor Cyan
    $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
    exit 1
}

Write-Host "✓ Running as Administrator" -ForegroundColor Green

# Get the current script directory
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$BatteryMonitorPath = Join-Path $ScriptDir "BatteryMonitor.ps1"
$BatchFilePath = Join-Path $ScriptDir "RunBatteryMonitor.bat"

# Check if files exist
if (-not (Test-Path $BatteryMonitorPath)) {
    Write-Host "ERROR: BatteryMonitor.ps1 not found at: $BatteryMonitorPath" -ForegroundColor Red
    exit 1
}

if (-not (Test-Path $BatchFilePath)) {
    Write-Host "ERROR: RunBatteryMonitor.bat not found at: $BatchFilePath" -ForegroundColor Red
    exit 1
}

Write-Host "✓ All required files found" -ForegroundColor Green

# Create the startup task using Task Scheduler
$TaskName = "BatteryMonitor"
$TaskDescription = "Battery Backup Monitor - Runs automatically on user logon"

try {
    Write-Host "Creating scheduled task..." -ForegroundColor Cyan
    
    # Remove existing task if it exists
    Write-Host "  Removing existing task (if any)..." -ForegroundColor Yellow
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue
    
    # Create the action
    Write-Host "  Creating task action..." -ForegroundColor Yellow
    $Action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-ExecutionPolicy Bypass -WindowStyle Hidden -File `"$BatteryMonitorPath`""
    
    # Create the trigger (on logon)
    Write-Host "  Creating task trigger..." -ForegroundColor Yellow
    $Trigger = New-ScheduledTaskTrigger -AtLogOn
    
    # Create the settings
    Write-Host "  Creating task settings..." -ForegroundColor Yellow
    $Settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -RunOnlyIfNetworkAvailable:$false
    
    # Create the task
    Write-Host "  Creating scheduled task..." -ForegroundColor Yellow
    $Task = New-ScheduledTask -Action $Action -Trigger $Trigger -Settings $Settings -Description $TaskDescription
    
    # Register the task for current user
    Write-Host "  Registering task..." -ForegroundColor Yellow
    Register-ScheduledTask -TaskName $TaskName -InputObject $Task -User $env:USERNAME
    
    Write-Host "✓ SUCCESS: Battery Monitor has been set up to run automatically on startup!" -ForegroundColor Green
    Write-Host "Task Name: $TaskName" -ForegroundColor Yellow
    Write-Host "You can manage this task in Task Scheduler (taskschd.msc)" -ForegroundColor Yellow
    
    # Test the task
    Write-Host "`nTesting the task..." -ForegroundColor Cyan
    Start-ScheduledTask -TaskName $TaskName
    Start-Sleep -Seconds 3
    
    $TaskStatus = Get-ScheduledTask -TaskName $TaskName
    Write-Host "✓ Task Status: $($TaskStatus.State)" -ForegroundColor Green
    
    Write-Host "`nSetup completed successfully!" -ForegroundColor Green
    Write-Host "The Battery Monitor will now start automatically every time you log in." -ForegroundColor Cyan
    
} catch {
    Write-Host "`n✗ ERROR: Failed to create scheduled task!" -ForegroundColor Red
    Write-Host "Error details: $($_.Exception.Message)" -ForegroundColor Red
    
    if ($_.Exception.Message -like "*Access is denied*") {
        Write-Host "`nThis usually means:" -ForegroundColor Yellow
        Write-Host "1. The script is not running as Administrator" -ForegroundColor White
        Write-Host "2. Your user account doesn't have permission to create scheduled tasks" -ForegroundColor White
        Write-Host "`nTry these solutions:" -ForegroundColor Yellow
        Write-Host "1. Right-click on SetupAutoStart.ps1 and select 'Run as Administrator'" -ForegroundColor White
        Write-Host "2. Or run PowerShell as Administrator and execute this script" -ForegroundColor White
    }
    
    Write-Host "`nAlternative: You can manually create the task in Task Scheduler:" -ForegroundColor Yellow
    Write-Host "1. Press Win+R, type 'taskschd.msc', press Enter" -ForegroundColor White
    Write-Host "2. Right-click 'Task Scheduler Library' → 'Create Basic Task'" -ForegroundColor White
    Write-Host "3. Name: BatteryMonitor, Trigger: At log on" -ForegroundColor White
    Write-Host "4. Action: Start a program, Program: powershell.exe" -ForegroundColor White
    Write-Host "5. Arguments: -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$BatteryMonitorPath`"" -ForegroundColor White
}

Write-Host "`nPress any key to exit..." -ForegroundColor Cyan
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
