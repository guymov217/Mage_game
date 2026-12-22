@echo off
setlocal DisableDelayedExpansion
set "ORDAN_COOP="
set "ORDAN_CUP="
set "ORDAN_WEEKEND="
set "ORDAN_GALLERY="
cd /d "%~dp0"
if exist "%~dp0Ordan\Ordan.exe" (
  set "GAME=%~dp0Ordan"
  set "ENGINE=%~dp0Ordan\Ordan.exe"
  if not exist "%~dp0Ordan\Ordan.pck" goto Incomplete
  if not exist "%~dp0Ordan\libvoxelcore.windows.template_release.x86_64.dll" goto Incomplete
  goto Ready
)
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
:Ready
if /I "%~1"=="school-lab" (
  set "MODE=--duel-bot 2 %RANDOM% --duel-party --school-lab --duel-map courtyard"
  goto Play
)
echo.
echo    O R D A N   /   Academy and multiplayer
echo.
echo    X    Offline demo - create a wizard, take a lesson and duel a bot
echo    A    Academy - title, wizard maker and library
echo    I    Academy - F4 journal, F5 story, Shift+F5 greenhouse, I wand
echo         F3 trials, F6 garden visitors, F7 master trials, F8 observatory
echo         F9 The living atlas - chapter four
echo         F10 The ink vault - chapter five
echo    W    Weekend cup or 90-second rehearsal on this LAN
echo    L    First lesson
echo    Y    Spell lab - change target and compare combinations
echo    G    Open your spellbook
echo    2    Train 2v2 offline with a teammate against two bots
echo    3    Train 3v3 offline with two teammates against three bots
echo    4    Party - everyone against everyone with three bots
echo    8    Open arena - 4 to 8 wizards, creatures and respawns, offline with bots
echo    O    Co-op - 10 waves, 2 bosses, 1 to 4 wizards solo or on LAN
echo    U    Private tournament - 8 or 16 entrants, solo or LAN, bots fill vacancies
echo    F    Friends - host teams, a short party or an open arena on this LAN
echo    K    Party vs Student - throw a rival with a large C, aim during lift
echo    H    Host one duel on your local network
echo    J    Join another computer on your local network
echo    B    Duel the Student bot
echo    D    Practice school bans against the Student bot
echo    V    Host a LAN duel with school bans - guest chooses J
echo    P    Practice spells at the wooden target
echo    T    Host a test duel with 120 ms added round-trip delay
echo    S    Run the dedicated duel server on this trusted LAN
echo    M    Join a tournament, a friends room or the duel hall
echo    C    Academy with a duel server address
echo    N    School lab - try 28 schools against a bot (F2)
echo    E    Map evaluation on LAN - separate test ratings
echo    R    Watch a friends room - live map and scores, no player seat
echo    Q    Quit
echo.
choice /C HJBPTALYGDVSMCFK2348OUNIWERXQ /N /M "Choose a mode   "
if errorlevel 29 exit /b 0
if errorlevel 28 goto Demo
if errorlevel 27 goto Gallery
if errorlevel 26 goto Evaluation
if errorlevel 25 goto Weekend
if errorlevel 24 goto AcademyWalk
if errorlevel 23 goto SchoolLab
if errorlevel 22 goto Cup
if errorlevel 21 goto Coop
if errorlevel 20 goto OpenTraining
if errorlevel 19 goto PartyTraining
if errorlevel 18 goto TrioTraining
if errorlevel 17 goto TeamTraining
if errorlevel 16 goto PartyBot
if errorlevel 15 goto Friends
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
:Demo
set "MODE=--demo"
goto Play
:AcademyWalk
set "MODE=--hub"
goto Play
:Weekend
echo    1   Saturday at 18:00 UTC, 8 human seats
echo    2   Saturday at 18:00 UTC, 16 human seats
echo    3   Rehearsal with bots, 90-second countdown, no awards
choice /C 123 /N /M "Choose an event   "
if errorlevel 4 exit /b 1
if not errorlevel 1 exit /b 1
set "EVENT_CHOICE=%ERRORLEVEL%"
set "ORDAN_WEEKEND=1"
if "%EVENT_CHOICE%"=="3" (
  set "ORDAN_WEEKEND=2"
  goto Cup
)
set "ORDAN_CUP=8"
if "%EVENT_CHOICE%"=="2" set "ORDAN_CUP=16"
set "ORDAN_SEATS=%ORDAN_CUP%"
set "ORDAN_CUP_TIER=2"
goto CupHost
:Cup
echo.
echo    Single elimination. First to 2 wins. First to 3 in the final.
echo    Choose 1 human to play alone. Bots fill all remaining places.
choice /C 12 /N /M "Bracket size [1 for 8 entrants, 2 for 16]   "
if errorlevel 3 exit /b 1
if errorlevel 2 goto CupLarge
if not errorlevel 1 exit /b 1
set "ORDAN_CUP=8"
choice /C 12345678 /N /M "Human players INCLUDING yourself [1-8]   "
goto CupSeats
:CupLarge
set "ORDAN_CUP=16"
echo    For 10 to 16 humans use A=10  B=11  C=12  D=13  E=14  F=15  G=16
choice /C 123456789ABCDEFG /N /M "Human players INCLUDING yourself [1-9 or A-G]   "
:CupSeats
set "ORDAN_SEATS=%ERRORLEVEL%"
if %ORDAN_SEATS% lss 1 exit /b 1
if %ORDAN_SEATS% gtr %ORDAN_CUP% exit /b 1
set "ORDAN_CUP_TIER=2"
if %ORDAN_SEATS% equ %ORDAN_CUP% goto CupHost
choice /C 12345 /N /M "Bot difficulty [1 easiest to 5 hardest, 2 Student]   "
set "ORDAN_CUP_TIER=%ERRORLEVEL%"
if %ORDAN_CUP_TIER% lss 1 exit /b 1
if %ORDAN_CUP_TIER% gtr 5 exit /b 1
:CupHost
echo To rejoin on this computer, run the launcher again and choose M then Enter.
if %ORDAN_SEATS% gtr 1 goto HostRoom
echo Private solo tournament. Keep this window open until the end.
goto RunRoom
:Coop
echo.
echo    Survive 10 waves. Bosses arrive on waves 5 and 10.
echo    Fallen allies return between waves if one wizard survives.
echo    1  Solo         2, 3 or 4  Host a LAN party
choice /C 1234 /N /M "How many wizards INCLUDING yourself [1-4]   "
set "ORDAN_SEATS=%ERRORLEVEL%"
if %ORDAN_SEATS% lss 1 exit /b 1
if %ORDAN_SEATS% gtr 4 exit /b 1
choice /C 123 /N /M "Difficulty [1 Easy, 2 Normal, 3 Hard]   "
set "ORDAN_COOP=%ERRORLEVEL%"
if %ORDAN_COOP% lss 1 exit /b 1
if %ORDAN_COOP% gtr 3 exit /b 1
call :PickMap
if errorlevel 1 exit /b 1
set "ORDAN_TEAMS=0"
set "ORDAN_OPEN=0"
if not "%ORDAN_SEATS%"=="1" goto HostRoom
set "MODE=--duel-coop %ORDAN_COOP% --duel-map %ORDAN_GROUP_MAP%"
goto Play
:Friends
echo.
set "ORDAN_TEAMS=0"
set "ORDAN_OPEN=0"
echo   O    Co-op - survive 10 waves together
echo   8    Open arena - everyone against everyone, with respawns
echo   T    Teams - 2 vs 2
echo   6    Teams - 3 vs 3
echo   2    Duel with gravity events
echo   3/4  Last wizard standing - number of players INCLUDING yourself
choice /C 234T68O /N /M "Choose a friends room [O, 8, T, 6, 2, 3 or 4]   "
if errorlevel 7 goto Coop
if errorlevel 6 goto OpenFriends
if errorlevel 5 goto Trios
if errorlevel 4 goto Teams
if errorlevel 3 goto Four
if errorlevel 2 goto Three
echo Your guest should choose J and enter your LAN address.
set "MODE=--duel-host 27642 --duel-lan --duel-party"
goto Arena
:OpenFriends
set "ORDAN_OPEN=1"
call :OpenSeats
goto Room
:OpenSeats
echo    First to 15 points or highest score at 8 minutes. Return after 5 seconds.
echo    A creature arrives every minute. Watch the warning and dodge its attack.
choice /C 45678 /N /M "How many wizards INCLUDING yourself [4-8]   "
set /a "ORDAN_SEATS=%ERRORLEVEL%+3" >nul
exit /b 0
:Three
set "ORDAN_SEATS=3"
goto Room
:Trios
set "ORDAN_TEAMS=1"
set "ORDAN_SEATS=6"
echo   Join in order. A, B and C play against D, E and F.
echo   Check your team in the lobby before the last friend joins.
goto Room
:Teams
set "ORDAN_TEAMS=1"
echo   First two to join play together as A and B against C and D.
echo   Ask your partner to join first. Check the pairings in the lobby.
:Four
set "ORDAN_SEATS=4"
:Room
call :GroupMap
if errorlevel 1 exit /b 1
:HostRoom
echo Your friends should choose M and enter your LAN address.
echo This window runs the room. Keep it open until everyone is done.
echo Use a trusted LAN only. Do not forward the port to the Internet.
if defined ORDAN_CUP goto RunRoom
choice /C NY /N /M "Allow up to two viewers to see positions, facing, cover, spells and scores in 2D/3D? [N/Y]   "
if errorlevel 3 exit /b 1
if not errorlevel 1 exit /b 1
if errorlevel 2 set "ORDAN_GALLERY=1"
if defined ORDAN_GALLERY echo Viewers can choose R instead of M. Press C for 3D.
:RunRoom
set "ORDAN_DUEL_ADDRESS=127.0.0.1"
powershell.exe -NoProfile -Command "$env:ORDAN_DUEL_LAUNCHER_PID=[string]$PID; $serverArgs=@('--headless','--single-threaded-scene','--','--duel-server','27643','--duel-friends',$env:ORDAN_SEATS); if([int]$env:ORDAN_SEATS -gt 1){$serverArgs+='--duel-lan'}; if($env:ORDAN_CUP){$serverArgs+=@('--duel-tournament',$env:ORDAN_CUP,'--cup-tier',$env:ORDAN_CUP_TIER); if($env:ORDAN_WEEKEND){$serverArgs+='--cup-weekend'}; if($env:ORDAN_WEEKEND -eq '2'){$serverArgs+='--cup-rehearsal'}}else{if($env:ORDAN_GALLERY){$serverArgs+='--duel-gallery'}; $serverArgs+=@('--duel-map',$env:ORDAN_GROUP_MAP); if($env:ORDAN_TEAMS -eq '1'){$serverArgs+='--duel-teams'}; if($env:ORDAN_OPEN -eq '1'){$serverArgs+='--duel-open'}; if($env:ORDAN_COOP){$serverArgs+='--duel-coop'; $serverArgs+=$env:ORDAN_COOP}}; $proc=Start-Process -WindowStyle Hidden -FilePath $env:ENGINE -WorkingDirectory $env:GAME -ArgumentList $serverArgs -PassThru; Write-Host 'Opening a private room on UDP 27643...'; if($proc.WaitForExit(8000)){Write-Host 'Could not open the room. Check whether a duel server is already running.';exit 1}; Start-Process -FilePath $env:ENGINE -WorkingDirectory $env:GAME -ArgumentList '--','--duel-queue'; Read-Host 'Press Enter to close the room for everyone' | Out-Null"
if errorlevel 1 pause
exit /b
:OpenTraining
set "ORDAN_FORMAT=--duel-open"
call :OpenSeats
goto TrainingMap
:PartyTraining
set "ORDAN_SEATS=4"
set "ORDAN_FORMAT=--duel-party"
echo    You are A. Everyone else is a rival. Dash through a pulse to dodge it.
goto TrainingMap
:TrioTraining
set "ORDAN_FORMAT=--duel-teams"
set "ORDAN_SEATS=6"
echo    You are A. Protect B and C. Defeat D, E and F.
goto TrainingMap
:TeamTraining
set "ORDAN_FORMAT=--duel-teams"
set "ORDAN_SEATS=4"
echo    You are A. Protect B. Defeat C and D.
:TrainingMap
call :GroupMap
if errorlevel 1 exit /b 1
set "MODE=--duel-bot 2 %RANDOM% %ORDAN_FORMAT% --duel-friends %ORDAN_SEATS% --duel-map %ORDAN_GROUP_MAP%"
goto Play
:GroupMap
echo.
echo    1  Frozen Lake       2  Great Library
echo    3  Alchemy Lab       4  Greenhouse        5  Founders' Graveyard
echo    6  Bell Market
call :ArenaTips
choice /C 123456 /N /M "Choose a group arena   "
set "PICK=%ERRORLEVEL%"
if "%PICK%"=="1" set "ORDAN_GROUP_MAP=lake"
if "%PICK%"=="2" set "ORDAN_GROUP_MAP=library"
if "%PICK%"=="3" set "ORDAN_GROUP_MAP=alchemy_lab"
if "%PICK%"=="4" set "ORDAN_GROUP_MAP=greenhouse"
if "%PICK%"=="5" set "ORDAN_GROUP_MAP=graveyard"
if "%PICK%"=="6" set "ORDAN_GROUP_MAP=bell_market"
if %PICK% lss 1 exit /b 1
if %PICK% gtr 6 exit /b 1
exit /b 0
:ArenaTips
echo.
echo    Lab         Hit flasks from cover. Ignite oil or spill acid.
echo    Greenhouse  Water grows cover. Fire burns it. Earth breaks the glass above.
echo    Graveyard   Fog hides distant trails. Hit graves to wake the dead.
if not defined ORDAN_COOP echo    Market      Strike bells to launch rivals. Water silences them.
echo.
exit /b 0
:SchoolLab
set "MODE=--duel-bot 2 %RANDOM% --duel-party --school-lab"
goto Arena
:PartyBot
set "MODE=--duel-bot 2 %RANDOM% --duel-party"
goto Arena
:Arena
call :PickMap
if errorlevel 1 exit /b 1
set "MODE=%MODE% --duel-map %ORDAN_GROUP_MAP%"
goto Play
:PickMap
echo.
echo    1  Academy Courtyard   2  Great Library    3  Frozen Lake
echo    4  Alchemy Lab         5  Greenhouse       6  Founders' Graveyard
if not defined ORDAN_COOP echo    7  Bell Market
call :ArenaTips
if defined ORDAN_COOP goto StandardPool
choice /C 1234567 /N /M "Choose an arena   "
goto ArenaChosen
:StandardPool
choice /C 123456 /N /M "Choose an arena   "
:ArenaChosen
set "PICK=%ERRORLEVEL%"
if "%PICK%"=="1" set "ORDAN_GROUP_MAP=courtyard"
if "%PICK%"=="2" set "ORDAN_GROUP_MAP=library"
if "%PICK%"=="3" set "ORDAN_GROUP_MAP=lake"
if "%PICK%"=="4" set "ORDAN_GROUP_MAP=alchemy_lab"
if "%PICK%"=="5" set "ORDAN_GROUP_MAP=greenhouse"
if "%PICK%"=="6" set "ORDAN_GROUP_MAP=graveyard"
if "%PICK%"=="7" set "ORDAN_GROUP_MAP=bell_market"
if %PICK% lss 1 exit /b 1
if %PICK% gtr 7 exit /b 1
exit /b 0
:Evaluation
echo    EVALUATION ONLY - ratings are separate from the regular league.
echo    Use a trusted LAN. Keep this server open and join via E then 2.
choice /C 12 /N /M "1 Host a test league   2 Join a test league    "
if errorlevel 3 exit /b 1
if errorlevel 2 goto EvaluationClient
if not errorlevel 1 exit /b 1
powershell.exe -NoProfile -Command "$env:ORDAN_DUEL_LAUNCHER_PID=[string]$PID; $proc=Start-Process -WindowStyle Hidden -FilePath $env:ENGINE -WorkingDirectory $env:GAME -ArgumentList '--headless','--single-threaded-scene','--','--duel-server','27644','--duel-lan','--duel-evaluate-maps' -PassThru; Write-Host 'Starting Ordan on UDP 27644...'; if($proc.WaitForExit(8000)){Write-Host 'Startup failed. Check the port and Godot log.';exit 1}; Read-Host 'Press Enter to shut down this server after all matches' | Out-Null"
if errorlevel 1 pause
exit /b
:EvaluationClient
set "ORDAN_DUEL_ADDRESS=127.0.0.1"
set /p "ORDAN_DUEL_ADDRESS=Test server LAN address [Enter for this computer]   "
set "MODE=--duel-evaluate-maps --duel-queue"
goto Play
:Server
echo Keep this window open. On both computers use M with the same server address.
echo Use only on a trusted LAN. Do not forward the port to the Internet.
powershell.exe -NoProfile -Command "$env:ORDAN_DUEL_LAUNCHER_PID=[string]$PID; $proc=Start-Process -WindowStyle Hidden -FilePath $env:ENGINE -WorkingDirectory $env:GAME -ArgumentList '--headless','--single-threaded-scene','--','--duel-server','27643','--duel-lan' -PassThru; Write-Host 'Starting Ordan on UDP 27643...'; if($proc.WaitForExit(8000)){Write-Host 'Startup failed. Check the port and Godot log.';exit 1}; Read-Host 'Press Enter to shut down this server after all matches' | Out-Null"
if errorlevel 1 pause
exit /b
:Gallery
set "MODE=--duel-watch"
goto Address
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
goto Arena
:Timed
set "MODE=--duel-host 27642 --duel-lan --duel-120"
goto Play
:Host
echo On the second computer choose J and enter this computer's LAN address.
set "MODE=--duel-host 27642 --duel-lan"
goto Arena
:Join
set "ORDAN_DUEL_ADDRESS="
set /p "ORDAN_DUEL_ADDRESS=Host LAN address   "
if not defined ORDAN_DUEL_ADDRESS exit /b 1
set "MODE=--duel-join"
goto Play
:Bot
set "MODE=--duel-bot 2 %RANDOM%"
goto Arena
:Practice
set "MODE=--spell-practice"
:Play
set "ORDAN_DUEL_RESULTS=%~dp0Ordan_Results"
start "" /D "%GAME%" "%ENGINE%" -- %MODE%
exit /b %errorlevel%
:Incomplete
echo Extract the complete Ordan folder including the PCK and physics library.
pause
exit /b 1
