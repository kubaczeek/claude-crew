#!/usr/bin/env bash
# PreToolUse guard: a deterministic net for a well-meaning agent's mistakes. Not a sandbox: regexes are
# best effort, and the known gaps are listed as `gap` rows in tests/guard.test.sh.
# Reads the hook payload (JSON) on stdin. Exit 2 blocks the call; stderr is shown to the model.
set -euo pipefail
# Fail closed: without jq every rule below would silently turn off.
command -v jq >/dev/null || { echo "guard: jq is required" >&2; exit 2; }

payload=$(cat)
tool=$(jq -r '.tool_name // ""' <<<"$payload")
cmd=$(jq -r '.tool_input.command // ""' <<<"$payload")
file=$(jq -r '.tool_input.file_path // .tool_input.path // ""' <<<"$payload")

block() { echo "guard: $1" >&2; exit 2; }

# git, also as `git -C dir`, `/usr/bin/git` or `\git`, followed by a subcommand.
GIT='(^|[;&|[:space:]/\\])git([[:space:]]+-[Cc][[:space:]]+[^[:space:]]+)*[[:space:]]+'
Q="[\"']"

case "$tool" in
  Bash)
    grep -Eq "${GIT}(commit|push|reset[[:space:]]+--hard|clean[[:space:]]+-[a-z]*f)" <<<"$cmd" \
      && block "commits and history changes are the human's call (commit, push, reset --hard, clean -f)."
    grep -Eq '(^|[;&|[:space:]])rm[[:space:]]+-[a-zA-Z]*r[a-zA-Z]*f?[[:space:]]+(/|~|\$HOME|\.\.?)([[:space:]]|/?$)' <<<"$cmd" \
      && block "recursive delete of /, ~ or the project root."
    # .env.example is fine; strip it first so it cannot shelter a real .env in the same command.
    grep -Eq "(^|[[:space:]/=<]|${Q})\.env(\.[A-Za-z0-9_-]+)?([[:space:];|&)]|${Q}|$)" <<<"${cmd//.env.example/}" \
      && block "secrets stay out of the transcript (.env)."
    grep -Eq '(^|[;&|[:space:]])(printenv|env)[[:space:]]*($|[;&|])' <<<"$cmd" \
      && block "dumping the environment leaks secrets."
    ;;
  Read|Edit|Write|MultiEdit|Grep)
    base=$(basename -- "$file")
    [[ "$base" =~ ^\.env(\..+)?$ && "$base" != ".env.example" ]] && block "secrets stay out of the transcript ($base)."
    [[ "$base" =~ \.(pem|key)$ || "$base" =~ ^id_(rsa|ed25519|ecdsa)$ ]] && block "private keys are off limits ($base)."
    ;;
esac
exit 0
