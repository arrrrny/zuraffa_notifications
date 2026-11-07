import 'package:zuraffa_notifications/zuraffa_notifications.dart';
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart';

/// The macOS entrypoint: registers the MethodChannel implementation with
/// the shared platform interface so `MethodChannelNotificationAdapter`
/// routes to the Swift plugin, and wires the real [NotificationPort] so
/// any app depending on this package gets OS notifications by default.
class ZuraffaNotificationsMacOS {
  static void registerWith() {
    ZuraffaNotificationsPlatform.instance = MethodChannelZuraffaNotifications();
    setPlatformNotificationPortFactory(() => MethodChannelNotificationAdapter());
    // listenForTaps is NOT called here — it requires the Flutter binding
    // to be initialized first. Call it from main() after
    // WidgetsFlutterBinding.ensureInitialized().
  }
}
