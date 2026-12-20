@echo off
rem start-lab.bat <lab_dir> <run_id> [claude|codex]
rem Usually called through <lab>\start.bat, a two-line wrapper that new-lab.bat writes
rem into each lab folder (it isn't in this repo). Run it from inside herdr.
rem Creates a herdr workspace named after the lab, with a lead pane and an adr pane.
rem Start engineers and verifiers later with <lab>\agent.bat as the lead creates tasks.
setlocal EnableExtensions DisableDelayedExpansion
if "%~2"=="" goto :usage
for %%L in ("%~1") do set "LAB_DIR=%%~fL"
for %%L in ("%LAB_DIR%") do set "LAB_NAME=%%~nxL"
for %%F in ("%~dp0..") do set "FACTORY_DIR=%%~fF"
set "RUN_ID=%~2"
set "CLI=%~3"
if "%CLI%"=="" set "CLI=claude"
if not exist "%LAB_DIR%\.lab" (echo Not a lab: %LAB_DIR% & exit /b 1)

set "PATH=%FACTORY_DIR%\bin;%PATH%"
set "HERDR=herdr"
if defined HERDR_BIN_PATH set "HERDR=%HERDR_BIN_PATH%"
set "J=%TEMP%\herdr_%RANDOM%%RANDOM%.json"

"%HERDR%" workspace create --cwd "%LAB_DIR%" --label "%LAB_NAME%" --no-focus > "%J%" || goto :herdr_failed
set "P1="
for /f "usebackq delims=" %%P in (`jq -r ".result.root_pane.pane_id // empty" "%J%"`) do set "P1=%%P"
if not defined P1 goto :herdr_failed

"%HERDR%" pane split %P1% --direction right --no-focus > "%J%" || goto :herdr_failed
set "P2="
for /f "usebackq delims=" %%P in (`jq -r ".result.pane.pane_id // empty" "%J%"`) do set "P2=%%P"
if not defined P2 goto :herdr_failed
del "%J%" >nul 2>&1

"%HERDR%" pane run %P1% "%LAB_DIR%\agent.bat lead plan %CLI% %RUN_ID%"
"%HERDR%" pane run %P2% "%LAB_DIR%\agent.bat adr adr %CLI% %RUN_ID%"

echo Workspace "%LAB_NAME%" started: lead in %P1%, adr in %P2%.
echo Add agents per task from a new pane in that workspace, for example:
echo   %LAB_DIR%\agent.bat engineer t01 codex %RUN_ID%
echo   %LAB_DIR%\agent.bat verifier t01 claude %RUN_ID%
exit /b 0

:herdr_failed
echo Could not create the herdr workspace. Is herdr running, and are you inside it?
if exist "%J%" type "%J%" & del "%J%" >nul 2>&1
exit /b 1

:usage
echo Usage: start-lab.bat ^<lab_dir^> ^<run_id^> [claude^|codex]
echo    or: ^<lab^>\start.bat ^<run_id^> [claude^|codex]
exit /b 1
