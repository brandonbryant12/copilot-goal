# Copilot Research Notes

Date checked: 2026-06-01

These notes explain why `copilot-goal` is packaged as a prompt file plus an agent skill.

## Customization Surfaces

### Prompt files

VS Code documents prompt files as slash commands. Workspace prompt files live in `.github/prompts`, use the `.prompt.md` extension, and can define a `name` field that is typed after `/` in chat. That makes `.github/prompts/goal.prompt.md` the right lightweight entrypoint for `/goal`.

Source: https://code.visualstudio.com/docs/copilot/customization/prompt-files

### Repository custom instructions

GitHub Copilot supports repository-wide custom instructions in `.github/copilot-instructions.md`, path-specific instructions in `.github/instructions/**/*.instructions.md`, and agent instructions such as `AGENTS.md` in some environments. Custom instructions are best for always-on guidance, not task-specific goal state.

Source: https://docs.github.com/en/copilot/concepts/prompting/response-customization

### Agent skills

GitHub documents Copilot agent skills as directories containing `SKILL.md`, plus optional scripts and resources. Copilot decides when to use a skill from its description, injects `SKILL.md` into context, and can use referenced scripts. Project skills can live in `.github/skills`, `.claude/skills`, or `.agents/skills`; personal Copilot skills can live in `~/.copilot/skills`.

Source: https://docs.github.com/en/copilot/how-tos/copilot-on-github/customize-copilot/customize-cloud-agent/add-skills

### Support matrix

GitHub's custom-instructions support matrix differs by surface. VS Code Copilot Chat supports repository-wide instructions, path-specific instructions, and `AGENTS.md`; Copilot cloud agent supports those plus `CLAUDE.md` and `GEMINI.md`; support varies in other IDEs.

Source: https://docs.github.com/en/copilot/reference/custom-instructions-support

## Billing And Usage

### Usage-based billing

GitHub's individual-plan docs now describe usage in AI credits. Interactions consume input, output, and cached tokens. Cost depends on the model and token volume, then converts to AI credits at 1 AI credit = $0.01 USD. Code completions and next edit suggestions are not billed in AI credits for paid plans.

Sources:

- https://docs.github.com/en/copilot/concepts/billing/usage-based-billing-for-individuals
- https://docs.github.com/en/copilot/reference/copilot-billing/models-and-pricing

### Legacy premium requests

GitHub still documents legacy premium requests for Copilot Pro and Pro+ annual subscribers who remained on request-based billing after June 1, 2026. Under that model, prompts in Copilot Chat and Copilot CLI can consume premium requests, multiplied by model rate. For agentic features, GitHub says only user prompts count as premium requests; autonomous tool calls do not.

Source: https://docs.github.com/en/copilot/reference/copilot-billing/request-based-billing-legacy/copilot-requests

## Design Implications

`copilot-goal` follows these constraints:

1. Use a prompt file for the visible `/goal` command in VS Code.
2. Use a skill for reusable behavior and optional scripts.
3. Store durable human-readable state in `.copilot-goals/current.md` so Copilot can resume with compact context.
4. Store structured goal state in `.copilot-goals/goals.sqlite`, mirroring Codex's observed `thread_goals` table where possible.
5. Avoid always-on repository instructions, because goal tracking is task-specific and should not inflate every Copilot request.
6. Encourage one rich initial prompt, batched questions, and local tool use to reduce both AI-credit usage and legacy premium-request usage.
