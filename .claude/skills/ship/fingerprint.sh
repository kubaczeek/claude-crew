#!/usr/bin/env bash
# Hash of the working tree's changes (tracked diff + untracked files), ignoring task cards in .crew/.
# /ship runs it before and after the verifier: a different hash means the verifier changed code.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
{
  git diff HEAD -- . ':(exclude).crew'
  # NUL-separated names, read as data: a filename can never become a command.
  git ls-files --others --exclude-standard -z -- . ':(exclude).crew' |
    while IFS= read -r -d '' f; do printf '%s\0' "$f"; cat -- "$f"; done
} | git hash-object --stdin
