The Apple federated packages translate the platform-neutral wire protocol into real `UNUserNotificationCenter` operations, but the hardest problem they solve is not posting notifications — it is **surviving alongside other notification plugins**. iOS and macOS each expose exactly one `UNUserNotificationCenter`, and exactly one `delegate` slot. Any plugin that claims that slot silently clobbers whoever held it before. This page dissects how `ZuraffaNotificationsPlugin` and its companion `NotificationTapDelegate` post, introspect, badge, and forward taps while preserving a predecessor delegate through a proxy chain — and it documents the precise, load-bearing divergences between the iOS and macOS source files that make one plugin body compile against two different Flutter module names.

Sources: [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_ios/ios/Classes/SwiftZuraffaNotificationsPlugin.swift#L1-L36), [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_macos/macos/zuraffa_notifications_macos/Sources/zuraffa_notifications_macos/SwiftZuraffaNotificationsPlugin.swift#L1-L50)

## Registration and the Delegate Claiming Protocol

Registration is where coexistence is won or lost. Both plugins follow an identical sequence: build a `FlutterMethodChannel` on the shared channel name `zuraffa_notifications`, retain it statically so the delegate can later invoke taps back to Dart, register the method-call delegate, and then perform the critical delegate swap. The swap reads `UNUserNotificationCenter.current().delegate`, and **only if an existing delegate is present and is not already the shared tap delegate** does it stash that predecessor into `tapDelegate.previousDelegate` before installing itself. This conditional is what makes the plugin idempotent under repeated registration and non-destructive toward a plugin such as `firebase_messaging` that installed its delegate first. The predecessor is held `weak`, so the proxy never keeps a dead delegate's object graph alive.

The two files diverge at the most basic level of module import and messenger access — divergences that are not cosmetic but compile-or-fail concerns annotated with issue #6. iOS uses `import Flutter` and the `registrar.messenger()` method spelling; macOS must use `import FlutterMacOS` and the `registrar.messenger` property, because the iOS spelling does not resolve against the macOS engine. On macOS the static channel is `fileprivate` (not `private`) precisely because `NotificationTapDelegate` in the same file reads it, and the assignment must be qualified as `ZuraffaNotificationsPlugin.channel = channel` because a local `let channel` shadows the static — a bare assignment would write the local to itself.

Sources: [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_ios/ios/Classes/SwiftZuraffaNotificationsPlugin.swift#L16-L36), [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_macos/macos/zuraffa_notifications_macos/Sources/zuraffa_notifications_macos/SwiftZuraffaNotificationsPlugin.swift#L19-L50), [zuraffa_notifications.podspec](zuraffa_notifications_ios/ios/zuraffa_notifications.podspec#L4-L16), [zuraffa_notifications.podspec](zuraffa_notifications_macos/macos/zuraffa_notifications.podspec#L4-L16)

## MethodChannel Surface and the Dispatch-to-Main Invariant

The `handle` method routes seven wire methods — `showNotification`, `cancelNotification`, `cancelAllNotifications`, `getPendingNotifications`, `getDeliveredNotifications`, `openNotificationSettings`, `registerChannel`, and `setBadgeCount` — against a freshly fetched `UNUserNotificationCenter.current()`. Every asynchronous center callback (`getPendingNotificationRequests`, `getDeliveredNotifications`, `center.add`) marshals its `result(...)` back through `DispatchQueue.main.async`, because Flutter requires all channel completions to run on the platform thread. The following table maps each method to its native effect and its completion contract.

| Wire method | Native operation | Completion |
|---|---|---|
| `showNotification` | Builds content + trigger, `center.add` | `FlutterError("notification_failed")` or `nil` on main |
| `cancelNotification` | Removes pending + delivered by id, prunes action category | `true` synchronously |
| `cancelAllNotifications` | Removes all pending + delivered, prunes all action categories | `nil` synchronously |
| `getPendingNotifications` | `getPendingNotificationRequests` → `requestToMap` | list, on main |
| `getDeliveredNotifications` | `getDeliveredNotifications` → `deliveredToMap` | list, on main |
| `openNotificationSettings` | UIKit `openSettingsURLString` / AppKit notifications pref pane | `Bool` synchronously |
| `registerChannel` | Maps channel → `UNNotificationCategory` (idempotent) | `nil` synchronously |
| `setBadgeCount` | `setBadgeCount` (16.0/13.0+) or legacy icon/dock badge | `nil` synchronously |

Sources: [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_ios/ios/Classes/SwiftZuraffaNotificationsPlugin.swift#L38-L103), [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_macos/macos/zuraffa_notifications_macos/Sources/zuraffa_notifications_macos/SwiftZuraffaNotificationsPlugin.swift#L52-L125)

## Building a Request: Categories, userInfo, and Scheduling

`showNotification` reveals the plugin's central design tension: **actions attach to categories, not requests**, and the category registry is last-writer-wins per identifier. If an actioned notification reused a caller's category id, re-registering it would silently swap that caller's action set. The resolution is to mint a **per-notification category** namespaced `__zuraffa_actions_<id>` whenever actions are present, leaving a caller-supplied category untouched otherwise. Deeplink, payload, and the raw actions list ride inside `content.userInfo` so the tap handler can reconstruct them verbatim. Scheduling converts an epoch-millisecond `scheduledAt` into a `UNTimeIntervalNotificationTrigger` with `timeInterval: max(1, interval)` and `repeats: false`; absent a future timestamp the request uses a `nil` trigger for immediate delivery.

The macOS file carries an additional, hard-won correctness rule at the top of both `handle` and `showNotification`: arguments must be **cast, never string-interpolated**. Under the old `[String: Any?]` cast, interpolating a value out of the Optional-valued dictionary baked the literal `Optional(<id>)` into the identity string; the per-notification category was then registered under a double-wrapped identifier the content never carried, `UNUserNotificationCenter` matched nothing, and action buttons silently never rendered on macOS. macOS therefore uses `[String: Any]` throughout and `as? String ?? ""` extraction, while iOS retains the `[String: Any?]` interpolation style. macOS also sets `content.sound = .default` explicitly; iOS omits it.

Sources: [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_ios/ios/Classes/SwiftZuraffaNotificationsPlugin.swift#L107-L191), [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_macos/macos/zuraffa_notifications_macos/Sources/zuraffa_notifications_macos/SwiftZuraffaNotificationsPlugin.swift#L56-L69), [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_macos/macos/zuraffa_notifications_macos/Sources/zuraffa_notifications_macos/SwiftZuraffaNotificationsPlugin.swift#L129-L217)

## The Category Registry and Its Pruning Lifecycle

Because `setNotificationCategories` **replaces the entire set**, the plugin maintains a process-wide `static var registeredCategories: [String: UNNotificationCategory]` and re-submits the whole dictionary on every mutation. `registerCategory` builds native actions — choosing `UNTextInputNotificationAction` when `textInput` is true (with a hardcoded `"Send"` button title and the caller's placeholder) and plain `UNNotificationAction` otherwise, mapping `opensApp` to the `.foreground` option — then writes the category and re-applies the full set. The pruning lifecycle prevents unbounded growth: `pruneActionCategory` removes a single per-notification category on cancel, and `pruneActionCategories` sweeps every key prefixed `__zuraffa_actions_` on cancel-all, both times preserving caller-registered categories. The only structural divergence here is that iOS re-applies `Array(...values)` while macOS re-applies `Set(...values)`, matching each platform's `setNotificationCategories` overload.

Sources: [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_ios/ios/Classes/SwiftZuraffaNotificationsPlugin.swift#L238-L320), [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_macos/macos/zuraffa_notifications_macos/Sources/zuraffa_notifications_macos/SwiftZuraffaNotificationsPlugin.swift#L264-L348)

## Badge, Introspection, and Settings Branches

Badge setting branches on OS version: on iOS 16.0 / macOS 13.0 and above it calls the native `center.setBadgeCount(count)`; below that threshold it falls back to `UIApplication.shared.applicationIconBadgeNumber` under `canImport(UIKit)` or `NSApp.dockTile.badgeLabel` under `canImport(AppKit)`. This dual `#if canImport` structure is what lets a single source file serve both platforms — UIKit is iOS-only, so the macOS file guards `import UIKit` behind `#if canImport(UIKit)` and relies on the same branch guards at every call site. Introspection is symmetric: `contentToMap` projects identifier, title, body, subtitle, category, deeplink, payload, actions, and a hardcoded `"importance": "default"` back into a wire map, with `requestToMap` and `deliveredToMap` as thin wrappers. `openSettings` opens `UIApplication.openSettingsURLString` on UIKit or the `x-apple.systempreferences:com.apple.preference.notifications` pane via `NSWorkspace` on AppKit.

Sources: [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_ios/ios/Classes/SwiftZuraffaNotificationsPlugin.swift#L195-L342), [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_macos/macos/zuraffa_notifications_macos/Sources/zuraffa_notifications_macos/SwiftZuraffaNotificationsPlugin.swift#L221-L371)

## Delegate Coexistence and Tap Forwarding

The `NotificationTapDelegate` singleton is the heart of coexistence. Its two `UNUserNotificationCenterDelegate` methods — `willPresent` (foreground presentation) and `didReceive` (response/tap) — each **first offer the call to `previousDelegate`**, ensuring the completion handler fires exactly once through whichever delegate ultimately owns it, and only fall back to presenting `[.banner, .list, .sound]` (or `[.alert, .sound]` pre-iOS-14/macOS-11) themselves when no predecessor handles it. The macOS file must use **optional chaining** on the delegate methods (`previous.userNotificationCenter?(...)`) because the protocol witnesses are `@objc optional`; it checks whether the optional call returned non-nil to decide if the proxy handled the event, whereas iOS calls the method directly. After the presentation/response is dispatched, the delegate filters out `UNNotificationDismissActionIdentifier` (a swipe-dismiss is not an open and must not fire a phantom `opened` engagement), normalizes the default action to `"default"`, extracts quick-reply text, and invokes `onNotificationTap` on the main thread. The text-response type differs by platform: iOS casts to `UNTextInputNotificationActionResponse`, macOS to `UNTextInputNotificationResponse`.

The following diagram shows the delegate coexistence chain and the tap-forwarding path back to Dart.

```mermaid
sequenceDiagram
    participant Other as Other UN Plugin
    participant Center as UNUserNotificationCenter
    participant Tap as NotificationTapDelegate.shared
    participant Prev as previousDelegate (weak)
    participant Dart as Dart (onNotificationTap)

    Note over Center,Tap: register(): if existing delegate ≠ shared,<br/>stash it as previousDelegate, then claim slot
    Other->>Center: installed its delegate first
    Center->>Tap: willPresent / didReceive
    alt previousDelegate exists
        Tap->>Prev: forward call (completion fires once, through it)
    else no predecessor
        Tap->>Tap: present [.banner,.list,.sound] / completion()
    end
    Note over Tap: dismiss action? → stop (no phantom opened)
    Tap->>Dart: invokeMethod("onNotificationTap", {id,actionId,deeplink,text?}) on main
```

Sources: [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_ios/ios/Classes/SwiftZuraffaNotificationsPlugin.swift#L345-L429), [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_macos/macos/zuraffa_notifications_macos/Sources/zuraffa_notifications_macos/SwiftZuraffaNotificationsPlugin.swift#L373-L464)

## iOS and macOS Divergence Reference

The two plugin bodies are deliberately near-identical, but every difference is a compile gate or a platform-behavior fix. This table consolidates them for quick reference when porting changes between the files.

| Concern | iOS | macOS |
|---|---|---|
| Flutter module | `import Flutter` | `import FlutterMacOS` (issue #6) |
| Messenger access | `registrar.messenger()` | `registrar.messenger` property |
| Static channel visibility | `private` | `fileprivate` (delegate reads it) |
| Channel assignment | `channel = channel` | `ZuraffaNotificationsPlugin.channel = channel` (shadowing) |
| Argument map cast | `[String: Any?]` + interpolation | `[String: Any]` + `as?`/nil-coalesce (Optional-poison fix) |
| Category set re-apply | `Array(...values)` | `Set(...values)` |
| Delegate method call | direct call | optional chaining `?(...)` (issue #6) |
| Text-response type | `UNTextInputNotificationActionResponse` | `UNTextInputNotificationResponse` |
| Sound | implicit | explicit `content.sound = .default` |
| Minimum OS | iOS 13.0 | macOS 10.15 |

Sources: [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_ios/ios/Classes/SwiftZuraffaNotificationsPlugin.swift#L1-L36), [SwiftZuraffaNotificationsPlugin.swift](zuraffa_notifications_macos/macos/zuraffa_notifications_macos/Sources/zuraffa_notifications_macos/SwiftZuraffaNotificationsPlugin.swift#L1-L50), [zuraffa_notifications.podspec](zuraffa_notifications_ios/ios/zuraffa_notifications.podspec#L14-L16), [zuraffa_notifications.podspec](zuraffa_notifications_macos/macos/zuraffa_notifications.podspec#L13-L16)

## Where the Native Bridge Connects to Dart

Each federated package's Dart entrypoint simply installs the shared `MethodChannelZuraffaNotifications` as the platform instance; macOS additionally wires the real `NotificationPort` factory and defers `listenForTaps()` to `main()` after the binding is initialized, while iOS calls `listenForTaps()` directly from `registerWith()`. The native `onNotificationTap` invocations documented above are the wire-level counterpart of that Dart listener, and the cold-start buffering and codec that carry these taps are covered separately.

Sources: [zuraffa_notifications_ios.dart](zuraffa_notifications_ios/lib/zuraffa_notifications_ios.dart#L1-L9), [zuraffa_notifications_macos.dart](zuraffa_notifications_macos/lib/zuraffa_notifications_macos.dart#L1-L16)

## Suggested Next Steps

Continue the Deep Dive → Native Platform Implementations track with [Android Native Engine: Notification Compatibility, Channels, and Remote Input](21-android-native-engine-notification-compatibility-channels-and-remote-input) to contrast the UN delegate proxy against Android's notification compatibility surface. For the wire events these delegates emit, read [Native-to-Dart Tap Forwarding and Cold-Start Buffering](19-native-to-dart-tap-forwarding-and-cold-start-buffering) and [Wire Protocol and Serialization Codec](18-wire-protocol-and-serialization-codec). To see how action buttons and quick-reply text originate on the Dart side, revisit [Adding Action Buttons and OS Quick-Reply Text Inputs](4-adding-action-buttons-and-os-quick-reply-text-inputs).