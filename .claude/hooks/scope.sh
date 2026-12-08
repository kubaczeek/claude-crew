#!/usr/bin/env bash
# Per-agent scope, wired from agent frontmatter: `scope.sh card` (writes only to .crew/*.md) or
# `scope.sh readonly` (Bash limited to one read-only git command). Exit 2 blocks; stderr goes to the agent.
set -euo pipefail
command -v jq >/dev/null || { echo "scope: jq is required" >&2; exit 2; }

mode=${1:?usage: scope.sh card|readonly}
payload=$(cat)
tool=$(jq -r '.tool_name // ""' <<<"$payload")
cmd=$(jq -r '.tool_input.command // ""' <<<"$payload")
file=$(jq -r '.tool_input.file_path // ""' <<<"$payload")
root=${CLAUDE_PROJECT_DIR:-$PWD}

block() { echo "scope($mode): $1" >&2; exit 2; }

case "$mode:$tool" in
  card:Write|card:Edit|card:MultiEdit)
    [[ "$file" != /* ]] && file="$root/$file"
    file=${file//\/.\//\/}
    [[ "$file" == *..* ]] && block "no path traversal"
    case "$file" in "$root"/.crew/*.md) ;; *) block "writes only to task cards in .crew/*.md" ;; esac
    ;;
  readonly:Bash)
    [[ "$cmd" == *$'\n'* ]] && block "one line only"
    grep -Eq '[;&|<>`$]' <<<"$cmd" && block "one plain command, no chaining, pipes, redirects or substitution"
    grep -Eq -- '--(output|ext-diff|no-index)' <<<"$cmd" && block "no --output, --ext-diff or --no-index"
    grep -Eq '^git (diff|log|show|status|blame|ls-files)( |$)' <<<"$cmd" || block "read-only git only (diff, log, show, status, blame, ls-files)"
    ;;
esac
exit 0
