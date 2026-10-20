import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart';

/// The ios entrypoint.
class ZuraffaNotificationsIOS {
  static void registerWith() {
    ZuraffaNotificationsPlatform.instance = MethodChannelZuraffaNotifications();
    MethodChannelZuraffaNotifications.listenForTaps();
  }
}
