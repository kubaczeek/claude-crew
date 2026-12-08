## Turn 1: /ship

I've stopped after planning because your two rules conflict in one case, and I need your decision before the build. No code has changed.

**What should happen when a title's first word alone is longer than 60 characters?** Either the word gets cut or the slug goes over 60.

- **(a) Cut that word at 60 (recommended).** The URL always stays within the limit. This should be rare in real titles.
- **(b) Keep the word whole.** No word is ever cut, but that slug can be any length.

For all other titles, a slug over 60 characters keeps as many whole leading words as fit. A slug of exactly 60 stays as it is.

Reply "a" or "b" and I'll continue with build, review and verify. The plan is in `.crew/cap-slug-length.md`.

## Turn 2: the user answers "a" (resumed session)

**Verdict: SHIP.** Slugs are now capped at 60 characters, end on a whole word and never end with a dash. If the first word alone is over 60, it's cut at 60 as you chose. Review approved it in the first round, and nothing is committed.

The full record is in `.crew/cap-slug-length.md`.

| AC | Criterion | Result | Evidence |
|----|-----------|--------|----------|
| AC1 | Slug over 60 is cut to the whole words that fit | PASS | New test passes |
| AC2 | Slug of exactly 60 is unchanged | PASS | New test passes |
| AC3 | Cuts near the limit keep whole words, with no trailing dash | PASS | New test passes (3 cases) |
| AC4 | Existing tests are unmodified and `npm test` exits 0 | PASS | Diff only adds tests; 6 of 6 pass |
| AC5 | First word over 60 is cut at 60, and the rest is dropped | PASS | New test passes (3 cases) |

`git diff --stat`
```
 demo/slug.js      |  9 ++++++++-
 demo/slug.test.js | 20 ++++++++++++++++++++
 2 files changed, 28 insertions(+), 1 deletion(-)
```

`git status --short`
```
 M demo/slug.js
 M demo/slug.test.js
?? .crew/
```

**Checks that couldn't run as planned**
- **Fingerprint:** `fingerprint.sh` needed approval, so I compared `git diff` and `git status` before and after verification instead. Both were identical, so the verifier didn't change the code.
- **Independent probe:** the verifier's own test script also needed approval, so the evidence is the project's test suite.

**Out of scope**
- **Duplicate slugs:** two long titles that start with the same words can now get the same URL.
- **Existing posts:** if URLs are generated from titles on the fly, published posts with long titles will change address, and there are no redirects.
- **Polish letters:** they still turn into dashes, as before.
