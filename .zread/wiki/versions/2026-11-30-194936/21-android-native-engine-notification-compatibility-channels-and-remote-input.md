The Android member of the zuraffa federated stack is a single Kotlin plugin, `ZuraffaNotificationsPlugin`, that translates the platform-neutral MethodChannel protocol into concrete `NotificationCompat` operations. This page dissects that engine at the source level: its compatibility baseline, its channel-creation and importance-resolution logic, the assembly of a postable notification, the wiring of action buttons and OS quick-reply `RemoteInput`, and the cold-start tap-buffering mechanism that guarantees no user interaction is lost between native intent arrival and Dart isolate readiness. The scope is strictly the Android native layer; the wire codec that both sides share is covered in [Wire Protocol and Serialization Codec](18-wire-protocol-and-serialization-codec), and the tap-forwarding contract shared with iOS/macOS is covered in [Native-to-Dart Tap Forwarding and Cold-Start Buffering](19-native-to-dart-tap-forwarding-and-cold-start-buffering).

## Compatibility Baseline and Build Topology

The engine targets a deliberately wide compatibility window: `minSdk = 23` (Android 6.0) with `compileSdk = 35`, compiled against Java 17 and Kotlin 2.1.0 via Android Gradle Plugin 8.7.3. This baseline is the reason the plugin leans on AndroidX `NotificationCompat` and `NotificationManagerCompat` rather than the raw framework `Notification.Builder` — the compat layer backports channel-less posting, action construction, and `RemoteInput` to API 23, while the plugin guards every API-26+ surface with an explicit `Build.VERSION.SDK_INT` check. The manifest contributes exactly one permission, `POST_NOTIFICATIONS`, which the engine enforces at post time by catching the `SecurityException` that API 33+ raises when the grant is absent. The Dart side of the registration is a two-line `registerWith()` that installs the `MethodChannelZuraffaNotifications` as the platform instance and immediately arms the tap listener, and the plugin's `pubspec.yaml` declares both `pluginClass` (the Kotlin entrypoint) and `dartPluginClass` (the Dart entrypoint) so the federated tooling wires the pair automatically.

Sources: [build.gradle](zuraffa_notifications_android/android/build.gradle#L1-L47), [AndroidManifest.xml](zuraffa_notifications_android/android/src/main/AndroidManifest.xml#L1-L3), [zuraffa_notifications_android.dart](zuraffa_notifications_android/lib/zuraffa_notifications_android.dart#L1-L10), [pubspec.yaml](zuraffa_notifications_android/pubspec.yaml#L12-L24)

## Plugin Lifecycle and the ActivityAware Contract

`ZuraffaNotificationsPlugin` implements three Flutter interfaces — `FlutterPlugin`, `MethodCallHandler`, and `ActivityAware` — because notification delivery and tap routing span two distinct lifecycles: the engine (application context, channel) and the activity (intents, cold-start taps). On `onAttachedToEngine` the plugin captures the application context, installs itself as the channel handler on the shared `zuraffa_notifications` channel name, and eagerly creates the default channel so a first-post never races channel creation. On `onAttachedToActivity` it registers a `NewIntentListener` for warm taps (a notification tapped while the app is already foreground) and — critically — snapshots the activity's launch intent into `pendingTap`, because `FlutterActivity.onCreate` fires before the Dart isolate has executed `listenForTaps()`. The `ActivityAware` reattach/detach hooks for configuration changes simply delegate to the attach/detach pair, so rotation does not drop the new-intent subscription.

```mermaid
flowchart TD
    A[onAttachedToEngine] --> B[capture applicationContext]
    B --> C[install MethodCallHandler on zuraffa_notifications]
    C --> D[ensureDefaultChannel]
    E[onAttachedToActivity] --> F[addOnNewIntentListener]
    F --> G[pendingTap = extractTap launch intent]
    G --> H[Dart: listenForTaps invokes tapsReady]
    H --> I[flushPendingTap -> onNotificationTap]
    F --> J[warm tap: NewIntent -> forwardTap]
```

Sources: [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L54-L125), [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L172-L221), [method_channel_zuraffa_notifications.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_zuraffa_notifications.dart#L85-L103)

## The MethodChannel Protocol Surface

The plugin's `onMethodCall` dispatcher is the authoritative map of the Android engine's capabilities. Each method mutates or reads a specific piece of native state and returns a typed result. The table below enumerates the full surface with the native mechanism each method drives and its return shape.

| Method | Native mechanism | Returns |
| --- | --- | --- |
| `showNotification` | `NotificationCompat.Builder` → `NotificationManagerCompat.notify` | `null` or `notification_permission` error |
| `cancelNotification` | `NotificationManagerCompat.cancel(id)` + sidecar cleanup | `Boolean` (was-known) |
| `cancelAllNotifications` | `NotificationManagerCompat.cancelAll()` + full state reset | `null` |
| `getPendingNotifications` | `NotificationManager.activeNotifications` (API 23+) | `List<Map>` snapshots |
| `getDeliveredNotifications` | same snapshot surface (delivered view) | `List<Map>` snapshots |
| `openNotificationSettings` | `Settings.ACTION_APP_NOTIFICATION_SETTINGS` intent | `Boolean` (launched) |
| `registerChannel` | `NotificationChannel` (API 26+), no-op below | `null` |
| `setBadgeCount` | stored; applied as `setNumber` on next post | `null` |
| `tapsReady` | flushes buffered cold-start tap | `null` |
| `onNotificationTap` (native→Dart) | `channel.invokeMethod` with tap map | — |

Sources: [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L127-L166), [method_channel_zuraffa_notifications.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_zuraffa_notifications.dart#L16-L67)

## Channel Creation and Importance Resolution

Android's notification channels (API 26 / Android 8.0 Oreo) are immutable after creation, so the engine treats channel creation as an idempotent `ensureChannel` guarded by `getNotificationChannel(id) != null` — an existing channel is never mutated, only its importance is read at creation time. The channel id is derived from the notification's `category` when present, falling back to `zuraffa_default`; the channel name is the literal `"Zuraffa"`; and the importance is resolved from the wire string through `managerImportanceFor`. Below API 26 the entire routine is a no-op, which is correct because pre-Oreo notifications carry priority on the notification itself rather than on a channel. The wire importance string is resolved twice along two different axes: `managerImportanceFor` drives the `NotificationChannel` importance (API 26+), while `priorityFor` drives the `NotificationCompat` priority (the pre-Oreo / compat path). Both mappings are total functions over the four wire values with `default` as the catch-all.

| Wire value | `managerImportanceFor` (channel, API 26+) | `priorityFor` (compat) |
| --- | --- | --- |
| `high` | `IMPORTANCE_HIGH` | `PRIORITY_HIGH` |
| `low` | `IMPORTANCE_LOW` | `PRIORITY_LOW` |
| `unspecified` | `IMPORTANCE_UNSPECIFIED` | `PRIORITY_DEFAULT` |
| `default` (else) | `IMPORTANCE_DEFAULT` | `PRIORITY_DEFAULT` |

Sources: [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L240-L243), [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L395-L420), [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L466-L478)

## Posting a Notification: Builder Assembly

`showNotification` is the engine's most complex path. It normalizes every field from the incoming map with string-coercion defaults, resolves the channel (creating it on demand), maps the string id to a stable integer via `notificationIdFor`, and assembles a `NotificationCompat.Builder` with the small icon, title, body, auto-cancel, priority, and badge `number`. The subtitle and category are attached only when present. The content intent is built from the package's own launch intent, stamped with the notification id, the deeplink, and the literal action id `"default"`, and made immutable with `FLAG_UPDATE_CURRENT` so a re-post updates rather than duplicates the pending intent. The whole post is wrapped in a `try/catch (SecurityException)` that converts a missing `POST_NOTIFICATIONS` grant on API 33+ into a structured `notification_permission` error rather than a crash.

```mermaid
flowchart LR
    A[map] --> B[normalize fields]
    B --> C[channelId = category ?: default]
    C --> D[ensureChannel]
    D --> E[notificationIdFor id]
    E --> F[NotificationCompat.Builder]
    F --> G{subtitle?}
    G --> H{category?}
    H --> I[content intent: launch + extras]
    I --> J[actions loop]
    J --> K[notify + postedIds.add]
    K --> L{success?}
    L -->|yes| M[result.success null]
    L -->|SecurityException| N[notification_permission error]
```

Sources: [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L227-L336)

## Action Buttons and OS Quick-Reply Remote Input

Each entry in the notification's `actions` list becomes a `NotificationCompat.Action` whose `PendingIntent` reuses the launcher activity but carries a distinct `EXTRA_ACTION_ID` and a request code drawn from the same monotonic counter as notification ids (`actionRequestCodeFor`), guaranteeing request codes can never collide with notification ids. When an action sets `textInput == true`, the engine attaches a `RemoteInput` under the fixed key `zuraffa_text`, labelled with the action's `placeholder` (falling back to its title); this is the OS quick-reply affordance that lets the user type a response inline from the notification shade. The full action list is also stashed in the `activeActions` sidecar keyed by the integer notification id, because `StatusBarNotification.extras` does not expose actions — this sidecar is what lets `getPendingNotifications` and `getDeliveredNotifications` round-trip actions the way the Apple platforms do. A documented v1 degradation applies: `opensApp = false` is honored on iOS/macOS but on Android every action still opens the app, since the background-receiver path is deferred.

Sources: [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L281-L322), [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L454-L458), [notification_wire_codec.dart](zuraffa_notifications_platform_interface/lib/src/notification_wire_codec.dart#L43-L63)

## Tap Forwarding and Cold-Start Buffering

Tap routing is the engine's most concurrency-sensitive concern, and it is solved with a single `pendingTap` buffer plus two delivery paths. A **cold start** (user taps a notification while the app is dead) delivers the launcher intent into `onAttachedToActivity`, where `extractTap` parses the id, action id, deeplink, and any `RemoteInput` text into a map that is held in `pendingTap`; it is released exactly once when Dart calls `tapsReady`. A **warm tap** (app already running) arrives as a `NewIntent` and is forwarded immediately via `forwardTap` → `channel.invokeMethod("onNotificationTap", …)`. `extractTap` is the single choke point that reads `RemoteInput.getResultsFromIntent(intent)` and pulls the typed characters out under `REMOTE_INPUT_KEY`, which is how a quick-reply response travels back to Dart as `NotificationInteraction.text`.

```mermaid
sequenceDiagram
    participant OS as Android OS
    participant P as Plugin
    participant D as Dart
    OS->>P: launcher intent (cold start)
    P->>P: pendingTap = extractTap(intent)
    Note over P: held until Dart is ready
    D->>P: tapsReady
    P->>D: onNotificationTap(pendingTap)
    OS->>P: NewIntent (warm tap)
    P->>D: onNotificationTap(extractTap)
    Note over P,D: text field carries RemoteInput typed reply
```

Sources: [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L194-L221), [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L64-L111), [method_channel_zuraffa_notifications.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_zuraffa_notifications.dart#L69-L103)

## Identifier and Sidecar State Management

The engine maintains five cooperating in-memory structures, all guarded by the plugin's single-threaded method-channel dispatch. `idAssignment` maps a caller's string id to a stable integer notification id so re-posting the same logical notification updates rather than duplicates; `nextNotificationId` (seeded at `40772`) is the shared monotonic counter feeding both notification ids and action request codes; `actionRequestCodes` guarantees per-(notification, action) PendingIntent uniqueness; `activeActions` is the actions sidecar for introspection round-tripping; and `postedIds` is the fallback set of live ids. Cancellation is thorough: `cancelNotification` removes the id mapping, every request code prefixed with `"$id|"`, the actions sidecar entry, and the posted id, then calls `NotificationManagerCompat.cancel`. `reverseIdLookup` inverts the assignment map so introspection snapshots can report the caller's original string id rather than the internal integer.

Sources: [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L88-L105), [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L342-L359), [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L446-L464)

## Introspection and Documented Degradation Boundaries

`activeNotificationsSnapshot` reads `NotificationManager.activeNotifications` (guarded to API 23+, returning an empty list below), projects each `StatusBarNotification` into a wire map by reading `EXTRA_TITLE` and `EXTRA_TEXT` from its extras, re-attaching actions from the `activeActions` sidecar, and reverse-looking-up the string id. The plugin's own header documents three explicit v1 boundaries that advanced integrators must design around: `scheduledAt` is accepted but posted immediately (OS alarm integration deferred); `opensApp = false` still opens the app on Android (background receiver deferred); and launcher badges are launcher-dependent, so `setBadgeCount` only stores the count and applies it as the notification `number` on the next post.

| Boundary | Android v1 behavior | Deferred to |
| --- | --- | --- |
| `scheduledAt` | posts immediately | OS alarm integration |
| `opensApp = false` | still opens the app | background-receiver path |
| `setBadgeCount` | stored; applied as `number` next post | launcher-native badge sync |

Sources: [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L365-L389), [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L28-L52), [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L44-L47)

## Where to Go Next

Having traced the Android engine from build topology through channel resolution, builder assembly, remote input, and cold-start tap buffering, the natural next reads are the sibling native engine in [Apple Platforms (iOS and macOS): User Notification Center and Delegate Coexistence](20-apple-platforms-ios-and-macos-user-notification-center-and-delegate-coexistence) for a contrasting delegate-based tap model, the shared wire contract in [Wire Protocol and Serialization Codec](18-wire-protocol-and-serialization-codec), and the cross-platform tap contract in [Native-to-Dart Tap Forwarding and Cold-Start Buffering](19-native-to-dart-tap-forwarding-and-cold-start-buffering). For the domain-side consumers of these channels and interactions, continue to [Notification V2 Port: Channels, Importance, and Interaction Streams](13-notification-v2-port-channels-importance-and-interaction-streams).