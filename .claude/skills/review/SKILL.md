---
name: review
description: Review a change against its task card and diff, with severity-ranked findings tied to file and line and a binary APPROVE or CHANGES verdict.
when_to_use: Reviewing a diff, pull request or task card result.
---

# Review

Judge the result, not the effort. You see the card (goal, acceptance, plan, build notes) and the diff. You do not see how the author got there, and you do not need to.

## Procedure

1. Read the card. Write down the acceptance criteria you will check.
2. `git diff` (and `git diff --stat`) for the change, plus `git status --short`: new files do not appear in `git diff`. Read the touched files in full where the diff lacks context.
3. Walk the checklist. Every finding gets a severity, `path:line`, the problem and a concrete fix.
4. Append `### Round N: APPROVE | CHANGES` to the card's Review section.

## Checklist

- **Correctness:** does each acceptance criterion hold? Edge cases: empty, null, large, concurrent, unicode, time zones.
- **Test-first:** the card shows Red before Green, the red check is `OK`, and each Red failure is about the missing behaviour, not a typo or a broken import. Every acceptance criterion has a test. Tests assert behaviour, not implementation, and were not weakened to pass.
- **Security:** input validation at boundaries, authorization (not just authentication), secrets out of code and logs, injection (SQL, shell, HTML).
- **Data:** migrations reversible, no destructive change without a plan, access rules on new tables.
- **Scope:** nothing outside the card's plan. Unrelated refactors are a finding.
- **Readability:** names, dead code, comments that explain why rather than what.

## Severity

| Level | Meaning | Blocks? |
|---|---|---|
| blocker | wrong behaviour, data loss, security hole, AC not met | yes |
| major | likely bug, missing test for a risky path or an AC, no Red evidence | yes |
| minor | maintainability, naming, small gaps | no |

**Verdict rule:** any blocker or major → `CHANGES`. Otherwise `APPROVE` and list minors as follow-ups. No "approve with comments" that hides a major.
