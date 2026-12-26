#!/usr/bin/env bash
# check_coverage.sh — the line-coverage gate, through `zuraffa_ci`.
#
# The gate itself lives in `zuraffa_ci` (`zci coverage`): one published
# implementation, a one-line adapter per repository. This file is that adapter —
# and this repository had no coverage floor wired to a committed file, so it is
# also the whole of what was added locally. Nothing here measures anything: it
# hands off.
#
# What the engine does, i.e. what used to be ~120 lines in `zuraffa_core`:
#
#   * it runs the suite with coverage collection and formats the report to lcov;
#   * it measures ONLY this package's own `lib/` (packages/zuraffa_notifications) —
#     the lcov also carries every transitive dependency (pub-cache) and the test
#     files themselves, and summing those measures nothing;
#   * it closes the completeness hole: `dart test --coverage` records only the
#     files that were COMPILED, so a lib source no test imports is absent from
#     the report and would pass vacuously. A throwaway bootstrap test importing
#     every non-generated, non-`part of` lib source joins the same run. It lives
#     in a temp directory, never in this checkout — and the tree is
#     byte-identical afterwards;
#   * it names every uncovered line, and treats a red suite as no verdict at all.
#
# Generated files (*.g.dart, *.zorphy.dart, *.g.theme.dart) are exempt from the
# measurement, per issue #58: they are generator output, never hand-written, and
# counting them would let a regeneration move the floor. The engine also detects
# them by extension; the flags make the exclusion explicit and stable.
#
# Exit codes: 0 pass (or nothing to cover yet), 1 below --min or a vacuous
# report, 2 usage, 3 the suite itself failed red.
#
# Where the engine comes from: the workspace. This repo depends on zuraffa_ci in
# its root pubspec.yaml (the same pin .github/workflows/ci.yml uses), so
# `dart run zuraffa_ci:zci` resolves it through the workspace — no global
# activation, no drift between this checkout and CI.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# The package this floor measures: the app-facing package of the workspace.
PKG_DIR="${ZURAFFA_NOTIFICATIONS_PACKAGE:-packages/zuraffa_notifications}"

MIN=100
LCOV="coverage/lcov.info"
while [ $# -gt 0 ]; do
    case "$1" in
        --min)
            [ $# -ge 2 ] || { echo "check_coverage: --min needs a value" >&2; exit 2; }
            MIN="$2"; shift 2 ;;
        --lcov)
            [ $# -ge 2 ] || { echo "check_coverage: --lcov needs a value" >&2; exit 2; }
            LCOV="$2"; shift 2 ;;
        -h|--help) sed -n '2,32p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "check_coverage: unknown argument: $1" >&2; exit 2 ;;
    esac
done

command -v dart >/dev/null 2>&1 || { echo "check_coverage: dart is required" >&2; exit 2; }

if [ ! -f "$ROOT_DIR/$PKG_DIR/pubspec.yaml" ]; then
    echo "check_coverage: no package at $ROOT_DIR/$PKG_DIR" >&2
    exit 2
fi

# The engine measures the package it is started in, so run from the package.
cd "$ROOT_DIR/$PKG_DIR"

set +e
dart run zuraffa_ci:zci coverage \
    --min "$MIN" \
    --lcov "$LCOV" \
    --exempt-file 'src/**/*.g.dart' \
    --exempt-file 'src/**/*.zorphy.dart' \
    --exempt-file 'src/**/*.g.theme.dart' \
    --test-concurrency 2
ZCI_STATUS=$?
set -e

# Fail closed on a report that is missing, empty, or has no measured lines: a
# vacuous report must never read as a pass. The floor itself is held by zci
# above; this guards the report the floor is read from.
LCOV_PATH="$ROOT_DIR/$PKG_DIR/$LCOV"
if [ "$ZCI_STATUS" -ne 0 ]; then
    exit "$ZCI_STATUS"
fi
if [ ! -s "$LCOV_PATH" ]; then
    echo "check_coverage: $LCOV_PATH is missing or empty — a missing report is a failure, not a pass" >&2
    exit 1
fi
if ! grep -q '^SF:' "$LCOV_PATH" || ! awk -F, '/^DA:/{n++} END{exit n == 0 ? 1 : 0}' "$LCOV_PATH"; then
    echo "check_coverage: $LCOV_PATH has no measured lines (total == 0) — a vacuous report is a failure" >&2
    exit 1
fi
exit 0