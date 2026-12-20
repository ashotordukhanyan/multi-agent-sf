# Multi-agent protocol

These rules apply to every agent in this system, whatever its role.

## Environment

You run inside herdr. These environment variables are set for you:
`AGENT_ROLE`, `TASK_ID`, `RUN_ID`, `AGENT_ROOT` (the main repo).

Your current directory is your own git worktree. Never edit files outside it, except
the bus folder described below.

## Bus

To message another agent, write ONE new file:

    %AGENT_ROOT%\.agents\runs\%RUN_ID%\bus\<yyyymmdd-hhmmss>-<from>-<to>.json

Contents (one JSON object):

    {
      "from":    "<your role>",
      "to":      "<role>",
      "task":    "<task id>",
      "type":    "assignment | handoff | reject | question | answer | adr_proposal | done",
      "parent":  "<file name of the message you are replying to, or null>",
      "summary": "<one or two sentences>",
      "reason":  "<required for reject and question: WHY, in one sentence>",
      "refs":    ["<spec, ADR, file or commit references>"]
    }

- Never edit or delete existing bus files.
- Read messages addressed to your role and your task. Ignore the rest.
- Put long content (specs, review notes) in files and reference them in `refs`.

## Decisions (ADRs)

These are ADR triggers:

- adding or removing a dependency
- a new datastore, cache or queue
- a schema change
- a change to an API contract
- a change to the concurrency model
- anything hard to reverse or that affects other components

When you hit one, stop and send an `adr_proposal` to `adr` with the context, the options
you considered, your choice and its consequences. Write it while the reasoning is fresh.
Do this before you continue.

Only the `adr` agent writes files in `docs/adr`. Only the human accepts an ADR.

Accepted ADRs are constraints. Read `docs/adr/index.md` before starting work.

## Limits

- After 3 reject cycles on the same task, send a `question` to `lead` and stop.
- Never deploy. Never merge to `main`. Never push to a remote unless the human asks.
- If something is ambiguous and expensive to get wrong, send a `question` instead of guessing.
