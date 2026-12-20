@echo off
rem setup-db.bat <lab_dir>
rem Usually called through <lab>\db.bat, a wrapper that new-lab.bat writes into each lab
rem folder (it isn't in this repo); db.bat also opens DuckDB afterwards.
rem Creates (or refreshes) <lab>\.lab\analytics.duckdb from the factory's views.sql.
rem The database holds only views; the data stays in the lab's JSONL files.
rem DuckDB needs at least one file per folder to create a view, so this writes one
rem placeholder ("seed") line per folder. The views filter seed lines out.
setlocal EnableExtensions
if "%~1"=="" (echo Usage: setup-db.bat ^<lab_dir^> & exit /b 1)
for %%L in ("%~1") do set "LAB_DIR=%%~fL"
for %%F in ("%~dp0..") do set "FACTORY_DIR=%%~fF"
if not exist "%LAB_DIR%\.lab" (echo Not a lab: %LAB_DIR% & exit /b 1)
if not exist "%FACTORY_DIR%\bin\duckdb.exe" (echo Put duckdb.exe in %FACTORY_DIR%\bin first. & exit /b 1)
cd /d "%LAB_DIR%"

set "S=.lab\runs\_seed"
if not exist "%S%\events" mkdir "%S%\events"
if not exist "%S%\bus" mkdir "%S%\bus"
if not exist ".lab\transcripts\claude" mkdir ".lab\transcripts\claude"
if not exist ".lab\transcripts\codex" mkdir ".lab\transcripts\codex"

> "%S%\events\_seed.jsonl" echo {"ts":"2000-01-01T00:00:00Z","event":"seed","session":"seed","session_name":"seed","lab":"seed","cli":"seed","role":"seed","task":"seed","run":"_seed","pane":null,"prompt_version":"seed","prompt":null,"transcript":null}
> "%S%\bus\_seed.json" echo {"from":"seed","from_session":"seed","to":"seed","task":"seed","type":"seed","parent":null,"summary":"seed","reason":null,"refs":[]}
> ".lab\transcripts\claude\_seed.jsonl" echo {"type":"seed","sessionId":"seed","message":{"id":"seed","model":"seed","usage":{"input_tokens":0,"cache_read_input_tokens":0,"cache_creation_input_tokens":0,"output_tokens":0}}}
> ".lab\transcripts\codex\_seed.jsonl" echo {"type":"seed","payload":{"type":"seed","info":{"total_token_usage":{"input_tokens":0,"cached_input_tokens":0,"output_tokens":0}}}}

"%FACTORY_DIR%\bin\duckdb.exe" ".lab\analytics.duckdb" < "%FACTORY_DIR%\views.sql"
if errorlevel 1 exit /b 1
echo Views ready in %LAB_DIR%\.lab\analytics.duckdb
