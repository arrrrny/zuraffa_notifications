# zuraffa_notifications Example

Pub.dev-discoverable runnable Flutter example and headless offline verification
suite for `zuraffa_notifications`.

> **Note on workspace root `example/`**: The repository also retains an older
> workspace-root `example/` referenced by existing native build workflows.
> Pub.dev ignores root examples when publishing `packages/zuraffa_notifications`;
> this directory (`packages/zuraffa_notifications/example/`) is the canonical
> pub.dev example using local relative `path:` dependencies.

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
| REQ-01 | Pub.dev placement, path bootstrap & messenger wiring | `installNotificationMessenger`, `defaultNotificationPort` | Local `path: ../` resolves; fallback vs registered port; widget renders & sends offline notification | PASS |
| REQ-06 | Zorphy v3 domain entities, companions & read-state helper | `InboxNotification`, `InboxNotificationReadState`, `NotificationRequest`, `ScheduledNotification` (+ 18 companions) | Wire/JSON round-trip, `Patch`, `MockData`, `Fields`, `Lenses`, `WireFixtures`, `copyWithReadAt(null)` | PASS |
| REQ-07 | Notification request repository, query & CRUD use cases | `EntityQuery`, `NotificationRequestRepository`, `Create/Get/GetList/DeleteNotificationRequestUseCase` | Create → get → list with `EntityQuery` → delete + missing-ID `Err` | PASS |
| REQ-08 | In-memory adapters (v1/v2) & permission-gated service | `InMemoryNotificationAdapter`, `InMemoryNotificationAdapterV2`, `NotificationService` | Denied permission returns `Err(PolicyDeniedFailure)`; scheduled stays pending until `deliverDue` | PASS |
| REQ-09 | Inbox persistence stores, filter, reconciliation & service | `InboxReconciliation`, `NotificationInboxStore`, `InMemoryNotificationInboxStore`, `FileNotificationInboxStore`, `InboxListFilter`, `NotificationInboxService` | Monotonic read state on `reconcile`, explicit `removedIds` tombstones, atomic JSON persistence across reload | PASS |
| REQ-10 | Engagement reporters & `NotificationsModule` lifecycle | `NotificationEngagementAction`, `NotificationEngagementEvent`, `NotificationEngagementReporter`, `VendureEngagementReporter`, `RecordingEngagementReporter`, `FaultTolerantEngagementReporter`, `vendureEngagementReporter`, `NotificationsModule` | Only `actionId == 'default'` emits `opened`; reporter failure never breaks navigation; loopback HTTP 200/500 handling; `stop()` releases router | PASS |

## Known Gaps & Workarounds

- None.
