@echo off
rem Hook for Claude Code and Codex. Appends one JSON line per hook event to
rem .agents\runs\<run>\events\<session>.jsonl. Prints nothing and always exits 0,
rem so it never adds to the agent's context or blocks a turn.
setlocal EnableExtensions DisableDelayedExpansion
if not defined RUN_ID set "RUN_ID=adhoc"
if not defined AGENT_ROOT goto :done

rem jq.exe lives in .agents\bin, which the launcher puts on PATH
where jq >nul 2>&1 || goto :done

rem Save the hook's JSON input to a temp file. All JSON handling happens in jq,
rem so prompt text never passes through cmd.
set "IN=%TEMP%\hook_%RANDOM%%RANDOM%.json"
findstr "^" > "%IN%"

set "SID="
for /f "usebackq delims=" %%A in (`jq -r ".session_id // empty" "%IN%"`) do set "SID=%%A"
if not defined SID set "SID=unknown"

set "DIR=%AGENT_ROOT%\.agents\runs\%RUN_ID%\events"
if not exist "%DIR%" mkdir "%DIR%" >nul 2>&1

jq -c "{ts:(now|todate), event:.hook_event_name, session:.session_id, cli:env.AGENT_CLI, role:env.AGENT_ROLE, task:env.TASK_ID, run:env.RUN_ID, prompt_version:env.PROMPT_VERSION, prompt:.prompt, transcript:.transcript_path}" "%IN%" >> "%DIR%\%SID%.jsonl" 2>nul

:done
if defined IN del "%IN%" >nul 2>&1
exit /b 0
