#!/usr/bin/env bash
# All checks: hook tables, the red check and the frontmatter lint. `bash tests/run.sh`
set -uo pipefail
cd "$(dirname "$0")/.."
status=0
bash tests/guard.test.sh || status=1
bash tests/scope.test.sh || status=1
bash tests/red.test.sh || status=1
node tests/lint-config.mjs || status=1
exit $status
