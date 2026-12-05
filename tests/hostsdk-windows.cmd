@echo off
rem The host library's tests on Windows (the Unix ones are tests/hostsdk.sh): the programs of
rem tests\hostsdk are built with -target host and run with SDL's dummy drivers, which need no
rem display and no sound.  Run from the repository's directory after tools\build-windows.ps1:
rem
rem     set SDL2_DIR=<the folder of SDL2's development package for Visual C>
rem     cmd /v:on /c tests\hostsdk-windows.cmd
rem
rem It prints what tests/expected/hostsdk.txt has for the Unix script, with the MD5 of each
rem picture in place of its checksum (certutil has no CRC) and without the font's check.
if "%SDL2_DIR%"=="" (
    echo tests\hostsdk-windows.cmd: SDL2_DIR is not set
    exit /b 1
)
set PATH=%SDL2_DIR%\lib\x64;%PATH%
set SDL_VIDEODRIVER=dummy
set SDL_AUDIODRIVER=dummy
set P8C=build\llvm64\p8c.exe
if not exist build\hostsdk mkdir build\hostsdk
if not exist build\hostsdk\only mkdir build\hostsdk\only
for %%f in (host_save.p8 host_audio.p8 host_audio.c host.p8) do copy /y lib\targets\host\%%f build\hostsdk\only >NUL
for %%n in (screen pads tiles pace) do (
    %P8C% -lib lib -target host -o build\hostsdk\%%n.exe tests\hostsdk\%%n.p8 || exit /b 1
)
rem (saved data and sound print to the console: built with those modules alone before the
rem  library's, so that textio is the console's)
for %%n in (save sound) do (
    %P8C% -lib lib -srcdirs build\hostsdk\only -target llvm64 -Xlink -L"%SDL2_DIR%\lib\x64" -o build\hostsdk\%%n.exe tests\hostsdk\%%n.p8 || exit /b 1
)
rem (for the run by a script: every variable in memory, and a map of where they are)
%P8C% -lib lib -target host -O 0 -Xlink -Wl,-map:build\hostsdk\steered.map -o build\hostsdk\steered.exe tests\hostsdk\tiles.p8 || exit /b 1
cd build\hostsdk
if exist slot0.sav del slot0.sav
if exist slot1.sav del slot1.sav
for %%n in (screen pads tiles) do (
    %%n.exe
    echo %%n: exit status !ERRORLEVEL!
    for /f "skip=1 tokens=*" %%h in ('certutil -hashfile %%n.bmp MD5') do if not defined done_%%n (
        echo picture: %%h
        set done_%%n=1
    )
)
rem the addresses of the script are the map's third column
for /f "tokens=3" %%a in ('findstr /c:" host.frame " steered.map') do set ANCHOR=%%a
for /f "tokens=3" %%a in ('findstr /c:" main.ship_x " steered.map') do set SHIP_X=%%a
for /f "tokens=3" %%a in ('findstr /c:" main.ship_y " steered.map') do set SHIP_Y=%%a
(
    echo # right for five frames, up for two, then the ship is put in column 5
    echo anchor !ANCHOR!
    echo watch !SHIP_X! !SHIP_Y!
    echo 3 pad 0 8
    echo 8 pad 0 0
    echo 10 pad 0 1
    echo 12 pad 0 0
    echo 14 poke !SHIP_X! 5
    echo 16 end
) > script
set P8P8_HOST_SCRIPT=script
set P8P8_HOST_LOG=log
steered.exe x
echo by a script: exit status !ERRORLEVEL!
type log
set P8P8_HOST_SCRIPT=
pace.exe
for %%n in (save sound) do (
    %%n.exe
    echo %%n: exit status !ERRORLEVEL!
)
sound.exe play
echo sound played: exit status !ERRORLEVEL!
