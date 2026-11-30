This page explains the two pure-Dart test doubles that make notification logic verifiable without a phone: **`InMemoryNotificationAdapter`** (an in-memory `NotificationPort` with a manually-driven clock) and **`InMemoryNotificationInboxStore`** (an in-memory inbox store). Both ship inside the main package, so any test that imports `zuraffa_notifications` gets them for free — no mocks, no platform channels, no `fake_async`. The central idea is simple: instead of waiting for real time to pass, your test *tells* the adapter what time it is.

Sources: [zuraffa_notifications.dart](lib/zuraffa_notifications.dart#L15-L16), [in_memory_notification_adapter.dart](lib/src/data/permission/in_memory_notification_adapter.dart#L1-L5)

## Why an In-Memory Port Exists

The package is built against a **port** (`NotificationPort`), not against iOS or Android. The port declares six operations — `show`, `cancel`, `cancelAll`, `pending`, `delivered`, `setBadgeCount` — and the documentation on the interface says explicitly that the in-memory class "records everything so notification logic tests in pure Dart". The default adapter is also the *production fallback*: when no federated platform package has registered a real adapter, the service silently uses the in-memory one, which is why the package works at all in a plain Dart test process.

Sources: [notification_port.dart](lib/src/domain/permission/notification_port.dart#L52-L80), [notification_service.dart](lib/src/notification_service.dart#L147-L169)

```mermaid
graph TD
    A["Your test code"] --> B["NotificationService<br/>(permission gate + inbox)"]
    B --> C["NotificationPort<br/>(abstract contract)"]
    C --> D["InMemoryNotificationAdapter<br/>(pure Dart, manual clock)"]
    C --> E["Platform adapter<br/>(iOS / macOS / Android)"]
    D --> F["deliveredLog / _pending<br/>badgeCount"]
```

## Anatomy of `InMemoryNotificationAdapter`

Everything the adapter knows lives in three observable places plus one private map. That is the whole trick: **state you can assert on** instead of state hidden behind an OS call.

| Member | Kind | What it does in a test |
| --- | --- | --- |
| `deliveredLog` | `List<PendingNotification>` | Every delivered notification, in delivery order — the primary assertion target |
| `deliverable` | `bool Function(PendingNotification)` | Hook simulating OS-level blocking; defaults to "let everything through" |
| `onDelivered` | callback | Optional side-channel invoked on each delivery |
| `badgeCount` | `int` | The last value passed to `setBadgeCount` (the launcher badge) |
| `_pending` | private map | Scheduled notifications waiting for their deadline |
| `deliverDue(int now)` | method | The manual scheduler tick — **not** part of the port interface |

`show` is where the immediate/scheduled split happens: a notification with `scheduledAt == null` is delivered at once, anything with a deadline is parked in `_pending` under its id (so re-showing the same id overwrites, matching the port's idempotency contract). `deliverDue` then delivers everything whose `scheduledAt <= now` and returns how many fired.

Sources: [in_memory_notification_adapter.dart](lib/src/data/permission/in_memory_notification_adapter.dart#L6-L31), [in_memory_notification_adapter.dart](lib/src/data/permission/in_memory_notification_adapter.dart#L58-L77)

## Deterministic Time: `deliverDue(now)`

Real schedulers are painful to test because time moves on its own. Here, **time is an argument**. `deliverDue` takes an epoch-millisecond value you choose, compares it against each pending notification's `scheduledAt`, delivers the due ones, and removes them from `_pending`. Nothing fires unless you call it, and nothing fires twice because a delivered notification is no longer pending. A real platform adapter maps this method onto its OS delivery callback; in tests, you *are* the OS.

Sources: [in_memory_notification_adapter.dart](lib/src/data/permission/in_memory_notification_adapter.dart#L58-L71)

```mermaid
flowchart LR
    A["show(notification)"] --> B{"scheduledAt<br/>== null?"}
    B -- "yes" --> C["_deliver now"]
    B -- "no" --> D["_pending[id] = notification"]
    D --> E["test calls deliverDue(now)"]
    E --> F{"scheduledAt<br/>&lt;= now?"}
    F -- "no" --> G["stays pending"]
    F -- "yes" --> H["remove + _deliver<br/>return count"]
```

The canonical test reads like a specification of the deadline boundary: before the deadline nothing fires, at the deadline it fires exactly once, and after the deadline it does not fire again.

| Call | Result | Meaning |
| --- | --- | --- |
| `deliverDue(4999)` | `0` | One millisecond early — still pending |
| `deliverDue(5000)` | `1` | Deadline reached — delivered once |
| `deliverDue(6000)` | `0` | Already delivered — no double delivery |

Sources: [notification_test.dart](test/notification_test.dart#L26-L50)

Two companion hooks cover the rest of the scheduler surface: overwriting a pending notification by re-showing the same id (the newest title and deadline win), and the `deliverable` gate, which lets you simulate the OS refusing a notification without throwing — a blocked notification simply never reaches `deliveredLog`.

Sources: [notification_test.dart](test/notification_test.dart#L52-L117)

## The v2 Extension: `InMemoryNotificationAdapterV2`

The v2 port adds channels and a user-interaction stream. Its in-memory implementation **extends** the v1 adapter, so every v1 behaviour (immediate delivery, `deliverDue`, badge count) still works, and layers on a channel map keyed by id plus a listener list. `emitInteraction` is the test's way of playing the operating system: it records the interaction in `interactions` and synchronously notifies every listener; `onInteraction` returns an unsubscribe closure.

Sources: [notification_port_v2.dart](lib/src/data/v2/notification_port_v2.dart#L68-L122)

| v2 addition | Test usage |
| --- | --- |
| `registerChannel` / `channels()` | Re-registering the same id replaces (last write wins) instead of duplicating |
| `emitInteraction` | Simulates an OS tap, action-button press, or typed quick-reply |
| `interactions` | Ordered history of everything emitted |
| `onInteraction` | Subscribe; call the returned function to stop receiving events |

Sources: [notification_v2_test.dart](test/notification_v2_test.dart#L8-L37), [notification_v2_test.dart](test/notification_v2_test.dart#L40-L75)

Because the interaction carries an optional `text` field, the same adapter verifies typed quick-replies end to end: emit an interaction with `text: 'approve the deploy'` and assert the listener received it verbatim, while a plain body tap leaves `text` null.

Sources: [text_input_actions_test.dart](test/text_input_actions_test.dart#L57-L74)

## The Second Seam: `InMemoryNotificationInboxStore`

The inbox engine (`NotificationInboxService`) is built on a store interface and defaults to the in-memory implementation when none is injected. It is a `Map<String, InboxNotification>` with `list()` returning entries sorted newest-first and wrapped in `List.unmodifiable`, so callers cannot mutate internal state. It also overrides `upsertAll` (batch insert without N round-trips) and `markAllRead` (one pass instead of N writes) — the same override points a file-backed store uses for efficiency.

Sources: [notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L59-L105), [notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L107-L154), [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L42-L49)

Pairing the in-memory store with the in-memory port gives you a fully observable inbox: `port.badgeCount` mirrors the unread count after every mutation, so a single test can assert accumulation, read-state changes, and badge synchronization together — for example, ingesting two entries yields `badgeCount == 2`, and marking one read drops it to `1`.

Sources: [notification_inbox_test.dart](test/notification_inbox_test.dart#L118-L141), [notification_inbox_test.dart](test/notification_inbox_test.dart#L30-L39)

## A Test Recipe, Step by Step

The standard shape used throughout this repository's suite is: build the doubles, inject them into the real service, drive them, assert on the recorded state.

```mermaid
flowchart TD
    A["1. new InMemoryNotificationAdapter<br/>(+ V2 when actions/channels matter)"] --> B["2. new InMemoryPermissionAdapter<br/>setPromptOutcome('notifications', granted)"]
    B --> C["3. NotificationService(port: ..., inbox: ...)"]
    C --> D["4a. showNow(...) → assert delivered()"]
    C --> E["4b. showScheduled(...) → deliverDue(t) → assert delivered()"]
    C --> F["4c. emitInteraction(...) → assert listener / inbox"]
```

| Goal | Doubles | Assertion surface |
| --- | --- | --- |
| Immediate delivery + permission gate | `InMemoryNotificationAdapter` + `InMemoryPermissionAdapter` | `service.delivered()` |
| Deadline behaviour | `InMemoryNotificationAdapter` | `deliverDue(now)` return value, `pending()`, `delivered()` |
| Badge / read-state | adapter + `NotificationInboxService` | `port.badgeCount`, `inbox.unreadCount()` |
| Actions, channels, taps | `InMemoryNotificationAdapterV2` | `interactions`, listener list, `channels()` |
| Scheduled items stay out of the inbox | both | `inbox.list()` empty, `badgeCount == 0` until delivery |

Sources: [notification_test.dart](test/notification_test.dart#L120-L186), [notification_inbox_test.dart](test/notification_inbox_test.dart#L613-L638), [text_input_actions_test.dart](test/text_input_actions_test.dart#L77-L108)

Note the deliberate design decision visible in the last row: `showScheduled` does **not** ingest into the inbox at schedule time, so a test can prove that the badge never leads delivery — an entry appears only when the notification actually reaches the user.

Sources: [notification_service.dart](lib/src/notification_service.dart#L93-L125), [notification_inbox_test.dart](test/notification_inbox_test.dart#L634-L637)

## What These Doubles Do Not Prove

In-memory adapters verify *your* logic — gating, accumulation, read-state monotonicity, badge arithmetic, interaction routing. They cannot verify native behaviour: real OS permission dialogs, actual channel registration on Android, or cold-start tap buffering. Those belong to the platform-specific test suites. Likewise, persistence across process restarts is out of scope here, since nothing is written to disk; that concern is covered by the file-backed store. Treat a green in-memory test as "the Dart half is correct", then verify the native half on device.

Sources: [in_memory_notification_adapter.dart](lib/src/data/permission/in_memory_notification_adapter.dart#L3-L4), [notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L107-L108)

## Where to Go Next

Continue with [Inbox Persistence Stores: Atomic JSON Writes and Mutation Serialization](16-inbox-persistence-stores-atomic-json-writes-and-mutation-serialization) for the production-grade counterpart to the in-memory store, then move to [Wire Protocol and Serialization Codec](18-wire-protocol-and-serialization-codec) to see how the same interactions cross the MethodChannel. For the broader test-suite layout and concurrency controls, see [Test Suite Architecture and Concurrency Controls](23-test-suite-architecture-and-concurrency-controls); for the permission double used alongside these adapters, see [Notification Service Facade and Permission Gating](12-notification-service-facade-and-permission-gating).