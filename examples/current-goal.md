# Copilot Goal

Thread ID: example-thread
Goal ID: 20260601T120000Z-example-payment-adapter
Created: 2026-06-01T12:00:00Z
Updated: 2026-06-01T12:05:00Z
State: active
Token Budget: unbounded

## Objective

Replace the legacy payment adapter with the v2 client and verify checkout still works.

## Completion Criteria

- [ ] The checkout flow uses the v2 payment client.
- [ ] Existing checkout tests pass or the validation gap is documented.
- [ ] The final response lists files changed and verification evidence.

## Assumptions

- The repository already contains a v2 payment client or documented API.

## Budget Policy

- Use local search to find payment code before asking the user.
- Batch any external API or credential questions.
- Keep this file compact so future continuation prompts are cheap.
- Use the SQLite ledger for structured status, token budget, token usage, and elapsed time.

## Plan

- [x] Find checkout and payment adapter code.
- [ ] Replace legacy adapter calls with the v2 client.
- [ ] Run checkout tests.
- [ ] Summarize result and mark complete.

## Evidence

- 2026-06-01T12:02:00Z: Found legacy adapter in `src/payments/legacy-adapter.ts`.

## Blockers

- None.

## Notes

- Continue from the replacement step.
