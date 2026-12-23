#!/usr/bin/env bash
# prepublish_compile_gate.sh — compile the macOS plugin before any package of
# this repo publishes (PR #15 follow-up #2).
#
# A resolvability gate cannot catch native Swift that never compiles: the
# 7.3.x line shipped non-compiling macOS Swift (#6), and 7.4.0 did it again
# (#15 / arrrrny/zuraffa#2063) — nothing built the plugin before
# `dart pub publish`. This gate builds the example app, which compiles the
# plugin's Swift through the real Xcode toolchain, and fails on any error.
# publish_fleet.sh runs it once, before this repo's first package publishes.
#
# The example resolves its fleet deps at ^<version>, which pub.dev cannot
# satisfy before this very publish — so the gate injects transient dev-mode
# path overrides (the same sibling shape update_fleet.sh strips before
# publish), builds, and RESTORES example/pubspec.yaml via trap: the working
# tree must stay publish-clean on both the success and the failure path.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT/example"

if [ ! -f lib/main.dart ] || [ ! -d macos ]; then
  echo "prepublish_compile_gate: example app or its macos/ target missing — gate cannot run" >&2
  exit 1
fi

# fleet dep -> path relative to example/; a missing sibling checkout is a
# hard error: the gate never compiles against a resolution it cannot verify
PAIRS=(
  "zuraffa_notifications=../packages/zuraffa_notifications"
  "zuraffa_notifications_platform_interface=../packages/zuraffa_notifications_platform_interface"
  "zuraffa_notifications_android=../packages/zuraffa_notifications_android"
  "zuraffa_notifications_ios=../packages/zuraffa_notifications_ios"
  "zuraffa_notifications_macos=../packages/zuraffa_notifications_macos"
  "zuraffa_permissions=../../zuraffa_permissions/packages/zuraffa_permissions"
  "zuraffa_permissions_platform_interface=../../zuraffa_permissions/packages/zuraffa_permissions_platform_interface"
  "zuraffa_permissions_macos=../../zuraffa_permissions/packages/zuraffa_permissions_macos"
)

restore() {
  git -C "$ROOT" checkout -q -- example/pubspec.yaml 2>/dev/null || true
  git -C "$ROOT" checkout -q -- example/pubspec.lock 2>/dev/null || true
}
trap restore EXIT

python3 - "$ROOT/example/pubspec.yaml" "${PAIRS[@]}" <<'PY'
import os, re, sys
path, pairs = sys.argv[1], sys.argv[2:]
deps = dict(p.split("=", 1) for p in pairs)
missing = [d for d, p in deps.items()
           if not os.path.isfile(os.path.normpath(os.path.join(os.path.dirname(path), p, "pubspec.yaml")))]
if missing:
    sys.exit("prepublish_compile_gate: missing sibling checkouts for: " + ", ".join(missing))
lines = open(path).read().rstrip("\n").split("\n")
start = next((i for i, ln in enumerate(lines) if re.match(r"^dependency_overrides:\s*$", ln)), None)
if start is None:
    lines.append("dependency_overrides:")
    start, end = len(lines) - 1, len(lines)
    kept = []
else:
    end = next((j for j in range(start + 1, len(lines))
                if lines[j].strip() and not re.match(r"^[ \t#]", lines[j])), len(lines))
    # keep the section's existing entries (fleet xml pin et al) — only the
    # sibling entries are transient
    kept = [ln for ln in lines[start + 1:end] if ln.strip()]
body = kept[:]
# a key the section already overrides is committed state (the fleet's
# sibling shape, the xml pin) — re-appending it emitted a duplicate mapping
# key and the pub tooling crashed parsing the pubspec before any Swift
# compiled (#20); only inject what the section does not already carry
overridden = {m.group(1) for ln in kept if (m := re.match(r"^  (\S[^:]*):", ln))}
for d, p in deps.items():
    if d in overridden:
        continue
    body += [f"  {d}:", f"    path: {p}"]
open(path, "w").write("\n".join(lines[:start + 1] + body + [""] + lines[end:]))
PY

echo "gate: flutter build macos --release (compiles the macOS plugin Swift)"
flutter build macos --release
echo "gate: macOS build OK"
