A notification does not have to be a dead end. By attaching **actions** to a notification you give the user tappable buttons directly on the OS banner, and by marking one action as a **text input** you get the operating system's own quick-reply field — the user types an answer without ever opening your app, and that typed text is delivered back to your Dart code. This page walks you from a plain notification to one that carries a "Reply" quick-reply box and an "Approve" button, then shows you how to receive both kinds of response in a single stream. Everything here works identically on iOS, macOS, and Android because the three platforms are driven by one shared wire contract, and every step is verifiable in pure Dart without a physical device.

Sources: [notification_action.dart](lib/src/domain/entities/notification_action/notification_action.dart#L1-L6), [zuraffa_notifications.dart](lib/zuraffa_notifications.dart#L26-L31)

## The Big Picture: How an Action Travels

Before touching code, it helps to see the full round trip, because an action is not a fire-and-forget decoration — it is a request that the OS will later answer. You build a `NotificationAction` in Dart, hand it to the service, the platform adapter serializes it onto the MethodChannel, the native plugin renders it as a real OS button or text field, and when the user responds the native side sends a tap payload back that your app decodes into a `NotificationInteraction`.

```mermaid
flowchart LR
    A["NotificationAction<br/>(id, title, opensApp,<br/>textInput, placeholder)"] --> B["NotificationService.showNow<br/>actions: [...]"]
    B --> C["PendingNotification.actions"]
    C --> D["NotificationWireCodec.toWireMap<br/>(actions key when non-empty)"]
    D --> E["Native plugin<br/>UNNotificationAction /<br/>NotificationCompat.Action"]
    E --> F["User taps button<br/>or types a reply"]
    F --> G["onNotificationTap<br/>(id, actionId, text?)"]
    G --> H["NotificationInteraction<br/>stream in Dart"]
```

The two ends of that diagram are the only two types you need to know: `NotificationAction` describes what the user sees, and `NotificationInteraction` describes what the user did. Everything in between is plumbing you get for free.

Sources: [notification_action.dart](lib/src/domain/entities/notification_action/notification_action.dart#L7-L31), [notification_port_v2.dart](lib/src/data/v2/notification_port_v2.dart#L7-L33)

## The Two Building Blocks

`NotificationAction` is a small immutable value object with five fields, and `NotificationInteraction` is the event the OS hands back. The table below is the complete surface — there is nothing else to configure.

| Type | Field | Type | Default | Meaning |
|------|-------|------|---------|---------|
| `NotificationAction` | `id` | `String` | required | Identifier delivered back as `actionId` on tap |
| `NotificationAction` | `title` | `String` | required | The button label the user reads |
| `NotificationAction` | `opensApp` | `bool` | `true` | `true` brings the app to the foreground; `false` is meant as a background action |
| `NotificationAction` | `textInput` | `bool` | `false` | `true` renders the OS quick-reply text field instead of a plain button |
| `NotificationAction` | `placeholder` | `String?` | `null` | Hint text inside the text field (`null` = OS default) |
| `NotificationInteraction` | `notificationId` | `String` | required | Which notification was touched |
| `NotificationInteraction` | `actionId` | `String` | required | The tapped action's `id`, or `'default'` for a body tap |
| `NotificationInteraction` | `text` | `String?` | `null` | The typed reply; `null` for plain taps and plain buttons |
| `NotificationInteraction` | `deeplink` | `String?` | `null` | The deeplink the notification carried |
| `NotificationInteraction` | `timestamp` | `int` | required | Epoch milliseconds of the interaction |

Two of these fields deserve emphasis because they are the ones beginners most often get wrong. First, `placeholder` alone does **not** create a text field — an action with only a placeholder is still a plain button, and the equality test suite asserts exactly that distinction. Second, `text` is `null` for a normal body tap and for a plain action button; it is populated only when the action was declared with `textInput: true`.

Sources: [notification_action.dart](lib/src/domain/entities/notification_action/notification_action.dart#L7-L44), [notification_port_v2.dart](lib/src/data/v2/notification_port_v2.dart#L7-L33), [text_input_actions_test.dart](test/text_input_actions_test.dart#L9-L36)

## Step 1: Declare Your Actions

Actions are plain `const` constructors, so you can define them once as constants and reuse them across notifications. The snippet below declares the two actions used throughout this page: a quick-reply field and a simple acknowledgement button.

```dart
const replyAction = NotificationAction(
  id: 'reply',
  title: 'Reply',
  textInput: true,
  placeholder: 'Type a reply',
);

const approveAction = NotificationAction(
  id: 'approve',
  title: 'Approve',
);
```

Because `NotificationAction` implements value equality over all five fields, two actions built with the same arguments are interchangeable — you can compare them, put them in sets, and assert on them in tests without surprises.

Sources: [notification_action.dart](lib/src/domain/entities/notification_action/notification_action.dart#L25-L44)

## Step 2: Attach the Actions to a Notification

Both delivery methods accept an `actions:` list, and both default it to an empty list so existing calls keep working untouched. The parameter is the last named argument on each method, which keeps it easy to add to an existing call site.

```dart
final notifications = NotificationService();

await notifications.showNow(
  id: 'n-1',
  title: 'Pierre needs you',
  body: 'captcha wall',
  actions: const [replyAction, approveAction],
);
```

The same list works for a scheduled notification, where the actions are stored with the pending entry and presented when the OS fires it. Note that the actions ride the `PendingNotification` itself, so they survive the trip through `pending()` and `delivered()` intact — a delivered notification reports back the exact actions it was shown with.

Sources: [notification_service.dart](lib/src/notification_service.dart#L65-L91), [notification_service.dart](lib/src/notification_service.dart#L98-L125), [notification_port.dart](lib/src/domain/permission/notification_port.dart#L34-L49)

## Step 3: Receive Taps and Typed Replies

The native plugins forward every user response as an `onNotificationTap` call on the shared channel. You subscribe by calling `listenForTaps()` once and listening to the broadcast `taps` stream; each event arrives as a `NotificationInteraction` whose `actionId` tells you which button fired and whose `text` carries the typed reply when there was one.

```dart
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  ZuraffaNotificationsMacOS.registerWith();
  MethodChannelZuraffaNotifications.listenForTaps();
  MethodChannelZuraffaNotifications.taps.listen(handleTap);
  runApp(const MyApp());
}

void handleTap(NotificationInteraction tap) {
  switch (tap.actionId) {
    case 'reply':
      debugPrint('User typed: ${tap.text}');
    case 'approve':
      debugPrint('Approved ${tap.notificationId}');
    default:
      debugPrint('Body tapped ${tap.notificationId}');
  }
}
```

The ordering in that snippet is not cosmetic. `listenForTaps()` installs the method-call handler and then calls `tapsReady` so the native side flushes any tap that was buffered during a cold start; it must run **after** the Flutter binding exists, which is why it belongs in `main()` after `ensureInitialized()` and never inside plugin registration.

Sources: [method_channel_zuraffa_notifications.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_zuraffa_notifications.dart#L69-L103), [example/lib/main.dart](example/lib/main.dart#L10-L23)

## What the OS Actually Renders

The single `textInput` flag fans out into two different native APIs, and knowing which one your platform uses explains the small cosmetic differences you will see on device.

| Concern | Apple (iOS / macOS) | Android |
|---------|---------------------|---------|
| Plain button | `UNNotificationAction` | `NotificationCompat.Action.Builder` |
| Text-input action | `UNTextInputNotificationAction` | `Action.Builder` + `RemoteInput` |
| Confirm button label | Hardcoded `"Send"` | Uses the action title |
| Placeholder source | `textInputPlaceholder` | `RemoteInput` label (`placeholder` or title) |
| How actions attach | Per-notification `UNNotificationCategory` named `__zuraffa_actions_<id>` | Added directly to the notification builder |
| Typed text extraction | `UNTextInputNotificationActionResponse.userText` | `RemoteInput.getResultsFromIntent` |

On Apple, actions cannot hang off the request, so the plugin registers a dedicated category per actioned notification and points the content at it; this deliberately avoids clobbering any category your app registered itself. On Android, a text-input action attaches a `RemoteInput` keyed `zuraffa_text`, and the reply is read back from the launching intent under that same key.

Sources: [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_ios/ios/Classes/SwiftZuraffaNotificationsPlugin.swift#L128-L146), [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_ios/ios/Classes/SwiftZuraffaNotificationsPlugin.swift#L246-L289), [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L281-L322), [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L59-L70)

## The Wire Contract at a Glance

You rarely need to touch the codec directly, but seeing the exact JSON-ish shape demystifies what crosses the channel. The `actions` key is omitted entirely when the list is empty, `placeholder` is omitted when it is `null`, and the tap payload only includes `text` when the user actually typed something.

| Direction | Method | Shape |
|-----------|--------|-------|
| Dart → native | `showNotification` | `{ id, title, body, …, actions: [{ id, title, opensApp, textInput, placeholder? }] }` |
| Native → Dart | `onNotificationTap` | `{ id, actionId, deeplink?, text? }` |

```mermaid
flowchart TD
    S["showNow(actions: [reply, approve])"] --> W["toWireMap"]
    W --> W1["actions[0]: id=reply, textInput=true, placeholder set"]
    W --> W2["actions[1]: id=approve, opensApp=false, no placeholder key"]
    W1 --> N["Native renders quick-reply + button"]
    W2 --> N
    N --> T["User responds"]
    T --> P["tapFromMap → NotificationInteraction"]
    P --> P1["actionId = the action id, or 'default'"]
    P --> P2["text = typed reply, or null"]
```

An empty typed reply is preserved as an empty string rather than collapsing to `null`, which lets you distinguish "the user submitted nothing" from "the user tapped a plain button". That distinction is asserted directly in the codec tests.

Sources: [notification_wire_codec.dart](zuraffa_notifications_platform_interface/lib/src/notification_wire_codec.dart#L22-L63), [notification_wire_codec.dart](zuraffa_notifications_platform_interface/lib/src/notification_wire_codec.dart#L95-L109), [wire_codec_test.dart](zuraffa_notifications_platform_interface/test/wire_codec_test.dart#L120-L155)

## Verify It Without a Device

The pure-Dart `InMemoryNotificationAdapterV2` implements the v2 port, so you can assert the whole round trip in a unit test: that actions attach to the delivered notification, and that a simulated typed reply reaches your listener with its text. No emulator, no native build, no platform channel.

```dart
test('a typed reply reaches listeners with its text', () {
  final port = InMemoryNotificationAdapterV2();
  final seen = <NotificationInteraction>[];
  port.onInteraction(seen.add);

  port.emitInteraction(const NotificationInteraction(
    notificationId: 'n-1',
    actionId: 'reply',
    timestamp: 3000,
    text: 'approve the deploy',
  ));

  expect(seen.single.text, 'approve the deploy');
  expect(seen.single.actionId, 'reply');
});
```

The existing suite already covers the three behaviours worth copying: an action list survives `showNow` into `delivered()`, a scheduled notification keeps its actions in `pending()` while a plain one reports an empty (never `null`) list, and a typed interaction reaches `onInteraction` listeners verbatim.

Sources: [notification_port_v2.dart](lib/src/data/v2/notification_port_v2.dart#L88-L122), [text_input_actions_test.dart](test/text_input_actions_test.dart#L57-L75), [text_input_actions_test.dart](test/text_input_actions_test.dart#L77-L138)

## Troubleshooting

| Symptom | Likely cause | Fix |
|---------|--------------|-----|
| No buttons appear at all | `actions` was left at its default empty list | Pass `actions:` explicitly to `showNow` / `showScheduled` |
| A field with a placeholder renders as a plain button | `textInput: true` is missing | Set `textInput: true`; the placeholder alone does nothing |
| `tap.text` is always `null` | The tapped action is not a text-input action, or it was a body tap | Check `actionId`; only `textInput` actions produce text |
| `onNotificationTap` never fires | `listenForTaps()` was not called, or ran before the binding existed | Call it in `main()` after `WidgetsFlutterBinding.ensureInitialized()` |
| A background action still opens the app on Android | Known v1 degradation: `opensApp: false` is not yet honoured there | Treat background actions as foreground-only on Android for now |
| An existing notification lost its action set | On Apple, a caller category is never rewritten when actions are present | Give actioned notifications their own category, which the plugin does automatically |

Sources: [notification_service.dart](lib/src/notification_service.dart#L65-L75), [text_input_actions_test.dart](test/text_input_actions_test.dart#L24-L35), [method_channel_zuraffa_notifications.dart](zuraffa_notifications_platform_interface/lib/src/method_channel_zuraffa_notifications.dart#L79-L84), [ZuraffaNotificationsPlugin.kt](zuraffa_notifications_android/android/src/main/kotlin/com/zuraffa/notifications/ZuraffaNotificationsPlugin.kt#L281-L285), [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_ios/ios/Classes/SwiftZuraffaNotificationsPlugin.swift#L128-L146)

## Where to Go Next

Now that your notifications can talk back, the natural next step is to do something with those taps. Continue to [Building the Profile-Tab Inbox and Click-to-Navigate Deeplinks](5-building-the-profile-tab-inbox-and-click-to-navigate-deeplinks) to route each interaction into an inbox and navigate the user. If you have not yet sent your first notification, start from [Requesting Permissions and Sending Immediate or Scheduled Alerts](3-requesting-permissions-and-sending-immediate-or-scheduled-alerts). To understand why the same action renders through two different native APIs, read [Apple Platforms (iOS and macOS): User Notification Center and Delegate Coexistence](20-apple-platforms-ios-and-macos-user-notification-center-and-delegate-coexistence) and [Android Native Engine: Notification Compatibility, Channels, and Remote Input](21-android-native-engine-notification-compatibility-channels-and-remote-input), and for the exact byte-level contract see [Wire Protocol and Serialization Codec](18-wire-protocol-and-serialization-codec).