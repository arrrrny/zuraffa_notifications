// The macOS Flutter engine exposes its API as the FlutterMacOS module;
// "import Flutter" is the iOS name and does not resolve in a macOS target
// (issue #6). The two are source-compatible for everything this plugin uses.
import FlutterMacOS
import UserNotifications
// UIKit is iOS-only: importing it unconditionally made the macOS target
// uncompilable (issue #6). The platform-specific call sites below already
// branch on canImport, so the guard here is all the macOS build needs.
#if canImport(UIKit)
import UIKit
#endif

/// The iOS/macOS implementation of zuraffa_notifications: real
/// UNUserNotificationCenter — immediate posting, cancellation, pending
/// and delivered introspection, settings launch, the app badge count,
/// deeplink passthrough, and tap forwarding back to Dart
/// (onNotificationTap) — with per-notification action buttons and
/// OS text-input quick replies whose typed text rides the tap.
public class ZuraffaNotificationsPlugin: NSObject, FlutterPlugin {
  private static let channelName = "zuraffa_notifications"

  // fileprivate, not private: NotificationTapDelegate in this file reads
  // it to forward taps, and a private static is invisible to it (issue #6).
  fileprivate static var channel: FlutterMethodChannel?

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: channelName,
      // macOS exposes the messenger as a property; messenger() is the
      // iOS spelling and does not compile against FlutterMacOS (issue #6).
      binaryMessenger: registrar.messenger
    )
    let instance = ZuraffaNotificationsPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
    // Qualified: the local channel above shadows the static, so a bare
    // assignment was writing the let to itself (issue #6).
    ZuraffaNotificationsPlugin.channel = channel

    // Tap forwarding: the plugin proxies the notification center's
    // delegate so foreground presentation and background taps both
    // reach Dart — a delegate another UN plugin installed first keeps
    // receiving its callbacks through the proxy instead of being
    // clobbered by this assignment.
    let center = UNUserNotificationCenter.current()
    let tapDelegate = NotificationTapDelegate.shared
    if let existing = center.delegate, existing !== tapDelegate {
      tapDelegate.previousDelegate = existing
    }
    center.delegate = tapDelegate
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let center = UNUserNotificationCenter.current()

    switch call.method {
    case "showNotification":
      // Arguments decode as a plain NSDictionary. Cast to [String: Any] and
      // extract fields with as?, NEVER string interpolation: on the old
      // [String: Any?] cast every value carried the dictionary's own
      // Optional, so interpolating it rendered "Optional(<id>)" into the
      // identity string — the per-notification action category was then
      // registered under a double-wrapped identifier the content never
      // carried, UNUserNotificationCenter matched nothing, and action
      // buttons silently never rendered on macOS.
      guard let map = call.arguments as? [String: Any] else {
        result(FlutterError(code: "bad_args", message: "Expected a map", details: nil))
        return
      }
      showNotification(map, center: center, result: result)

    case "cancelNotification":
      let id = (call.arguments as? String) ?? ""
      center.removePendingNotificationRequests(withIdentifiers: [id])
      center.removeDeliveredNotifications(withIdentifiers: [id])
      pruneActionCategory("__zuraffa_actions_\(id)", center: center)
      result(true)

    case "cancelAllNotifications":
      center.removeAllPendingNotificationRequests()
      center.removeAllDeliveredNotifications()
      pruneActionCategories(center: center)
      result(nil)

    case "getPendingNotifications":
      center.getPendingNotificationRequests { requests in
        DispatchQueue.main.async {
          result(requests.map { self.requestToMap($0) })
        }
      }

    case "getDeliveredNotifications":
      center.getDeliveredNotifications { notifications in
        DispatchQueue.main.async {
          result(notifications.map { self.deliveredToMap($0) })
        }
      }

    case "openNotificationSettings":
      result(openSettings())

    case "registerChannel":
      // iOS categories map from the channel map; UNNotificationCategory
      // registration is idempotent per identifier.
      guard let map = call.arguments as? [String: Any] else {
        result(nil)
        return
      }
      registerCategory(map, center: center)
      result(nil)

    case "setBadgeCount":
      // The iOS/Android launcher count the user changes by reading
      // notifications: a real icon badge on iOS, the dock label on
      // macOS.
      guard let count = call.arguments as? Int else {
        result(FlutterError(code: "bad_args", message: "Expected an int", details: nil))
        return
      }
      setBadgeCount(count, center: center)
      result(nil)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - show

  private func showNotification(
    _ map: [String: Any],
    center: UNUserNotificationCenter,
    result: @escaping FlutterResult
  ) {
    // Cast, never interpolate: string-interpolating a value out of an
    // Optional-valued map bakes "Optional(<value>)" into the string (see
    // handle()) and poisoned every identity comparison downstream.
    let id = map["id"] as? String ?? ""
    let title = map["title"] as? String ?? ""
    let body = map["body"] as? String ?? ""
    let subtitle = map["subtitle"] as? String
    let category = map["category"] as? String
    let deeplink = map["deeplink"] as? String
    let payload = map["payload"] as? [String: Any]
    let scheduledAt = map["scheduledAt"] as? Int
    let actions = parseActions(map["actions"])

    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    if let subtitle = subtitle, !subtitle.isEmpty {
      content.subtitle = subtitle
    }
    if !actions.isEmpty {
      // Actions hang off categories, not requests — and the category
      // registry is last-writer-wins per id, so re-registering a caller
      // category here would silently swap its action set. Always give
      // an actioned notification its own per-notification category.
      let actionCategoryId = "__zuraffa_actions_\(id)"
      content.categoryIdentifier = actionCategoryId
      registerCategory(
        [
          "id": actionCategoryId, "name": title, "importance": "default",
        ],
        actions: actions,
        center: center
      )
    } else if let category = category, !category.isEmpty {
      content.categoryIdentifier = category
      // The caller category keeps whatever action set it was registered
      // with via setNotificationCategories — never rewritten here.
    }
    // Deeplink + payload ride userInfo so the tap handler can hand
    // them back to Dart verbatim.
    var userInfo: [String: Any] = [:]
    if let deeplink = deeplink, !deeplink.isEmpty {
      userInfo["deeplink"] = deeplink
    }
    if let payload = payload {
      userInfo["payload"] = payload
    }
    if let actionsRaw = map["actions"] as? [Any] {
      userInfo["actions"] = actionsRaw
    }
    content.userInfo = userInfo
    content.sound = .default

    let request: UNNotificationRequest
    if let scheduledAt = scheduledAt, scheduledAt > 0 {
      // Scheduled: fire at the epoch-ms timestamp.
      let interval = Double(scheduledAt) / 1000.0 - Date().timeIntervalSince1970
      let trigger = UNTimeIntervalNotificationTrigger(
        timeInterval: max(1, interval),
        repeats: false
      )
      request = UNNotificationRequest(
        identifier: id, content: content, trigger: trigger
      )
    } else {
      request = UNNotificationRequest(
        identifier: id, content: content, trigger: nil
      )
    }

    center.add(request) { error in
      DispatchQueue.main.async {
        if let error = error {
          result(FlutterError(
            code: "notification_failed",
            message: error.localizedDescription,
            details: nil
          ))
        } else {
          result(nil)
        }
      }
    }
  }

  // MARK: - badge

  private func setBadgeCount(_ count: Int, center: UNUserNotificationCenter) {
    if #available(iOS 16.0, macOS 13.0, *) {
      center.setBadgeCount(count)
    } else {
      #if canImport(UIKit)
        UIApplication.shared.applicationIconBadgeNumber = count
      #elseif canImport(AppKit)
        NSApp.dockTile.badgeLabel = count > 0 ? "\(count)" : nil
      #endif
    }
  }

  // MARK: - introspection mapping

  private func contentToMap(
    _ identifier: String, _ content: UNNotificationContent
  ) -> [String: Any?] {
    return [
      "id": identifier,
      "title": content.title,
      "body": content.body,
      "subtitle": content.subtitle.isEmpty ? nil : content.subtitle,
      "category": content.categoryIdentifier.isEmpty
        ? nil : content.categoryIdentifier,
      "deeplink": content.userInfo["deeplink"] as? String,
      "payload": content.userInfo["payload"] as? [String: Any],
      "actions": content.userInfo["actions"] as? [Any],
      "importance": "default",
    ]
  }

  private func requestToMap(_ request: UNNotificationRequest) -> [String: Any?] {
    return contentToMap(request.identifier, request.content)
  }

  private func deliveredToMap(
    _ notification: UNNotification
  ) -> [String: Any?] {
    return contentToMap(
      notification.request.identifier, notification.request.content
    )
  }

  // MARK: - categories (channel equivalent)

  /// Categories registered this process. setNotificationCategories
  /// replaces the whole set, so every registration carries the
  /// previously registered ones along — a per-notification category
  /// would otherwise wipe the app's other categories.
  private static var registeredCategories: [String: UNNotificationCategory] = [:]

  /// Parses the wire actions list (id, title, opensApp, textInput,
  /// placeholder?) into raw action maps. Elements are cast to
  /// [String: Any] — see handle() for why identity fields must never
  /// travel through Optional string interpolation.
  private func parseActions(_ raw: Any?) -> [[String: Any]] {
    guard let list = raw as? [Any] else { return [] }
    return list.compactMap { $0 as? [String: Any] }
  }

  private func registerCategory(
    _ map: [String: Any],
    actions: [[String: Any]] = [],
    center: UNUserNotificationCenter
  ) {
    let id = map["id"] as? String ?? ""
    guard !id.isEmpty else { return }
    let nativeActions: [UNNotificationAction] = actions.map { action in
      let actionId = action["id"] as? String ?? ""
      let title = action["title"] as? String ?? actionId
      let opensApp = action["opensApp"] as? Bool ?? true
      let options: UNNotificationActionOptions = opensApp ? [.foreground] : []
      if action["textInput"] as? Bool == true {
        return UNTextInputNotificationAction(
          identifier: actionId,
          title: title,
          options: options,
          textInputButtonTitle: "Send",
          textInputPlaceholder: (action["placeholder"] as? String) ?? ""
        )
      }
      return UNNotificationAction(
        identifier: actionId,
        title: title,
        options: options
      )
    }
    ZuraffaNotificationsPlugin.registeredCategories[id] = UNNotificationCategory(
      identifier: id,
      actions: nativeActions,
      intentIdentifiers: [],
      options: []
    )
    center.setNotificationCategories(
      Set(ZuraffaNotificationsPlugin.registeredCategories.values)
    )
  }

  /// Drops the per-notification action category registered for a
  /// notification that was just cancelled, so the registry does not
  /// grow without bound across shows and cancels.
  private func pruneActionCategory(
    _ categoryId: String, center: UNUserNotificationCenter
  ) {
    guard
      ZuraffaNotificationsPlugin.registeredCategories.removeValue(
        forKey: categoryId) != nil
    else { return }
    center.setNotificationCategories(
      Set(ZuraffaNotificationsPlugin.registeredCategories.values)
    )
  }

  /// cancelAll counterpart: prunes every per-notification action
  /// category, keeping caller-registered categories intact.
  private func pruneActionCategories(center: UNUserNotificationCenter) {
    let before = ZuraffaNotificationsPlugin.registeredCategories.count
    ZuraffaNotificationsPlugin.registeredCategories.keys
      .filter { $0.hasPrefix("__zuraffa_actions_") }
      .forEach {
        ZuraffaNotificationsPlugin.registeredCategories.removeValue(forKey: $0)
      }
    if ZuraffaNotificationsPlugin.registeredCategories.count != before {
      center.setNotificationCategories(
        Set(ZuraffaNotificationsPlugin.registeredCategories.values)
      )
    }
  }

  // MARK: - settings

  private func openSettings() -> Bool {
    #if canImport(UIKit)
      guard let url = URL(string: UIApplication.openSettingsURLString),
        UIApplication.shared.canOpenURL(url)
      else { return false }
      UIApplication.shared.open(url)
      return true
    #elseif canImport(AppKit)
      guard
        let url = URL(
          string: "x-apple.systempreferences:com.apple.preference.notifications"
        )
      else { return false }
      NSWorkspace.shared.open(url)
      return true
    #else
      return false
    #endif
  }
}

/// Forwards notification presentation and taps back to Dart over the
/// plugin channel (onNotificationTap → id, actionId, deeplink,
/// text?), and
/// proxies any delegate another UN plugin installed first so
/// coexisting plugins keep receiving its callbacks.
public class NotificationTapDelegate: NSObject,
  UNUserNotificationCenterDelegate {
  static let shared = NotificationTapDelegate()

  /// The delegate installed before this plugin claimed the center
  /// (another notification plugin's, e.g. firebase_messaging) — its
  /// callbacks keep firing through this proxy.
  weak var previousDelegate: UNUserNotificationCenterDelegate?

  /// Show banners while the app is in the foreground. A coexisting
  /// plugin's delegate (if any) decides the presentation instead —
  /// the completion handler must fire exactly once, through it.
  public func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler:
      @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    if let previous = previousDelegate {
      // UNUserNotificationCenterDelegate's methods are @objc optional, so the
      // witness is an optional function: optional chaining yields nil when the
      // proxy does not implement it, and this plugin then presents itself
      // (issue #6 — the previous bare call did not compile on macOS).
      let handled: Void? = previous.userNotificationCenter?(
        center, willPresent: notification,
        withCompletionHandler: completionHandler
      )
      if handled != nil { return }
    }
    if #available(iOS 14.0, macOS 11.0, *) {
      completionHandler([.banner, .list, .sound])
    } else {
      completionHandler([.alert, .sound])
    }
  }

  public func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    // A coexisting plugin's delegate (if any) handles the response;
    // the completion handler fires exactly once, through it. Optional
    // chaining because the delegate method is @objc optional (issue #6).
    if let previous = previousDelegate,
      previous.userNotificationCenter?(
        center, didReceive: response, withCompletionHandler: completionHandler
      ) != nil
    {
      // handled by the proxy
    } else {
      completionHandler()
    }

    // A swipe-dismiss also arrives here, but it is not an open —
    // don't forward it as a tap (that would mark the entry read and
    // fire a phantom opened engagement).
    guard response.actionIdentifier != UNNotificationDismissActionIdentifier
    else { return }

    let content = response.notification.request.content
    let actionId = response.actionIdentifier == UNNotificationDefaultActionIdentifier
      ? "default"
      : response.actionIdentifier
    var tap: [String: Any?] = [
      "id": response.notification.request.identifier,
      "actionId": actionId,
      "deeplink": content.userInfo["deeplink"] as? String,
    ]
    if let textResponse = response as? UNTextInputNotificationResponse {
      tap["text"] = textResponse.userText
    }
    // Delegate callbacks run on a secondary queue; the channel
    // invoke must ride the platform (main) thread like every other
    // completion in this file.
    if let channel = ZuraffaNotificationsPlugin.channel {
      DispatchQueue.main.async {
        channel.invokeMethod("onNotificationTap", arguments: tap)
      }
    }
  }
}

#if canImport(AppKit)
import AppKit
#endif
