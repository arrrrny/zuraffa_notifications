The profile-tab inbox is the durable, user-facing ledger that sits behind every delivered notification. This page dissects the three coupled guarantees that make it trustworthy: **accumulation** (every delivered notification becomes an entry with its deeplink preserved), **monotonic read-state reconciliation** (a server sync converges content without ever resurrecting a locally-read entry as unread), and **badge synchronization** (the OS launcher count is a pure projection of the unread count). These three concerns are deliberately fused inside a single engine, `NotificationInboxService`, because each mutation of the ledger must leave the badge coherent and, on startup sync, must never let a stale remote copy re-inflate it. The engine programs against a `NotificationInboxStore` seam and pushes counts through the `NotificationPort`; the persistence mechanics of that seam are covered separately in [Inbox Persistence Stores: Atomic JSON Writes and Mutation Serialization](16-inbox-persistence-stores-atomic-json-writes-and-mutation-serialization), and the engagement side-effects of a tap are covered in [Engagement Reporting and Fault-Tolerant Vendure GraphQL Delivery](15-engagement-reporting-and-fault-tolerant-vendure-graphql-delivery).

Sources: [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L10-L49), [notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L59-L65)

## The Accumulation Contract: `ingest`

Accumulation is the write path taken when a notification *just arrived on this device*. `ingest` builds an `InboxNotification` from the delivered `PendingNotification`, stamps `receivedAt` (defaulting to `DateTime.now().millisecondsSinceEpoch`, overridable for deterministic tests), and — critically — sets `readAt: null`, so **every fresh delivery starts unread**. The entry is written through `store.upsert`, and the badge is immediately resynced. Because the store keys entries by `id`, a re-delivery of the same id *replaces* the prior entry and resets it to unread: a fresh delivery is treated as a fresh chance to engage, not a no-op. The `receivedAt` stamp is what orders the profile tab; the store's `list()` sorts descending so the newest notification surfaces first.

Sources: [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L51-L86), [notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L111-L116)

The following diagram traces a single delivery from the service facade through the store to the badge, showing where accumulation and synchronization interleave:

```mermaid
flowchart TD
    A["NotificationService.showNow"] -->|"port.show"| B["OS delivery"]
    A -->|"inbox.ingest"| C["build InboxNotification<br/>readAt = null"]
    C --> D["store.upsert(entry)"]
    D --> E["syncBadge()"]
    E --> F["unreadCount() =<br/>count readAt == null"]
    F --> G["port.setBadgeCount(n)"]
    G --> H["OS launcher badge"]
```

A subtle but load-bearing detail is that `showScheduled` deliberately does **not** ingest at schedule time — the inbox and badge track *deliveries*, not *plans*, so a notification scheduled weeks out never inflates the badge before it actually reaches the user. Accumulation therefore happens either through the `showNow` path (immediate delivery) or the tap path (a scheduled notification that fired and was interacted with).

Sources: [notification_service.dart](lib/src/notification_service.dart#L63-L125), [notification_inbox_test.dart](test/notification_inbox_test.dart#L613-L638)

## Read-State Transitions and the Stamp-Clearing Problem

Read state is a single nullable `int? readAt` on the entity — epoch-ms when read, `null` when unread. The naive way to flip it would be the generated `copyWith`, but that method skips `null` arguments by design (`readAt: readAt ?? this.readAt`), which means `copyWith(readAt: null)` **cannot clear a stamp** to mark an entry unread. To solve this once for every consumer, the read-state transitions live in a hand-written extension, `InboxNotificationReadState`, that rebuilds the entity field-by-field and short-circuits when the stamp is unchanged. `copyWithReadAt` sets or clears the stamp; `markedReadAt` is the read-only convenience that leaves an already-read entry untouched. This is why the extension is hand-written rather than Zorphy-generated: it must survive regeneration, and it must be able to express the "clear" transition the generator cannot.

Sources: [inbox_notification_read_state.dart](lib/src/domain/entities/inbox_notification/inbox_notification_read_state.dart#L3-L36), [inbox_notification.zorphy.dart](lib/src/domain/entities/inbox_notification/inbox_notification.zorphy.dart#L49-L73)

| Operation | Method | Effect on `readAt` | Badge resync |
|---|---|---|---|
| Read one | `markRead(id)` | set to now | yes |
| Unread one | `markUnread(id)` | cleared to `null` | yes |
| Read all | `markAllRead()` | set on every unread entry | yes |
| Tap (default) | `handleTap` | set to now if unread | yes (only if flipped) |

The read/unread mutators all funnel through a private `_setReadAt` that returns `null` for an unknown id (no write, no badge change), and each successful mutation calls `syncBadge`. `markAllRead` delegates the batch flip to the store so a file-backed store can flip everything in one write rather than N full-file rewrites.

Sources: [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L88-L128)

## Monotonic Read-State Reconciliation: `reconcile`

Reconciliation is the *other* write path, and it is deliberately **not** `ingest`. Where `ingest` means "a notification just arrived here" (re-delivery resets to unread), `reconcile` means "the remote list describes what exists" — so it must **converge** rather than re-deliver. This distinction is the crux of the monotonic guarantee: on every app start a server-backed inbox syncs its authoritative list, and reconciliation must apply that truth without ever resurrecting read state. It does so with three rules. First, an id the inbox has never seen is inserted with the remote's read state. Second, a known id takes the remote *content* (an operator's edit is canonical) while its **read state is merged monotonically**: an entry is read when *either* copy is read. Third, an id missing from the remote page is left alone — absence from one page of a paginated sync is not a deletion — and only explicit `removedIds` tombstones converge deletions.

Sources: [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L164-L207)

The monotonic merge is implemented by `_firstRead`, which returns the **earliest** non-null stamp (treating `null` as "not read"). This is what prevents badge re-inflation: a locally-read entry (`readAt` set) reconciled against a stale remote copy (`readAt: null`) keeps its local stamp, so `unreadCount` stays put and the badge never climbs back up. When both copies are read, the earlier stamp wins because that is when the entry was *first* read across devices.

```mermaid
flowchart LR
    subgraph Merge["_firstRead(local, remote)"]
      L0["local null"] --> R["remote wins"]
      R0["remote null"] --> L["local wins"]
      B["both non-null"] --> M["min(local, remote)<br/>earliest read"]
    end
    M --> Badge["unreadCount unchanged<br/>badge does not re-inflate"]
```

Content equality is decided by `_sameContent`, which compares every field *except* read state, and — because a Dart `Map` compares by identity — compares payloads through `_payloadKey`, an order-independent, canonically-encoded string (keys sorted, joined by a null delimiter). This ensures a rebuilt-but-equal payload does not read as a spurious content change that would trigger a needless write and badge resync.

Sources: [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L246-L272)

The per-entry decision inside the reconcile loop is worth stating precisely, because it is where convergence and monotonicity meet:

| Remote vs Local | Content | Read state | Result |
|---|---|---|---|
| Unknown id | — | remote's | inserted (`added`, maybe `addedUnread`) |
| Same content, same stamp | equal | equal | skipped (no write) |
| Changed content | differs | merged | content applied, local read kept (`contentUpdated`) |
| Local unread, remote read | any | → read | flipped read (`markedRead`) |
| Both read, stamps differ | any | earliest | stamp moved earlier (`readAtAdjusted`) |
| In `removedIds` | — | — | deleted (`removed`) |

All changes are batched into a single `store.upsertAll(toWrite)` call (one write, not N), tombstones are applied via `store.delete`, and the badge is resynced once if anything changed. The outcome is returned as an `InboxReconciliation` value object so the caller can decide what to surface — for example an app-start banner when `hasNewUnread` (`addedUnread > 0`) — without re-diffing the inbox itself.

Sources: [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L208-L244), [notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L7-L57)

### The `InboxReconciliation` Result Surface

`InboxReconciliation` is a pure value object whose fields each name a distinct class of change, and whose `isEmpty` getter is the idempotence signal a startup sync checks to confirm the second pass converged. A `readAtAdjusted` on an otherwise-empty diff still counts as a write, so `isEmpty` is `false` whenever a stamp moved.

| Field | Meaning | Drives |
|---|---|---|
| `added` | remote entries never seen | — |
| `addedUnread` | of `added`, how many arrived unread | `hasNewUnread` banner |
| `contentUpdated` | existing entries whose content changed | — |
| `markedRead` | local unread → read (read on another device) | — |
| `readAtAdjusted` | two read stamps merged to the earlier | write occurred |
| `removed` | tombstones that existed and were deleted | — |

Sources: [notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L10-L56), [notification_inbox_test.dart](test/notification_inbox_test.dart#L851-L868)

## Badge Synchronization: The Unread Count as Single Source of Truth

Badge synchronization is intentionally trivial in mechanism and strict in timing: `syncBadge` reads `unreadCount()` (the count of entries whose `readAt == null`) and pushes it to `port.setBadgeCount`. When no port is attached (the default in pure-Dart tests), it is a no-op. The `NotificationPort.setBadgeCount` contract is the OS-facing seam — the in-memory adapter merely records the last value, while platform adapters forward it to the iOS/Android launcher. Because *every* mutating path — `ingest`, `_setReadAt`, `markAllRead`, `delete`, `deleteAll`, `handleTap`, and `reconcile` — calls `syncBadge` after the store settles, the badge is always a faithful projection of the ledger, never an independently-tracked counter that could drift.

Sources: [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L274-L279), [notification_port.dart](lib/src/domain/permission/notification_port.dart#L76-L80), [in_memory_notification_adapter.dart](lib/src/data/permission/in_memory_notification_adapter.dart#L18-L19)

The following state diagram captures the invariant the whole page protects — the badge is a pure function of read state, so any transition that changes the unread set must resync, and reconciliation's monotonic merge is the one path that must *not* change the unread set for a locally-read entry:

```mermaid
stateDiagram-v2
    [*] --> Unread: ingest / reconcile(add)
    Unread --> Read: markRead / handleTap(default) / reconcile(remote read)
    Read --> Unread: markUnread
    Read --> Read: reconcile(stale remote unread) — monotonic, no change
    Unread --> [*]: delete
    Read --> [*]: delete
    note right of Read
      every transition → syncBadge()
      badge == count(readAt == null)
    end note
```

## Click-to-Navigate as a Read + Badge + Engagement Junction

`handleTap` is where accumulation, read state, and badge meet the navigation concern. It looks up the entry (returning `null` for an unknown id, with no side effects), and if the entry is still unread it stamps `readAt` and resyncs the badge — but only when a flip actually occurs. It then returns the preserved deeplink for the app to route, and fires the `opened` engagement event **only** for the default body tap (`actionId == 'default'`); a custom action button navigates but is not an `opened`, and a swipe-dismiss never reaches Dart because the native side filters it. The engagement dispatch is fault-tolerant — a failing report increments `engagementFailures` but never blocks the navigation that triggered it. The engagement transport itself is out of scope here and detailed in [Engagement Reporting and Fault-Tolerant Vendure GraphQL Delivery](15-engagement-reporting-and-fault-tolerant-vendure-graphql-delivery); the click-to-navigate routing surface is introduced in [Building the Profile-Tab Inbox and Click-to-Navigate Deeplinks](5-building-the-profile-tab-inbox-and-click-to-navigate-deeplinks).

Sources: [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L130-L162), [notification_inbox_test.dart](test/notification_inbox_test.dart#L222-L312)

## Wiring the Engine

The engine is assembled in one place. `NotificationInboxService` takes an optional `store` (defaulting to `InMemoryNotificationInboxStore`), an optional `port` (the badge target), and an optional `engagement` reporter (wrapped in a `FaultTolerantEngagementReporter`). `registerNotificationDependencies` wires the same trio onto `getIt`, threading the resolved `NotificationPort` into the inbox so the badge target and the delivery port are one and the same. This is the composition root that the facade `NotificationService` consumes, and it is why attaching an inbox to `showNow` automatically yields accumulation plus a coherent badge with no extra caller wiring.

Sources: [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L42-L49), [notification_service.dart](lib/src/notification_service.dart#L171-L200)

## Where to Go Next

The store seam that this engine writes through — atomic temp-file-plus-rename writes, serialized read-modify-write chains, and corrupt-file recovery — is the subject of [Inbox Persistence Stores: Atomic JSON Writes and Mutation Serialization](16-inbox-persistence-stores-atomic-json-writes-and-mutation-serialization). The deterministic, in-memory adapters that make these guarantees testable in pure Dart (including the badge-recording `InMemoryNotificationAdapter` and the scheduler tick) are covered in [In-Memory Adapters and Deterministic Scheduler Testing](17-in-memory-adapters-and-deterministic-scheduler-testing). To see how the interaction stream that feeds `handleTap` is produced natively and buffered on cold start, continue to [Native-to-Dart Tap Forwarding and Cold-Start Buffering](19-native-to-dart-tap-forwarding-and-cold-start-buffering).