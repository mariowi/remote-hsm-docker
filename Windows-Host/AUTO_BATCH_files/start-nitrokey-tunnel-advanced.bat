@echo off
REM start-nitrokey-tunnel-advanced.bat
REM Master-Script mit Windows Terminal Support
REM Ausfuehren als Administrator!

setlocal EnableDelayedExpansion

echo ============================================================
echo   Nitrokey HSM --^> EJBCA Tunnel Starter (Advanced)
echo ============================================================
echo.

REM Pruefe Admin-Rechte
net session >nul 2>&1
if %errorLevel% NEQ 0 (
    echo FEHLER: Bitte als Administrator ausfuehren!
    echo.
    echo Rechtsklick -^> "Als Administrator ausfuehren"
    pause
    exit /b 1
)

REM === KONFIGURATION (anpassen!) ===
set WSL_DISTRO=Ubuntu
set REMOTE_SERVER=172.25.250.11
set REMOTE_USER=mario
REM ==================================

echo [1/4] Pruefe WSL2...
wsl --status >nul 2>&1
if %errorLevel% NEQ 0 (
    echo FEHLER: WSL2 nicht verfuegbar
    pause
    exit /b 1
)
echo OK: WSL2 laeuft

echo.
echo [2/4] Pruefe remote-hsm-docker.sh in WSL2...
wsl -d %WSL_DISTRO% test -f ~/remote-hsm-docker.sh
if %errorLevel% NEQ 0 (
    echo WARNUNG: ~/remote-hsm-docker.sh nicht gefunden
    echo   Bitte Script in WSL2 Home-Verzeichnis kopieren
    pause
)

echo.
echo [3/4] Attache Nitrokey an WSL2...
powershell -ExecutionPolicy Bypass -File "%~dp0attach-nitrokey-wsl.ps1"
if %errorLevel% NEQ 0 (
    echo FEHLER: Nitrokey Attach fehlgeschlagen
    pause
    exit /b 1
)

echo.
echo [4/4] Starte SSH-Tunnel...

REM Versuche Windows Terminal zu verwenden
where wt >nul 2>&1
if %errorLevel% EQU 0 (
    echo Verwende Windows Terminal...
    start "" wt -w 0 new-tab --title "Nitrokey HSM Tunnel" -d ~ wsl -d %WSL_DISTRO% bash -c "./remote-hsm-docker.sh; exec bash"
) else (
    echo Verwende Standard WSL2-Terminal...
    start "Nitrokey HSM Tunnel" wsl -d %WSL_DISTRO% bash -c "cd ~ && ./remote-hsm-docker.sh; exec bash"
)

timeout /t 3 /nobreak >nul

echo.
echo ============================================================
echo   Tunnel gestartet!
echo ============================================================
echo.
echo   Server: %REMOTE_USER%@%REMOTE_SERVER%
echo.
echo   Der Tunnel laeuft in einem separaten Fenster.
echo   Schliessen Sie dieses Fenster NICHT!
echo.
echo   Zum Beenden: Tunnel-Fenster schliessen
echo.
pause
