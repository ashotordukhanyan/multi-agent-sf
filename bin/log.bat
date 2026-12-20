@echo off
rem Hook for Claude Code and Codex. Appends one JSON line per hook event to
rem <lab>\.lab\runs\<run>\events\<session>.jsonl. Prints nothing and always exits 0,
rem so it never adds to the agent's context or blocks a turn.
setlocal EnableExtensions DisableDelayedExpansion
if not defined LAB_DIR goto :done
if not defined RUN_ID set "RUN_ID=adhoc"

rem jq.exe lives in the factory's bin folder, which the launcher puts on PATH
where jq >nul 2>&1 || goto :done

rem Save the hook's JSON input to a temp file. All JSON handling happens in jq,
rem so prompt text never passes through cmd.
set "IN=%TEMP%\hook_%RANDOM%%RANDOM%.json"
findstr "^" > "%IN%"

set "SID="
for /f "usebackq delims=" %%A in (`jq -r ".session_id // empty" "%IN%"`) do set "SID=%%A"
if not defined SID set "SID=unknown"

set "DIR=%LAB_DIR%\.lab\runs\%RUN_ID%\events"
if not exist "%DIR%" mkdir "%DIR%" >nul 2>&1

jq -c "{ts:(now|todate), event:.hook_event_name, session:.session_id, session_name:env.SESSION_NAME, lab:env.LAB_NAME, cli:env.AGENT_CLI, role:env.AGENT_ROLE, task:env.TASK_ID, run:env.RUN_ID, pane:env.HERDR_PANE_ID, prompt_version:env.PROMPT_VERSION, prompt:.prompt, transcript:.transcript_path}" "%IN%" >> "%DIR%\%SID%.jsonl" 2>nul

del "%IN%" >nul 2>&1

:done
exit /b 0
