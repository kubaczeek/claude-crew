#!/usr/bin/env bash
# Table test for the per-agent scope hook: `bash tests/scope.test.sh`.
set -uo pipefail
cd "$(dirname "$0")/.."
export CLAUDE_PROJECT_DIR=/repo
pass=0; fail=0

check() { # verdict mode tool json-input description
  local out code got=allow
  out=$(jq -nc --arg t "$3" --argjson i "$4" '{tool_name:$t, tool_input:$i}' | .claude/hooks/scope.sh "$2" 2>&1); code=$?
  [[ $code -eq 2 ]] && got=block
  if [[ $got == "$1" ]]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL ($got, want $1): $5 ${out}"; fi
}

check allow card Write '{"file_path":"/repo/.crew/add-slugify.md"}'      "card in .crew"
check allow card Edit  '{"file_path":".crew/add-slugify.md"}'            "relative card path"
check allow card Write '{"file_path":"/repo/./.crew/a.md"}'              "dot segment"
check block card Write '{"file_path":"/repo/src/index.js"}'              "source file"
check block card Write '{"file_path":"/repo/.crew/../src/index.js"}'     "traversal out of .crew"
check block card Write '{"file_path":"/repo/.crew/notes.txt"}'           "non-markdown in .crew"
check block card Edit  '{"file_path":"/elsewhere/.crew/x.md"}'           ".crew of another project"
check allow card Read  '{"file_path":"/repo/src/index.js"}'              "reads are not scoped"

check allow readonly Bash '{"command":"git diff --stat"}'                "git diff"
check allow readonly Bash '{"command":"git status --short"}'             "git status (new files)"
check allow readonly Bash '{"command":"git log --oneline -5"}'           "git log"
check allow readonly Bash '{"command":"git show HEAD:src/a.js"}'         "git show"
check block readonly Bash '{"command":"git checkout -- src"}'            "checkout discards work"
check block readonly Bash '{"command":"git diff > /tmp/x"}'              "redirect"
check block readonly Bash '{"command":"git diff --output=/tmp/x"}'       "git writes a file itself"
check block readonly Bash '{"command":"git status && rm -rf src"}'       "chaining"
check block readonly Bash '{"command":"git status\nrm -rf src"}'         "second line"
check block readonly Bash '{"command":"git log $(rm -rf src)"}'          "substitution"
check block readonly Bash '{"command":"npm test"}'                       "not git"

echo "scope: $pass passed, $fail failed"
[[ $fail -eq 0 ]]
