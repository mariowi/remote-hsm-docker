@echo off
REM start-nitrokey-silent.bat
REM Starts Nitrokey tunnel completely in the background
REM Run as administrator!

setlocal

echo ============================================================
echo   Nitrokey HSM Tunnel - Silent Start
echo ============================================================
echo.

REM admin check
net session >nul 2>&1
if %errorLevel% NEQ 0 (
    echo ERROR: Run as administrator!
    pause
    exit /b 1
)

REM Check whether it is already running
wsl pgrep -f "remote-hsm-docker.sh" >nul 2>&1
if %errorLevel% EQU 0 (
    echo INFO: Tunnel is already running!
    echo.
    choice /C YN /M "Restart"
    if !errorLevel! NEQ 1 exit /b 0
    
    echo exit old tunnel...
    wsl pkill -f "remote-hsm-docker.sh"
    wsl pkill -f "ssh.*-R.*pcscd"
    timeout /t 2 /nobreak >nul
)

echo [1/2] Attach Nitrokey...
powershell -WindowStyle Hidden -ExecutionPolicy Bypass -File "%~dp0attach-nitrokey-wsl.ps1"
if %errorLevel% NEQ 0 (
    echo ERROR: Attach failed
    pause
    exit /b 1
)

echo [2/2] Start tunnel in the background...

REM Start WSL2 process in the background (minimized)
start /MIN "" wsl bash -c "cd ~ && nohup ./remote-hsm-docker.sh > ~/nitrokey-tunnel.log 2>&1 &"

timeout /t 3 /nobreak >nul

REM check whether started
wsl pgrep -f "ssh.*-R.*pcscd" >nul 2>&1
if %errorLevel% EQU 0 (
    echo.
    echo ============================================================
    echo   OK: Tunnel is running in background!
    echo ============================================================
    echo.
    echo   log file in WSL2: ~/nitrokey-tunnel.log
    echo.
    echo   To exit:
    echo     run the 'stop-nitrokey-tunnel.bat' script
    echo   or
    echo     wsl pkill -f remote-hsm-docker
    echo.
) else (
    echo.
    echo WARNING: Tunnel status unknown
    echo   Check: wsl ps aux ^| grep remote-hsm
)

pause
