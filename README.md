# copilot-goal

`copilot-goal` adds Codex-style `/goal` behavior to GitHub Copilot using the customization surfaces Copilot already supports:

- a VS Code prompt file that appears as `/goal`
- an agent skill that can be installed into Copilot-enabled repositories
- a local state helper that writes `.copilot-goals/current.md` and a Codex-shaped SQLite ledger

The point is simple: give Copilot one durable objective, make it track progress locally, and reduce repeated user prompts while still forcing a clear finish condition. The helper mirrors Codex's observed `thread_goals` SQLite model where Copilot does not have a native goal runtime.

## Quick Install

Install into the current repository:

```sh
COPILOT_GOAL_VERSION=v0.2.0
curl -fsSL "https://raw.githubusercontent.com/brandonbryant12/copilot-goal/${COPILOT_GOAL_VERSION}/scripts/install.sh" \
  | bash -s -- --repo . --raw-base "https://raw.githubusercontent.com/brandonbryant12/copilot-goal/${COPILOT_GOAL_VERSION}"
```

Or, from a clone of this repository:

```sh
./scripts/install.sh --repo /path/to/your/repo
```

This installs:

- `.github/prompts/goal.prompt.md`
- `.github/skills/goal/SKILL.md`
- `.github/skills/goal/scripts/goal.sh`

If you only want the skill and your GitHub CLI is new enough for Copilot skills, you can install it with:

```sh
gh skill install brandonbryant12/copilot-goal goal
```

GitHub documents `gh skill` as public preview and requires GitHub CLI 2.90.0 or later.

## Use

In VS Code Copilot Chat, type:

```text
/goal replace the legacy payment adapter with the v2 client and verify checkout still works
```

For an existing goal:

```text
/goal status
/goal continue
/goal complete
```

Copilot should create or update `.copilot-goals/current.md` and `.copilot-goals/goals.sqlite` in your workspace. The markdown file is the cheap context surface: objective, plan, evidence, blockers, and completion criteria live there instead of being re-explained in every prompt. The SQLite file is the structured ledger: `thread_id`, `goal_id`, status, optional token budget, token usage, elapsed seconds, and timestamps.

You can inspect the ledger directly:

```sh
.github/skills/goal/scripts/goal.sh status
.github/skills/goal/scripts/goal.sh db-path
sqlite3 .copilot-goals/goals.sqlite 'select * from thread_goals;'
```

## Why This Minimizes Usage

As of June 1, 2026, GitHub's current billing docs describe Copilot usage-based billing in AI credits: interactions consume input, output, and cached tokens, and cost depends on the model plus token volume. GitHub also keeps legacy premium-request docs for Copilot Pro and Pro+ annual subscribers who stayed on request-based billing.

This package is designed for both models:

- Put the whole objective in one `/goal` prompt instead of steering the agent with many follow-up prompts.
- Persist state in `.copilot-goals/current.md` so resumed work can load a compact summary rather than the whole chat history.
- Persist structured status and budget counters in `.copilot-goals/goals.sqlite` so automation does not need to parse prose.
- Ask at most one batched clarification when the objective is genuinely ambiguous.
- Prefer local search, file reads, tests, and tool calls over asking the user for information Copilot can discover.
- Use lightweight or auto-selected models for status and routine continuation, reserving stronger models for hard planning or debugging.
- Keep the prompt file and skill concise so they add behavior without bloating every request.

For legacy premium-request plans, GitHub's docs say each user prompt in Copilot Chat or Copilot CLI can count as a premium request, multiplied by the model rate, while autonomous tool calls in agentic workflows do not count as additional premium requests. The goal workflow leans into that: one strong initial instruction, then autonomous execution with local state.

## Files

- `.github/prompts/goal.prompt.md` is the slash-command entrypoint for VS Code.
- `skills/goal/SKILL.md` is the reusable Copilot agent skill.
- `skills/goal/scripts/goal.sh` creates and updates the markdown state file and SQLite `thread_goals` ledger.
- `docs/codex-goal-model.md` records the local Codex goal model that this repo emulates.
- `docs/copilot-research.md` records the Copilot docs and billing assumptions behind the design.
- `examples/current-goal.md` shows the state file format.

## Security

Read any skill before installing it. The included helper script only creates or updates files under `.copilot-goals/`, but you should still inspect it before allowing Copilot to run shell commands automatically. GitHub's skill docs explicitly warn against pre-approving shell tools for untrusted skills.

## Sources

- VS Code prompt files as slash commands: https://code.visualstudio.com/docs/copilot/customization/prompt-files
- GitHub Copilot response customization: https://docs.github.com/en/copilot/concepts/prompting/response-customization
- GitHub Copilot agent skills: https://docs.github.com/en/copilot/how-tos/copilot-on-github/customize-copilot/customize-cloud-agent/add-skills
- Copilot custom-instructions support matrix: https://docs.github.com/en/copilot/reference/custom-instructions-support
- Usage-based billing for individuals: https://docs.github.com/en/copilot/concepts/billing/usage-based-billing-for-individuals
- Models and pricing for GitHub Copilot: https://docs.github.com/en/copilot/reference/copilot-billing/models-and-pricing
- Legacy premium requests: https://docs.github.com/en/copilot/reference/copilot-billing/request-based-billing-legacy/copilot-requests

## License

MIT
