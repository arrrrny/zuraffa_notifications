This page walks you through the **profile-tab inbox**: the layer that turns fire-and-forget OS notifications into a durable, interactive list your users can revisit. By the end you will have an inbox that *accumulates* every delivered notification, *preserves* the deeplink each one carries, tracks *read/unread* state, keeps the *OS badge count* honest, and — the centerpiece — routes a user tap back into your app's navigation via **click-to-navigate**. This is a hands-on workflow page; for the internal mechanics of read-state reconciliation and badge synchronization, follow the deep-dive links at the bottom.

Sources: [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L10-L26), [README.md](README.md#L3-L6)

## The Mental Model: One Engine, One Store, One Port

Before writing code, anchor the three collaborators. The **`NotificationInboxService`** is the engine — it owns every operation (ingest, list, mark read, delete, tap). It reads and writes entries through a **`NotificationInboxStore`** (the persistence seam), and it pushes the unread count to the OS through a **`NotificationPort`** (the same port that delivers notifications, reused here only for `setBadgeCount`). A fourth optional collaborator, the **`NotificationEngagementReporter`**, reports taps back to your backend but never blocks navigation.

```mermaid
flowchart LR
    App["Your App / Profile Tab"]
    Service["NotificationInboxService<br/>(the engine)"]
    Store["NotificationInboxStore<br/>(memory or JSON file)"]
    Port["NotificationPort<br/>(setBadgeCount)"]
    Engage["EngagementReporter<br/>(Vendure, optional)"]

    App -->|"ingest / list / markRead / handleTap"| Service
    Service <-->|"entries + read state"| Store
    Service -->|"unread count → badge"| Port
    Service -.->|"opened event (never blocks)"| Engage
```

The engine is deliberately ignorant of *where* entries live and *how* the badge is shown — both are injected. That is what lets the same `NotificationInboxService` run in pure-Dart tests (in-memory store, in-memory port) and in production (file store, real platform port) without a single conditional.

Sources: [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L27-L49), [notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L59-L65)

## Step 1 — Wire the Inbox into the Notification Service

The inbox does not deliver notifications itself; it *observes* deliveries made through `NotificationService`. Attach it once at construction, and every `showNow` call will automatically ingest its notification. The `port` you hand the inbox is the badge target — reuse the same adapter the service delivers through.

```dart
final notifications = NotificationService(
  permissions: PermissionService(),               // from zuraffa_permissions
  inbox: NotificationInboxService(
    port: port,                                    // badge count target
    engagement: VendureEngagementReporter(         // optional backend reporting
      client: http.Client(),
      endpoint: Uri.parse('https://shop.example.com/shop-api'),
    ),
  ),
);
```

If you prefer dependency injection, `registerNotificationDependencies` wires the port, inbox, and service onto `getIt` in one call, threading the port into the inbox so badge sync works out of the box.

Sources: [README.md](README.md#L10-L19), [notification_service.dart](lib/src/notification_service.dart#L171-L200)

## Step 2 — Deliver Notifications That Carry Deeplinks

The `deeplink` you pass to `showNow` is preserved **verbatim** on the inbox entry — this is the string your app will later navigate to. Delivery is permission-gated, and only a *successful* delivery ingests into the inbox.

| Parameter | Purpose in the inbox |
|-----------|----------------------|
| `id` | Stable identity; a re-delivery of the same id **replaces** the entry and resets it to unread |
| `deeplink` | The route string preserved for click-to-navigate (`app://orders/42`) |
| `payload` | App-defined map, echoed back with the engagement event |
| `importance` | Carried onto the entry for channel/visual decisions |

A crucial asymmetry: **`showScheduled` does not ingest at schedule time.** The inbox tracks *deliveries*, not *plans* — an entry appears only when the notification actually reaches the user, so the badge never leads reality by a week.

Sources: [notification_service.dart](lib/src/notification_service.dart#L63-L125), [notification_port.dart](lib/src/domain/permission/notification_port.dart#L21-L23)

## Step 3 — Render the Profile Tab

Reading the inbox is a single `list()` call, newest first (highest `receivedAt` wins). Filter to `unreadOnly: true` for a bold/dot treatment, and use `unreadCount()` to drive a tab badge or header pill.

```dart
final entries = await inbox.list();                 // newest first
final unread  = await inbox.list(unreadOnly: true); // only unread
final count   = await inbox.unreadCount();          // integer for a pill
```

Each entry is an `InboxNotification` exposing `id`, `title`, `body`, `subtitle`, `category`, `deeplink`, `payload`, `importance`, `receivedAt`, and a nullable `readAt` (null = unread). The `readAt` stamp is your single source of truth for read state.

Sources: [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L75-L86), [inbox_notification.dart](lib/src/domain/entities/inbox_notification/inbox_notification.dart#L10-L33)

## Step 4 — Read, Unread, Delete, and Let the Badge Follow

Every state mutation resyncs the badge automatically, so you never compute the count yourself. `markRead` stamps `readAt`, `markUnread` clears it, `markAllRead` flips the whole batch, and `delete`/`deleteAll` remove entries. Each returns a useful result — the updated entry, a bool, or a count.

| Operation | Returns | Badge effect |
|-----------|---------|--------------|
| `markRead(id)` | updated entry, or `null` if unknown | resynced |
| `markUnread(id)` | updated entry, or `null` | resynced |
| `markAllRead()` | how many flipped | resynced |
| `delete(id)` | whether one was removed | resynced if removed |
| `deleteAll()` | how many removed | resynced |

The badge always equals `unreadCount()` because `syncBadge()` runs after every mutation. Clearing a read stamp is handled by the shared `copyWithReadAt` extension, which exists precisely because the generated `copyWith` skips null arguments and therefore cannot clear a stamp on its own.

Sources: [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L88-L128), [inbox_notification_read_state.dart](lib/src/domain/entities/inbox_notification/inbox_notification_read_state.dart#L10-L36)

## Step 5 — Click-to-Navigate: The Heart of the Inbox

This is where a tap becomes navigation. The native plugins forward every user tap onto a broadcast stream as a `NotificationInteraction` (carrying `notificationId`, `actionId`, `text`, `deeplink`, `timestamp`). You subscribe once, and route each interaction through `handleTap`, which returns the deeplink to navigate to.

```dart
MethodChannelZuraffaNotifications.listenForTaps();          // wire native → Dart once
MethodChannelZuraffaNotifications.taps.listen((tap) async {
  final deeplink = await notifications.handleTap(tap);      // mark read + badge + engagement
  if (deeplink != null) router.go(deeplink);                // click-to-navigate
});
```

`handleTap` does four things atomically for a known id: **marks the entry read**, **resyncs the badge**, **fires the `opened` engagement event** (only when `actionId == 'default'`, i.e. the notification body — a custom action button still navigates but is not an "open"), and **returns the preserved deeplink**. An unknown id returns `null` and reports nothing, and a failing engagement report never blocks the navigation.

```mermaid
flowchart TD
    Tap["User taps notification"] --> Stream["taps stream<br/>(NotificationInteraction)"]
    Stream --> Handle["inbox.handleTap(interaction)"]
    Handle --> Known{"id known?"}
    Known -->|no| Null["return null<br/>(no report)"]
    Known -->|yes| Read["mark read + syncBadge"]
    Read --> Default{"actionId == 'default'?"}
    Default -->|yes| Report["fire 'opened' engagement<br/>(fault-tolerant)"]
    Default -->|no| Skip["skip engagement"]
    Report --> Return["return deeplink"]
    Skip --> Return
    Return --> Nav["router.go(deeplink)"]
```

If you only need the link *without* side effects — say, to preview a route — use `deeplinkFor(id)`, a pure lookup that never touches read state or the badge.

Sources: [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L130-L162), [notification_port_v2.dart](lib/src/data/v2/notification_port_v2.dart#L7-L33), [method_channel_zuraffa_notifications.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_zuraffa_notifications.dart#L69-L102)

## Step 6 — Persist the Inbox Across Restarts

The default `InMemoryNotificationInboxStore` loses everything on restart. Swap in `FileNotificationInboxStore(path)` and entries — deeplinks and read state included — survive. Writes are **atomic** (temp file + rename, so a crash mid-write cannot corrupt the file) and **serialized** (a mutation chain guarantees a concurrent ingest never interleaves between one mutation's read and write). A corrupt or truncated file recovers to empty rather than poisoning every subsequent operation.

```dart
final inbox = NotificationInboxService(
  store: FileNotificationInboxStore('${appDir.path}/inbox.json'),
  port: port,
);
```

For batch-heavy paths (a startup sync of N entries), the store's `upsertAll` and `markAllRead` persist in a single read/write rather than N full-file rewrites. Apps that need SQLite or hive implement the same `NotificationInboxStore` interface.

Sources: [notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L156-L209), [notification_inbox_test.dart](test/notification_inbox_test.dart#L358-L394)

## Step 7 (Optional) — Reconcile a Server-Backed Inbox

If your inbox is authoritative on a server and syncs on every app start, call `reconcile(remote, removedIds: …)` instead of re-ingesting. It **converges** rather than re-delivers: new ids are inserted, known ids take the remote *content* while read state stays **monotonic** (an entry read locally is never resurrected as unread by a stale remote copy, so the badge never re-inflates), and absence from one page of a paginated sync is **not** a deletion — pass explicit `removedIds` tombstones for that. The returned `InboxReconciliation` tells you what changed (including `hasNewUnread`) without re-diffing yourself.

```dart
final result = await inbox.reconcile(remotePage, removedIds: serverTombstones);
if (result.hasNewUnread) showAppStartBanner(result.addedUnread);
```

Sources: [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L164-L244), [notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L7-L57)

## Before / After: What the Inbox Adds

| Concern | Without the inbox | With the inbox |
|---------|-------------------|----------------|
| History | Notification is gone once dismissed | Entries accumulate newest-first |
| Navigation | Deeplink lost after the OS banner | Preserved and returned on tap |
| Read state | None | `readAt` stamp + `unreadCount` |
| Badge | Manually guessed | Always equals the unread count |
| Durability | Lost on restart | Survives via the file store |
| Backend feedback | None | `opened` engagement reported |

Sources: [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L10-L26), [README.md](README.md#L60-L64)

## Troubleshooting

| Symptom | Likely cause | Fix |
|---------|--------------|-----|
| `handleTap` returns `null` | Unknown id, or no inbox attached | Confirm the id matches an ingested entry; attach an inbox to `NotificationService` |
| Badge stuck / not updating | Inbox built without a `port` | Pass the delivery `port` into `NotificationInboxService` |
| Entry reappears unread after sync | Using `ingest` for a server sync | Use `reconcile`, which keeps read state monotonic |
| Deeplink is `null` on tap | Notification delivered without a `deeplink` | Supply `deeplink:` on `showNow` |
| Tap does nothing in app | Tap stream not wired | Call `listenForTaps()` and subscribe to `taps` |
| Engagement failures rising | Backend rejecting reports | Check `inbox.engagementFailures`; navigation still succeeds |

Sources: [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L142-L162), [notification_inbox_test.dart](test/notification_inbox_test.dart#L260-L355)

## Where to Go Next

You now have a working profile-tab inbox with click-to-navigate. To understand *why* it behaves this way, continue into the deep dives: [Inbox Accumulation, Monotonic Read-State Reconciliation, and Badge Synchronization](14-inbox-accumulation-monotonic-read-state-reconciliation-and-badge-synchronization) for the read-state and badge internals, and [Engagement Reporting and Fault-Tolerant Vendure GraphQL Delivery](15-engagement-reporting-and-fault-tolerant-vendure-graphql-delivery) for the backend feedback path. For the persistence mechanics behind the file store, see [Inbox Persistence Stores: Atomic JSON Writes and Mutation Serialization](16-inbox-persistence-stores-atomic-json-writes-and-mutation-serialization). To see how native taps reach the stream in the first place, read [Native-to-Dart Tap Forwarding and Cold-Start Buffering](19-native-to-dart-tap-forwarding-and-cold-start-buffering). If you have not yet added action buttons and quick-reply text inputs to your notifications, start with [Adding Action Buttons and OS Quick-Reply Text Inputs](4-adding-action-buttons-and-os-quick-reply-text-inputs).