# Agent Guidance

This repository packages `/goal` behavior for GitHub Copilot.

- Keep installable files small and readable.
- Prefer portable shell over dependencies.
- Update `docs/copilot-research.md` when Copilot customization or billing assumptions change.
- Validate scripts with `bash -n` and a temporary repository before publishing.
- Do not add generated goal state files to commits.
