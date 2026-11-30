This page explains the structural backbone of `zuraffa_notifications`: why the codebase is split into **five federated Dart/Flutter packages**, how dependency direction is enforced so the core stays platform-agnostic, and how the **hexagonal (ports-and-adapters)** discipline lets the same notification logic run against a pure-Dart in-memory adapter in tests and against real Kotlin/Swift native engines in production. Everything here is verifiable from the package manifests and source trees; deeper treatments of registration mechanics, the wire protocol, and native engines live on their own pages.

## The Five-Package Federation

The repository is not a single Flutter plugin — it is a **federation of five packages** sharing one repository and one version line. The app-facing package `zuraffa_notifications` (version `7.6.2`) is deliberately **pure Dart**: its manifest declares no Flutter SDK dependency at all, only `http`, `json_annotation`, `zorphy_annotation`, `zuraffa`, and `zuraffa_permissions`. That purity is the architectural keystone — the domain and application logic compile and test under plain `dart test` with no platform binding, no binary messenger, and no native toolchain.

Around that core sit four sibling packages, each pinned at `7.6.1`. The `zuraffa_notifications_platform_interface` package carries the `plugin_platform_interface` token and the MethodChannel protocol. The three platform packages — `_android`, `_ios`, and `_macos` — each declare `flutter.plugin.implements: zuraffa_notifications` in their manifests, which is the pub-side contract that makes them **federated implementations** of the core plugin rather than independent plugins. Flutter's tooling uses that `implements` declaration to discover and register the right native `dartPluginClass` (`ZuraffaNotificationsAndroid`, `ZuraffaNotificationsIOS`, `ZuraffaNotificationsMacOS`) at app startup.

Sources: [pubspec.yaml](pubspec.yaml#L1-L16), [zuraffa_notifications_platform_interface/pubspec.yaml](zuraffa_notifications_platform_interface/pubspec.yaml#L1-L16), [zuraffa_notifications_android/pubspec.yaml](zuraffa_notifications_android/pubspec.yaml#L12-L24), [zuraffa_notifications_ios/pubspec.yaml](zuraffa_notifications_ios/pubspec.yaml#L12-L23), [zuraffa_notifications_macos/pubspec.yaml](zuraffa_notifications_macos/pubspec.yaml#L12-L24)

The following diagram shows the federation and the direction every dependency edge points. Read it as a layered graph: arrows always point **toward** the contract, never away from it.

```mermaid
graph TD
    APP["App / example"] --> CORE
    APP --> MACOS
    APP --> PI
    MACOS --> CORE
    MACOS --> PI
    ANDROID --> PI
    IOS --> PI
    PI --> CORE
    CORE --> Z["zuraffa + zuraffa_permissions"]
    ANDROID -.->|"native: NotificationCompat"| KOTLIN["Kotlin plugin"]
    IOS -.->|"native: UNUserNotificationCenter"| SWIFT["Swift plugin"]
    MACOS -.->|"native: UNUserNotificationCenter"| SWIFT2["Swift plugin"]
```

| Package | Version | Role | Depends on |
|---|---|---|---|
| `zuraffa_notifications` | 7.6.2 | Pure-Dart core: domain ports, entities, `NotificationService`, inbox, DI seam | `zuraffa`, `zuraffa_permissions`, `http`, `json_annotation`, `zorphy_annotation` |
| `zuraffa_notifications_platform_interface` | 7.6.1 | MethodChannel protocol, wire codec, `NotificationPort` bridge | `zuraffa_notifications`, `plugin_platform_interface`, Flutter |
| `zuraffa_notifications_android` | 7.6.1 | Android federated implementation (Kotlin, `NotificationCompat`) | `zuraffa_notifications_platform_interface` |
| `zuraffa_notifications_ios` | 7.6.1 | iOS federated implementation (Swift, `UNUserNotificationCenter`) | `zuraffa_notifications_platform_interface` |
| `zuraffa_notifications_macos` | 7.6.1 | macOS federated implementation (Swift, `UNUserNotificationCenter`) | `zuraffa_notifications` **and** `zuraffa_notifications_platform_interface` |

Sources: [pubspec.yaml](pubspec.yaml#L1-L16), [zuraffa_notifications_android/pubspec.yaml](zuraffa_notifications_android/pubspec.yaml#L1-L24), [zuraffa_notifications_ios/pubspec.yaml](zuraffa_notifications_ios/pubspec.yaml#L1-L23), [zuraffa_notifications_macos/pubspec.yaml](zuraffa_notifications_macos/pubspec.yaml#L20-L24)

## Dependency Direction: The Contract Owns the Edge

The one asymmetry in the federation is intentional and load-bearing: **the platform interface depends on the core**, not the other way around. `zuraffa_notifications_platform_interface` imports `package:zuraffa_notifications/zuraffa_notifications.dart` so its `MethodChannelNotificationAdapter` can implement the core's `NotificationPort` and its wire codec can speak in `PendingNotification` and `NotificationInteraction` types. The core, in turn, knows nothing about any platform package — it never imports the interface package. This inversion is what makes the core independently testable and independently publishable.

The `_macos` package is the only platform package that also depends on the core directly, because its `registerWith()` does more than the others: it calls `setPlatformNotificationPortFactory`, a core-level seam. The Android and iOS packages only touch the platform interface. The table below captures the resulting coupling rules.

| Edge | Direction | Purpose |
|---|---|---|
| `platform_interface → core` | Toward the port | Adapter implements `NotificationPort`; codec uses domain types |
| `android/ios → platform_interface` | Toward the contract | Register the MethodChannel native instance |
| `macos → core + platform_interface` | Toward both | Registers native instance **and** installs the real port factory |
| `core → platform packages` | **Forbidden** | Core stays pure Dart; no reverse edge exists |

Sources: [zuraffa_notifications_platform_interface/pubspec.yaml](zuraffa_notifications_platform_interface/pubspec.yaml#L12-L16), [zuraffa_notifications_macos/pubspec.yaml](zuraffa_notifications_macos/pubspec.yaml#L20-L24), [zuraffa_notifications_macos/lib/zuraffa_notifications_macos.dart](zuraffa_notifications_macos/lib/zuraffa_notifications_macos.dart#L8-L15)

## Hexagonal Ports: The Driving Contract

The hexagonal discipline in this codebase centers on a single **driving port**: the abstract class `NotificationPort` in the domain layer. It declares six operations — `show`, `cancel`, `cancelAll`, `pending`, `delivered`, and `setBadgeCount` — expressed entirely in domain vocabulary (`PendingNotification`, `NotificationImportance`, `NotificationAction`). The `PendingNotification` value object that travels through the port is the **technology-agnostic** description of a notification: caller-chosen idempotent id, title, body, optional subtitle/category/deeplink, payload map, importance, optional epoch-ms `scheduledAt`, and the action rail. Nothing in this contract mentions a MethodChannel, an intent, or a `UNNotificationRequest`.

The v2 surface extends the same port rather than replacing it: `NotificationPortV2 implements NotificationPort`, adding `registerChannel`, `channels`, `emitInteraction`, and `onInteraction` for channels and the user-interaction stream. Because it is a subtyping extension, every existing consumer of `NotificationPort` — including `NotificationService` — keeps working unchanged when handed a v2 adapter.

```mermaid
graph LR
    subgraph Domain["Domain layer (pure Dart)"]
        PORT["NotificationPort<br/>show / cancel / cancelAll<br/>pending / delivered / setBadgeCount"]
        PORT2["NotificationPortV2<br/>+ channels + interaction stream"]
        ENT["PendingNotification<br/>NotificationChannel<br/>NotificationInteraction"]
    end
    subgraph Adapters["Driven adapters (right side)"]
        MEM["InMemoryNotificationAdapter"]
        MEM2["InMemoryNotificationAdapterV2"]
        MC["MethodChannelNotificationAdapter"]
    end
    PORT2 -->|"implements"| PORT
    MEM -->|"implements"| PORT
    MEM2 -->|"implements"| PORT2
    MC -->|"implements"| PORT
    PORT --> ENT
```

Sources: [lib/src/domain/permission/notification_port.dart](lib/src/domain/permission/notification_port.dart#L4-L80), [lib/src/data/v2/notification_port_v2.dart](lib/src/data/v2/notification_port_v2.dart#L68-L91)

## The Adapter Seam: Three Implementations, One Contract

The port has exactly three production-relevant adapters, and the choice between them is a **constructor argument**, never a branch inside the logic. `NotificationService` accepts an optional `NotificationPort` and falls back to `_defaultNotificationPort()`, which returns whatever the platform factory registered — or the in-memory adapter if nothing did. This single fallback expression is the entire runtime selection mechanism.

| Adapter | Package | Implements | Behavior |
|---|---|---|---|
| `InMemoryNotificationAdapter` | core | `NotificationPort` | Pure-Dart scheduler + delivery log; `deliverDue(now)` tick; `deliverable` gate hook; `onDelivered` callback |
| `InMemoryNotificationAdapterV2` | core | `NotificationPortV2` | Everything the in-memory adapter does, plus channel registry and interaction stream |
| `MethodChannelNotificationAdapter` | platform_interface | `NotificationPort` | Bridges every call onto `ZuraffaNotificationsPlatform` via the wire codec |

Sources: [lib/src/notification_service.dart](lib/src/notification_service.dart#L43-L49), [lib/src/data/permission/in_memory_notification_adapter.dart](lib/src/data/permission/in_memory_notification_adapter.dart#L3-L31), [zuraffa_notifications_platform_interface/lib/src/method_channel_notification_adapter.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_notification_adapter.dart#L6-L21)

A second hexagonal seam exists at the persistence edge for the remote request entity: the domain declares the abstract `NotificationRequestRepository` (create/get/getList/delete), and the data layer supplies `DataNotificationRequestRepository`, which implements it by delegating to a `NotificationRequestDataSource`. Both files are marked `GENERATED - DO NOT EDIT` by the zfa/Zorphy CLI — the port/adapter split here is scaffolded, not hand-maintained.

Sources: [lib/src/domain/repositories/notification_request_repository.dart](lib/src/domain/repositories/notification_request_repository.dart#L1-L15), [lib/src/data/repositories/data_notification_request_repository.dart](lib/src/data/repositories/data_notification_request_repository.dart#L1-L38)

## The Registration Cascade

The federation wires itself through a **three-step cascade** that runs when Flutter starts the app. First, the platform package's `registerWith()` sets `ZuraffaNotificationsPlatform.instance` to the MethodChannel client — the token-verified setter from `plugin_platform_interface` ensures only a legitimate platform implementation can claim the slot. Second, the macOS package additionally calls `setPlatformNotificationPortFactory`, installing a closure that mints `MethodChannelNotificationAdapter` on demand. Third, when application code constructs `NotificationService` (or `registerNotificationDependencies` runs), `_defaultNotificationPort()` invokes that factory — or falls back to `InMemoryNotificationAdapter` when no platform package ever registered, which is precisely why the core tests in pure Dart.

```mermaid
sequenceDiagram
    participant Flutter
    participant PlatformPkg as Platform package
    participant PI as ZuraffaNotificationsPlatform
    participant Core as Core (port factory)
    participant App as NotificationService
    Flutter->>PlatformPkg: registerWith()
    PlatformPkg->>PI: instance = MethodChannelZuraffaNotifications()
    Note over PlatformPkg: macOS only:
    PlatformPkg->>Core: setPlatformNotificationPortFactory(...)
    App->>Core: _defaultNotificationPort()
    alt factory registered
        Core-->>App: MethodChannelNotificationAdapter()
    else no platform package
        Core-->>App: InMemoryNotificationAdapter()
    end
```

The Android and iOS entrypoints are minimal — two statements: assign the platform instance and start tap listening. The macOS entrypoint deliberately **omits** `listenForTaps()` because registering a method-call handler requires the Flutter binding to be initialized first; the example app therefore calls it explicitly from `main()` after `WidgetsFlutterBinding.ensureInitialized()`. This asymmetry is a direct consequence of the hexagonal boundary: the port factory can be installed at registration time, but the native→Dart tap channel cannot.

Sources: [zuraffa_notifications_android/lib/zuraffa_notifications_android.dart](zuraffa_notifications_android/lib/zuraffa_notifications_android.dart#L3-L9), [zuraffa_notifications_ios/lib/zuraffa_notifications_ios.dart](zuraffa_notifications_ios/lib/zuraffa_notifications_ios.dart#L3-L9), [zuraffa_notifications_macos/lib/zuraffa_notifications_macos.dart](zuraffa_notifications_macos/lib/zuraffa_notifications_macos.dart#L8-L15), [lib/src/notification_service.dart](lib/src/notification_service.dart#L156-L169), [example/lib/main.dart](example/lib/main.dart#L10-L18)

On the native side of the channel, both the Kotlin plugin (`com.zuraffa.notifications.ZuraffaNotificationsPlugin`) and the Swift plugin (`ZuraffaNotificationsPlugin`) register a `FlutterMethodChannel` under the same name, `zuraffa_notifications`, and mirror the Dart protocol method-for-method. The platform interface's `DefaultZuraffaNotificationsPlatform` acts as the **null object**: before any platform package registers, every operation is a safe no-op, so the app never crashes on an unsupported platform — it simply does nothing.

Sources: [zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L1-L40), [zuraffa_notifications_ios/ios/Classes/SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_ios/ios/Classes/SwiftZuraffaNotificationsPlugin.swift#L1-L30), [zuraffa_notifications_platform_interface/lib/src/notification_platform_interface.dart](zuraffa_notifications_platform_interface/lib/src/notification_platform_interface.dart#L66-L137)

## Why This Topology Matters

The federation delivers three concrete properties. **Testability without a platform**: because the core is pure Dart and the default adapter is in-memory, notification logic tests run under `dart test` with deterministic scheduler ticks. **Native freedom**: platform packages can evolve their Kotlin/Swift engines independently as long as they honor the channel protocol, and new platforms are added as new federated siblings without touching the core. **Consumer simplicity**: an app that depends only on the core gets a working (in-memory) notification stack; an app that adds `_macos`/`_ios`/`_android` gets real OS notifications with zero additional wiring, thanks to the port-factory cascade.

Sources: [lib/zuraffa_notifications.dart](lib/zuraffa_notifications.dart#L1-L13), [README.md](README.md#L57-L91)

## Suggested Reading Progression

Now that the topology and port architecture are clear, continue with the pages that drill into each seam:

- [Dependency Injection and Service Registration](10-dependency-injection-and-service-registration) — how `registerNotificationDependencies` and `setupDependencies` wire the stack onto GetIt.
- [Wire Protocol and Serialization Codec](18-wire-protocol-and-serialization-codec) — the `NotificationWireCodec` that both directions of the MethodChannel speak.
- [Apple Platforms (iOS and macOS): User Notification Center and Delegate Coexistence](20-apple-platforms-ios-and-macos-user-notification-center-and-delegate-coexistence) and [Android Native Engine: Notification Compatibility, Channels, and Remote Input](21-android-native-engine-notification-compatibility-channels-and-remote-input) — the driven adapters' native halves.
- [Notification V2 Port: Channels, Importance, and Interaction Streams](13-notification-v2-port-channels-importance-and-interaction-streams) — the v2 extension of the port in detail.
- [Fleet Mono-Versioning and Pub Registry Resolvability Gate](22-fleet-mono-versioning-and-pub-registry-resolvability-gate) — why all five packages move on one version line.