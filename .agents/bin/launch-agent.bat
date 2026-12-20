@echo off
rem launch-agent.bat <role> <task_id> <claude|codex> <run_id>
rem Starts one agent in its own worktree with project-local config and its role prompt.
setlocal EnableExtensions

set "AGENT_ROLE=%~1"
set "TASK_ID=%~2"
set "AGENT_CLI=%~3"
set "RUN_ID=%~4"
if "%AGENT_ROLE%"=="" goto :usage
if "%TASK_ID%"=="" goto :usage
if "%AGENT_CLI%"=="" set "AGENT_CLI=claude"
if "%RUN_ID%"=="" goto :usage
if /i not "%AGENT_CLI%"=="claude" if /i not "%AGENT_CLI%"=="codex" goto :usage

rem Repo root = two levels above this script
for %%R in ("%~dp0..\..") do set "AGENT_ROOT=%%~fR"

rem Project-local config homes: nothing is read from the user profile
set "CLAUDE_CONFIG_DIR=%AGENT_ROOT%\.agents\claude-home"
set "CODEX_HOME=%AGENT_ROOT%\.agents\codex-home"
set "PATH=%AGENT_ROOT%\.agents\bin;%PATH%"

set "PROMPTS=%AGENT_ROOT%\.agents\prompts"
if not exist "%PROMPTS%\%AGENT_ROLE%.md" (
  echo No prompt file for role "%AGENT_ROLE%" in %PROMPTS%
  exit /b 1
)

rem Bus folder for this run
if not exist "%AGENT_ROOT%\.agents\runs\%RUN_ID%\bus" mkdir "%AGENT_ROOT%\.agents\runs\%RUN_ID%\bus"

rem One worktree per task, outside the repo
set "WT=%AGENT_ROOT%-wt\%TASK_ID%"
if not exist "%WT%" (
  git -C "%AGENT_ROOT%" worktree add "%WT%" -b "task/%TASK_ID%" || exit /b 1
)

rem Prompt version = last commit touching the shared protocol or role prompts
set "PROMPT_VERSION=uncommitted"
for /f "usebackq delims=" %%H in (`git -C "%AGENT_ROOT%" log -1 --format^=%%h -- AGENTS.md .agents/prompts`) do set "PROMPT_VERSION=%%H"

set "KICKOFF=You are the %AGENT_ROLE% on task %TASK_ID% (run %RUN_ID%). Read AGENTS.md and the messages addressed to you on the bus, then begin."

cd /d "%WT%"

if /i "%AGENT_CLI%"=="claude" (
  call claude --append-system-prompt-file "%PROMPTS%\%AGENT_ROLE%.md" "%KICKOFF%"
) else (
  rem Codex: generate a profile from the same prompt file every launch
  (echo developer_instructions = '''& type "%PROMPTS%\%AGENT_ROLE%.md"& echo ''') > "%CODEX_HOME%\%AGENT_ROLE%.config.toml"
  call codex --profile %AGENT_ROLE% "%KICKOFF%"
)
exit /b %ERRORLEVEL%

:usage
echo Usage: launch-agent.bat ^<role^> ^<task_id^> ^<claude^|codex^> ^<run_id^>
echo Roles: lead, engineer, verifier, adr
exit /b 1
