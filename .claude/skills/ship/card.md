# <Task title>

> Card: `.crew/<slug>.md`. The single source of truth between agents. Each agent appends only its own section.

## Goal
One or two sentences: the user-visible outcome and why it matters.

## Acceptance
- [ ] AC1: observable behaviour, checkable by a test or a command
- [ ] AC2: ...

## Out of scope
- What we deliberately do not touch.

## Plan  _(planner)_
- Test command: `npm test` (the project's own; it must exit non-zero when a test fails)
- Tests first, one or more per AC:

| AC | Test (file › name) | Fails today because |
|----|--------------------|---------------------|
| AC1 | `src/cart.test.ts › applies the discount` | discount is ignored |

- Files to change and why (with paths).
- Risks and how the builder should test them.
- Complexity: low | medium | high

## Build  _(builder, one entry per round)_
### Round 1
- **Red:** tests written first; `command` → the failing lines, and why each fails for the right reason
- **Green:** `path` (what, why); `command` → passing lines
- **Refactor:** what was tidied with tests green, or "none"
- Notes for the reviewer: decisions, trade-offs, anything skipped and why.

## Red check  _(orchestrator, `red.sh`, one entry per round)_
### Round 1
`red.sh <command>`: OK | FAIL | NO TESTS | CANNOT JUDGE, with the lines that show it.

## Review  _(reviewer, one entry per round)_
### Round 1: APPROVE | CHANGES
- [blocker|major|minor] `path:line`: problem → concrete fix

## Verify  _(verifier)_
| AC | Result | Evidence |
|----|--------|----------|
| AC1 | PASS / FAIL | test that covers it + command + relevant output |

**Verdict:** SHIP | NO-SHIP
