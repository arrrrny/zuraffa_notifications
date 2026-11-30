This page is the first hands-on step in the *Core Notification Workflows* track: getting the user's permission to notify them, then delivering an alert **right now** or **at a future time**. By the end you will have wired a `NotificationService`, gated delivery behind the OS permission prompt, and sent both an immediate and a scheduled notification — all in pure Dart, testable without a physical device. Everything here programs against the app-facing `NotificationService` facade; the native bridge and inbox internals live on other pages.

Sources: [notification_service.dart](lib/src/notification_service.dart#L17-L49), [zuraffa_notifications.dart](lib/zuraffa_notifications.dart#L1-L31)

## The Two-Step Contract: Permission Then Delivery

Every real notification flow in this package follows one rule: **you may not deliver until the notifications permission is granted**. The `NotificationService` enforces this for you — its `showNow` and `showScheduled` methods both call `ensurePermission()` internally and silently return `false` when the gate is closed, so a blocked notification never reaches the OS and never throws. This means the safest calling pattern is always "check the gate, then send," and the return value tells you which branch you landed in.

The diagram below traces a single `showNow` call from your app down through the permission gate and out to the platform adapter (the `NotificationPort`). Read it top-to-bottom: the decision diamond is the permission check that appears in both send paths.

```mermaid
flowchart TD
    A[App calls showNow / showScheduled] --> B{ensurePermission}
    B -->|granted or limited| C[Build PendingNotification]
    B -->|denied / permanently denied| Z[Return false — nothing sent]
    C --> D[port.show notification]
    D --> E{notification.scheduledAt?}
    E -->|null| F[Deliver immediately]
    E -->|epoch ms set| G[Hold as pending until due]
    F --> H[Return true]
    G --> H
```

Sources: [notification_service.dart](lib/src/notification_service.dart#L54-L125), [in_memory_notification_adapter.dart](lib/src/data/permission/in_memory_notification_adapter.dart#L21-L31)

## Step 1 — Construct the Service

Create one `NotificationService` and reuse it. Its constructor takes three optional collaborators, and each falls back to a sensible default so you can start with zero arguments. The `permissions` collaborator comes from the sibling `zuraffa_permissions` package (declared as a dependency), and `port` defaults to whichever real platform adapter registered itself — or to the in-memory adapter when none has, which is exactly what makes local testing possible.

| Parameter | Type | Default when omitted | Role |
|-----------|------|----------------------|------|
| `port` | `NotificationPort?` | platform adapter, else `InMemoryNotificationAdapter` | The delivery/scheduling engine |
| `permissions` | `PermissionService?` | `PermissionService()` | The permission gate read by `ensurePermission` |
| `inbox` | `NotificationInboxService?` | `null` (no bookkeeping) | Optional profile-tab inbox (covered on its own page) |

```dart
final notifications = NotificationService(); // defaults are enough to start
```

Sources: [notification_service.dart](lib/src/notification_service.dart#L31-L49), [notification_service.dart](lib/src/notification_service.dart#L156-L169), [pubspec.yaml](pubspec.yaml#L11-L16)

## Step 2 — Request the Notification Permission

Call `ensurePermission()` before your first send (and again on demand from a settings screen). It asks `PermissionService` to request the `'notifications'` scope and then reduces the result to a single `bool`: it returns `true` for both `granted` **and** `limited`, and `false` for `denied` or permanently-denied. A permanent denial still returns `false` rather than throwing — the design leaves the "route the user to system settings" decision to you, the caller.

```dart
final granted = await notifications.ensurePermission();
if (!granted) {
  // Denied or permanently denied — decide whether to deep-link to settings.
}
```

The example app requests permission once on first launch via a post-frame callback, then reuses the same gate for every send, which is the recommended lifecycle.

Sources: [notification_service.dart](lib/src/notification_service.dart#L51-L61), [example/lib/main.dart](example/lib/main.dart#L64-L70), [example/lib/main.dart](example/lib/main.dart#L111-L116)

## Step 3 — Send an Immediate Alert with `showNow`

`showNow` delivers on the spot. It re-checks permission, builds a `PendingNotification` with `scheduledAt` left null, hands it to `port.show`, and (if an inbox is attached) ingests it. Because `scheduledAt` is null, the adapter delivers immediately and leaves nothing pending. The call returns `true` when the notification was sent and `false` when the permission gate blocked it.

| `showNow` parameter | Required | Meaning |
|---------------------|----------|---------|
| `id` | yes | Caller-chosen id; reusing an id overwrites the pending entry |
| `title` | yes | Notification title |
| `body` | yes | Notification body text |
| `subtitle` | no | Optional subtitle line |
| `category` | no | Grouping/category tag |
| `deeplink` | no | Route to navigate on tap (used later by the inbox) |
| `payload` | no | App-defined `Map<String, Object?>` carried along |
| `importance` | no | `NotificationImportance`, defaults to `default_` |
| `actions` | no | Action/quick-reply buttons (covered on the actions page) |

```dart
final ok = await notifications.showNow(
  id: 'order-42',
  title: 'Order shipped',
  body: 'Track it',
  deeplink: 'app://orders/42',
);
```

Sources: [notification_service.dart](lib/src/notification_service.dart#L63-L91), [notification_port.dart](lib/src/domain/permission/notification_port.dart#L4-L49), [notification_importance.dart](lib/src/domain/entities/enums/notification_importance.dart#L6-L12)

## Step 4 — Schedule an Alert for Later with `showScheduled`

`showScheduled` is identical to `showNow` except it requires one extra argument, `scheduledAt`, expressed as **epoch milliseconds** (for example `DateTime.now().add(const Duration(seconds: 5)).millisecondsSinceEpoch`). The notification is stored as *pending* and only fires when its time arrives; a key design choice is that scheduled notifications are **not** placed in the inbox at schedule time, so the inbox reflects what actually reached the user rather than filling up with far-future entries.

| `showScheduled` parameter | Required | Meaning |
|---------------------------|----------|---------|
| `scheduledAt` | yes | **Epoch milliseconds** when the alert should fire |
| all others | — | Same set as `showNow` (`id`, `title`, `body`, …) |

```dart
final at = DateTime.now().add(const Duration(seconds: 5));
final ok = await notifications.showScheduled(
  id: 'scheduled-${DateTime.now().millisecondsSinceEpoch}',
  title: 'Scheduled',
  body: 'Fires at ${at.hour}:${at.minute}:${at.second}',
  scheduledAt: at.millisecondsSinceEpoch,
);
```

Sources: [notification_service.dart](lib/src/notification_service.dart#L93-L125), [example/lib/main.dart](example/lib/main.dart#L89-L99)

## Immediate vs Scheduled at a Glance

The two send methods share the same permission gate and the same `PendingNotification` shape; they differ only in timing and inbox behavior. Use this table to pick the right one.

| Aspect | `showNow` | `showScheduled` |
|--------|-----------|-----------------|
| `scheduledAt` | null (immediate) | required epoch ms |
| Adapter behavior | delivers straight away | stays pending until due |
| Appears in `pending()` | no | yes, until it fires |
| Ingested into inbox | immediately, if inbox attached | not at schedule time |
| Permission gate | yes | yes |
| Returns | `true` sent / `false` blocked | `true` scheduled / `false` blocked |

Sources: [notification_service.dart](lib/src/notification_service.dart#L63-L125), [in_memory_notification_adapter.dart](lib/src/data/permission/in_memory_notification_adapter.dart#L21-L31), [notification_test.dart](test/notification_test.dart#L10-L50)

## Managing What You Have Queued

Because scheduled alerts sit in a pending queue, the service exposes three follow-up operations that pass straight through to the port. `cancel(id)` removes one pending notification and reports whether anything was removed; `cancelAll()` clears the queue; and `pending()` lists everything still waiting (immediate notifications never appear here because they have already delivered).

| Method | Returns | Use it to |
|--------|---------|-----------|
| `cancel(id)` | `Future<bool>` — true if one was removed | Withdraw a single scheduled alert |
| `cancelAll()` | `Future<void>` | Clear the whole pending queue |
| `pending()` | `Future<List<PendingNotification>>` | Inspect what is still scheduled |

```dart
await notifications.cancelAll();
final waiting = await notifications.pending(); // scheduled, not-yet-fired
```

Sources: [notification_service.dart](lib/src/notification_service.dart#L127-L134), [in_memory_notification_adapter.dart](lib/src/data/permission/in_memory_notification_adapter.dart#L33-L46)

## Before and After: Why Gate Through the Service

A common beginner mistake is to bypass the service and talk to a port directly, which skips the permission gate entirely. The comparison below shows the difference — the "after" version is shorter *and* safe.

| Before (skips the gate) | After (goes through the service) |
|-------------------------|----------------------------------|
| `await port.show(PendingNotification(...))` | `await notifications.showNow(id: ..., title: ..., body: ...)` |
| No permission check — may fail at OS level | Permission checked; returns `false` cleanly if blocked |
| You build `PendingNotification` by hand | Service builds it for you |
| No inbox bookkeeping | Ingests into the inbox when one is attached |

Sources: [notification_service.dart](lib/src/notification_service.dart#L63-L91), [notification_port.dart](lib/src/domain/permission/notification_port.dart#L52-L61)

## Verifying Without a Device

You do not need a phone to confirm this flow. The default `InMemoryNotificationAdapter` records deliveries and exposes a `deliverDue(now)` tick that fires any scheduled notification whose `scheduledAt` has passed — so a scheduled alert stays pending until you advance the clock, then delivers exactly once. Tests drive the permission gate with an in-memory permission adapter, asserting that granted lets a send through, denied blocks it without throwing, and permanent denial returns `false`.

```dart
final adapter = InMemoryPermissionAdapter()
  ..setPromptOutcome('notifications', PermissionStatus.granted);
final service = NotificationService(permissions: PermissionService(port: adapter));
expect(await service.showNow(id: 'welcome', title: 'Hello', body: 'Hi'), isTrue);
```

Sources: [in_memory_notification_adapter.dart](lib/src/data/permission/in_memory_notification_adapter.dart#L58-L77), [notification_test.dart](test/notification_test.dart#L120-L186)

## Troubleshooting

| Symptom | Likely cause | Fix |
|---------|--------------|-----|
| `showNow` returns `false` | Permission denied or permanently denied | Call `ensurePermission()`; if still false, route the user to system settings |
| Scheduled alert never appears in `pending()` | `scheduledAt` was null | Pass epoch-ms `scheduledAt` to `showScheduled` |
| Alert fires immediately when you meant later | `scheduledAt` left at default | Set `scheduledAt: someDate.millisecondsSinceEpoch` |
| Wrong fire time / fires in the past | `scheduledAt` not in epoch ms | Use `DateTime.…millisecondsSinceEpoch`, not seconds |
| Re-sending with the same `id` replaced the old one | Idempotent show by id | Use a fresh `id` per distinct notification |
| Nothing delivers in a unit test | No platform adapter registered | Inject `InMemoryNotificationAdapter` (default) or drive `deliverDue` |

Sources: [notification_service.dart](lib/src/notification_service.dart#L54-L125), [in_memory_notification_adapter.dart](lib/src/data/permission/in_memory_notification_adapter.dart#L21-L31), [example/lib/main.dart](example/lib/main.dart#L78-L99)

## Where to Go Next

You now request permission and deliver immediate or scheduled alerts. Continue building the notification experience in this order:

- [Adding Action Buttons and OS Quick-Reply Text Inputs](4-adding-action-buttons-and-os-quick-reply-text-inputs) — attach `actions` to the sends you just learned.
- [Building the Profile-Tab Inbox and Click-to-Navigate Deeplinks](5-building-the-profile-tab-inbox-and-click-to-navigate-deeplinks) — accumulate delivered alerts and navigate on tap.
- [Running the Cross-Platform Example Application](6-running-the-cross-platform-example-application) — see these exact buttons (`Send Now`, `Schedule +5s`) run on a real device.

For the reasoning behind the permission gate, read [Notification Service Facade and Permission Gating](12-notification-service-facade-and-permission-gating).