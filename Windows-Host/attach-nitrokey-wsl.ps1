# Nitrokey USB/IP Attach Helper for WSL2
# This script attaches the Nitrokey HSM to WSL2

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host " Nitrokey HSM --> WSL2 Attach Helper" -ForegroundColor Cyan  
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

# Check whether it is running as admin
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "ERROR: This script must be run as administrator!" -ForegroundColor Red
    Write-Host ""
    Write-Host "Right click --> Run as administrator" -ForegroundColor Yellow
    Read-Host "Enter to exit"
    exit 1
}

# Check whether usbipd is installed
$usbipd = Get-Command usbipd -ErrorAction SilentlyContinue
if (-not $usbipd) {
    Write-Host "ERROR: usbipd-win is not installed!" -ForegroundColor Red
    Write-Host ""
    Write-Host "Please install usbipd-win:" -ForegroundColor Yellow
    Write-Host "  https://github.com/dorssel/usbipd-win/releases" -ForegroundColor Cyan
    Write-Host ""
    Read-Host "Enter to exit"
    exit 1
}

Write-Host "Searching for Nitrokey HSM..." -ForegroundColor Cyan
Write-Host ""

# List USB devices
$devices = usbipd list | Out-String

# Zeige alle Geraete
Write-Host "Available USB devices:" -ForegroundColor Gray
Write-Host "-----------------------------------------" -ForegroundColor Gray
Write-Host $devices
Write-Host ""

# Search Nitrokey
$nitrokeyLine = $devices -split "`n" | Where-Object { $_ -match "Nitrokey|Clay Logic|Usbccid-Smartcard-Leser" }

if (-not $nitrokeyLine) {
    Write-Host "WARNING: No Nitrokey HSM found!" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "Possible reasons:" -ForegroundColor Yellow
    Write-Host "  1. Nitrokey not plugged in" -ForegroundColor Gray
    Write-Host "  2. Driver not installed" -ForegroundColor Gray
    Write-Host "  3. Device has a different name" -ForegroundColor Gray
    Write-Host ""
    
    $busid = Read-Host "BUSID manually (e.g. 2-3) or Enter to cancel"
    if ([string]::IsNullOrWhiteSpace($busid)) {
        exit 0
    }
} else {
    Write-Host "OK: Nitrokey HSM found!" -ForegroundColor Green
    Write-Host $nitrokeyLine -ForegroundColor White
    Write-Host ""
    
    # Extract BUSID (Format: "1-2")
    if ($nitrokeyLine -match "(\d+-\d+)") {
        $busid = $matches[1]
        Write-Host "  BUSID: $busid" -ForegroundColor Cyan
    } else {
        Write-Host "ERROR: Could not extract BUSID" -ForegroundColor Red
        exit 1
    }
}

Write-Host ""
Write-Host "-----------------------------------------" -ForegroundColor Gray

# Check if already bound
$currentState = usbipd list | Select-String -Pattern $busid
if ($currentState -match "Attached") {
    Write-Host "Status: Already attached to WSL2" -ForegroundColor Yellow
    Write-Host ""
    
    $action = Read-Host "Action: [D]etach, [R]e-attach, [A]bort? (D/R/A)"
    
    switch ($action.ToUpper()) {
        "D" {
            Write-Host "Detaching from WSL2..." -ForegroundColor Cyan
            usbipd detach --busid $busid
            Write-Host "OK: Detached" -ForegroundColor Green
            Read-Host "Enter to exit"
            exit 0
        }
        "R" {
            Write-Host "Detaching and re-attaching..." -ForegroundColor Cyan
            usbipd detach --busid $busid
            Start-Sleep -Seconds 2
            # Continue with Attach below
        }
        default {
            Write-Host "Aborted" -ForegroundColor Yellow
            exit 0
        }
    }
}

# Bind (if not already bound)
Write-Host ""
Write-Host "Step 1: Bind BUSID $busid..." -ForegroundColor Cyan
try {
    usbipd bind --busid $busid 2>&1 | Out-Null
    Write-Host "OK: Bound" -ForegroundColor Green
} catch {
    # Possibly already bound, continue
    Write-Host "  (Already bound)" -ForegroundColor Gray
}

# Attach to WSL
Write-Host ""
Write-Host "Step 2: Attach to WSL2..." -ForegroundColor Cyan
try {
    usbipd attach --wsl --busid $busid
    Write-Host "OK: Attached to WSL2!" -ForegroundColor Green
} catch {
    Write-Host "ERROR: Attach failed: $_" -ForegroundColor Red
    Write-Host ""
    Write-Host "Possible reasons:" -ForegroundColor Yellow
    Write-Host "  1. WSL2 is not running (wsl --status)" -ForegroundColor Gray
    Write-Host "  2. Device is used by Windows" -ForegroundColor Gray
    Write-Host "  3. USB driver problem" -ForegroundColor Gray
    Read-Host "Enter to exit"
    exit 1
}

Write-Host ""
Write-Host "==========================================" -ForegroundColor Green
Write-Host " OK: Nitrokey HSM is now in WSL2!" -ForegroundColor Green
Write-Host "==========================================" -ForegroundColor Green
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Cyan
Write-Host "  1. Open WSL2 Terminal" -ForegroundColor White
Write-Host "  2. Check: lsusb | grep -i nitrokey" -ForegroundColor White
Write-Host "  3. Start: ./remote-hsm-docker.sh" -ForegroundColor White
Write-Host ""

#Read-Host "Enter zum Beenden"
