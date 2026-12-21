@echo off
setlocal DisableDelayedExpansion
cd /d "%~dp0"
set "GAME=%~dp0Mage_game"
if not exist "%GAME%\project.godot" if exist "%~dp0..\..\project.godot" set "GAME=%~dp0..\.."
set "ENGINE=%~dp0Godot.exe"
if not exist "%ENGINE%" set "ENGINE=D:\godot\Godot_v4.7.2-stable_win64.exe"
if not exist "%ENGINE%" (
  echo Install Godot 4.7.2 or put Godot.exe beside this launcher.
  pause
  exit /b 1
)
if not exist "%GAME%\.godot\global_script_class_cache.cfg" (
  echo Preparing the Ordan courtyard on this computer. Please wait...
  "%ENGINE%" --headless --path "%GAME%" --import
  if errorlevel 1 (
    echo Import failed. Check available disk space and the Godot log.
    pause
    exit /b 1
  )
)
echo.
echo    O R D A N   /   Academy Courtyard
echo.
echo    A    Academy - title, wizard maker and library
echo    L    First lesson
echo    Y    Spell lab - change target and compare combinations
echo    G    Open your spellbook
echo    H    Host one duel on your local network
echo    J    Join another computer on your local network
echo    B    Duel the Student bot
echo    D    Practice school bans against the Student bot
echo    V    Host a LAN duel with school bans - guest chooses J
echo    P    Practice spells at the wooden target
echo    T    Host a test duel with 120 ms added round-trip delay
echo    S    Run the dedicated duel server on this trusted LAN
echo    M    Enter the duel hall - casual and ranked queues
echo    C    Academy with a duel server address
echo    Q    Quit
echo.
choice /C HJBPTALYGDVSMCQ /N /M "Choose a mode   "
if errorlevel 15 exit /b 0
if errorlevel 14 goto Connected
if errorlevel 13 goto Match
if errorlevel 12 goto Server
if errorlevel 11 goto DraftHost
if errorlevel 10 goto DraftBot
if errorlevel 9 goto Grimoire
if errorlevel 8 goto Lab
if errorlevel 7 goto Lesson
if errorlevel 6 goto Academy
if errorlevel 5 goto Timed
if errorlevel 4 goto Practice
if errorlevel 3 goto Bot
if errorlevel 2 goto Join
if errorlevel 1 goto Host
exit /b 1
:Server
echo Keep this window open. On both computers use M with the same server address.
echo Use only on a trusted LAN. Do not forward the port to the Internet.
powershell.exe -NoProfile -Command "$env:ORDAN_DUEL_LAUNCHER_PID=[string]$PID; $proc=Start-Process -WindowStyle Hidden -FilePath $env:ENGINE -WorkingDirectory $env:GAME -ArgumentList '--headless','--path','.','--','--duel-server','27643','--duel-lan' -PassThru; Write-Host 'Starting Ordan on UDP 27643...'; if($proc.WaitForExit(8000)){Write-Host 'Startup failed. Check the port and Godot log.';exit 1}; Read-Host 'Press Enter to shut down this server after all matches' | Out-Null"
if errorlevel 1 pause
exit /b
:Connected
set "MODE="
goto Address
:Match
set "MODE=--duel-queue"
:Address
set "ORDAN_DUEL_ADDRESS=127.0.0.1"
set /p "ORDAN_DUEL_ADDRESS=Server LAN address [Enter for this computer]   "
goto Play
:Academy
set "MODE="
goto Play
:Lesson
set "MODE=--lesson"
goto Play
:Lab
set "MODE=--lab"
goto Play
:Grimoire
set "MODE=--grimoire"
goto Play
:DraftBot
set "MODE=--duel-bot 2 %RANDOM% --duel-draft"
goto Play
:DraftHost
set "MODE=--duel-host 27642 --duel-lan --duel-draft"
goto Play
:Timed
set "MODE=--duel-host 27642 --duel-lan --duel-120"
goto Play
:Host
echo On the second computer choose J and enter this computer's LAN address.
set "MODE=--duel-host 27642 --duel-lan"
goto Play
:Join
set "ORDAN_DUEL_ADDRESS="
set /p "ORDAN_DUEL_ADDRESS=Host LAN address   "
if not defined ORDAN_DUEL_ADDRESS exit /b 1
set "MODE=--duel-join"
goto Play
:Bot
set "MODE=--duel-bot 2 %RANDOM%"
goto Play
:Practice
set "MODE=--spell-practice"
:Play
set "ORDAN_DUEL_RESULTS=%~dp0Ordan_Results"
start "" "%ENGINE%" --path "%GAME%" -- %MODE%
