#!/bin/bash
# Local dev signing for the example app.
#
# Workaround for https://github.com/arrrrny/zuraffa_notifications/issues/7:
# `flutter build macos` signs the Runner binary with the development team but
# leaves FlutterMacOS.framework ad-hoc, so dyld aborts at launch with
# "mapping process and mapped file (non-platform) have different Team IDs".
# Re-sign the nested frameworks first, then the bundle with the sandbox
# entitlements, so binary and frameworks carry one team signature.
set -euo pipefail
cd "$(dirname "$0")/.."

IDENTITY="Apple Development: Ahmet Tok (J82RRB32HT)"
APP=build/macos/Build/Products/Release/example.app

for item in "$APP"/Contents/Frameworks/*.framework "$APP"/Contents/Frameworks/*.dylib; do
    [[ -e "$item" ]] || continue
    codesign --force --sign "$IDENTITY" --options runtime "$item"
done
codesign --force --sign "$IDENTITY" --options runtime \
    --entitlements macos/Runner/Release.entitlements "$APP"

codesign -dv "$APP" 2>&1 | head -6
