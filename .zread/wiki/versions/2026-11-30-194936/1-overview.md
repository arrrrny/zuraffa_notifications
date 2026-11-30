Welcome to **zuraffa_notifications** — a typed, cross-platform local-notification package for the Zuraffa ecosystem. This page is your map of the whole system: what problem the package solves, how its pieces fit together, and where to go next. It deliberately stays at the "what and why" level; the "how" lives in the workflow and deep-dive pages linked at the bottom.

Sources: [README.md](README.md#L1-L7), [pubspec.yaml](pubspec.yaml#L1-L6)

## What This Package Does

At its core, the package turns a simple Dart call into a real OS notification — and then keeps a tidy record of it. When you call `showNow`, the notification is delivered by the operating system *and* accumulated into a **profile-tab inbox**: it keeps its deeplink, tracks read/unread, drives the iOS/Android badge count, and reports the engagement event back to a Vendure backend. Scheduled notifications work the same way, firing at a later epoch-millisecond time instead of immediately.

The design goal is **testability without a device**. Until a real platform package registers itself, the package runs entirely in pure Dart with an in-memory adapter that records every delivery — so your notification logic is testable with `flutter test` and no simulator. On a real device, a federated sibling package (Android, iOS, or macOS) plugs in and routes the same calls to native code.

Sources: [README.md](README.md#L1-L29), [lib/src/notification_service.dart](lib/src/notification_service.dart#L17-L30), [lib/src/data/permission/in_memory_notification_adapter.dart](lib/src/data/permission/in_memory_notification_adapter.dart#L1-L11)

## Architecture at a Glance

The system is built on a **port-and-adapter (hexagonal)** pattern. Your app talks only to `NotificationService`, a small facade that gates every delivery behind the notifications permission. The service delegates the actual OS work to a `NotificationPort` — a technology-agnostic contract. Two kinds of things implement that contract: a pure-Dart in-memory adapter (the default, for tests) and a `MethodChannelNotificationAdapter` that bridges to native code on a real device.

The diagram below shows the full request path. Read it top-down: your app calls the service, the service either records into the inbox or forwards through the port, and the port either stays in Dart or crosses the MethodChannel into a native engine.

```mermaid
graph TD
    App[Your Flutter App] --> Service[NotificationService<br/>permission gate + facade]
    Service -->|delivered notifications| Inbox[NotificationInboxService<br/>profile-tab inbox]
    Service -->|show / cancel / badge| Port[NotificationPort<br/>the contract]
    Inbox --> Store[NotificationInboxStore<br/>in-memory or JSON file]
    Inbox -->|engagement events| Engage[Engagement Reporter<br/>Vendure GraphQL]
    Inbox -->|unread count| Port
    Port --> Memory[InMemoryNotificationAdapter<br/>pure-Dart default]
    Port --> Bridge[MethodChannelNotificationAdapter<br/>real-device bridge]
    Bridge --> Platform[ZuraffaNotificationsPlatform<br/>MethodChannel protocol]
    Platform --> Android[Android · Kotlin]
    Platform --> iOS[iOS · Swift]
    Platform --> macOS[macOS · Swift]
```

The two branches from `NotificationPort` are the heart of the design: the **left branch** is what runs in tests and CI, the **right branch** is what runs on a phone or desktop. Because both satisfy the same contract, the rest of the system never needs to know which one is active.

Sources: [lib/src/notification_service.dart](lib/src/notification_service.dart#L31-L91), [lib/src/domain/permission/notification_port.dart](lib/src/domain/permission/notification_port.dart#L52-L80), [zuraffa_notifications_platform_interface/lib/src/method_channel_notification_adapter.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_notification_adapter.dart#L16-L54)

## Federated Package Topology

The repository is a **mono-repo of five coordinated packages**. The core package holds all the Dart logic; a platform-interface package defines the wire protocol; and three sibling packages carry the real native engines. This is the standard Flutter federated-plugin layout, and it is what lets the same Dart API drive Kotlin on Android and Swift on Apple platforms.

| Package | Responsibility | Native Language |
|---------|----------------|-----------------|
| `zuraffa_notifications` | Core: service facade, inbox engine, domain entities, in-memory adapter | Dart |
| `zuraffa_notifications_platform_interface` | MethodChannel protocol, wire codec, tap stream | Dart |
| `zuraffa_notifications_android` | NotificationCompat, channels, RemoteInput quick replies | Kotlin |
| `zuraffa_notifications_ios` | UNUserNotificationCenter, categories, badge | Swift |
| `zuraffa_notifications_macos` | UNUserNotificationCenter via AppKit, dock badge | Swift |

Each native package is tiny by design: its `registerWith()` simply installs the shared `MethodChannelZuraffaNotifications` as the active platform instance, which is the seam the core package's default port factory looks for at startup.

Sources: [README.md](README.md#L71-L91), [zuraffa_notifications_android/lib/zuraffa_notifications_android.dart](zuraffa_notifications_android/lib/zuraffa_notifications_android.dart#L1-L10), [zuraffa_notifications_ios/lib/zuraffa_notifications_ios.dart](zuraffa_notifications_ios/lib/zuraffa_notifications_ios.dart#L1-L10), [zuraffa_notifications_macos/lib/zuraffa_notifications_macos.dart](zuraffa_notifications_macos/lib/zuraffa_notifications_macos.dart#L1-L17)

## The Core Types You Will Meet

Six concepts cover almost everything you will touch. Learn these and the rest of the documentation reads like a natural extension.

| Type | What It Is | Why You Care |
|------|-----------|--------------|
| `NotificationService` | The app-facing entry point | The permission gate plus `showNow` / `showScheduled` / `handleTap` |
| `NotificationPort` | The contract every adapter implements | Lets you swap the in-memory default for a real OS engine |
| `PendingNotification` | A notification prepared for delivery | The data object you hand to `showNow` |
| `NotificationInboxService` | The profile-tab engine | Accumulates entries, tracks read/unread, returns deeplinks on tap |
| `NotificationInboxStore` | The persistence seam | In-memory by default; JSON-file or your own store for restarts |
| `NotificationEngagementReporter` | The backend-reporting seam | Ships `opened` / `read` / `read_all` events to Vendure |

A seventh type, `NotificationAction`, adds interactivity: action buttons and OS quick-reply text inputs that ride along with a notification and come back on the tap stream.

Sources: [lib/zuraffa_notifications.dart](lib/zuraffa_notifications.dart#L15-L31), [lib/src/notification_service.dart](lib/src/notification_service.dart#L31-L145), [lib/src/data/inbox/notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L27-L73), [lib/src/domain/entities/notification_action/notification_action.dart](lib/src/domain/entities/notification_action/notification_action.dart#L1-L31)

## Project Structure

The repository is organized so the public surface is small and the internals are layered. The `lib/src` tree separates **domain** (entities and contracts), **data** (adapters and services), and **di** (dependency wiring); the sibling `zuraffa_notifications_*` folders are the federated native packages.

```text
zuraffa_notifications/
├── lib/
│   ├── zuraffa_notifications.dart        # public exports (the API surface)
│   └── src/
│       ├── notification_service.dart     # NotificationService facade
│       ├── domain/                       # entities + NotificationPort contract
│       ├── data/                         # inbox, engagement, v2 port, in-memory adapter
│       └── di/                           # GetIt registration (generated + hand-written)
├── zuraffa_notifications_platform_interface/  # MethodChannel protocol + wire codec
├── zuraffa_notifications_android/        # Kotlin native engine
├── zuraffa_notifications_ios/            # Swift native engine
├── zuraffa_notifications_macos/          # Swift native engine
├── example/                              # runnable Flutter demo app
└── test/                                 # pure-Dart + concurrency-controlled tests
```

The `lib/zuraffa_notifications.dart` barrel file is the single source of truth for what is public: it re-exports the port, the in-memory adapter, the inbox trio, the v2 surface, and the service. If a symbol is not exported there, it is an internal detail.

Sources: [lib/zuraffa_notifications.dart](lib/zuraffa_notifications.dart#L1-L32), [lib/src/di/index.dart](lib/src/di/index.dart#L1-L15), [example/lib/main.dart](example/lib/main.dart#L10-L23)

## How the Pieces Cooperate

To make the static picture concrete, trace a single "send now" call. The service first asks the permission service whether notifications are allowed; if not, it returns `false` and sends nothing. If allowed, it builds a `PendingNotification`, hands it to the port for OS delivery, and — when an inbox is attached — ingests the same object so it appears in the profile tab as a new unread entry. The badge is then resynced from the unread count.

A user tap flows the opposite direction. The native engine fires `onNotificationTap`, which the platform interface decodes into a `NotificationInteraction` and pushes onto a broadcast `taps` stream. Routing that interaction into `inbox.handleTap` marks the entry read, resyncs the badge, fires an `opened` engagement event (only for the default body tap), and returns the preserved deeplink for your app to navigate to.

Sources: [lib/src/notification_service.dart](lib/src/notification_service.dart#L54-L125), [lib/src/data/inbox/notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L142-L162), [zuraffa_notifications_platform_interface/lib/src/method_channel_zuraffa_notifications.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_zuraffa_notifications.dart#L69-L103)

## Where to Go Next

The catalog is sequenced to take you from zero to a working, verified integration. Follow it in order:

1. **[Quick Start](2-quick-start)** — install the package and send your first notification in minutes.
2. **[Requesting Permissions and Sending Immediate or Scheduled Alerts](3-requesting-permissions-and-sending-immediate-or-scheduled-alerts)** — the permission gate and the two delivery paths in detail.
3. **[Adding Action Buttons and OS Quick-Reply Text Inputs](4-adding-action-buttons-and-os-quick-reply-text-inputs)** — interactive notifications and typed replies.
4. **[Building the Profile-Tab Inbox and Click-to-Navigate Deeplinks](5-building-the-profile-tab-inbox-and-click-to-navigate-deeplinks)** — the inbox engine and tap routing.

Once the workflows are comfortable, the **Deep Dive** section explains *why* the system is shaped this way — starting with [Federated Package Topology and Hexagonal Port Architecture](9-federated-package-topology-and-hexagonal-port-architecture) and [Dependency Injection and Service Registration](10-dependency-injection-and-service-registration). To verify your work locally, see [Running the Cross-Platform Example Application](6-running-the-cross-platform-example-application) and [Local CI Execution and Pre-Publish Compile Verification](7-local-ci-execution-and-pre-publish-compile-verification).