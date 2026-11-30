Every notification this package delivers crosses a boundary: a Flutter `MethodChannel` separates the pure-Dart domain layer from Kotlin and Swift native engines. This page documents the **wire contract** that governs that crossing — the single serialization codec that shapes every payload in both directions, the shared method vocabulary all three platforms speak, and the defensive parsing rules that keep the boundary robust. By the end you will understand exactly how a `PendingNotification` becomes a native post, and how a native tap becomes a typed `NotificationInteraction`.

## The Single Source of Truth

The wire shape is defined in exactly one place: `NotificationWireCodec`, an `abstract final class` of static methods deliberately kept **free of Flutter imports**. This is an architectural decision with a concrete payoff — the wire contract is verifiable with plain Dart tooling, while the method-channel classes remain thin delegates over it. The codec owns three transformations: building the `showNotification` map from a `PendingNotification`, parsing pending/delivered maps back into `PendingNotification`, and parsing native tap payloads into `NotificationInteraction`.

Sources: [notification_wire_codec.dart](zuraffa_notifications_platform_interface/lib/src/notification_wire_codec.dart#L5-L20)

Because the codec is pure, the same logic is exercised two ways: directly in `wire_codec_test.dart` (importing the codec file) and indirectly through the real adapter over a mock binary messenger in `actions_wire_test.dart`. This dual coverage means the contract is tested both in isolation and in its actual transport context.

Sources: [wire_codec_test.dart](zuraffa_notifications_platform_interface/test/wire_codec_test.dart#L1-L4), [actions_wire_test.dart](zuraffa_notifications_platform_interface/test/actions_wire_test.dart#L1-L17)

## The Shared Channel and Method Vocabulary

Before examining any payload, understand the transport envelope. All three platforms converge on one channel name — the string literal `zuraffa_notifications` — declared on the Dart client, the Android `CHANNEL_NAME` constant, and the iOS `channelName` constant. The wire vocabulary is a fixed set of method names, each with a defined argument shape and return type, documented once on the platform interface and honored verbatim by the native handlers.

Sources: [method_channel_zuraffa_notifications.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_zuraffa_notifications.dart#L12-L19), [notification_platform_interface.dart](zuraffa_notifications_platform_interface/lib/src/notification_platform_interface.dart#L43-L65)

The following diagram shows the direction of each method. Read it as a contract map: solid arrows are Dart→native invocations, the dashed arrow is the sole native→Dart callback.

```mermaid
flowchart LR
    Dart["Dart client<br/>MethodChannelZuraffaNotifications"]
    Native["Native engine<br/>Kotlin / Swift"]

    Dart -->|"showNotification (map)"| Native
    Dart -->|"cancelNotification (id) → bool"| Native
    Dart -->|"cancelAllNotifications"| Native
    Dart -->|"getPendingNotifications → List"| Native
    Dart -->|"getDeliveredNotifications → List"| Native
    Dart -->|"registerChannel (map)"| Native
    Dart -->|"setBadgeCount (int)"| Native
    Dart -->|"tapsReady"| Native
    Native -.->|"onNotificationTap (map)"| Dart
```

The complete method-to-argument-to-result table below is the authoritative reference. Note that `onNotificationTap` is the only inbound method, and `tapsReady` is the handshake that tells native the Dart handler is live.

| Method | Direction | Arguments | Result |
| --- | --- | --- | --- |
| `showNotification` | Dart → native | notification map | `null` |
| `cancelNotification` | Dart → native | `String id` | `bool` |
| `cancelAllNotifications` | Dart → native | none | `null` |
| `getPendingNotifications` | Dart → native | none | `List<Map>` |
| `getDeliveredNotifications` | Dart → native | none | `List<Map>` |
| `registerChannel` | Dart → native | channel map | `null` |
| `setBadgeCount` | Dart → native | `int count` | `null` |
| `tapsReady` | Dart → native | none | `null` |
| `onNotificationTap` | native → Dart | tap map | `null` |

Sources: [notification_platform_interface.dart](zuraffa_notifications_platform_interface/lib/src/notification_platform_interface.dart#L45-L65), [method_channel_zuraffa_notifications.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_zuraffa_notifications.dart#L16-L67)

## Serialization Outbound: `toWireMap`

The outbound transform, `toWireMap`, converts a `PendingNotification` into the map native expects. Its defining characteristic is **conditional inclusion**: required fields (`id`, `title`, `body`, `importance`) are always present, while optional fields (`subtitle`, `category`, `deeplink`, `payload`, `scheduledAt`, `actions`) appear only when meaningful. A plain notification therefore produces a minimal map — the `actions` key is entirely absent rather than an empty list, a guarantee the tests assert explicitly.

Sources: [notification_wire_codec.dart](zuraffa_notifications_platform_interface/lib/src/notification_wire_codec.dart#L22-L41), [wire_codec_test.dart](zuraffa_notifications_platform_interface/test/wire_codec_test.dart#L46-L53)

The `importance` field is not passed as its Dart enum index but translated to a stable wire string via `NotificationImportanceWire.fromIndex`. This indirection decouples the wire vocabulary from the enum's declaration order, so reordering the Dart enum cannot silently corrupt the native contract.

Sources: [notification_wire_codec.dart](zuraffa_notifications_platform_interface/lib/src/notification_wire_codec.dart#L31-L33)

## The Importance Wire Vocabulary

Importance is the one field requiring a bidirectional numeric↔string mapping, and it lives in `NotificationImportanceWire`. The critical subtlety is the naming asymmetry: the Dart enum's third value is `default_` (to avoid the reserved word) carrying `@JsonValue('default')`, and the wire string for that tier is `'default'` — not `'standard'`. Both `fromIndex` and `toIndex` default to the standard tier for any unrecognized input, making the mapping total and forward-compatible.

Sources: [notification_platform_interface.dart](zuraffa_notifications_platform_interface/lib/src/notification_platform_interface.dart#L3-L41), [notification_importance.dart](lib/src/domain/entities/enums/notification_importance.dart#L6-L12)

| Enum index | Dart enum | Wire string |
| --- | --- | --- |
| 0 | `unspecified` | `unspecified` |
| 1 | `low` | `low` |
| 2 | `default_` | `default` |
| 3 | `high` | `high` |
| (fallback) | `default_` | `default` |

## Nested Codec: Actions on the Wire

Actions ride **inside** the notification map rather than as a separate call. When `actions` is non-empty, `toWireMap` maps each `NotificationAction` through the private `_actionToWireMap`, which always emits `id`, `title`, `opensApp`, and `textInput`, and includes `placeholder` only when set. The corresponding `actionFromMap` reverses this with defensive coercion — every field is stringified with a fallback, and booleans use strict `== true` so a missing key becomes `false` rather than throwing.

Sources: [notification_wire_codec.dart](zuraffa_notifications_platform_interface/lib/src/notification_wire_codec.dart#L36-L63)

The `NotificationAction` domain model confirms why these four fields matter: `opensApp` distinguishes foreground from background actions, and `textInput` promotes the button into an OS quick-reply field whose typed text later returns through the tap stream. The wire codec is the faithful carrier of both flags.

Sources: [notification_action.dart](lib/src/domain/entities/notification_action/notification_action.dart#L7-L31)

## Serialization Inbound: `fromWireMap`

The inbound transform, `fromWireMap`, reconstructs a `PendingNotification` from a pending/delivered map. It mirrors `toWireMap`'s optionality but adds **layered type guards** for robustness against imperfect native data. The `payload` is accepted only when it `is Map` (otherwise an empty map), `scheduledAt` only when it `is int` (otherwise null), and the `actions` list comprehension silently skips any non-map entry — a garbage string or stray integer in the list is dropped rather than crashing the parse.

Sources: [notification_wire_codec.dart](zuraffa_notifications_platform_interface/lib/src/notification_wire_codec.dart#L67-L90), [wire_codec_test.dart](zuraffa_notifications_platform_interface/test/wire_codec_test.dart#L90-L105)

This defensive posture is verified by a dedicated test that feeds a mixed list of a valid action map, a raw string, and an integer, then asserts exactly one action survives. The round-trip test additionally confirms field-by-field fidelity across every attribute including `importance` and `scheduledAt`, since `PendingNotification` intentionally has no value equality.

Sources: [wire_codec_test.dart](zuraffa_notifications_platform_interface/test/wire_codec_test.dart#L56-L88)

## Native → Dart: The Tap Payload

The final transform, `tapFromMap`, parses the `onNotificationTap` arguments into a `NotificationInteraction`. Two design choices stand out. First, it **normalizes the raw key type** by rebuilding the map with stringified keys, since native maps arrive as `Map<Object?, Object?>`. Second, `timestampMillis` is a required caller-supplied parameter rather than read internally — this keeps the codec deterministic in tests while the production caller injects `DateTime.now().millisecondsSinceEpoch`.

Sources: [notification_wire_codec.dart](zuraffa_notifications_platform_interface/lib/src/notification_wire_codec.dart#L92-L109), [method_channel_zuraffa_notifications.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_zuraffa_notifications.dart#L85-L98)

The tap contract has a precise rule for `actionId` and `text`: a plain body tap defaults `actionId` to `'default'` with `text` null, while a text-input action carries the typed string — including an **empty string**, which is preserved distinctly from null. Both native engines honor this: Android's `extractTap` reads the RemoteInput char sequence, and Swift attaches `userText` only for `UNTextInputNotificationActionResponse`.

Sources: [notification_port_v2.dart](lib/src/data/v2/notification_port_v2.dart#L8-L33), [wire_codec_test.dart](zuraffa_notifications_platform_interface/test/wire_codec_test.dart#L120-L155)

| Tap kind | `actionId` | `text` |
| --- | --- | --- |
| Plain body tap | `'default'` | `null` |
| Plain action button | action's `id` | `null` |
| Text-input reply | action's `id` | typed string (may be `''`) |

Sources: [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L201-L213), [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_ios/ios/Classes/SwiftZuraffaNotificationsPlugin.swift#L403-L414)

## End-to-End Flow

The diagram below traces a single notification's full lifecycle across the wire. The prerequisite is the vocabulary above: the codec sits at the center, the adapter and method-channel client are thin wrappers, and native engines are the far endpoints.

```mermaid
sequenceDiagram
    participant App
    participant Adapter as MethodChannelNotificationAdapter
    participant Codec as NotificationWireCodec
    participant Client as MethodChannelZuraffaNotifications
    participant Native as Native engine

    App->>Adapter: show(PendingNotification)
    Adapter->>Codec: toWireMap(notification)
    Codec-->>Adapter: wire map
    Adapter->>Client: showNotification(map)
    Client->>Native: invokeMethod("showNotification")
    Note over Native: user taps (text-input)
    Native->>Client: onNotificationTap(tap map)
    Client->>Codec: tapFromMap(args, timestamp)
    Codec-->>Client: NotificationInteraction
    Client-->>App: taps stream emits
```

The `MethodChannelNotificationAdapter` is the seam that connects this wire layer to the hexagonal port architecture — it implements `NotificationPort`, delegating `show` to `toWireMap` and `pending`/`delivered` to `fromWireMap`, so the rest of the app never touches a raw map.

Sources: [method_channel_notification_adapter.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_notification_adapter.dart#L16-L53)

## Design Principles Summary

The codec embodies four deliberate principles that together make the boundary safe. **Single source of truth** — one pure-Dart class defines the shape, eliminating drift between serialization and parsing. **Conditional inclusion** — optional fields vanish rather than serialize as null, keeping payloads minimal and native parsing simple. **Defensive inbound parsing** — type guards and silent skips tolerate imperfect native data. **Deterministic timestamps** — the caller supplies time, keeping the codec testable.

Sources: [notification_wire_codec.dart](zuraffa_notifications_platform_interface/lib/src/notification_wire_codec.dart#L5-L20)

## Where to Go Next

Having established the wire contract, continue into the runtime behavior of the inbound tap path — buffering, cold-start flushing, and the `tapsReady` handshake — in [Native-to-Dart Tap Forwarding and Cold-Start Buffering](19-native-to-dart-tap-forwarding-and-cold-start-buffering). For the native halves that honor this protocol, see [Apple Platforms (iOS and macOS): User Notification Center and Delegate Coexistence](20-apple-platforms-ios-and-macos-user-notification-center-and-delegate-coexistence) and [Android Native Engine: Notification Compatibility, Channels, and Remote Input](21-android-native-engine-notification-compatibility-channels-and-remote-input). To understand how the adapter plugs into the port system, revisit [Federated Package Topology and Hexagonal Port Architecture](9-federated-package-topology-and-hexagonal-port-architecture) and [Dependency Injection and Service Registration](10-dependency-injection-and-service-registration).