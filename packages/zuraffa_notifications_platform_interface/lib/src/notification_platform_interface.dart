import 'dart:async';

import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'notification_port_v2.dart';
import 'notification_tap_router.dart';

/// Wire vocabulary for notification importance over the channel.
abstract final class NotificationImportanceWire {
  static const unspecified = 'unspecified';
  static const low = 'low';
  static const standard = 'default';
  static const high = 'high';

  /// Maps the package's typed enum onto the wire string.
  static String fromIndex(int index) {
    switch (index) {
      case 0:
        return unspecified;
      case 1:
        return low;
      case 2:
        return standard;
      case 3:
        return high;
      default:
        return standard;
    }
  }

  /// Maps a wire string back onto the typed enum index.
  static int toIndex(String wire) {
    switch (wire) {
      case unspecified:
        return 0;
      case low:
        return 1;
      case standard:
        return 2;
      case high:
        return 3;
      default:
        return 2;
    }
  }
}

/// The native notification contract every platform package implements.
///
/// Channel protocol (method → arguments → result):
/// - `showNotification` → the notification map (id, title, body,
///   subtitle?, category?, deeplink?, payload?, importance,
///   scheduledAt?, actions?) → `null`. `actions`, when present, is a
///   list of action maps (id, title, opensApp, textInput,
///   placeholder?) presented as native notification buttons (or OS
///   text-input quick replies when textInput is true).
/// - `cancelNotification` → `[String id]` → `bool`.
/// - `cancelAllNotifications` → none → `null`.
/// - `getPendingNotifications` → none → `List<Map<Object?, Object?>>`.
/// - `getDeliveredNotifications` → none → `List<Map<Object?, Object?>>`.
/// - `openNotificationSettings` → none → `bool`.
/// - `registerChannel` → channel map (id, name, description?,
///   importance) → `null`.
/// - `setBadgeCount` → `[int count]` → `null`.
/// - `tapsReady` → none → `null` — Dart's tap handler is live; native
///   flushes any cold-start tap it buffered before the isolate was up.
/// - `onNotificationTap` (native → Dart) → tap map (id, actionId?,
///   deeplink?, text?) — the plugins invoke it when the user taps;
///   `text` carries what the user typed into a text-input action
///   (absent for plain body taps and plain action buttons).
abstract class ZuraffaNotificationsPlatform extends PlatformInterface
    implements ZfaPlatformPort {
  /// Constructs a platform interface.
  ZuraffaNotificationsPlatform() : super(token: _token);

  static final Object _token = Object();

  static ZuraffaNotificationsPlatform _instance =
      DefaultZuraffaNotificationsPlatform();

  /// The active instance (platform packages replace at registration).
  static ZuraffaNotificationsPlatform get instance => _instance;

  /// Platform packages set this to their native implementation.
  static set instance(ZuraffaNotificationsPlatform value) {
    PlatformInterface.verifyToken(value, _token);
    _instance = value;
  }

  /// Shows (or schedules when `scheduledAt` is set) a notification.
  Future<void> showNotification(Map<String, Object?> notification);

  /// Cancels the pending notification [id]; returns whether one was
  /// removed.
  Future<bool> cancelNotification(String id);

  /// Cancels every pending notification.
  Future<void> cancelAllNotifications();

  /// Pending notifications (immediate + scheduled).
  Future<List<Map<String, Object?>>> getPendingNotifications();

  /// Delivered notifications.
  Future<List<Map<String, Object?>>> getDeliveredNotifications();

  /// Opens the OS notification settings; returns whether launched.
  Future<bool> openNotificationSettings();

  /// Registers a channel/category for grouping (idempotent).
  Future<void> registerChannel(Map<String, Object?> channel);

  /// Sets the app badge count (iOS icon badge / macOS dock label /
  /// Android best-effort, launcher-dependent).
  Future<void> setBadgeCount(int count);

  /// The stream of notification taps the native plugins forward as
  /// `onNotificationTap` invocations.
  ///
  /// Backed by the process-wide [notificationTapRouter], which
  /// `NotificationsModule.stop()` closes and recreates.
  Stream<NotificationInteraction> get taps => notificationTapRouter.taps;

  /// Wires the channel's native→Dart tap events onto [taps].
  ///
  /// Must be called AFTER the Flutter binding is initialized (from
  /// `main()` after `WidgetsFlutterBinding.ensureInitialized()`, or a
  /// post-frame callback): calling it during plugin registration throws
  /// because the binary messenger is not yet available. Idempotent.
  Future<void> listenForTaps() async {}

  /// Releases everything this platform holds (the tap handler and any
  /// native resources). Idempotent, never throws.
  @override
  Future<void> dispose() async {}
}

/// The fallback used before a platform package registers: every
/// operation is a safe no-op (nothing shows, nothing errors).
class DefaultZuraffaNotificationsPlatform extends ZuraffaNotificationsPlatform {
  @override
  Future<void> showNotification(Map<String, Object?> notification) async {}

  @override
  Future<bool> cancelNotification(String id) async => false;

  @override
  Future<void> cancelAllNotifications() async {}

  @override
  Future<List<Map<String, Object?>>> getPendingNotifications() async => [];

  @override
  Future<List<Map<String, Object?>>> getDeliveredNotifications() async => [];

  @override
  Future<bool> openNotificationSettings() async => false;

  @override
  Future<void> registerChannel(Map<String, Object?> channel) async {}

  @override
  Future<void> setBadgeCount(int count) async {}
}
