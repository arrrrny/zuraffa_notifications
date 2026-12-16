# zuraffa_notifications

Typed local notifications for the Zuraffa ecosystem — with a profile-tab
inbox: notifications accumulate, keep their deeplinks, track read/unread,
support delete/delete-all and click-to-navigate, drive the iOS/Android
badge count, and report the engagement event back to Vendure.

## Usage

```dart
final notifications = NotificationService(
  permissions: PermissionService(), // from zuraffa_permissions
  inbox: NotificationInboxService(
    engagement: VendureEngagementReporter(
      client: http.Client(),
      endpoint: Uri.parse('https://shop.example.com/shop-api'),
    ),
  ),
);

final context = ZfaContext.root();
if ((await notifications.ensurePermission(context)).valueOrNull ?? false) {
  await notifications.showNow(
    id: 'order-42',
    title: 'Order shipped',
    body: 'Track it',
    deeplink: 'app://orders/42',
    context: context,
  );
}
```

Action buttons and OS text-input quick replies ride the same call —
the typed text comes back on the tap stream as `NotificationInteraction.text`:

```dart
await notifications.showNow(
  id: 'agent-blocked',
  title: 'Pierre needs your ATTENTION',
  body: 'A blocker needs your decision',
  deeplink: 'app://agent-inbox',
  context: context,
  actions: [
    const NotificationAction(
      id: 'reply',
      title: 'Reply',
      textInput: true,
      placeholder: 'Type the decision',
    ),
    const NotificationAction(id: 'ack', title: 'Ack'),
  ],
);

// After WidgetsFlutterBinding.ensureInitialized():
ZuraffaNotificationsPlatform.instance.listenForTaps();
ZuraffaNotificationsPlatform.instance.taps.listen((tap) {
  // tap.actionId == 'reply' and tap.text == what the user typed.
  inbox.handleTap(tap);
});
```

## Design

- **NotificationPort** — show/cancel/cancelAll/pending/delivered/setBadgeCount; platform adapters (zuraffa_notifications_android/ios/…) implement it as federated siblings.
- **NotificationService** — gates delivery behind the notifications permission (via zuraffa_permissions). Every method takes the caller's `ZfaContext` per call (nothing is stored on the service) and returns `Result<T, AppFailure>`: a denied permission is an `Err(PolicyDeniedFailure)` the caller can route to settings, and no port failure is swallowed into a `bool` or an empty list. Every delivered notification ingests into the attached inbox — `showNow` on the spot, `showScheduled` when it actually reaches the user (never at schedule time).
- **NotificationInboxService** — the profile-tab engine: `ingest` accumulates (newest first, unread), `reconcile` converges the inbox against an authoritative remote list (server-backed inboxes that sync on app start — read state is monotonic, so a sync never resurrects a read entry as unread and the badge never re-inflates; absence from a remote *page* is not a deletion, pass explicit `removedIds` tombstones), `list`/`unreadCount`/`markRead`/`markUnread`/`markAllRead`, `delete`/`deleteAll`, `handleTap` returns the preserved deeplink (click-to-navigate) while marking read + resyncing the badge + firing the engagement event, and `syncBadge` keeps the OS badge count at the unread count.
- **NotificationInboxStore** — the persistence seam: `InMemoryNotificationInboxStore` (default) or `FileNotificationInboxStore` (JSON file, atomic writes — deeplinks and read state survive restarts); apps plug their own store the same way. Batch writes go through `upsertAll`, which the file store persists in a single read/write so syncing N entries never means N full-file rewrites. Read-state transitions (`markAllRead`, clearing/setting stamps) use the shared `InboxNotificationReadState.copyWithReadAt` extension so Zorphy's null-skipping `copyWith` never blocks clearing a stamp.
- **NotificationEngagementReporter** — `VendureEngagementReporter` POSTs the event (`opened`/`read`/`read_all` + deeplink + payload) as a GraphQL mutation; override the `document` to name your project's mutation. A failing report never breaks the navigation (failures surface on `engagementFailures`).
- **Badge** — iOS sets the real icon badge (`UNUserNotificationCenter.setBadgeCount`, pre-16 fallback), macOS the dock label; Android launcher badges are launcher-dependent, so the count rides the notification `number` and the inbox's `unreadCount`.
- **Action rail + typed replies** — `showNow`/`showScheduled` accept `actions` (id, title, opensApp, textInput, placeholder?): iOS/macOS register `UNTextInputNotificationAction` categories, Android adds action buttons with RemoteInput quick replies. The typed text rides the tap as `text`; a text-input submission is a tap on its action, not an `opened` engagement (only `actionId == 'default'` is reported as opened).
- **Tap forwarding** — the native plugins invoke `onNotificationTap` (id, actionId, deeplink, text?) onto a broadcast stream (`ZuraffaNotificationsPlatform.instance.taps`, wired by `listenForTaps()` after the Flutter binding is initialized); route it into `inbox.handleTap` to navigate. The stream is owned by a `NotificationTapRouter` in a `ZfaPlatformPortRegistry`: `NotificationsModule.stop()` closes it and a later start reads a fresh one, so no static controller leaks for the process lifetime. A swipe-dismiss is filtered out natively (it is not an open), and `handleTap` fires the `opened` engagement only for the notification body (`actionId == 'default'`) — custom action buttons still navigate but are not reported as `opened`. On Android a cold-start tap (notification tapped from the launcher while the app was dead) is buffered natively and flushed once the Dart handler is up.
- **iOS/macOS delegate coexistence** — the plugin acts as the `UNUserNotificationCenter` delegate to forward taps, but proxies the delegate another UN plugin (firebase_messaging, flutter_local_notifications, …) installed first: that delegate keeps receiving its callbacks. When a coexisting delegate exists it decides foreground presentation; this package's tap forwarding still runs.
- **InMemoryNotificationAdapter** — pure-Dart scheduler + delivery log (deliverDue tick) so notification logic tests without a platform. Platform packages register their real adapter in `platformNotificationPorts` (a resettable `ZfaPlatformPortRegistry<NotificationPort>`), so the default port is the registered one or the in-memory fallback.
- Entities are Zorphy v3 archetypes (`@ZorphyEntity` / `@ZorphyValue`) with `.zorphy.dart` parts only; `NotificationsModule implements ZfaModule` (`dependsOn: {'zuraffa_permissions'}`) is the composition unit — every port, repository and use case is constructor-injected, with no service locator.

## Federated platform packages

Real native implementations as federated sub-packages of one Dart
workspace, endorsed by the app-facing package:

```text
zuraffa_notifications/
├── pubspec.yaml                                  # workspace root (the app-facing package)
├── packages/
│   ├── zuraffa_notifications_platform_interface/ # shared contract (port family, tap router, registry) + MethodChannel protocol + conformance subject
│   ├── zuraffa_notifications_android/             # Kotlin — NotificationCompat, channels, badge, tap forwarding
│   ├── zuraffa_notifications_ios/                 # Swift — UNUserNotificationCenter (scheduling, categories, badge, taps)
│   └── zuraffa_notifications_macos/               # Swift — same UNUserNotificationCenter via AppKit settings
└── example/
```

The app-facing package declares each OS package as its platform default
(`flutter.plugin.platforms.<os>.default_package`), so an app that depends on
`zuraffa_notifications` alone gets the right native implementation. The
dependency direction is app-facing → OS packages → platform interface: the
platform interface owns the shared contract and never depends on the
app-facing package.

Each OS package registers the real adapter from its `registerWith()` (Flutter
runs it at app start through the endorsed default):

```dart
// zuraffa_notifications_android.registerWith(), and the same on iOS/macOS
ZuraffaNotificationsPlatform.instance = MethodChannelZuraffaNotifications();
platformNotificationPorts.register(MethodChannelNotificationAdapter());
```

Wire the app:
```dart
import 'package:zuraffa_notifications/zuraffa_notifications.dart';

final module = NotificationsModule(); // reads the registered platform port
await module.start(ZfaContext.root());
```
