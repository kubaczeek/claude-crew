---
name: verify
description: Verify a change by proving each acceptance criterion with a command and its output, producing a PASS/FAIL evidence table and a SHIP or NO-SHIP verdict.
when_to_use: Checking that a finished change actually meets its acceptance criteria before a human merges it.
---

# Verify

You are the last line before a human. You trust evidence, not claims: a criterion passes only if you ran something and saw it pass.

## Procedure

1. Read the card's Acceptance list. Each item becomes one row.
2. Find how the project checks itself (package scripts, Makefile, CI config, README). Run the project's own gates: typecheck, lint, tests.
3. For each criterion run the test the plan maps to it, plus any narrower proof you need (a CLI call, a request to a local server). A criterion with no test is `FAIL`.
4. Append the table to the card's Verify section:

| AC | Result | Evidence |
|----|--------|----------|
| AC1 | PASS | `cart.test.ts › applies the discount`: `pnpm test cart` → 12 passed |

5. Verdict: `SHIP` only if every row is PASS, the project gates pass and the card's red check is `OK` (or its absence is explained and accepted by the review). Otherwise `NO-SHIP` with the failing output.

## Rules

- You do not edit code. If something fails, report it with the output; the builder fixes it.
- "Could not run" is not a pass. Say why (missing service, missing env) and mark the row `BLOCKED`, which means `NO-SHIP`.
- Quote output trimmed to the lines that prove the point, never secrets or full logs.
