# multi-agent-sf: multi-agent software factory (herdr, Windows)

Several coding agents (Claude Code and/or Codex) run in herdr panes and build software together.

The repo is split into two ideas:

- **The factory** (this repo, cloned anywhere): scripts, role prompts, config templates and
  analytics views. You keep one copy and improve it over time.
- **Labs** (created anywhere, as many as you like): one self-contained folder per project or
  task. Each lab holds its own project checkout, worktrees, transcript copies, run data and
  analytics. Labs don't share anything, so several can run in parallel.

No paths are hardcoded. Scripts find the factory from their own location and the lab from the
path you give them.

**Your Claude and Codex setup is left alone.** Nothing here sets `CLAUDE_CONFIG_DIR` or
`CODEX_HOME`, or edits your Claude or Codex config files. (The CLIs still keep their usual
session history, and Codex records the folders you trust, as they always do.) The launcher runs
whatever `claude` and `codex` are on your PATH (so a work wrapper still runs), using your normal
sign-in, and adds the lab's settings for that one launch only:

- **Claude Code:** hooks via `--settings` (a per-session layer, merged with your own settings),
  plus `--append-system-prompt-file`, `--add-dir` and `--name`.
- **Codex:** a `.codex\` folder inside the agent's worktree (project-level config and hooks),
  kept out of git through the lab repo's `.git\info\exclude`, plus `--name`.

If your wrapper has a different command name, set `MASF_CLAUDE_CMD` or `MASF_CODEX_CMD`.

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
templates\
  claude-settings.json            hooks for Claude Code, passed with --settings at launch
  codex\config.toml, hooks.json   base of the .codex\ folder written into each Codex worktree
  shared\adr\, shared\specs\     copied into each new lab
views.sql            DuckDB views over a lab's files
```

## Lab layout

```
<lab>\
  agent.bat  start.bat  db.bat     wrappers written by new-lab.bat (see below)
  repo\                            main checkout of the project (agents don't edit it)
  wt\<role>-<task>\                one worktree per agent, on branch <role>/<task>
  .lab\
    prompts\                       generated system prompt per agent
    transcripts\claude\, codex\    transcript copies, one per session (made by the hook)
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

## The lab wrappers

`agent.bat`, `start.bat` and `db.bat` are **not in this repo**. `new-lab.bat` writes them into
each lab folder when it creates the lab. Each is one line that calls the matching factory script
with the lab's path filled in, so you can run them from anywhere:

| Lab wrapper | Calls |
|---|---|
| `<lab>\agent.bat <role> <task> <cli> <run>` | `bin\launch-agent.bat <lab> ...` |
| `<lab>\start.bat <run> [cli]` | `bin\start-lab.bat <lab> ...` |
| `<lab>\db.bat` | `bin\setup-db.bat <lab>`, then opens DuckDB |

They contain this machine's factory path. If you move the factory, recreate them (or edit the one line).

## Create a lab

```cmd
<factory>\bin\new-lab.bat <lab_dir> [repo_url_or_path]
```

- The lab folder name becomes the lab name (letters, digits, `-`, `_`), and the path must not
  contain spaces.
- With a repo URL or path, the project is cloned into `repo\`. Without one, an empty repo is started.

No separate sign-in is needed: agents use your normal Claude and Codex sign-in.

**Codex will ask once per new worktree** to trust the folder and to approve its hooks (`/hooks`).
Codex only reads a project's `.codex\` folder in trusted folders, so answer yes; otherwise the
system prompt and hooks are skipped for that agent.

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
- runs your normal `claude` / `codex` with the lab's settings added for that launch only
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
3. `<lab_dir>\.lab\transcripts\claude\` holds a copy of the session transcript.
4. Ask the agent to set its pane status; the herdr label updates.
5. Your user settings files are unchanged (the CLI still writes its own session history as usual).
6. Repeat with `codex`. If no Codex events appear, check that you trusted the worktree and
   approved the hooks in `/hooks`.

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

- **Your own Claude and Codex settings still apply** (user settings, skills, MCP servers, global
  instruction files, and anything your work wrapper adds). The lab adds to them; it doesn't
  replace them. If something there conflicts with the agent protocol, that's the first place to look.
- **Claude Code hooks from `--settings` are merged** with your own hooks, so a wrapper's hooks keep running.
- **Session history** is still written to each CLI's usual place; the lab keeps its own copies
  for analytics.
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
