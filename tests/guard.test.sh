#!/usr/bin/env bash
# Table test for the guard hook: `bash tests/guard.test.sh`. No dependencies beyond bash and jq.
# Verdicts: block, allow, and gap = a known limit of a regex guard, kept as executable documentation
# (it must still pass through; when someone closes it, the test says so).
set -uo pipefail
cd "$(dirname "$0")/.."
pass=0; fail=0; gaps=0

check() { # verdict tool json-input description
  local out code got=allow
  out=$(jq -nc --arg t "$2" --argjson i "$3" '{tool_name:$t, tool_input:$i}' | .claude/hooks/guard.sh 2>&1); code=$?
  [[ $code -eq 2 ]] && got=block
  if [[ $1 == gap ]]; then
    if [[ $got == allow ]]; then gaps=$((gaps+1)); else fail=$((fail+1)); echo "GAP CLOSED: $4 (turn this row into block)"; fi
  elif [[ $got == "$1" ]]; then pass=$((pass+1))
  else fail=$((fail+1)); echo "FAIL ($got, want $1): $4 ${out}"; fi
}

check block Bash '{"command":"git push origin main"}'              "push"
check block Bash '{"command":"npm test && git push"}'              "push after &&"
check block Bash '{"command":"git -C ../other push"}'              "push with -C"
check block Bash '{"command":"/usr/bin/git push"}'                 "absolute git path"
check block Bash '{"command":"git commit -am wip"}'                "commit is the human call"
check block Bash '{"command":"git reset --hard HEAD~1"}'           "reset --hard"
check block Bash '{"command":"git clean -fdx"}'                    "clean -f"
check block Bash '{"command":"rm -rf /"}'                          "rm -rf /"
check block Bash '{"command":"rm -rf ~"}'                          "rm -rf ~"
check block Bash '{"command":"rm -rf ."}'                          "rm -rf ."
check block Bash '{"command":"cat .env"}'                          "cat .env"
check block Bash '{"command":"source .env.local && npm start"}'    "source .env.local"
check block Bash '{"command":"cp .env.example .env && cat .env"}'  ".env sheltered by .env.example"
check block Bash '{"command":"wc -l <.env"}'                       "redirect from .env"
check block Bash '{"command":"printenv"}'                          "printenv"
check block Read '{"file_path":"/repo/.env.production"}'           "read .env.production"
check block Edit '{"file_path":"/repo/certs/server.key"}'          "edit private key"
check block Read '{"file_path":"/home/u/.ssh/id_ed25519"}'         "read ssh key"

check allow Bash '{"command":"git status && git diff"}'            "read-only git"
check allow Bash '{"command":"git log --grep=push"}'               "push as a search term"
check allow Bash '{"command":"rm -rf dist node_modules/.cache"}'   "rm -rf build output"
check allow Bash '{"command":"cp .env.example .env.example.bak"}'  ".env.example"
check allow Bash '{"command":"echo $NODE_ENV && pnpm test"}'       "env var, not env dump"
check allow Read '{"file_path":"/repo/.env.example"}'              "read .env.example"
check allow Read '{"file_path":"/repo/src/environment.ts"}'        "file with env in name"
check allow Write '{"file_path":"/repo/src/keys.ts"}'              "keys.ts is code"

check gap Bash '{"command":"g=git; $g push"}'                      "command assembled in a variable"
check gap Bash '{"command":"rm -r -f /"}'                          "rm flags split apart"
check gap Bash '{"command":"git show HEAD:.env"}'                  "committed .env through git show"
check gap Bash '{"command":"git --no-pager push"}'                "global git option before the subcommand"

echo "guard: $pass passed, $fail failed, $gaps known gaps"
[[ $fail -eq 0 ]]
