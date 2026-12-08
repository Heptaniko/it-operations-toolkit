#!/usr/bin/env bash
set -u

SCRIPT_DIRECTORY="$(cd "$(dirname "${BASH_SOURCE[0]}")/../linux" && pwd)"
. "$SCRIPT_DIRECTORY/common.sh"

output="$(itot_require_commands __itot_command_that_must_not_exist__ 2>&1)" && {
    echo "Missing dependencies were accepted." >&2
    exit 1
}
[[ "$output" == *"required command(s) not found"* ]] || {
    echo "Missing dependency error message was not actionable." >&2
    exit 1
}
echo "Linux dependency checks: OK"
