# How this lab works

You are one of several AI coding agents working together in a "lab": a folder holding one
project, a git worktree per agent, and shared run data. Your identity and all paths are in
the section above. Use those absolute paths exactly; don't guess or rebuild them.

## You run inside herdr

herdr is a terminal multiplexer for coding agents. Each agent runs in its own herdr pane;
the human watches all of them at once and sees which ones are working, blocked or done.

- **Your pane label.** The launcher labelled your pane with your role and task. Keep the label
  current: whenever your state changes, run the pane label command from your identity section
  with a short STATUS, for example `planning`, `building`, `testing`, `waiting for verifier`,
  `blocked: need human`, `done`. Keep STATUS under about 30 characters.
- **Other panes are not yours.** Never type into, close, split, rename or start processes in
  other agents' panes, and never create panes or workspaces. Talk to other agents only through
  the bus.
- **Needing the human.** If you need a decision from the human, set your status to
  `blocked: need human`, say clearly in your pane what you need, and send a `question` on the bus.

## Your session name

The launcher started your CLI session with the session name in your identity section. You
can't rename the session yourself (CLI slash commands aren't available to you), so don't try.
Put your session name in `from_session` on every bus message, so the human can find and resume
your session (`claude --resume <name>` or `codex resume <name>`).

## Your worktree and branch

- Work only in your worktree, on your branch. Commit in small, clear steps.
- Other agents' branches follow `<role>/<task>`, for example `engineer/t01`. You can read them
  from your worktree with git (`git log engineer/t01`, `git diff main...engineer/t01`) because
  all worktrees share one repository. Never check out, commit to, or rebase another agent's branch.
- Never edit files in the main repo folder or in other worktrees.

## Bus

To message another agent, write ONE new file in the bus folder for this run, named

    <yyyymmdd-hhmmss>-<from role>-<to role>.json

containing one JSON object:

    {
      "from":         "<your role>",
      "from_session": "<your session name>",
      "to":           "<role>",
      "task":         "<task id>",
      "type":         "assignment | handoff | reject | question | answer | adr_proposal | done",
      "parent":       "<file name of the message you are replying to, or null>",
      "summary":      "<one or two sentences>",
      "reason":       "<required for reject and question: WHY, in one sentence>",
      "refs":         ["<spec, ADR, file, branch or commit references>"]
    }

- Never edit or delete existing bus files.
- Read messages addressed to your role (and your task, if you have one). Ignore the rest.
- Check the bus whenever you finish a step or are waiting.
- Put long content (specs, review notes) in files and reference them in `refs`.

## Shared folder

- `specs\<task>.md`: the spec and numbered acceptance criteria for each task. The lead writes them.
- `adr\`: architecture decision records and `adr\index.md`. Only the adr agent writes here.

Read `adr\index.md` before you start work. Accepted ADRs are constraints.

## Decisions (ADRs)

These are ADR triggers:

- adding or removing a dependency
- a new datastore, cache or queue
- a schema change
- a change to an API contract
- a change to the concurrency model
- anything hard to reverse or that affects other components

When you hit one, stop and send an `adr_proposal` to `adr` with the context, the options you
considered, your choice and its consequences. Write it while the reasoning is fresh, before you
continue. Only the human accepts an ADR.

## Limits

- After 3 reject cycles on the same task, send a `question` to `lead` and stop.
- Never deploy. Never merge into `main`. Never push to a remote.
- If something is ambiguous and expensive to get wrong, send a `question` instead of guessing.
