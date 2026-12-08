# Cap slug length at 60 characters

> Card: `.crew/cap-slug-length.md`. The single source of truth between agents. Each agent appends only its own section.

## Goal
Long blog titles give short, readable URLs: `slugify` returns at most 60 characters, made of whole words, with no trailing dash.

## Acceptance
Lengths are of the resulting slug. "Word" means a run of `[a-z0-9]` between dashes. AC1-AC3 cover titles whose first word is at most 60 characters; AC5 covers longer first words, the only case where a word is cut.

- [ ] AC1: A slug over 60 characters is cut to the longest run of leading whole words that fits: `slugify('word '.repeat(20))` is 12 `word`s joined by dashes (59 characters).
- [ ] AC2: A slug of exactly 60 characters is unchanged: `slugify('a'.repeat(58) + ' b')` equals `'a'.repeat(58) + '-b'`.
- [ ] AC3: Cuts at the boundary keep whole words and leave no trailing dash:
  - `slugify('a'.repeat(60) + ' bbb')` equals `'a'.repeat(60)` (word ends exactly at 60, must be kept)
  - `slugify('a'.repeat(59) + ' bb')` equals `'a'.repeat(59)` (character 60 is the dash)
  - `slugify('aaa ' + 'b'.repeat(57))` equals `'aaa'` (61 characters, one over)
- [ ] AC4: The two existing tests in `demo/slug.test.js` are unmodified and `npm test` exits 0.
- [ ] AC5: A first word longer than 60 characters is cut at 60, and any words after it are dropped:
  - `slugify('a'.repeat(80))` equals `'a'.repeat(60)`
  - `slugify('a'.repeat(61) + ' bbb')` equals `'a'.repeat(60)` (one over, followed by more words)
  - `slugify('a'.repeat(80) + ' bbb ccc')` equals `'a'.repeat(60)`

## Open questions
1. **Resolved by the user: (a), see AC5.** What should happen when the first word alone is longer than 60 characters (e.g. `'a'.repeat(80)`)? The two rules conflict: "at most 60" needs a cut, "never cut a word" forbids it.
   - (a) Cut that word at 60: the URL stays short. Recommended.
   - (b) Keep the word whole: the slug exceeds 60.

## Out of scope
- Transliteration (Polish letters), slug uniqueness after truncation, redirects for already published URLs.
- A configurable limit or a new dependency.
- `examples/`, `.claude/`, `tests/`.

## Plan  _(planner)_
- `demo/slug.js`: after the existing normalisation and trim, shorten only if the slug is over 60 characters, cutting at the last dash at or before index 60, or at 60 if there is no such dash (AC5). Cut after normalising, because the raw title's length differs from the slug's.
- `demo/slug.test.js`: add tests for AC1-AC3 and AC5.
- Risks:
  - Off by one: slicing to 60 and then dropping the last partial word also drops a word that ends exactly at 60. Covered by AC3, first case.
  - No dash in the first 61 characters: `lastIndexOf` returns -1 and `slice(0, -1)` silently drops one character. Handle explicitly by cutting at 60. Covered by AC5.
- Complexity: low

## Build  _(builder, one entry per round)_

### Round 1
- `demo/slug.js`: after normalising, if the slug is over 60 characters, cut at `lastIndexOf('-', 60)`, or at 60 when there is no dash (AC5). Limit is a `MAX_LENGTH` constant.
- `demo/slug.test.js`: added 4 tests covering AC1, AC2, AC3 (3 cases), AC5 (3 cases). The two existing tests are unmodified (AC4).
- Ran `npm test`: all 6 node tests pass, and `tests/run.sh` passes (the pipeline reached the node tests). No lint or typecheck is configured.
- Skipped nothing; no deviations from the plan.

## Review  _(reviewer, one entry per round)_

### Round 1: APPROVE
No findings.

- AC1, AC2, AC3, AC5: hold by reading `demo/slug.js:9-13`; every example in the card has an exact assertion in `demo/slug.test.js:13-31`. The AC1, AC3 and AC5 tests fail without the change; AC2 passes either way and guards the boundary.
- AC4: the existing tests are unmodified in the diff. `npm test` was not run here (read-only); left to the verifier.
- Scope: only the two planned files changed.

## Verify  _(verifier)_

Gates: `npm test` exits 0 (`tests/run.sh` plus `node --test demo/*.test.js`: 6 tests, 6 pass, 0 fail). No lint or typecheck is configured.

| AC | Result | Evidence |
|----|--------|----------|
| AC1 | PASS | test "cuts a long slug to whole words" passes; asserts 12 `word`s joined by dashes |
| AC2 | PASS | test "keeps a slug of exactly 60 characters" passes |
| AC3 | PASS | test "boundary cuts keep whole words and leave no trailing dash" passes (all 3 exact assertions) |
| AC4 | PASS | `git diff demo/slug.test.js` shows no removed lines (additions only); `npm test` exit 0 |
| AC5 | PASS | test "cuts a first word longer than 60 and drops the rest" passes (all 3 exact assertions) |

Verdict: SHIP
