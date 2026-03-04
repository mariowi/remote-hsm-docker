@echo off
REM start-nitrokey-tunnel.bat
REM Master Script: Starts complete Nitrokey-to-EJBCA connection
REM Run as administrator!

echo ============================================================
echo   Nitrokey HSM --> EJBCA Tunnel Starter
echo ============================================================
echo.

REM Check admin rights
net session >nul 2>&1
if %errorLevel% NEQ 0 (
    echo ERROR: Please run as administrator!
    echo.
    echo Right-click on the file --> "Run as administrator"
    echo.
    pause
    exit /b 1
)

echo [1/3] Check WSL2...
wsl --status >nul 2>&1
if %errorLevel% NEQ 0 (
    echo ERROR: WSL2 is not available!
    echo   Please start WSL2 first: wsl
    pause
    exit /b 1
)
echo OK: WSL2 is running

echo.
echo [2/3] Attach Nitrokey to WSL2...
powershell -ExecutionPolicy Bypass -File "%~dp0attach-nitrokey-wsl.ps1"
if %errorLevel% NEQ 0 (
    echo ERROR: Nitrokey attach failed
    pause
    exit /b 1
)

echo.
echo [3/3] Start SSH tunnel in WSL2...
echo.
echo   The WSL2 window will remain open.
echo   DO NOT CLOSE - Tunnel is running in it!
echo.

REM Start WSL2 Terminal with remote-hsm-docker.sh
REM The window remains open
start "Nitrokey SSH Tunnel (WSL2)" wsl bash -c "cd ~ && ./remote-hsm-docker.sh; exec bash"

echo.
echo ============================================================
echo   Tunnel started!
echo ============================================================
echo.
echo   A new WSL2 window has been opened.
echo   The tunnel is running as long as this window is open.
echo.
echo   To stop the tunnel: Close the WSL2 window or press Ctrl+C
echo.
pause
