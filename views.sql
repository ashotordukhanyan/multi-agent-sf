-- DuckDB views over the project's JSONL files. Run from the lab root
-- (setup-db.bat does this). The database stores only these definitions.

-- One row per hook event (SessionStart, UserPromptSubmit, Stop)
CREATE OR REPLACE VIEW events AS
SELECT *
FROM read_json_auto('.lab/runs/*/events/*.jsonl',
                    union_by_name = true, ignore_errors = true)
WHERE event <> 'seed';  -- setup-db.bat writes one seed line per folder so views bind on a fresh clone

-- One row per agent session, tagged with role, task, run and prompt version
CREATE OR REPLACE VIEW sessions AS
SELECT session,
       any_value(session_name)   AS session_name,
       any_value(lab)            AS lab,
       any_value(pane)           AS pane,
       any_value(cli)            AS cli,
       any_value(role)           AS role,
       any_value(task)           AS task,
       any_value(run)            AS run,
       any_value(prompt_version) AS prompt_version,
       min(ts)                   AS started,
       max(ts)                   AS last_seen,
       count(*) FILTER (WHERE event = 'UserPromptSubmit') AS prompts
FROM events
GROUP BY session;

-- Transcripts are copied into .lab/transcripts/<cli>/<session>.jsonl by the Stop hook.
-- Claude Code: one row per model response (deduped; streaming can repeat lines)
CREATE OR REPLACE VIEW claude_usage AS
SELECT sessionId                                 AS session,
       message.model                             AS model,
       message.usage.input_tokens                AS fresh_in,
       message.usage.cache_read_input_tokens     AS cache_read,
       message.usage.cache_creation_input_tokens AS cache_write,
       message.usage.output_tokens               AS outp
FROM (
  SELECT DISTINCT ON (message.id) *
  FROM read_json_auto('.lab/transcripts/claude/*.jsonl',
                      union_by_name = true, ignore_errors = true)
  WHERE type = 'assistant'
);

-- Codex: highest running total per session.
-- OpenAI input_tokens INCLUDES cached tokens, so subtract them to get fresh input.
CREATE OR REPLACE VIEW codex_usage AS
SELECT regexp_extract(filename, '([^/\\]+?)\.jsonl', 1) AS session,
       max(t.input_tokens - t.cached_input_tokens)          AS fresh_in,
       max(t.cached_input_tokens)                           AS cache_read,
       0                                                    AS cache_write,
       max(t.output_tokens)                                 AS outp
FROM (
  SELECT filename, payload.info.total_token_usage AS t
  FROM read_json_auto('.lab/transcripts/codex/*.jsonl*',
                      filename = true, union_by_name = true, ignore_errors = true)
  WHERE type = 'event_msg'
    AND payload.type = 'token_count'
    AND payload.info IS NOT NULL
)
GROUP BY 1;

-- Both CLIs in one shape
CREATE OR REPLACE VIEW usage AS
SELECT session, 'claude' AS cli, fresh_in, cache_read, cache_write, outp FROM claude_usage
UNION ALL
SELECT session, 'codex'  AS cli, fresh_in, cache_read, cache_write, outp FROM codex_usage;

-- Tokens by run, role, CLI and prompt version
CREATE OR REPLACE VIEW usage_by_role AS
SELECT s.lab, s.run, s.role, s.cli, s.prompt_version,
       count(DISTINCT s.session) AS sessions,
       sum(u.fresh_in)    AS fresh_in,
       sum(u.cache_read)  AS cache_read,
       sum(u.cache_write) AS cache_write,
       sum(u.outp)        AS outp
FROM usage u
JOIN sessions s USING (session)
GROUP BY ALL
ORDER BY s.run, s.role;

-- Bus messages between agents (one JSON file per message)
CREATE OR REPLACE VIEW bus AS
SELECT regexp_extract(filename, '[/\\]runs[/\\]([^/\\]+)[/\\]', 1) AS run,
       regexp_extract(filename, '([^/\\]+)\.json$', 1)            AS msg,
       *
FROM read_json_auto('.lab/runs/*/bus/*.json',
                    filename = true, union_by_name = true, ignore_errors = true)
WHERE type <> 'seed';

-- Reject loops per task
CREATE OR REPLACE VIEW reject_loops AS
SELECT run, task, count(*) AS rejects, list(reason) AS reasons
FROM bus
WHERE type = 'reject'
GROUP BY run, task
ORDER BY rejects DESC;

-- To get dollars: create a prices table from each vendor's pricing page, e.g.
--   CREATE TABLE prices (cli VARCHAR, model VARCHAR,
--                        fresh_in_per_m DOUBLE, cache_read_per_m DOUBLE,
--                        cache_write_per_m DOUBLE, out_per_m DOUBLE);
-- and join it on model (Claude) or on the model named in the Codex turn_context lines.
