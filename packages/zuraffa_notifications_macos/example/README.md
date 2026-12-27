# zuraffa_notifications_macos Example

Headless offline verification example for `zuraffa_notifications_macos` using
`TestDefaultBinaryMessengerBinding` on `MethodChannel('zuraffa_notifications')`.

## Setup & Run

```bash
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test --concurrency=2 test/example_verification_test.dart
```

## Feature × Public Surface × Assertion Matrix

| Req | Feature Area | Public Surface | Core Assertions | Status |
| --- | ------------ | -------------- | --------------- | ------ |
| REQ-05 | Endorsed macOS adapter registration offline | `ZuraffaNotificationsMacOS` | Idempotent `registerWith()`, `show`/`pending`/`delivered`/`cancel`/`cancelAll`/`setBadgeCount`, simulated native `onNotificationTap` with `text`, `PlatformException` mapped to `Err(AppFailure)` | PASS |

## Known Gaps & Workarounds

- None.
