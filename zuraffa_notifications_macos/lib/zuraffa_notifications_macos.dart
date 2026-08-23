import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart';

/// The macOS entrypoint.
class ZuraffaNotificationsMacOS {
  static void registerWith() {
    ZuraffaNotificationsPlatform.instance =
        MethodChannelZuraffaNotifications();
  }
}
