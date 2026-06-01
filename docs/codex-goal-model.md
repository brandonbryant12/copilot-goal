# Codex Goal Model

Date inspected: 2026-06-01

This repository originally used a markdown-only goal file. Local inspection of this Mac's Codex installation showed that Codex has a more structured goal runtime, so `copilot-goal` now mirrors the parts that can reasonably be emulated in Copilot.

## Local Evidence

Codex CLI version:

```text
codex-cli 0.130.0
```

The local Codex home contains goal databases:

```text
~/.codex/goals_1.sqlite
~/.codex/state_5.sqlite
```

Both include a `thread_goals` table. The observed schema is:

```sql
CREATE TABLE thread_goals (
    thread_id TEXT PRIMARY KEY NOT NULL,
    goal_id TEXT NOT NULL,
    objective TEXT NOT NULL,
    status TEXT NOT NULL CHECK(status IN (
        'active',
        'paused',
        'blocked',
        'usage_limited',
        'budget_limited',
        'complete'
    )),
    token_budget INTEGER,
    tokens_used INTEGER NOT NULL DEFAULT 0,
    time_used_seconds INTEGER NOT NULL DEFAULT 0,
    created_at_ms INTEGER NOT NULL,
    updated_at_ms INTEGER NOT NULL
);
```

The installed Codex binary also contains references to:

- `core/src/tools/handlers/goal/get_goal.rs`
- `core/src/tools/handlers/goal/create_goal.rs`
- `core/src/tools/handlers/goal/update_goal.rs`
- `codex.goal.created`
- `codex.goal.budget_limited`
- `codex.goal.completed`
- `codex.goal.token_count`
- `codex.goal.duration_s`
- `thread_goal_updated`

In a real goal run, the session rollout emitted repeated `thread_goal_updated` events with increasing `tokensUsed` and `timeUsedSeconds`, then emitted a final `complete` event after `update_goal`.

## What Can Be Emulated In Copilot

Copilot does not expose Codex's native runtime hooks, but a skill can emulate the durable parts:

- a thread-scoped SQLite `thread_goals` table
- a separate `goal_id`
- statuses matching Codex's observed status set
- optional token budget
- token/time accounting commands
- budget-limited transition when usage reaches the budget
- human-readable markdown state for cheap agent context

## What Cannot Be Fully Emulated

The following Codex behaviors are runtime-level and cannot be guaranteed by a Copilot skill alone:

- automatic token counting from model usage
- automatic elapsed goal-turn accounting
- platform-emitted `thread_goal_updated` events
- system-enforced budget limits
- native continuation scheduling
- native completion audit prompts

`copilot-goal` handles those gaps by making the helper script responsible for structured persistence and by instructing Copilot to update the ledger when it has enough information.
