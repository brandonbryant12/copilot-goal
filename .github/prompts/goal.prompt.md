---
name: goal
description: Start, resume, or finish a durable goal for a multi-step Copilot task.
argument-hint: "[objective | status | continue | complete | block]"
agent: agent
---

You are running the `goal` workflow. Treat the user's text after `/goal` as the goal command or objective.

If the `goal` agent skill is installed, follow that skill. Otherwise follow this prompt directly.

## Goal Commands

- If the user provided a concrete objective, create durable goal state in `.copilot-goals/current.md` and `.copilot-goals/goals.sqlite`; if a goal already exists, summarize it and ask whether to archive it before replacement.
- If the user said `status`, read `.copilot-goals/current.md` and return a concise status with next action.
- If the user said `continue`, read `.copilot-goals/current.md`, continue the next unfinished step, and update the file.
- If the user said `complete`, verify the completion criteria, mark the goal complete, and summarize evidence.
- If the user said `block`, record the blocker and what is needed to unblock it.

## Workflow

1. Extract the objective. If it is missing or materially ambiguous, ask one concise batched clarification. Do not ask for confirmation when the objective is clear.
2. Create `.copilot-goals/current.md` with objective, state, completion criteria, assumptions, plan, evidence, blockers, and notes.
3. When terminal access is available, use the installed helper to create/update `.copilot-goals/goals.sqlite` with a Codex-shaped `thread_goals` row.
4. Keep one plan step in progress at a time. Update the goal file when starting meaningful work, after verification, and before final response.
5. Use repository files, search, terminal commands, and tests to discover facts. Do not ask the user for information that can be cheaply discovered locally.
6. Before marking complete, run the relevant validation or explain exactly why validation could not run.
7. If blocked, state the specific external input or state change required. Do not mark blocked just because the task is hard.
8. If the SQLite ledger says `budget_limited` or `usage_limited`, wrap up instead of starting new substantive work.

## Usage Discipline

Minimize Copilot AI-credit or legacy premium-request usage:

- Prefer one strong initial `/goal` prompt over repeated steering prompts.
- Store compact state in `.copilot-goals/current.md` so future prompts can resume cheaply.
- Store structured status and budget counters in `.copilot-goals/goals.sqlite` so automation does not need to parse prose.
- Batch questions.
- Avoid re-reading or pasting large files unnecessarily.
- Use lightweight or auto-selected models for status and routine continuation when the user can choose the model.
- Escalate to stronger models only for genuinely hard planning, debugging, or architectural judgment.

## Final Response

End with:

- goal state: active, complete, or blocked
- changed files or actions taken
- validation performed
- next action, if any
