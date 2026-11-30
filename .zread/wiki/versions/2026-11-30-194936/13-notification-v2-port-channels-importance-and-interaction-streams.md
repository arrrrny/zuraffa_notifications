The Notification V2 port is the **additive extension** of the base `NotificationPort` that introduces three capabilities the v1 surface lacked: named **delivery channels**, a typed **importance** vocabulary, and a first-class **interaction stream** carrying user taps (including quick-reply text) back into Dart. It is defined entirely in pure Dart so notification logic is testable without a platform, while federated platform packages bridge the same concepts over the MethodChannel. This page documents the port's type surface, the in-memory reference adapter, and how interactions flow from the OS into the inbox.

Sources: [notification_port_v2.dart](lib/src/data/v2/notification_port_v2.dart#L1-L123), [notification_port.dart](lib/src/domain/permission/notification_port.dart#L52-L81)

## The V2 Extension Model
`NotificationPortV2` is an **abstract interface that extends the v1 `NotificationPort`** rather than replacing it. This is a deliberate additive design: any adapter that implements V2 automatically satisfies the v1 contract (`show`, `cancel`, `cancelAll`, `pending`, `delivered`, `setBadgeCount`), so existing consumers keep working unchanged. V2 layers four new members on top — `registerChannel`, `channels`, `emitInteraction`, and `onInteraction` — giving the port a channel registry and a bidirectional interaction surface.

The relationship is best understood as a widening hierarchy: the v1 port governs *outbound delivery*, while V2 adds *channel grouping* and an *inbound tap stream*. The reference implementation, `InMemoryNotificationAdapterV2`, extends the v1 `InMemoryNotificationAdapter` and implements `NotificationPortV2`, so it inherits the scheduler/delivery log and adds a channel map plus a listener list.

```mermaid
classDiagram
    class NotificationPort {
        <<abstract>>
        +show(PendingNotification) Future~void~
        +cancel(String) Future~bool~
        +cancelAll() Future~void~
        +pending() Future~List~
        +delivered() Future~List~
        +setBadgeCount(int) Future~void~
    }
    class NotificationPortV2 {
        <<abstract>>
        +registerChannel(NotificationChannel) Future~void~
        +channels() Future~List~
        +emitInteraction(NotificationInteraction) void
        +onInteraction(listener) UnsubscribeFn
    }
    class InMemoryNotificationAdapter {
        +deliveredLog
        +deliverDue(int) Future~int~
    }
    class InMemoryNotificationAdapterV2 {
        +interactions
        +registerChannel(...)
        +emitInteraction(...)
    }
    NotificationPort <|-- NotificationPortV2
    NotificationPort <|-- InMemoryNotificationAdapter
    InMemoryNotificationAdapter <|-- InMemoryNotificationAdapterV2
    NotificationPortV2 <|.. InMemoryNotificationAdapterV2
```

Sources: [notification_port_v2.dart](lib/src/data/v2/notification_port_v2.dart#L68-L122), [in_memory_notification_adapter.dart](lib/src/data/permission/in_memory_notification_adapter.dart#L1-L31)

## Channels: Grouping and Idempotent Registration
A `NotificationChannel` is the delivery grouping primitive — an **Android notification channel** or an **iOS category** in native terms. It carries an `id`, a human-readable `name`, an optional `description`, and an `importance` that the channel registers with (defaulting to `NotificationImportance.default_`). Equality is value-based over `id`, `name`, and `importance`, which makes channel comparison deterministic in tests.

Registration is **idempotent by id**: `registerChannel` writes into a map keyed by channel id, so re-registering the same id *overwrites* rather than appends — the last registration wins. `channels()` returns an unmodifiable snapshot of all registered channels. This mirrors the native contract where channel creation is a no-op if the channel already exists.

| Member | Type | Behavior |
|--------|------|----------|
| `id` | `String` | Stable channel identifier; the map key |
| `name` | `String` | User-visible channel name |
| `description` | `String?` | Optional explanatory text |
| `importance` | `NotificationImportance` | Registered importance; defaults to `default_` |
| `registerChannel` | `Future<void>` | Idempotent upsert by id |
| `channels` | `Future<List<NotificationChannel>>` | Unmodifiable snapshot |

Sources: [notification_port_v2.dart](lib/src/data/v2/notification_port_v2.dart#L35-L105), [notification_v2_test.dart](test/notification_v2_test.dart#L8-L38)

## Importance: The Typed Delivery Vocabulary
`NotificationImportance` is a Zorphy-generated enum with four ordered values: `unspecified`, `low`, `default_`, and `high`. The `default_` member carries a `@JsonValue('default')` annotation because `default` is a reserved word in Dart — the trailing underscore is the language-level escape, while the wire form remains the clean string `default`. Importance appears in two places: on a channel (the importance it registers with) and on a `PendingNotification` (the delivery importance of an individual alert), both defaulting to `default_`.

Because the enum crosses the MethodChannel boundary, the platform interface defines a parallel **`NotificationImportanceWire`** vocabulary that maps the typed enum index to and from stable wire strings (`unspecified`, `low`, `default`, `high`). This keeps the wire contract decoupled from Dart's enum ordering and reserved-word constraints.

| Enum value | Wire string | Notes |
|------------|-------------|-------|
| `unspecified` | `unspecified` | Index 0 |
| `low` | `low` | Index 1; quiet channels |
| `default_` | `default` | Index 2; `@JsonValue('default')` |
| `high` | `high` | Index 3; prominent alerts |

Sources: [notification_importance.dart](lib/src/domain/entities/enums/notification_importance.dart#L1-L13), [notification_platform_interface.dart](zuraffa_notifications_platform_interface/lib/src/notification_platform_interface.dart#L3-L30)

## Interaction Streams: Taps, Actions, and Quick-Reply Text
`NotificationInteraction` is the inbound record the OS delivers when a user touches a notification. It carries the `notificationId`, an `actionId` (`'default'` for a body tap, otherwise the tapped action's id), optional `text` (what the user typed into a text-input quick reply), an optional `deeplink`, and an epoch-ms `timestamp`. The stream itself is a **register-and-emit** model: adapters call `emitInteraction` to push a record (native OS callbacks in production, test simulation in pure Dart), and consumers subscribe via `onInteraction`, which returns an **unsubscribe function**.

The `NotificationAction` entity rides on the notification and defines what buttons the OS presents. When `textInput` is true the action becomes a quick-reply text field, and the typed text surfaces as `NotificationInteraction.text`; `opensApp` distinguishes foreground buttons from background ones. Every tap — body or button — is reported through the stream keyed by the action's `id`.

```mermaid
sequenceDiagram
    participant OS
    participant Adapter as InMemoryAdapterV2
    participant Sub as onInteraction listener
    OS->>Adapter: emitInteraction(interaction)
    Adapter->>Adapter: interactions.add(record)
    loop each listener (snapshot)
        Adapter->>Sub: listener(interaction)
    end
    Note over Sub: unsubscribe() removes listener
```

Sources: [notification_port_v2.dart](lib/src/data/v2/notification_port_v2.dart#L7-L121), [notification_action.dart](lib/src/domain/entities/notification_action/notification_action.dart#L1-L45), [notification_v2_test.dart](test/notification_v2_test.dart#L40-L75)

## The In-Memory V2 Reference Adapter
`InMemoryNotificationAdapterV2` is the pure-Dart reference that implements the full V2 surface for tests. It stores channels in a `Map<String, NotificationChannel>` and listeners in a `List`, and it keeps an ordered `interactions` list for **introspection** — every emitted record is retained so tests can assert on history. `emitInteraction` iterates over a *copy* of the listener list (`List.of(...)`), so a listener that unsubscribes during dispatch does not disturb the current broadcast. `onInteraction` returns a closure that removes the listener, giving callers a clean teardown handle.

Because it extends the v1 in-memory adapter, the V2 adapter still delivers immediate notifications straight to the log and holds scheduled ones pending until `deliverDue(now)` ticks — the v1 surface is fully preserved, which the test suite verifies by driving a permission-gated `NotificationService` through the V2 adapter.

Sources: [notification_port_v2.dart](lib/src/data/v2/notification_port_v2.dart#L88-L122), [notification_v2_test.dart](test/notification_v2_test.dart#L77-L107)

## Bridging to the OS: Wire Codec and Tap Forwarding
On a real device the V2 concepts cross the MethodChannel. `registerChannel` is forwarded as a channel map (`id`, `name`, `description?`, `importance`) to native, where it becomes an Android channel or iOS category. Inbound taps arrive as native `onNotificationTap` invocations; `MethodChannelZuraffaNotifications.listenForTaps()` installs the handler, parses each payload through `NotificationWireCodec.tapFromMap` (supplying the timestamp deterministically), and pushes the resulting `NotificationInteraction` onto a broadcast `taps` stream. After wiring the handler it calls `tapsReady` so native can flush any **cold-start buffered tap** (Android holds the launcher intent until Dart is live).

The codec's `tapFromMap` normalizes the raw native map: a missing `actionId` defaults to `'default'`, and `deeplink`/`text` are preserved as nullable strings. This is the single point where the native tap shape becomes the typed Dart interaction the inbox consumes.

| Direction | Method | Payload | Result |
|-----------|--------|---------|--------|
| Dart → native | `registerChannel` | channel map | `null` |
| Native → Dart | `onNotificationTap` | tap map (id, actionId?, deeplink?, text?) | parsed `NotificationInteraction` |
| Dart → native | `tapsReady` | none | cold-start flush |

Sources: [method_channel_zuraffa_notifications.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_zuraffa_notifications.dart#L56-L103), [notification_wire_codec.dart](zuraffa_notifications_platform_interface/lib/src/notification_wire_codec.dart#L92-L109), [notification_platform_interface.dart](zuraffa_notifications_platform_interface/lib/src/notification_platform_interface.dart#L50-L65)

## Where the Stream Lands: Inbox Tap Routing
The interaction stream is the front door for click-to-navigate. `NotificationService.handleTap` delegates to the inbox, which looks up the entry, marks it read (resyncing the badge), and — **only for the `'default'` body action** — fires an `opened` engagement event. A custom action button is deliberately *not* counted as an `opened`, and unknown ids return `null` without side effects. This keeps engagement semantics precise: the stream carries every tap, but only body taps constitute an "open."

Sources: [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L135-L162), [notification_service.dart](lib/src/notification_service.dart#L139-L145)

## Where to Go Next
Having established the V2 port's channels, importance, and interaction stream, continue with the pages that build on and surround it:

- [Notification Service Facade and Permission Gating](12-notification-service-facade-and-permission-gating) — the v1 surface V2 extends and the permission gate every flow passes through.
- [Inbox Accumulation, Monotonic Read-State Reconciliation, and Badge Synchronization](14-inbox-accumulation-monotonic-read-state-reconciliation-and-badge-synchronization) — what happens to an interaction after `handleTap`.
- [Wire Protocol and Serialization Codec](18-wire-protocol-and-serialization-codec) — the full codec that carries channels and taps across the MethodChannel.
- [Native-to-Dart Tap Forwarding and Cold-Start Buffering](19-native-to-dart-tap-forwarding-and-cold-start-buffering) — the native side of the interaction stream.
- [In-Memory Adapters and Deterministic Scheduler Testing](17-in-memory-adapters-and-deterministic-scheduler-testing) — the testing seams the V2 adapter plugs into.