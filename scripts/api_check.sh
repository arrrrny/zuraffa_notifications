#!/usr/bin/env bash
# api_check.sh — the api golden gate, with a budget that fits a real analysis
# run and progress so a hang is distinguishable from slow analysis (issue #51).
#
# Why: `dart run api_summary --check` analyzes the package, and on a loaded host
# it outlived a 240s step cap and was killed (exit 124) — a verdict about the
# clock, not about the golden. api_summary (an external package) exposes no
# timeout and no progress, so this wrapper owns both: every member check gets a
# budget that cannot be set below 600 seconds, and a heartbeat line is printed
# while it runs.
#
# Usage:
#   scripts/api_check.sh                          # every member with an api.txt
#   scripts/api_check.sh packages/foo             # one member
#   API_CHECK_TIMEOUT=900 scripts/api_check.sh    # a larger budget (never < 600)
#
# Env:
#   API_CHECK_TIMEOUT    per-member budget in seconds (default 600, minimum 600)
#   API_CHECK_HEARTBEAT  seconds between progress lines (default 30)
#
# Exit status: 0 when every checked member matches its golden; the first
# member's failing exit code otherwise (124 on a timeout), 2 on usage errors.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
cd "$ROOT"

MIN_BUDGET=600 # issue #51: 240s killed a single-package check mid-analysis
BUDGET="${API_CHECK_TIMEOUT:-$MIN_BUDGET}"
HEARTBEAT="${API_CHECK_HEARTBEAT:-30}"

if ! [[ "$BUDGET" =~ ^[0-9]+$ ]] || (( 10#$BUDGET < MIN_BUDGET )); then
  echo "api_check: refusing a budget below ${MIN_BUDGET}s (got '${BUDGET}') — issue #51: a 240s cap killed the check; use API_CHECK_TIMEOUT=${MIN_BUDGET} or more" >&2
  exit 2
fi
BUDGET=$((10#$BUDGET))
if ! [[ "$HEARTBEAT" =~ ^[0-9]+$ ]] || (( HEARTBEAT < 1 )); then
  echo "api_check: API_CHECK_HEARTBEAT must be a positive integer (got '${HEARTBEAT}')" >&2
  exit 2
fi

members=()
if (( $# > 0 )); then
  for member in "$@"; do
    member="${member%/}"
    if [ ! -f "$member/api.txt" ]; then
      echo "api_check: $member carries no api.txt golden" >&2
      exit 2
    fi
    members+=("$member")
  done
else
  for member in packages/*/; do
    if [ -f "${member}api.txt" ]; then
      members+=("${member%/}")
    fi
  done
fi

if (( ${#members[@]} == 0 )); then
  echo "api_check: no member commits an api.txt golden — nothing to check"
  exit 0
fi

# check_member <member>: run one golden check under the budget, heartbeat while
# it runs, and return its exit code (124 when the budget was exhausted).
check_member() {
  local member="$1"
  local start=$SECONDS
  local rcfile rc=0 killed=0 pid elapsed next_beat group=0
  rcfile="$(mktemp)"

  if [ "${GITHUB_ACTIONS:-}" = "true" ]; then
    printf '::group::%s\n' "$member"
    group=1
  fi
  printf 'api_check: %s (budget %ss)\n' "$member" "$BUDGET" >&2

  # The child runs in a subshell that records its exit code in $rcfile: the
  # parent never reaps a zombie, and a killed child still leaves a readable
  # verdict (or an empty file, which the parent reads as 124).
  if command -v timeout >/dev/null 2>&1; then
    (
      set +e
      timeout --foreground -k 10 "$BUDGET" dart run api_summary --check -p "$member"
      printf '%s\n' "$?" >"$rcfile"
    ) &
  else
    (
      set +e
      dart run api_summary --check -p "$member"
      printf '%s\n' "$?" >"$rcfile"
    ) &
  fi
  pid=$!

  next_beat=$((SECONDS + HEARTBEAT))
  while [ ! -s "$rcfile" ]; do
    sleep 1
    elapsed=$((SECONDS - start))
    if (( SECONDS >= next_beat )); then
      printf 'api_check: %s still running (%ss elapsed, %ss budget)\n' \
        "$member" "$elapsed" "$BUDGET" >&2
      next_beat=$((SECONDS + HEARTBEAT))
    fi
    # Without timeout(1) (macOS), this watcher enforces the budget itself.
    if ! command -v timeout >/dev/null 2>&1 && (( elapsed >= BUDGET )); then
      printf 'api_check: %s exceeded its %ss budget — killing\n' \
        "$member" "$BUDGET" >&2
      killed=1
      pkill -P "$pid" 2>/dev/null || true
      kill "$pid" 2>/dev/null || true
      break
    fi
  done
  wait "$pid" 2>/dev/null || true
  if [ -s "$rcfile" ]; then
    rc="$(cat "$rcfile")"
  fi
  rm -f "$rcfile"
  if (( killed )); then
    rc=124
  fi

  elapsed=$((SECONDS - start))
  if (( rc == 0 )); then
    printf 'api_check: %s OK (%ss)\n' "$member" "$elapsed"
  elif (( rc == 124 )); then
    printf 'api_check: %s TIMED OUT after %ss (budget %ss)\n' \
      "$member" "$elapsed" "$BUDGET" >&2
  else
    printf 'api_check: %s FAILED (exit %s, %ss)\n' "$member" "$rc" "$elapsed" >&2
  fi
  if (( group )); then
    printf '::endgroup::\n'
  fi
  return "$rc"
}

total_start=$SECONDS
for member in "${members[@]}"; do
  rc=0
  check_member "$member" || rc=$?
  if (( rc != 0 )); then
    echo "api_check: ${member} did not match its golden" >&2
    exit "$rc"
  fi
done
printf 'api_check: %s member(s) OK (%ss)\n' \
  "${#members[@]}" "$((SECONDS - total_start))"
