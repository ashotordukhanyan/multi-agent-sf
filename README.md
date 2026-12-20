# multi-agent-sf: multi-agent software factory (herdr, Windows)

Several coding agents (Claude Code and/or Codex) run in herdr panes and build software together.

The repo is split into two ideas:

- **The factory** (this repo, cloned anywhere): scripts, role prompts, config templates and
  analytics views. You keep one copy and improve it over time.
- **Labs** (created anywhere, as many as you like): one self-contained folder per project or
  task. Each lab holds its own project checkout, worktrees, CLI config and sign-ins, transcripts,
  run data and analytics. Labs don't share anything, so several can run in parallel.

No paths are hardcoded. Scripts find the factory from their own location and the lab from the
path you give them.

## Roles

| Role | Job |
|---|---|
| `lead` | Architect and orchestrator. Writes specs with acceptance criteria, splits work, routes, decides when work is done. |
| `engineer` | Builds one task on its own branch and worktree. Drafts ADRs when it hits a trigger. |
| `verifier` | Tester and reviewer for one task. Judges against the spec and accepted ADRs only. |
| `adr` | Catches decisions nobody wrote down, asks the agent that made them, keeps the ADR records and index. |
| you | Approve plans, accept ADRs, merge branches, deploy. |

## Factory layout

```
bin\
  new-lab.bat        create a lab
  launch-agent.bat   start one agent in a lab
  start-lab.bat      create a herdr workspace for a lab with lead + adr panes
  setup-db.bat       create or refresh a lab's analytics database
  log.bat            hook used by both CLIs
  jq.exe, duckdb.exe (you add these; git-ignored)
prompts\
  protocol.md        shared rules: herdr, session names, worktrees, bus, ADRs, limits
  lead.md engineer.md verifier.md adr.md
templates\           copied into each new lab
  claude-home\settings.json      hooks (Claude Code)
  codex-home\config.toml, hooks.json   hooks (Codex)
  shared\adr\, shared\specs\     ADR template and index, specs folder
views.sql            DuckDB views over a lab's files
```

## Lab layout

```
<lab>\
  agent.bat  start.bat  db.bat     wrappers that call this machine's factory
  repo\                            main checkout of the project (agents don't edit it)
  wt\<role>-<task>\                one worktree per agent, on branch <role>/<task>
  .lab\
    claude-home\  codex-home\      isolated CLI config, sign-ins and transcripts
    prompts\                       generated system prompt per agent
    runs\<run_id>\events\          hook events, one JSONL file per session
    runs\<run_id>\bus\             messages between agents, one JSON file per message
    shared\specs\  shared\adr\     specs and ADRs every agent can read
    analytics.duckdb               views only; data stays in the files
```

## One-time setup (factory)

1. Clone this repo to a path **without spaces**.
2. Put two single-file tools in `bin\`:
   - `jq.exe` from https://github.com/jqlang/jq/releases
   - `duckdb.exe` from https://github.com/duckdb/duckdb/releases (Windows CLI)
3. Requirements: git 2.28+, herdr, and Claude Code and/or Codex CLI (Codex 0.146+ for `--name`).

## Create a lab

```cmd
<factory>\bin\new-lab.bat <lab_dir> [repo_url_or_path]
```

- The lab folder name becomes the lab name (letters, digits, `-`, `_`), and the path must not
  contain spaces.
- With a repo URL or path, the project is cloned into `repo\`. Without one, an empty repo is started.

Then sign in once per CLI **for this lab** (credentials stay in the lab and nowhere else):

```cmd
set CLAUDE_CONFIG_DIR=<lab_dir>\.lab\claude-home
claude
set CODEX_HOME=<lab_dir>\.lab\codex-home
codex
```

In Codex, open `/hooks` once and approve the hooks. Optionally, for herdr's agent state
tracking, run `herdr integration install claude` while `CLAUDE_CONFIG_DIR` points at the lab.

## Run agents

From inside herdr:

```cmd
<lab_dir>\start.bat <run_id> [claude|codex]
```

This creates a herdr workspace named after the lab, with the lead and adr agents in two panes.
Give the lead your goal in its pane. As the lead creates tasks, start engineers and verifiers
from new panes in that workspace:

```cmd
<lab_dir>\agent.bat engineer t01 codex  <run_id>
<lab_dir>\agent.bat verifier t01 claude <run_id>
```

Each launch:

- creates the agent's worktree `wt\<role>-<task>` on branch `<role>/<task>` if needed
- points `CLAUDE_CONFIG_DIR` / `CODEX_HOME` at the lab, so nothing user-level is read
- labels the herdr pane `<role>:<task>` (the agent keeps the status suffix current)
- names the CLI session `<lab>-<run>-<role>-<task>` (resume later with `claude --resume <name>`
  or `codex resume <name>`)
- writes a system prompt with the agent's identity and absolute paths, then the shared protocol,
  then the role prompt
- gives the agent write access to the bus and shared folder (and, for Codex, the repo's `.git`,
  where worktree commits are stored)

**Running labs in parallel:** create one lab per project or task and run `start.bat` for each.
Each lab gets its own herdr workspace, so panes from different labs don't mix.

## Smoke test

1. In a herdr pane: `<lab_dir>\agent.bat engineer t01 claude smoke`. The pane label changes to
   `engineer:t01`. Send one prompt and let it finish.
2. `type <lab_dir>\.lab\runs\smoke\events\*.jsonl` shows `SessionStart`, `UserPromptSubmit` and
   `Stop` lines with lab, role, task, session name and pane.
3. `<lab_dir>\.lab\claude-home\projects\` holds a new transcript.
4. Ask the agent to set its pane status; the herdr label updates.
5. Nothing changed in `%USERPROFILE%\.claude` or `%USERPROFILE%\.codex`.
6. Repeat with `codex`. If no Codex events appear, check `/hooks` and `[features] hooks = true`.

## Analytics

```cmd
<lab_dir>\db.bat
```

```sql
SELECT * FROM usage_by_role;
SELECT * FROM sessions;
SELECT * FROM reject_loops;
```

`db.bat` refreshes the views and opens DuckDB. Add a `prices` table (per-million-token prices
per model from each vendor's pricing page) to get dollars. Costs on subscription plans are
notional, but still useful for comparing roles and CLIs.

## Notes and limits

- **Sign-in per lab** is the price of full isolation. Each lab has its own config homes.
- **Agents can't rename their CLI session** (slash commands aren't available to models), so the
  launcher names it. Agents can and should update their herdr pane label.
- **Transcript formats are internal** to each CLI and can change between versions. If a view
  breaks after an upgrade, that's the likely cause.
- **Token counts differ by vendor.** Codex `input_tokens` includes cached tokens; Claude's
  doesn't. The views normalize both.
- **DuckDB allows one writer process.** Hooks never write to the database, only to one JSONL file
  per session.
- **Admin-managed policy** on the machine still applies and can't be overridden.
- **Prompt files must not contain `'''`** (the launcher wraps them in a TOML string for Codex).
- **Not yet run on Windows:** the scripts were written for Windows but tested only by review and
  by running the DuckDB views on sample data. Run the smoke test first.
