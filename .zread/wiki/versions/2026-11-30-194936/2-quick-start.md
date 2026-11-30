This page takes you from an empty Flutter app to a real OS notification that lands in an in-app inbox, carries a deeplink, and navigates when tapped. It covers installation, the one-time native registration in `main()`, the four service calls you will actually use, and how to confirm the whole chain works before you build UI on top of it. Everything here is verified against the checked-in source; deeper mechanics live on their own pages and are linked where they belong.

## What You Need

The core package is **pure Dart** — `zuraffa_notifications` declares no Flutter dependency, only `http`, `json_annotation`, `zorphy_annotation`, `zuraffa`, and `zuraffa_permissions`, against Dart SDK `^3.11.0`. The Flutter-side bridge lives in the separate `zuraffa_notifications_platform_interface` package, which requires Flutter `>=3.41.0`. In practice this means your app needs a Dart 3.11+ / Flutter 3.41+ toolchain, and the notification permission service from the same family (`zuraffa_permissions`) is a hard requirement because every send is permission-gated.

Sources: [pubspec.yaml](pubspec.yaml#L8-L16), [zuraffa_notifications_platform_interface/pubspec.yaml](zuraffa_notifications_platform_interface/pubspec.yaml#L8-L16)

| Requirement | Constraint | Where it comes from |
| --- | --- | --- |
| Dart SDK | `^3.11.0` | core package |
| Flutter SDK | `>=3.41.0` | platform interface + each native package |
| Permission gate | `zuraffa_permissions: ^7.6.1` | `NotificationService.permissions` |
| Native implementation | one federated package per target OS | see the table below |

Sources: [pubspec.yaml](pubspec.yaml#L8-L16), [zuraffa_notifications_macos/pubspec.yaml](zuraffa_notifications_macos/pubspec.yaml#L8-L18)

## How the Pieces Fit

Before the code, the shape of the runtime: your app talks to exactly one class, `NotificationService`. That class owns a **NotificationPort** (the technology-agnostic show/cancel/pending/badge contract) and an optional **NotificationInboxService**. Which port is real depends on whether a federated platform package registered itself at startup — if none did, you silently get the in-memory adapter, which is precisely what makes the package testable in pure Dart.

```mermaid
flowchart TD
    App["Your app code"] --> Svc["NotificationService<br/>ensurePermission / showNow / showScheduled"]
    Svc -->|"permission gate"| Perm["PermissionService<br/>(zuraffa_permissions)"]
    Svc --> Port["NotificationPort"]
    Svc --> Inbox["NotificationInboxService<br/>(optional)"]
    Inbox --> Store["NotificationInboxStore<br/>in-memory (default) or JSON file"]
    Inbox -->|"unread count"| Port
    Port -->|"no platform package yet"| Mem["InMemoryNotificationAdapter"]
    Port -->|"platform package registered"| MCA["MethodChannelNotificationAdapter"]
    MCA --> Native["zuraffa_notifications_macos / _ios / _android"]
    Native --> OS["UNUserNotificationCenter / NotificationCompat"]
    Native -->|"onNotificationTap"| Taps["MethodChannelZuraffaNotifications.taps"]
    Taps --> Inbox
```

Sources: [lib/src/notification_service.dart](lib/src/notification_service.dart#L31-L49), [lib/src/data/permission/in_memory_notification_adapter.dart](lib/src/data/permission/in_memory_notification_adapter.dart#L5-L31), [zuraffa_notifications_platform_interface/lib/src/method_channel_notification_adapter.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_notification_adapter.dart#L6-L21)

## Step 1 — Add the Dependencies

Add the core package plus the native package for each platform you ship. The native packages are **federated siblings** that declare `implements: zuraffa_notifications` in their pubspec, so Flutter's plugin tooling wires them without any extra configuration from you.

| Target platform | Package to add | Native engine |
| --- | --- | --- |
| macOS | `zuraffa_notifications_macos` | Swift, `UNUserNotificationCenter` |
| iOS | `zuraffa_notifications_ios` | Swift, `UNUserNotificationCenter` |
| Android | `zuraffa_notifications_android` | Kotlin, `NotificationCompat` |

Sources: [zuraffa_notifications_macos/pubspec.yaml](zuraffa_notifications_macos/pubspec.yaml#L12-L18), [zuraffa_notifications_ios/pubspec.yaml](zuraffa_notifications_ios/pubspec.yaml#L12-L18), [zuraffa_notifications_android/pubspec.yaml](zuraffa_notifications_android/pubspec.yaml#L12-L19)

```yaml
dependencies:
  zuraffa_notifications: ^7.6.1
  zuraffa_permissions: ^7.6.1
  zuraffa_notifications_platform_interface: ^7.6.1
  zuraffa_notifications_macos: ^7.6.1   # keep the ones you ship
```

The checked-in example app pins exactly this set for macOS, and adds `zuraffa_permissions_macos` alongside it — mirror that if you are starting from the example.

Sources: [example/pubspec.yaml](example/pubspec.yaml#L9-L18)

## Step 2 — Register the Native Stack in `main()`

This is the one step with a strict ordering rule. `registerWith()` installs the platform MethodChannel implementation and hands the service its real port factory, but **tap forwarding must be wired after `WidgetsFlutterBinding.ensureInitialized()`** — calling it during plugin registration throws because the binary messenger is not yet available. macOS therefore does *not* call `listenForTaps()` for you; iOS and Android do it inside their own `registerWith()`.

```dart
import 'package:flutter/material.dart';
import 'package:zuraffa_notifications/zuraffa_notifications.dart';
import 'package:zuraffa_notifications_macos/zuraffa_notifications_macos.dart';
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  ZuraffaNotificationsMacOS.registerWith();          // native + port factory
  MethodChannelZuraffaNotifications.listenForTaps(); // after the binding
  runApp(const MyApp());
}
```

Sources: [example/lib/main.dart](example/lib/main.dart#L10-L23), [zuraffa_notifications_macos/lib/zuraffa_notifications_macos.dart](zuraffa_notifications_macos/lib/zuraffa_notifications_macos.dart#L8-L16), [zuraffa_notifications_platform_interface/lib/src/method_channel_zuraffa_notifications.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_zuraffa_notifications.dart#L79-L103)

If you skip this step nothing crashes — you just get `InMemoryNotificationAdapter`, which records deliveries in memory and shows nothing on screen. That fallback is intentional, not a bug.

Sources: [lib/src/notification_service.dart](lib/src/notification_service.dart#L156-L169)

## Step 3 — Construct the Service

The constructor takes everything as optional: omit `port` and the platform factory decides, omit `permissions` and you get a default `PermissionService()`, omit `inbox` and notifications are delivered without any inbox bookkeeping.

```dart
final notifications = NotificationService(
  inbox: NotificationInboxService(), // add this to accumulate entries
);
```

Sources: [lib/src/notification_service.dart](lib/src/notification_service.dart#L43-L49), [lib/src/data/inbox/notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L42-L49)

In an app that already uses `GetIt`, the same stack registers itself in one call — `registerNotificationDependencies` wires the port, the inbox (constructed with that port so the badge count has a target), and the service.

Sources: [lib/src/notification_service.dart](lib/src/notification_service.dart#L171-L200)

## Step 4 — Ask Permission and Send Your First Notification

`ensurePermission()` requests the `notifications` permission when it is undetermined and resolves to a plain `bool`: `true` for `granted` or `limited`, `false` when permanently denied — the return value is your signal to route the user to settings. `showNow` calls that gate itself and returns `false` instead of throwing when delivery is not allowed, so a blocked send is a value you branch on, never an exception.

```dart
if (await notifications.ensurePermission()) {
  final sent = await notifications.showNow(
    id: 'order-42',
    title: 'Order shipped',
    body: 'Track it',
    deeplink: 'app://orders/42',
  );
}
```

`id` is caller-chosen and idempotent — showing the same id again overwrites the pending notification rather than duplicating it. When an inbox is attached, an immediate notification is ingested on the spot, which is what makes it appear in the profile tab and bump the badge.

Sources: [lib/src/notification_service.dart](lib/src/notification_service.dart#L51-L91), [lib/src/domain/permission/notification_port.dart](lib/src/domain/permission/notification_port.dart#L4-L23)

## Step 5 — Schedule One for Later

Scheduling is the same call with `scheduledAt` expressed as **epoch milliseconds**. Note the deliberate asymmetry: scheduled notifications are *not* ingested into the inbox at schedule time, because the inbox and badge track deliveries — an entry appears when the notification actually reaches the user, not days early.

```dart
final at = DateTime.now().add(const Duration(seconds: 5));
await notifications.showScheduled(
  id: 'reminder-1',
  title: 'Scheduled',
  body: 'Fires in 5s',
  scheduledAt: at.millisecondsSinceEpoch,
);
```

Sources: [lib/src/notification_service.dart](lib/src/notification_service.dart#L93-L125), [example/lib/main.dart](example/lib/main.dart#L89-L99)

## Step 6 — Route Taps to a Deeplink

Native taps arrive on a broadcast stream. Subscribe once, hand each interaction to the inbox, and navigate to whatever deeplink comes back — `handleTap` marks the entry read, resyncs the badge, reports the engagement event, and returns `null` for an unknown id or when there is no inbox.

```dart
MethodChannelZuraffaNotifications.taps.listen((tap) async {
  final deeplink = await notifications.handleTap(tap);
  if (deeplink != null) router.go(deeplink);
});
```

Sources: [zuraffa_notifications_platform_interface/lib/src/method_channel_zuraffa_notifications.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_zuraffa_notifications.dart#L69-L77), [lib/src/data/inbox/notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L135-L162)

## Verify It Works

Three checks, cheapest first. Run the pure-Dart suite to confirm the port contract and the permission gate behave; run the example app with the self-test environment flag to fire a real OS notification with no UI interaction; then click through the example's buttons (Request Permission, Send Now, Schedule +5s, List Pending, Cancel All).

| Check | Command / action | What success looks like |
| --- | --- | --- |
| Unit suite | `dart test -j 2` | port + scheduler + permission-gate tests pass |
| Widget/native suite | `flutter test --concurrency=2` | example and integration tests pass |
| Headless native send | `ZURAFFA_NOTIF_SELFTEST=1` with the example app | a real notification ~3s after launch |
| Manual | example app buttons | status line flips to `Sent #n` / `Scheduled` |

The concurrency flags are a fleet guard, not a suggestion — an un-capped `flutter test` fan has starved the shared host before, and `flutter test` ignores `dart_test.yaml` entirely, so the flag must be passed every time.

Sources: [AGENTS.md](AGENTS.md#L153-L172), [example/lib/main.dart](example/lib/main.dart#L25-L35), [example/lib/main.dart](example/lib/main.dart#L111-L161)

## Optional: Make the Inbox Survive Restarts

Two constructor arguments turn the default in-memory setup into something production-shaped. A `FileNotificationInboxStore(path)` persists entries as JSON with atomic writes so deeplinks and read state survive restarts, and a `VendureEngagementReporter` posts `opened`/`read`/`read_all` events back to your GraphQL endpoint. A failing engagement report never blocks the navigation that triggered it — failures are counted on `engagementFailures` instead.

```dart
final inbox = NotificationInboxService(
  store: FileNotificationInboxStore(inboxPath),
  port: MethodChannelNotificationAdapter(),
  engagement: VendureEngagementReporter(
    client: http.Client(),
    endpoint: Uri.parse('https://shop.example.com/shop-api'),
  ),
);
```

Sources: [lib/src/data/inbox/notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L59-L67), [lib/src/data/inbox/notification_inbox_store.dart](lib/src/data/inbox/notification_inbox_store.dart#L161-L167), [lib/src/data/inbox/notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L36-L49)

## First-Run Troubleshooting

| Symptom | Likely cause | Fix |
| --- | --- | --- |
| Nothing appears, no error | no native package registered, so the in-memory port is active | add the platform package and call its `registerWith()` |
| `ensurePermission()` returns `false` forever | permission permanently denied | route the user to the OS settings page |
| Taps never arrive | `listenForTaps()` called before the binding existed, or never called | call it from `main()` after `ensureInitialized()` |
| Scheduled entry missing from the inbox | by design — scheduled sends are not ingested until delivery | read `pending()` to inspect what is queued |
| `showNow` returns `false` | permission gate rejected the send | check `permissions.check('notifications')` |

Sources: [lib/src/notification_service.dart](lib/src/notification_service.dart#L51-L61), [lib/src/notification_service.dart](lib/src/notification_service.dart#L165-L169), [zuraffa_notifications_macos/lib/zuraffa_notifications_macos.dart](zuraffa_notifications_macos/lib/zuraffa_notifications_macos.dart#L12-L14), [example/lib/main.dart](example/lib/main.dart#L72-L76)

## Where to Go Next

You now have notifications flowing end to end. Follow the catalog in order to build on that base: [Requesting Permissions and Sending Immediate or Scheduled Alerts](3-requesting-permissions-and-sending-immediate-or-scheduled-alerts) for the full parameter surface, [Adding Action Buttons and OS Quick-Reply Text Inputs](4-adding-action-buttons-and-os-quick-reply-text-inputs) for the action rail and typed replies, and [Building the Profile-Tab Inbox and Click-to-Navigate Deeplinks](5-building-the-profile-tab-inbox-and-click-to-navigate-deeplinks) for the inbox UI. To run and verify the shipped example locally, continue with [Running the Cross-Platform Example Application](6-running-the-cross-platform-example-application). When you want the reasoning behind the layout you just used, read [Federated Package Topology and Hexagonal Port Architecture](9-federated-package-topology-and-hexagonal-port-architecture), [Dependency Injection and Service Registration](10-dependency-injection-and-service-registration), and [Notification Service Facade and Permission Gating](12-notification-service-facade-and-permission-gating). Newcomers should skim [Overview](1-overview) first if any term above felt unfamiliar.