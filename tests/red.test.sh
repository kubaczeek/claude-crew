#!/usr/bin/env bash
# red.sh against throwaway git repos: a tiny Node project whose add() is wrong on HEAD.
set -uo pipefail
RED="$(cd "$(dirname "$0")/.." && pwd)/.claude/skills/ship/red.sh"
# Hermetic: ignore the machine's git config and set an identity, so it behaves the same on a CI runner.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid
pass=0; fail=0; dirs=()
trap 'rm -rf "${dirs[@]}"' EXIT
check() { [[ $2 == "$3" ]] && pass=$((pass+1)) || { fail=$((fail+1)); echo "FAIL ($2, want $3): $1"; }; }

fresh() { # new repo with a buggy add() and one passing test committed
  d=$(mktemp -d); dirs+=("$d"); cd "$d" || exit 1
  git init -q
  printf 'export const add = (a, b) => a - b\n' > math.js
  printf "import test from 'node:test'\nimport assert from 'node:assert'\nimport { add } from './math.js'\ntest('zero', () => assert.equal(add(0, 0), 0))\n" > math.test.js
  printf '{"type":"module"}\n' > package.json
  git add -A && git commit -qm init
}
newtest() { printf "test('adds', () => assert.equal(add(2, 3), 5))\n" >> "${1:-math.test.js}"; }
fix() { printf 'export const add = (a, b) => a + b\n' > math.js; }
run() { bash "$RED" "${@:-node --test}" >/dev/null 2>&1; echo $?; }
fp() { { git diff HEAD; git status --porcelain; } | git hash-object --stdin; }

fresh; newtest; fix; before=$(fp)
check "a test that fails on HEAD is red"                 "$(run node --test)" 0
check "the working tree is untouched"                    "$(fp)" "$before"
check "the throwaway worktree is removed"                "$(git worktree list | wc -l | tr -d ' ')" 1

fresh; fix; printf "test('still zero', () => assert.equal(add(0, 0), 0))\n" >> math.test.js
check "a test that passes on HEAD proves nothing"        "$(run node --test)" 1

fresh; fix
check "code without a test is refused"                   "$(run node --test)" 2

fresh; fix; cp math.test.js "new case.test.js"; git checkout -q math.test.js; newtest "new case.test.js"
check "an untracked test with a space in its name"       "$(run node --test)" 0

fresh; fix; mkdir -p src/deep; cp math.test.js src/deep/more.test.js; sed -i.bak 's#./math.js#../../math.js#' src/deep/more.test.js; rm src/deep/more.test.js.bak; newtest src/deep/more.test.js
check "a new test in a nested directory"                 "$(run node --test)" 0

fresh; fix; mkdir .crew; printf 'card\n' > .crew/notes.test.js
check ".crew/ is never treated as tests"                 "$(run node --test)" 2

fresh; newtest; fix
check "a test command that does not exist"               "$(run no-such-runner --test)" 3

fresh; printf "test('broken', () => assert.equal(1, 2))\n" >> math.test.js; git commit -qam broken; newtest; fix
check "a suite already red on HEAD cannot judge"         "$(run node --test)" 3

d=$(mktemp -d); dirs+=("$d"); cd "$d" && git init -q && printf "x\n" > a.test.js
check "a repo with no commits cannot judge"              "$(run node --test)" 3

echo "red: $pass passed, $fail failed"
[[ $fail -eq 0 ]]
