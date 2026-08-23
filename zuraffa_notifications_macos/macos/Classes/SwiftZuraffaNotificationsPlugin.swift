import Flutter
import UserNotifications
import UIKit

/// The iOS/macOS implementation of zuraffa_notifications: real
/// UNUserNotificationCenter — immediate posting, cancellation, pending
/// and delivered introspection, and settings launch.
public class ZuraffaNotificationsPlugin: NSObject, FlutterPlugin {
  private static let channelName = "zuraffa_notifications"

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: registrar.messenger()
    )
    let instance = ZuraffaNotificationsPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let center = UNUserNotificationCenter.current()

    switch call.method {
    case "showNotification":
      guard let map = call.arguments as? [String: Any?] else {
        result(FlutterError(code: "bad_args", message: "Expected a map", details: nil))
        return
      }
      showNotification(map, center: center, result: result)

    case "cancelNotification":
      let id = (call.arguments as? String) ?? ""
      center.removePendingNotificationRequests(withIdentifiers: [id])
      center.removeDeliveredNotifications(withIdentifiers: [id])
      result(true)

    case "cancelAllNotifications":
      center.removeAllPendingNotificationRequests()
      center.removeAllDeliveredNotifications()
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
      guard let map = call.arguments as? [String: Any?] else {
        result(nil)
        return
      }
      registerCategory(map, center: center)
      result(nil)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - show

  private func showNotification(
    _ map: [String: Any?],
    center: UNUserNotificationCenter,
    result: @escaping FlutterResult
  ) {
    let id = "\(map["id"] ?? "")"
    let title = "\(map["title"] ?? "")"
    let body = "\(map["body"] ?? "")"
    let subtitle = map["subtitle"] as? String
    let category = map["category"] as? String
    let scheduledAt = map["scheduledAt"] as? Int

    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    if let subtitle = subtitle, !subtitle.isEmpty {
      content.subtitle = subtitle
    }
    if let category = category, !category.isEmpty {
      content.categoryIdentifier = category
      registerCategory([
        "id": category, "name": category, "importance": "default",
      ], center: center)
    }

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

  // MARK: - introspection mapping

  private func requestToMap(_ request: UNNotificationRequest) -> [String: Any?] {
    let content = request.content
    return [
      "id": request.identifier,
      "title": content.title,
      "body": content.body,
      "subtitle": content.subtitle.isEmpty ? nil : content.subtitle,
      "category": content.categoryIdentifier.isEmpty
        ? nil : content.categoryIdentifier,
      "importance": "default",
    ]
  }

  private func deliveredToMap(
    _ notification: UNNotification
  ) -> [String: Any?] {
    let content = notification.request.content
    return [
      "id": notification.request.identifier,
      "title": content.title,
      "body": content.body,
      "subtitle": content.subtitle.isEmpty ? nil : content.subtitle,
      "category": content.categoryIdentifier.isEmpty
        ? nil : content.categoryIdentifier,
      "importance": "default",
    ]
  }

  // MARK: - categories (channel equivalent)

  private func registerCategory(
    _ map: [String: Any?],
    center: UNUserNotificationCenter
  ) {
    let id = "\(map["id"] ?? "")"
    guard !id.isEmpty else { return }
    let category = UNNotificationCategory(
      identifier: id,
      actions: [],
      intentIdentifiers: [],
      options: []
    )
    center.setNotificationCategories([category])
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

#if canImport(AppKit)
import AppKit
#endif
