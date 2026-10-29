import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart';

/// The macos entrypoint.
class ZuraffaNotificationsMacOS {
  static void registerWith() {
    ZuraffaNotificationsPlatform.instance = MethodChannelZuraffaNotifications();
    MethodChannelZuraffaNotifications.listenForTaps();
  }
}
