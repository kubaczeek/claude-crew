#!/usr/bin/env bash
# Red check: do the new or changed tests fail without the change? In a throwaway worktree at HEAD it runs the test
# command twice: as is, which must pass (a green baseline), then with only the new test files copied in, which must
# fail. The working tree and index are never touched.
# Usage: red.sh <test command...>   (one plain command: no &&, pipes or VAR=x prefixes)
# Exit 0 = red confirmed, 1 = tests pass without the change, 2 = no new tests,
#      3 = cannot judge (no HEAD, baseline already failing, command not found).
# Limits: a red caused by a missing new helper or fixture still counts; the reviewer judges the reason from the
# builder's Red notes. Only the top-level node_modules is linked.
set -uo pipefail
[[ $# -gt 0 ]] || { echo "usage: red.sh <test command...>" >&2; exit 3; }
cd "$(git rev-parse --show-toplevel)" || exit 3
TEST_RE='(^|/)(tests?|__tests__|spec)/|\.(test|spec)\.[cm]?[jt]sx?$|(^|/)(test_[^/]*|tests)\.py$|_(test|spec)\.(go|py|rb)$|Tests?\.(java|kt|php|cs)$'

tests=(); other=()
while IFS= read -r -d '' f; do
  [[ "$f" == .crew/* || ! -f "$f" ]] && continue
  if grep -Eq "$TEST_RE" <<<"$f"; then tests+=("$f"); else other+=("$f"); fi
done < <(git diff --name-only -z --diff-filter=d HEAD 2>/dev/null; git ls-files -o --exclude-standard -z)
(( ${#tests[@]} )) || { echo "red: no new or changed test files. Write the failing test first." >&2; exit 2; }

tmp=$(mktemp -d) || exit 3
trap 'git worktree remove --force "$tmp" >/dev/null 2>&1; rm -rf "$tmp"' EXIT
git worktree add -q --detach "$tmp" HEAD 2>/dev/null || { echo "red: cannot check out HEAD (no commits yet?)" >&2; exit 3; }
[[ -d node_modules ]] && ln -s "$PWD/node_modules" "$tmp/node_modules"

out=$(cd "$tmp" && "$@" 2>&1); status=$?
if (( status != 0 )); then
  tail -n 15 <<<"$out"
  echo "red: cannot judge. \`$*\` already fails on HEAD (exit $status), so a failure would prove nothing." >&2; exit 3
fi

for f in "${tests[@]}"; do mkdir -p "$tmp/$(dirname -- "$f")"; cp -- "$f" "$tmp/$f"; done
echo "red: running \`$*\` on HEAD plus ${#tests[@]} new test file(s): ${tests[*]}"
(( ${#other[@]} )) && echo "red: not copied (the change itself): ${other[*]}"
out=$(cd "$tmp" && "$@" 2>&1); status=$?
tail -n 15 <<<"$out"
case $status in
  0)       echo "red: FAIL. The tests pass without the change, so they do not prove it." >&2; exit 1 ;;
  126|127) echo "red: cannot judge. The command did not run (exit $status)." >&2; exit 3 ;;
esac
echo "red: OK. The tests fail without the change (exit $status)."
