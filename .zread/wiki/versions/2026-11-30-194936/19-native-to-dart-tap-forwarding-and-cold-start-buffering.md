When a user taps a notification body or action button, the operating system invokes native code—not Dart. The plugin must forward that interaction across the MethodChannel boundary into the Dart isolate, where the inbox service marks the entry read, resynchronizes the badge, reports engagement, and returns the deeplink for navigation. This page documents the **tap forwarding protocol** (native→Dart `onNotificationTap` invocations), the **cold-start buffering mechanism** that prevents taps from vanishing when native code fires before Dart registers its handler, and the **pure-Dart codec** that keeps the wire contract deterministic and testable.

## Tap Forwarding Architecture

The following diagram illustrates the complete tap event flow from OS callback through native bridge to Dart stream consumption:

```mermaid
sequenceDiagram
    participant User
    participant OS as OS Notification Center
    participant Native as Native Plugin (Swift/Kotlin)
    participant Channel as MethodChannel
    participant Dart as Dart Isolate
    participant Inbox as NotificationInboxService
    
    User->>OS: Taps notification
    OS->>Native: didReceive response / onNewIntent
    Native->>Native: Extract id, actionId, deeplink, text
    Native->>Channel: invokeMethod("onNotificationTap", map)
    Channel->>Dart: setMethodCallHandler receives call
    Dart->>Dart: NotificationWireCodec.tapFromMap()
    Dart->>Dart: _taps.add(NotificationInteraction)
    Dart->>Inbox: handleTap(interaction)
    Inbox->>Inbox: Mark read, sync badge, report engagement
    Inbox-->>Dart: Returns deeplink
```

The architecture employs a **broadcast StreamController** in Dart that decouples tap reception from business logic. Native plugins invoke `onNotificationTap` with a wire map containing `id`, `actionId`, `deeplink`, and optionally `text` (for text-input quick replies). The Dart side converts this map into a typed `NotificationInteraction` via `NotificationWireCodec.tapFromMap()`, adds it to the broadcast stream, and the app routes each interaction through `NotificationService.handleTap()` or custom logic. The codec injects `DateTime.now().millisecondsSinceEpoch` as the timestamp at the moment the tap crosses into Dart, keeping the codec pure and deterministic for testing.

Sources: [method_channel_zuraffa_notifications.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_zuraffa_notifications.dart#L69-L103), [notification_wire_codec.dart](zuraffa_notifications_platform_interface/lib/src/notification_wire_codec.dart#L92-L109)

## iOS and macOS: UNUserNotificationCenterDelegate Proxy Pattern

iOS and macOS plugins register a **singleton proxy delegate** (`NotificationTapDelegate.shared`) that intercepts both foreground presentation callbacks (`willPresent`) and user response callbacks (`didReceive`). The registration code checks if another UN plugin (e.g., `firebase_messaging`) already installed a delegate; if so, it stores that delegate in `previousDelegate` and forwards all callbacks through the proxy chain, ensuring coexistence without clobbering. This proxy pattern is critical because `UNUserNotificationCenter` supports only one delegate at a time—last-writer-wins—and silently replacing another plugin's delegate would break its foreground presentation and tap handling.

When `didReceive` fires, the delegate filters out swipe-dismiss actions (`UNNotificationDismissActionIdentifier`) because a dismissal is not an open and should not mark the entry read or fire a phantom `opened` engagement event. For valid taps, it extracts the notification request identifier, maps `UNNotificationDefaultActionIdentifier` to the string `"default"`, pulls the `deeplink` from `userInfo`, and—when the response is a `UNTextInputNotificationActionResponse`—extracts `userText` as the `text` field. The delegate then dispatches `channel.invokeMethod("onNotificationTap", arguments: tap)` on the main queue, because delegate callbacks run on a secondary queue but MethodChannel invocations must ride the platform thread.

Sources: [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_ios/ios/Classes/SwiftZuraffaNotificationsPlugin.swift#L25-L36), [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_ios/ios/Classes/SwiftZuraffaNotificationsPlugin.swift#L382-L423), [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_macos/macos/zuraffa_notifications_macos/Sources/zuraffa_notifications_macos/SwiftZuraffaNotificationsPlugin.swift#L39-L50)

## Android: Activity Lifecycle and Intent Extra Extraction

Android's tap forwarding operates through **Android Activity intents** rather than a notification center delegate. When a user taps a notification, the `PendingIntent` built during `showNotification` launches the app's launcher activity with extras: `EXTRA_NOTIFICATION_ID`, `EXTRA_DEEPLINK`, and `EXTRA_ACTION_ID`. For text-input actions, the typed text rides in `RemoteInput.getResultsFromIntent()` under the key `"zuraffa_text"`. The plugin implements `ActivityAware` and registers an `OnNewIntentListener` in `onAttachedToActivity`; when the activity receives a new intent (warm start or action button tap), the listener calls `forwardTap(intent)`, which extracts the tap map via `extractTap()` and invokes `channel.invokeMethod("onNotificationTap", tap)`.

The `extractTap()` method returns `null` when the intent carries no `EXTRA_NOTIFICATION_ID`, filtering out normal launcher intents. It defaults `actionId` to `"default"` when no action extra is present (body tap), includes the `deeplink` as a nullable string, and extracts `text` from `RemoteInput` results as a nullable string—`null` for plain taps and action buttons without text input. The tap map mirrors the iOS/macOS wire shape exactly: `id`, `actionId`, `deeplink`, `text?`.

Sources: [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L172-L179), [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L194-L213)

## Cold-Start Buffering: The tapsReady Handshake

The following sequence diagram shows the cold-start race condition and how the buffering protocol resolves it:

```mermaid
sequenceDiagram
    participant OS
    participant Native as Native Plugin
    participant Flutter as Flutter Engine
    participant Dart as Dart Isolate
    
    Note over OS,Dart: Cold Start Scenario (App Launched by Tap)
    OS->>Native: Activity onCreate / Plugin register
    Native->>Native: Buffer tap in pendingTap
    Flutter->>Dart: Spawn isolate, run main()
    Dart->>Dart: WidgetsFlutterBinding.ensureInitialized()
    Dart->>Dart: MethodChannelZuraffaNotifications.listenForTaps()
    Dart->>Native: invokeMethod("tapsReady")
    Native->>Native: flushPendingTap()
    Native->>Dart: invokeMethod("onNotificationTap", buffered tap)
    Dart->>Dart: Handler receives tap, adds to stream
```

**The Problem**: On Android, `onAttachedToActivity` fires during `FlutterActivity.onCreate`—*before* the Dart isolate has executed `main()` and registered the `setMethodCallHandler` callback. If the plugin immediately invokes `onNotificationTap` at this point, the tap vanishes into the handler-less channel because no Dart code is listening yet. This is the **cold-start tap loss** race condition.

**The Solution**: Android buffers the cold-start tap in a `pendingTap: Map<String, Any?>?` field during `onAttachedToActivity`. The Dart side calls `MethodChannelZuraffaNotifications.listenForTaps()` after `WidgetsFlutterBinding.ensureInitialized()`, which registers the `setMethodCallHandler` and then invokes `channel.invokeMethod('tapsReady')` to signal readiness. The Android plugin's `onMethodCall` handler receives `"tapsReady"` and calls `flushPendingTap()`, which invokes `channel.invokeMethod("onNotificationTap", pendingTap)` exactly once and clears the buffer. Implementations without buffering (iOS/macOS) simply ignore the `tapsReady` call—the `.catchError` on the Dart side swallows the resulting `MissingPluginException` on platforms that don't implement the method.

| Platform | Buffering Field | Flush Trigger | Implementation |
|----------|----------------|---------------|----------------|
| Android | `pendingTap: Map<String, Any?>?` | `tapsReady` method call | Buffers in `onAttachedToActivity`, flushes in `onMethodCall` |
| iOS | None | N/A | Taps arrive via delegate after delegate registration; Dart handler is typically ready |
| macOS | None | N/A | Same as iOS |

Sources: [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L107-L111), [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L160-L163), [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L215-L221), [method_channel_zuraffa_notifications.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_zuraffa_notifications.dart#L99-L103)

## Wire Codec: Pure-Dart Tap Deserialization

The `NotificationWireCodec.tapFromMap()` method is the **single source of truth** for converting native tap payloads into typed `NotificationInteraction` objects. It accepts a `Map<Object?, Object?>` (the raw MethodChannel arguments) and a `timestampMillis: int` parameter supplied by the caller. The codec normalizes all map keys to strings via string interpolation (`'${entry.key}'`), extracts `id` (defaulting to empty string), `actionId` (defaulting to `"default"`), nullable `deeplink` and `text` fields, and constructs the interaction with the provided timestamp.

The codec is deliberately **free of Flutter imports** so it can be tested with plain Dart tooling—the mock binary-messenger tests in `zuraffa_notifications_platform_interface/test/` exercise the same codec through the real `MethodChannelZuraffaNotifications` adapter. The timestamp injection pattern keeps the codec deterministic: tests pass fixed timestamps (e.g., `timestampMillis: 1731000000000`), while production code passes `DateTime.now().millisecondsSinceEpoch` at the moment `listenForTaps` receives the call.

| Wire Field | Type | Default | Notes |
|------------|------|---------|-------|
| `id` | String | `""` | Notification request identifier |
| `actionId` | String | `"default"` | `"default"` for body taps; custom string for action buttons |
| `deeplink` | String? | `null` | Preserved from notification's `userInfo` / intent extra |
| `text` | String? | `null` | Typed text from `UNTextInputNotificationAction` / Android `RemoteInput` |
| `timestamp` | int | (injected) | Epoch-ms; supplied by caller, not in wire map |

Sources: [notification_wire_codec.dart](zuraffa_notifications_platform_interface/lib/src/notification_wire_codec.dart#L92-L109), [wire_codec_test.dart](zuraffa_notifications_platform_interface/test/wire_codec_test.dart#L135-L154)

## Dart Tap Stream Consumption and Inbox Integration

The `MethodChannelZuraffaNotifications.taps` getter exposes a broadcast stream of `NotificationInteraction` objects. Apps subscribe to this stream and route each interaction through `NotificationService.handleTap(interaction)`, which delegates to `NotificationInboxService.handleTap()`. The inbox service performs four operations atomically: (1) marks the entry read by stamping `readAt` if not already read, (2) resynchronizes the OS badge count to match the unread count, (3) fires an `opened` engagement event **only for the default action** (custom action buttons are not opens), and (4) returns the preserved deeplink for the app to navigate to. Unknown notification ids return `null` and report nothing; a failing engagement report never blocks navigation because the reporter is fault-tolerant.

The `listenForTaps()` static method must be called **after** `WidgetsFlutterBinding.ensureInitialized()`—typically in `main()` after binding initialization or from a post-frame callback. Calling it during plugin registration throws because the binary messenger is not yet available. Once called, it stays active for the app's lifetime; the `setMethodCallHandler` remains registered and the broadcast stream stays open.

Sources: [method_channel_zuraffa_notifications.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_zuraffa_notifications.dart#L74-L103), [notification_inbox_service.dart](lib/src/data/inbox/notification_inbox_service.dart#L135-L150), [notification_service.dart](lib/src/notification_service.dart#L139-L145)

## Testing Tap Forwarding

The platform interface package includes comprehensive tests that mock the binary messenger and verify tap deserialization. The `actions_wire_test.dart` test suite uses `TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage()` to simulate native→Dart calls, encoding a `MethodCall('onNotificationTap', {...})` with the standard codec and feeding it into the channel. The test verifies that `listenForTaps()` surfaces the typed text from a text-input action (`text: 'Ship it'`), that plain body taps keep `text` null and default `actionId` to `"default"`, and that the full wire map round-trips through `NotificationWireCodec.tapFromMap()`.

| Test File | What It Verifies |
|-----------|------------------|
| `actions_wire_test.dart` | End-to-end tap forwarding through mocked MethodChannel; text-input actions and plain taps |
| `wire_codec_test.dart` | Pure codec deserialization: `tapFromMap()` with various map shapes and fixed timestamps |
| `text_input_actions_test.dart` | Text extraction from native payloads; empty string vs null semantics |

Sources: [actions_wire_test.dart](zuraffa_notifications_platform_interface/test/actions_wire_test.dart#L93-L150), [wire_codec_test.dart](zuraffa_notifications_platform_interface/test/wire_codec_test.dart#L130-L154)

## Platform-Specific Behavior Summary

| Aspect | iOS | macOS | Android |
|--------|-----|-------|---------|
| **Tap Source** | `UNUserNotificationCenterDelegate.didReceive` | Same as iOS | `Activity.onNewIntent` / `onAttachedToActivity` |
| **Delegate Coexistence** | Proxy pattern with `previousDelegate` | Same as iOS | N/A (intent-based) |
| **Swipe-Dismiss Filter** | Filters `UNNotificationDismissActionIdentifier` | Same as iOS | N/A (dismiss doesn't launch activity) |
| **Text Input** | `UNTextInputNotificationActionResponse.userText` | `UNTextInputNotificationResponse.userText` | `RemoteInput.getResultsFromIntent()["zuraffa_text"]` |
| **Cold-Start Buffer** | None | None | `pendingTap` field, flushed on `tapsReady` |
| **Thread Safety** | Dispatches to main queue | Same as iOS | MethodChannel invocations are main-thread-safe |
| **Default Action ID** | Maps `UNNotificationDefaultActionIdentifier` → `"default"` | Same as iOS | Defaults to `"default"` when extra absent |

Sources: [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_ios/ios/Classes/SwiftZuraffaNotificationsPlugin.swift#L400-L414), [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_macos/macos/zuraffa_notifications_macos/Sources/zuraffa_notifications_macos/SwiftZuraffaNotificationsPlugin.swift#L435-L448), [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L201-L213)

## Integration Checklist

To wire tap forwarding into your app:

1. **Initialize the Flutter binding** before anything else in `main()`.
2. **Register platform adapters** (iOS/macOS/Android) via their `registerWith()` methods.
3. **Call `MethodChannelZuraffaNotifications.listenForTaps()`** after binding initialization.
4. **Subscribe to `MethodChannelZuraffaNotifications.taps`** and route each interaction through `NotificationService.handleTap()` or custom logic.
5. **Handle the returned deeplink** with your navigation system (e.g., `Navigator.pushNamed`, `go_router`, `app_links`).

The cold-start buffer operates transparently—Android holds the tap until you call `listenForTaps()`, then flushes it automatically. No additional configuration is needed.

Sources: [method_channel_zuraffa_notifications.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_zuraffa_notifications.dart#L79-L103), [example/main.dart](example/lib/main.dart#L10-L23)

## Next Steps

- **[Wire Protocol and Serialization Codec](18-wire-protocol-and-serialization-codec)**: Deep dive into the complete bidirectional wire format, including `showNotification` map construction and pending/delivered list parsing.
- **[Inbox Accumulation, Monotonic Read-State Reconciliation, and Badge Synchronization](14-inbox-accumulation-monotonic-read-state-reconciliation-and-badge-synchronization)**: How the inbox service consumes tap events to mark entries read, sync badges, and report engagement.
- **[Apple Platforms (iOS and macOS): User Notification Center and Delegate Coexistence](20-apple-platforms-ios-and-macos-user-notification-center-and-delegate-coexistence)**: Full coverage of UNUserNotificationCenter integration, category registration, and the proxy delegate pattern.
- **[Android Native Engine: Notification Compatibility, Channels, and Remote Input](21-android-native-engine-notification-compatibility-channels-and-remote-input)**: Complete Android implementation details, including NotificationCompat, channel management, and RemoteInput handling.