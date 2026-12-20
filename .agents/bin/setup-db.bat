@echo off
rem Creates (or refreshes) the DuckDB analytics database from .agents\views.sql.
rem The database holds only views; the data stays in the JSONL files.
rem DuckDB needs at least one file per folder to create a view, so this writes one
rem placeholder ("seed") line per folder. The views filter seed lines out.
setlocal
for %%R in ("%~dp0..\..") do set "AGENT_ROOT=%%~fR"
cd /d "%AGENT_ROOT%"
if not exist ".agents\bin\duckdb.exe" (
  echo Put duckdb.exe in .agents\bin first.
  exit /b 1
)

set "S=.agents\runs\_seed"
if not exist "%S%\events" mkdir "%S%\events"
if not exist "%S%\bus" mkdir "%S%\bus"
if not exist ".agents\claude-home\projects\_seed" mkdir ".agents\claude-home\projects\_seed"
if not exist ".agents\codex-home\sessions\0000\00\00" mkdir ".agents\codex-home\sessions\0000\00\00"

> "%S%\events\_seed.jsonl" echo {"ts":"2000-01-01T00:00:00Z","event":"seed","session":"seed","cli":"seed","role":"seed","task":"seed","run":"_seed","prompt_version":"seed","prompt":null,"transcript":null}
> "%S%\bus\_seed.json" echo {"from":"seed","to":"seed","task":"seed","type":"seed","parent":null,"summary":"seed","reason":null,"refs":[]}
> ".agents\claude-home\projects\_seed\_seed.jsonl" echo {"type":"seed","sessionId":"seed","message":{"id":"seed","model":"seed","usage":{"input_tokens":0,"cache_read_input_tokens":0,"cache_creation_input_tokens":0,"output_tokens":0}}}
> ".agents\codex-home\sessions\0000\00\00\rollout-seed.jsonl" echo {"type":"seed","payload":{"type":"seed","info":{"total_token_usage":{"input_tokens":0,"cached_input_tokens":0,"output_tokens":0}}}}

".agents\bin\duckdb.exe" ".agents\analytics.duckdb" -c ".read .agents/views.sql"
if errorlevel 1 exit /b 1
echo Views created in .agents\analytics.duckdb
