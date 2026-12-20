@echo off
rem new-lab.bat <lab_dir> [repo_url_or_path]
rem Creates a self-contained lab: a project checkout, worktrees, run data, transcript
rem copies and analytics, all under <lab_dir>. Your Claude and Codex config is not touched.
setlocal EnableExtensions

if "%~1"=="" goto :usage
for %%L in ("%~1") do set "LAB_DIR=%%~fL"
for %%F in ("%~dp0..") do set "FACTORY_DIR=%%~fF"
for %%L in ("%LAB_DIR%") do set "LAB_NAME=%%~nxL"

if not "%LAB_DIR%"=="%LAB_DIR: =%" (echo Lab path must not contain spaces: %LAB_DIR% & exit /b 1)
if not "%FACTORY_DIR%"=="%FACTORY_DIR: =%" (echo Factory path must not contain spaces: %FACTORY_DIR% & exit /b 1)
echo %LAB_NAME%| findstr /r /x "[A-Za-z0-9_-]*" >nul || (echo Lab folder name may only use letters, digits, - and _ & exit /b 1)
if exist "%LAB_DIR%\.lab" (echo Already a lab: %LAB_DIR% & exit /b 1)
if not exist "%LAB_DIR%" mkdir "%LAB_DIR%" || exit /b 1

rem --- Project checkout --------------------------------------------------------
if "%~2"=="" goto :init_repo
git clone "%~2" "%LAB_DIR%\repo" || exit /b 1
goto :repo_ready
:init_repo
git init -q -b main "%LAB_DIR%\repo" || exit /b 1
:repo_ready
rem Worktrees need at least one commit
git -C "%LAB_DIR%\repo" rev-parse --verify -q HEAD >nul 2>&1
if errorlevel 1 git -C "%LAB_DIR%\repo" commit -q --allow-empty -m "Initial commit" || exit /b 1

rem --- Lab state ----------------------------------------------------------------
set "S=%LAB_DIR%\.lab"
mkdir "%S%\runs" "%S%\prompts" "%S%\transcripts\claude" "%S%\transcripts\codex" "%LAB_DIR%\wt" || exit /b 1
xcopy /e /i /q /y "%FACTORY_DIR%\templates\shared" "%S%\shared" >nul || exit /b 1

rem Each agent's worktree gets a .codex\ folder; keep it out of git without touching
rem the project's .gitignore (info\exclude is local to this clone).
if not exist "%LAB_DIR%\repo\.git\info" mkdir "%LAB_DIR%\repo\.git\info"
>>"%LAB_DIR%\repo\.git\info\exclude" echo .codex/

rem --- Wrappers written into the lab folder (not part of the factory repo) ---------
rem agent.bat -> launch-agent.bat, start.bat -> start-lab.bat, db.bat -> setup-db.bat + DuckDB.
rem They contain this machine's factory path, so each lab works from any directory.
> "%LAB_DIR%\agent.bat" echo @"%FACTORY_DIR%\bin\launch-agent.bat" "%%~dp0." %%*
> "%LAB_DIR%\start.bat" echo @"%FACTORY_DIR%\bin\start-lab.bat" "%%~dp0." %%*
> "%LAB_DIR%\db.bat"    echo @"%FACTORY_DIR%\bin\setup-db.bat" "%%~dp0." ^&^& "%FACTORY_DIR%\bin\duckdb.exe" "%%~dp0.lab\analytics.duckdb"

echo.
echo Lab "%LAB_NAME%" created at %LAB_DIR%
echo.
echo Next, from a herdr pane:
echo   Lead + adr agents:  %LAB_DIR%\start.bat ^<run_id^> [claude^|codex]
echo   One agent:          %LAB_DIR%\agent.bat ^<role^> ^<task_id^> ^<claude^|codex^> ^<run_id^>
echo   Analytics:          %LAB_DIR%\db.bat
exit /b 0

:usage
echo Usage: new-lab.bat ^<lab_dir^> [repo_url_or_path]
echo   Creates a lab at ^<lab_dir^>. Clones the repo if given, otherwise starts an empty one.
exit /b 1
