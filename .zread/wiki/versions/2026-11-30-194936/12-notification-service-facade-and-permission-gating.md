`NotificationService` is the single object an application is meant to hold: it fuses the technology-agnostic `NotificationPort` with the OS permission gate that every real notification flow depends on, and optionally with the profile-tab inbox that accumulates what actually reached the user. This page dissects that facade — its member surface, the exact status algebra inside `ensurePermission()`, how the underlying port is resolved when the caller injects nothing, and the deliberate asymmetries between immediate and scheduled delivery. Everything documented here is verifiable in `lib/src/notification_service.dart` and the tests that pin it; deeper treatment of the v2 interaction surface, inbox reconciliation, and the MethodChannel bridge lives on their own pages.

Sources: [notification_service.dart](lib/src/notification_service.dart#L17-L49), [zuraffa_notifications.dart](lib/zuraffa_notifications.dart#L1-L13)

## The Facade Contract at a Glance

The class is intentionally thin: three injected collaborators held as public finals, and eight methods that either delegate or compose. `port` is the delivery mechanism, `permissions` is the gate, and `inbox` is the optional bookkeeping sink — the constructor's null-coalescing defaults mean an app can construct `NotificationService()` with zero wiring and still get a working, testable object. Because all three fields are public, the facade is a **composition root rather than a cage**: callers who need v2 channels or the raw interaction stream reach through `service.port` without the facade growing a second API.

| Member | Kind | Responsibility | Gate? |
| --- | --- | --- | --- |
| `port` | field | `NotificationPort` — platform adapter or in-memory default | — |
| `permissions` | field | `PermissionService` from `zuraffa_permissions` | — |
| `inbox` | field | `NotificationInboxService?` — null disables bookkeeping | — |
| `ensurePermission()` | method | Requests `notifications` if undetermined; returns delivery eligibility | the gate |
| `showNow(...)` | method | Builds a `PendingNotification`, shows it, ingests into inbox | yes |
| `showScheduled(...)` | method | Builds a `PendingNotification` with `scheduledAt`, shows it, no ingest | yes |
| `cancel(id)` / `cancelAll()` | method | Pure delegation to the port | no |
| `pending()` / `delivered()` | method | Pure delegation (introspection/test surface) | no |
| `handleTap(interaction)` | method | Delegates to the inbox; returns the deeplink to route | no |

Sources: [notification_service.dart](lib/src/notification_service.dart#L31-L144), [notification_port.dart](lib/src/domain/permission/notification_port.dart#L52-L80)

The collaboration topology below is the prerequisite for reading the rest of this page: the facade never talks to an OS, a MethodChannel, or a file store directly. Every arrow is a port crossing, which is precisely why the same object behaves identically in a pure-Dart test run and on a physical device.

```mermaid
classDiagram
    class NotificationService {
        +NotificationPort port
        +PermissionService permissions
        +NotificationInboxService inbox
        +ensurePermission() Future~bool~
        +showNow(...) Future~bool~
        +showScheduled(...) Future~bool~
        +handleTap(interaction) Future~String~
    }
    class PermissionService {
        <<zuraffa_permissions>>
        +request(scope) Future~PermissionRequestResult~
        +check(scope) Future~PermissionStatus~
    }
    class NotificationPort {
        <<abstract>>
        +show(notification)
        +cancel(id)
        +cancelAll()
        +pending()
        +delivered()
        +setBadgeCount(count)
    }
    class NotificationInboxService {
        +ingest(notification)
        +handleTap(interaction)
        +syncBadge()
    }
    class InMemoryNotificationAdapter
    class MethodChannelNotificationAdapter
    NotificationService --> PermissionService : permission gate
    NotificationService --> NotificationPort : delivery
    NotificationService --> NotificationInboxService : optional ingest
    InMemoryNotificationAdapter ..|> NotificationPort
    MethodChannelNotificationAdapter ..|> NotificationPort
    NotificationInboxService --> NotificationPort : badge target
```

Sources: [notification_service.dart](lib/src/notification_service.dart#L31-L49), [in_memory_notification_adapter.dart](lib/src/data/permission/in_memory_notification_adapter.dart#L5-L19), [method_channel_notification_adapter.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_notification_adapter.dart#L16-L21)

## Permission Gating: One Gate, Two Doors

The gate is a single method with a two-line body of real logic, and its whole design rests on one decision: **collapse the platform's rich permission result into a boolean, and never throw**. `ensurePermission()` calls `permissions.request('notifications')`, reads `.status` off the returned `PermissionRequestResult` (which also carries scope and `requestedAt`, both ignored here), and treats `granted` **and** `limited` as permission to proceed. Every other status — `denied`, `permanentlyDenied`, `undetermined` — yields `false`. The doc comment states the contract explicitly: permanently-denied returns false and *the caller decides whether to route to settings*, so the facade accumulates no policy about deep-linking into the OS settings pane.

Sources: [notification_service.dart](lib/src/notification_service.dart#L51-L61), [pubspec.yaml](pubspec.yaml#L11-L16)

| `PermissionStatus` | `ensurePermission()` | Delivery | Caller obligation |
| --- | --- | --- | --- |
| `granted` | `true` | proceeds | none |
| `limited` | `true` | proceeds (treated as granted) | none |
| `denied` | `false` | blocked, no throw | may re-prompt later in a context of your choosing |
| `permanentlyDenied` | `false` | blocked, no throw | route the user to the OS settings surface yourself |
| `undetermined` | `false` | blocked (the request resolves it) | treat as "not yet answered" |

Sources: [notification_service.dart](lib/src/notification_service.dart#L54-L61), [notification_test.dart](test/notification_test.dart#L138-L167)

Both delivery doors — `showNow` and `showScheduled` — open with the identical guard clause `if (!await ensurePermission()) return false;`, which means scheduling rides the same gate as immediate delivery and a blocked call is indistinguishable from a successful one *by exception*: the boolean return value is the only signal. This is a deliberate inversion of the usual Dart habit of throwing on failure, and it is what lets the example app render `'Blocked (no permission)'` from a plain `if (!ok)` branch.

Sources: [notification_service.dart](lib/src/notification_service.dart#L63-L76), [notification_service.dart](lib/src/notification_service.dart#L92-L110), [main.dart](example/lib/main.dart#L78-L99)

```mermaid
flowchart TD
    A["showNow / showScheduled called"] --> B["ensurePermission()"]
    B --> C["permissions.request('notifications')"]
    C --> D{"result.status"}
    D -->|"granted / limited"| E["build PendingNotification"]
    D -->|"denied / permanentlyDenied / undetermined"| F["return false — nothing shown, nothing thrown"]
    E --> G["port.show(notification)"]
    G --> H{"inbox attached AND immediate?"}
    H -->|"yes"| I["inbox.ingest(notification)"]
    H -->|"no"| J["return true"]
    I --> J
```

Sources: [notification_service.dart](lib/src/notification_service.dart#L54-L91), [notification_service.dart](lib/src/notification_service.dart#L98-L125)

Note the placement of the gate: it guards *submission to the port*, not the OS. A second, independent gate exists one layer down — the in-memory adapter's `deliverable` predicate simulates OS-level blocking and silently drops a notification from the delivery log — so a test can exercise "the OS refused" without involving permissions at all.

Sources: [in_memory_notification_adapter.dart](lib/src/data/permission/in_memory_notification_adapter.dart#L9-L14), [in_memory_notification_adapter.dart](lib/src/data/permission/in_memory_notification_adapter.dart#L73-L77), [notification_test.dart](test/notification_test.dart#L105-L117)

## Port Resolution: Platform Factory or In-Memory Default

When the caller injects no port, the facade resolves one through a module-level factory slot. `_platformPortFactory` starts `null`; a federated platform package installs a real adapter by calling `setPlatformNotificationPortFactory(...)` from its `registerWith()`, and `_defaultNotificationPort()` evaluates that slot **per construction** — `factory?.call() ?? InMemoryNotificationAdapter()`. Because resolution happens at construction time rather than being cached in a top-level final, registration order is flexible and tests remain hermetic: with no platform package loaded, the package stays pure Dart and hands you the in-memory scheduler.

Sources: [notification_service.dart](lib/src/notification_service.dart#L147-L169), [CHANGELOG.md](CHANGELOG.md#L35-L38)

Here the archaeology surfaces a genuine asymmetry worth knowing before you ship. Only the macOS sibling installs the port factory; the iOS and Android siblings register the `ZuraffaNotificationsPlatform` instance and the tap listener but leave the slot untouched. The practical consequence is that `NotificationService()` on iOS or Android falls back to `InMemoryNotificationAdapter` — notifications are recorded in memory and never reach the OS — unless the app injects `MethodChannelNotificationAdapter()` explicitly (or via `registerNotificationDependencies(getIt, port: ...)`).

| Platform package | Registers platform instance | Installs port factory | Default `NotificationService()` on that OS |
| --- | --- | --- | --- |
| `zuraffa_notifications_macos` | yes | **yes** | real OS notifications via MethodChannel |
| `zuraffa_notifications_ios` | yes | no | in-memory only unless `port:` is injected |
| `zuraffa_notifications_android` | yes | no | in-memory only unless `port:` is injected |

Sources: [zuraffa_notifications_macos.dart](zuraffa_notifications_macos/lib/zuraffa_notifications_macos.dart#L8-L15), [zuraffa_notifications_ios.dart](zuraffa_notifications_ios/lib/zuraffa_notifications_ios.dart#L4-L9), [zuraffa_notifications_android.dart](zuraffa_notifications_android/lib/zuraffa_notifications_android.dart#L4-L9), [method_channel_notification_adapter.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_notification_adapter.dart#L6-L21)

## Composition: The Inbox and the Schedule-Time Rule

`showNow` performs a two-step composition after the port accepts the notification: `port.show(notification)` followed by `await inbox?.ingest(notification)`. The null-aware call means an unattached inbox costs nothing and changes nothing about delivery. `showScheduled` deliberately omits the ingest step, and the doc comment gives the reason: the inbox and the badge track **deliveries**, so an entry must appear when the notification actually reaches the user weeks later — never at schedule time, which would inflate the unread count and the badge for a plan rather than an event. The test suite pins both halves of this rule, including the assertion that `port.badgeCount` stays `0` while a week-out notification sits pending.

Sources: [notification_service.dart](lib/src/notification_service.dart#L76-L90), [notification_service.dart](lib/src/notification_service.dart#L92-L97), [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L51-L73), [notification_inbox_test.dart](test/notification_inbox_test.dart#L613-L638)

`handleTap` is the read-side counterpart: it forwards a `NotificationInteraction` straight into the inbox and returns whatever deeplink comes back, or `null` when no inbox is attached or the id is unknown. The facade contributes no logic of its own here — mark-read, badge resync, and the `opened` engagement event are all inbox concerns, which keeps click-to-navigate testable without a platform.

Sources: [notification_service.dart](lib/src/notification_service.dart#L139-L144), [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L135-L162), [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L274-L279)

## Registration Seam

`registerNotificationDependencies(getIt, ...)` in the same file wires the stack as three lazy singletons in dependency order: `NotificationPort` (explicit `port` or the platform/in-memory default), then `NotificationInboxService` (which receives the resolved port as its badge target plus an optional engagement reporter and store), then `NotificationService` (which receives the resolved port, the optional `permissions`, and the inbox). Note that `permissions` is passed through untouched rather than constructed here — when omitted, the facade's own default `PermissionService()` applies, so a test can inject an in-memory permission adapter and get deterministic gating.

Sources: [notification_service.dart](lib/src/notification_service.dart#L171-L200), [notification_test.dart](test/notification_test.dart#L206-L220)

## Boundaries and Non-Goals

The facade is a v1-shaped surface plus one v2 escape hatch, and knowing where it stops prevents misdirected blame during integration. It exposes no `registerChannel`, no `onInteraction`, and no `emitInteraction` — those belong to `NotificationPortV2`, reachable through the public `port` field when the injected adapter implements it, and covered on [Notification V2 Port: Channels, Importance, and Interaction Streams](13-notification-v2-port-channels-importance-and-interaction-streams). It exposes no `setBadgeCount` either: badge arithmetic is owned by the inbox's unread count on [Inbox Accumulation, Monotonic Read-State Reconciliation, and Badge Synchronization](14-inbox-accumulation-monotonic-read-state-reconciliation-and-badge-synchronization). The `cancel`/`pending`/`delivered` methods are pure pass-throughs with no permission check, because cancelling your own pending notification is not a delivery.

One piece of generated archaeology deserves a flag: `NotificationPermissionOutcome { granted, denied, undetermined }` exists in the domain enums, generated by Zorphy, and is referenced nowhere in `lib`, `test`, or `example`. The facade reads `PermissionStatus` from `zuraffa_permissions` instead, so this enum is currently a parallel, unused vocabulary for the same concept — a maintenance hazard if a future contributor wires it up expecting it to be authoritative.

Sources: [notification_service.dart](lib/src/notification_service.dart#L127-L137), [notification_port_v2.dart](lib/src/data/v2/notification_port_v2.dart#L68-L86), [notification_permission_outcome.dart](lib/src/domain/entities/enums/notification_permission_outcome.dart#L1-L4)

## Verification Surface

Every claim above is pinned by an executable test, which is the practical reason the facade can be refactored with confidence. The table maps behavior to the file that guards it — useful when you need to change the gate and want to know what will fail.

| Behavior | Pinning test |
| --- | --- |
| granted lets `showNow` through and records delivery | [notification_test.dart](test/notification_test.dart#L121-L136) |
| denied blocks without throwing | [notification_test.dart](test/notification_test.dart#L138-L149) |
| permanently denied returns false, caller routes to settings | [notification_test.dart](test/notification_test.dart#L151-L167) |
| scheduling rides the same gate | [notification_test.dart](test/notification_test.dart#L169-L186) |
| v2 adapter satisfies the v1 facade surface | [notification_v2_test.dart](test/notification_v2_test.dart#L77-L107) |
| `showNow` ingests; `showScheduled` does not; `handleTap` routes | [notification_inbox_test.dart](test/notification_inbox_test.dart#L589-L660) |
| DI wiring with an injected permission service | [notification_test.dart](test/notification_test.dart#L206-L220) |
| startup permission request over mocked channels | [widget_test.dart](example/test/widget_test.dart#L12-L23) |

Sources: [notification_test.dart](test/notification_test.dart#L120-L220), [notification_inbox_test.dart](test/notification_inbox_test.dart#L589-L660)

## Where to Go Next

With the facade's contract and gate established, the natural progression is outward through the layers it composes: [Dependency Injection and Service Registration](10-dependency-injection-and-service-registration) for how `registerNotificationDependencies` fits the wider `GetIt` topology, then [Notification V2 Port: Channels, Importance, and Interaction Streams](13-notification-v2-port-channels-importance-and-interaction-streams) for the capabilities the facade intentionally leaves on the port, followed by [Inbox Accumulation, Monotonic Read-State Reconciliation, and Badge Synchronization](14-inbox-accumulation-monotonic-read-state-reconciliation-and-badge-synchronization) for the sink behind `ingest` and `handleTap`. If you came here to ship a first notification rather than to read architecture, [Requesting Permissions and Sending Immediate or Scheduled Alerts](3-requesting-permissions-and-sending-immediate-or-scheduled-alerts) is the task-shaped path through the same material.