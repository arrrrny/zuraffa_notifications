# Workaround: `entity-query-barrel-collision`

- **Issue**: https://github.com/arrrrny/zuraffa_core/issues/598
- **Status**: Active
- **Req**: `REQ-07` (`EXAMPLE_PLAN.md`)
- **Created**: 2026-12-27

## Why (Misfire + Root Cause)

Importing `package:zuraffa_notifications/zuraffa_notifications.dart` together with `package:zuraffa_permissions/zuraffa_permissions.dart` fails `flutter analyze --fatal-infos` with 8 `ambiguous_import` errors on `EntityQuery`.

Both packages ship byte-for-byte identical copies of `class EntityQuery` in:
- `packages/zuraffa_notifications/lib/src/domain/query/entity_query.dart`
- `packages/zuraffa_permissions/packages/zuraffa_permissions/lib/src/domain/query/entity_query.dart`

`zuraffa_core` does not yet define or export a shared `EntityQuery`.

## What (Exact Sites Changed)

- `packages/zuraffa_notifications/example/test/example_verification_test.dart`:
  imports `package:zuraffa_permissions/zuraffa_permissions.dart hide EntityQuery;` with an inline `WORKAROUND(entity-query-barrel-collision)` comment.

## Proper Implementation Plan

1. Define a single canonical `EntityQuery` in `arrrrny/zuraffa_core` and export it from `package:zuraffa_core/zuraffa_core.dart`.
2. Replace the duplicate `lib/src/domain/query/entity_query.dart` definitions in `zuraffa_notifications` and `zuraffa_permissions` with re-exports of `zuraffa_core`'s `EntityQuery`.
3. Bump both packages' `zuraffa_core` constraint to the release carrying `EntityQuery`.

## Exit Criteria

- `https://github.com/arrrrny/zuraffa_core/issues/598` is resolved and released, and both `zuraffa_notifications` and `zuraffa_permissions` re-export the shared `EntityQuery`.
- Removing `hide EntityQuery` in `packages/zuraffa_notifications/example/test/example_verification_test.dart` passes `flutter analyze --fatal-infos` and `flutter test --concurrency=2`.
- This directory (`.workarounds/entity-query-barrel-collision/`) is removed.
