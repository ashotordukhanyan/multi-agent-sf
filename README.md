# multi-agent-sf: multi-agent software factory (herdr, Windows)

Several coding agents (Claude Code and/or Codex) run in herdr panes and work together
through files in this repo. Everything is local to the project: config, prompts, hooks,
tools, transcripts, and the analytics database. Nothing is read from your user-level
`%USERPROFILE%\.claude` or `%USERPROFILE%\.codex`.

## Roles

| Role | Job |
|---|---|
| `lead` | Architect and orchestrator. Writes the spec and acceptance criteria, splits work, routes, decides when work is done. Drafts ADRs for its own decisions. |
| `engineer` | One per independent task, each in its own git worktree. Builds, runs tests, keeps docs in step. Drafts ADRs when it hits a trigger. |
| `adr` | Catches decisions nobody wrote down, asks the agent that made them, is the only one who writes files in `docs/adr`, keeps the index. |
| `verifier` | Tester and reviewer. Judges each change against the spec and accepted ADRs only. |
| you + CI/CD | Accept ADRs, approve merges, approve deploys. No deployment agent. |

## Three layers

| Layer | Where | What it holds |
|---|---|---|
| Shared protocol | `AGENTS.md` (Codex reads it; `CLAUDE.md` imports it) | Bus format, ADR triggers, limits |
| Role system prompt | `.agents/prompts/<role>.md` | What this agent is, may and may not do, what "done" means |
| Measurement | Hooks → `.agents/runs/<run>/events/*.jsonl` → DuckDB views | Prompts, sessions, tokens. No LLM involved. |

## Layout

```
.agents/
  bin/            launch-agent.bat, log.bat, setup-db.bat (+ jq.exe, duckdb.exe: you add these)
  prompts/        lead.md, engineer.md, verifier.md, adr.md
  claude-home/    CLAUDE_CONFIG_DIR (settings.json tracked, rest ignored)
  codex-home/     CODEX_HOME (config.toml, hooks.json tracked, rest ignored)
  runs/<run_id>/  events/, bus/ (ignored)
  views.sql       DuckDB views over the files
docs/adr/         ADRs (template + index)
..\<repo>-wt\<task>\   git worktrees, one per task (outside the repo)
```

## One-time setup

1. **Clone to a path with no spaces**, for example `C:\dev\multi-agent-sf`.
2. **Edit the two absolute paths** that point at the bus folder:
   - `.agents\claude-home\settings.json` → `permissions.additionalDirectories`
   - `.agents\codex-home\config.toml` → `sandbox_workspace_write.writable_roots`
3. **Add the tools** (single executables) to `.agents\bin\`:
   - `jq.exe` from https://github.com/jqlang/jq/releases
   - `duckdb.exe` from https://github.com/duckdb/duckdb/releases (CLI for Windows)
4. **Sign in once per CLI** in this project's isolated config homes:
   ```cmd
   set CLAUDE_CONFIG_DIR=C:\dev\multi-agent-sf\.agents\claude-home
   claude
   set CODEX_HOME=C:\dev\multi-agent-sf\.agents\codex-home
   codex
   ```
   Credentials stay in those folders and are git-ignored.
5. **Approve Codex hooks** once: start `codex` (with `CODEX_HOME` set as above) and open `/hooks`.
6. **Optional: herdr state tracking.** With `CLAUDE_CONFIG_DIR` set as above, run
   `herdr integration install claude` so herdr's hook goes into the project config home.
7. **Create the analytics database:** `.agents\bin\setup-db.bat`

## Running agents

From a herdr pane, in the repo root:

```cmd
.agents\bin\launch-agent.bat <role> <task_id> <claude|codex> <run_id>
```

Examples:

```cmd
.agents\bin\launch-agent.bat lead     plan  claude r001
.agents\bin\launch-agent.bat engineer t01   codex  r001
.agents\bin\launch-agent.bat verifier t01   claude r001
.agents\bin\launch-agent.bat adr      adr   claude r001
```

The launcher creates the worktree if needed, sets the isolated config homes, records the
prompt version (git hash of `AGENTS.md` and `.agents/prompts`), and starts the CLI with the
role's system prompt.

## Smoke test

1. `.agents\bin\launch-agent.bat engineer t01 claude smoke`, send one prompt, let it finish.
2. `type .agents\runs\smoke\events\*.jsonl` shows `SessionStart`, `UserPromptSubmit`, `Stop`
   lines with role, task and prompt version.
3. `.agents\claude-home\projects\` holds a new transcript.
4. Nothing changed in `%USERPROFILE%\.claude` or `%USERPROFILE%\.codex`.
5. Repeat with `codex`. If no Codex events appear, check `/hooks` and `[features] hooks = true`.

## Analytics

```cmd
.agents\bin\duckdb.exe .agents\analytics.duckdb
```

```sql
SELECT * FROM usage_by_role;
SELECT * FROM bus WHERE type = 'reject';
```

The database holds only view definitions; the data stays in the JSONL files. Add a
`prices` table (per-million-token prices per model from each vendor's pricing page) to get
dollars. Costs on subscription plans are notional; they're still useful for comparing roles.

## Notes and limits

- **Transcript formats are internal** to each CLI and can change between versions. If a view
  breaks after an upgrade, that's the likely cause.
- **Token counts differ by vendor.** Codex `input_tokens` includes cached tokens; Claude's
  doesn't. The views normalize both to fresh input / cache read / cache write / output.
- **DuckDB allows one writer process.** Hooks never write to the database, only to one JSONL
  file per session.
- **Admin-managed policy** on the machine still applies and can't be overridden locally.
- **Role prompts must not contain `'''`** (the launcher wraps them in a TOML literal string
  for Codex).
