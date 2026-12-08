#!/usr/bin/env bash

itot_require_commands() {
    local missing=()
    local command_name
    for command_name in "$@"; do
        if ! command -v "$command_name" >/dev/null 2>&1; then
            missing+=("$command_name")
        fi
    done
    if ((${#missing[@]})); then
        printf 'ERROR: required command(s) not found: %s\n' "${missing[*]}" >&2
        return 2
    fi
    if ((BASH_VERSINFO[0] < 4)); then
        printf 'ERROR: Bash 4 or later is required (found %s).\n' "$BASH_VERSION" >&2
        return 2
    fi
}
