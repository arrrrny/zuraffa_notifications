#!/usr/bin/env bash
# Thin adapter over the shared mutation gate (`zuraffa_mutation_gate`).
#
# The model (scope parsing, sharding, report grading) lives in the published
# package; this script is this repository's configuration: one scope file,
# one output directory.
#
# Usage:
#   scripts/mutation_gate.sh                 # sweep + grade the whole scope
#   scripts/mutation_gate.sh --shard 1/4     # sweep + grade one shard
#   scripts/mutation_gate.sh --report-only   # grade the existing report
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/.." && pwd)"
cd "$REPO_ROOT"

OUT="mutation-out"

case "${1:-}" in
  '')
    exec dart run zuraffa_mutation_gate:zmutation_gate \
      --config mutation-scope.xml --out "$OUT"
    ;;
  --shard)
    [ $# -eq 2 ] || { echo 'mutation_gate: --shard needs <i>/<n>' >&2; exit 2; }
    shard="$2"
    exec dart run zuraffa_mutation_gate:zmutation_gate \
      --config mutation-scope.xml --shard "$shard" \
      --out "$OUT/shard-${shard//\//-}"
    ;;
  --report-only)
    exec dart run zuraffa_mutation_gate:zmutation_gate \
      --config mutation-scope.xml \
      --report "$OUT/mutation-test.xunit.xml" \
      --require-cover --allow-zero-mutants
    ;;
  *)
    echo "mutation_gate: unknown argument: $1" >&2
    exit 2
    ;;
esac
