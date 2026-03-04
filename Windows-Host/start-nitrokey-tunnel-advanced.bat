@echo off
REM start-nitrokey-tunnel-advanced.bat
REM Master Script with Windows Terminal Support
REM Run as administrator!

setlocal EnableDelayedExpansion

echo ============================================================
echo    Nitrokey HSM --> EJBCA Tunnel Starter (Advanced)
echo ============================================================
echo.

REM Check admin rights
net session >nul 2>&1
if %errorLevel% NEQ 0 (
    echo ERROR: Please run as administrator!
    echo.
    echo Right-click --> "Run as administrator"
    pause
    exit /b 1
)

REM === CONFIGURATION (customize!) ===
set WSL_DISTRO=Ubuntu
set REMOTE_SERVER=172.12.123.45
set REMOTE_USER=user
REM ==================================

echo [1/4] Check WSL2...
wsl --status >nul 2>&1
if %errorLevel% NEQ 0 (
    echo ERROR: WSL2 not available
    pause
    exit /b 1
)
echo OK: WSL2 is running

echo.
echo [2/4] Check remote-hsm-docker.sh in WSL2...
wsl -d %WSL_DISTRO% test -f ~/remote-hsm-docker.sh
if %errorLevel% NEQ 0 (
    echo WARNING: ~/remote-hsm-docker.sh not found
    echo   Please copy the script to the WSL2 home directory
    pause
)

echo.
echo [3/4] Attach Nitrokey to WSL2...
powershell -ExecutionPolicy Bypass -File "%~dp0attach-nitrokey-wsl.ps1"
if %errorLevel% NEQ 0 (
    echo ERROR: Nitrokey attach failed
    pause
    exit /b 1
)

echo.
echo [4/4] Starting SSH tunnel...

REM Try using Windows Terminal
where wt >nul 2>&1
if %errorLevel% EQU 0 (
    echo Using Windows Terminal...
    start "" wt -w 0 new-tab --title "Nitrokey HSM Tunnel" -d ~ wsl -d %WSL_DISTRO% bash -c "./remote-hsm-docker.sh; exec bash"
) else (
    echo UUse standard WSL2 terminal...
    start "Nitrokey HSM Tunnel" wsl -d %WSL_DISTRO% bash -c "cd ~ && ./remote-hsm-docker.sh; exec bash"
)

timeout /t 3 /nobreak >nul

echo.
echo ============================================================
echo   Tunnel started!
echo ============================================================
echo.
echo   Server: %REMOTE_USER%@%REMOTE_SERVER%
echo.
echo   The tunnel is running in a separate window.
echo   Do NOT close this window!
echo.
echo   To stop the tunnel: Close the tunnel window
echo.
pause
