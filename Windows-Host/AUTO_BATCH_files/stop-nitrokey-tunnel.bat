@echo off
REM stop-nitrokey-tunnel.bat
REM Cleanly terminates the Nitrokey SSH tunnel

echo ============================================================
echo   Nitrokey HSM Tunnel - Stop
echo ============================================================
echo.

echo [1/3] Check status...
wsl pgrep -f "remote-hsm-docker.sh" >nul 2>&1
if %errorLevel% NEQ 0 (
    echo INFO: No tunnel active
    pause
    exit /b 0
)

echo OK: Tunnel is running
echo.

echo [2/3] Terminate SSH tunnel in WSL2...
wsl pkill -f "ssh.*-R.*pcscd"
wsl pkill -f "remote-hsm-docker"
timeout /t 2 /nobreak >nul

echo [3/3] Detach Nitrokey from WSL2...
for /f "tokens=1" %%i in ('usbipd list ^| findstr /i "Nitrokey Clay" ^| findstr /i "Attached"') do (
    echo Detaching BUSID %%i...
    usbipd detach --busid %%i
)

echo.
echo ============================================================
echo   Tunnel stopped!
echo ============================================================
echo.
pause
