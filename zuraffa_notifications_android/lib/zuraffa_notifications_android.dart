import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart';

/// The android entrypoint.
class ZuraffaNotificationsAndroid {
  static void registerWith() {
    ZuraffaNotificationsPlatform.instance = MethodChannelZuraffaNotifications();
    MethodChannelZuraffaNotifications.listenForTaps();
  }
}
