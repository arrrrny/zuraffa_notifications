#!/usr/bin/env bash
# local_ci.sh — this repo's CI gate adapter. The engine is zuraffa_ci; the
# activation contract is zci_engine.sh (ZURAFFA_CI_VERSION pin, ^1.5.7 here),
# then every argument and the exit code are handed to it (0 pass, 1 failed,
# 2 config, 3 inconclusive, 4 hung).
#
# The engine reads `.github/workflows/*` at run time and executes that
# workflow's jobs and steps in order, so it cannot drift from CI — it is not a
# second copy of the gate. Edit the workflow and the local run changes with it.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PATH="${PUB_CACHE:-$HOME/.pub-cache}/bin:$PATH"
export PATH
: "${ZURAFFA_CI_VERSION:=^1.5.7}"
export ZURAFFA_CI_VERSION

. "$ROOT_DIR/scripts/zci_engine.sh"
zci_engine_guard || exit 2
cd "$ROOT_DIR"
exec dart pub global run zuraffa_ci:local_ci --repo "$ROOT_DIR" "$@"
