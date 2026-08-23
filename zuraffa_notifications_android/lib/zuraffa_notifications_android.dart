import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart';

/// The Android entrypoint: registers the MethodChannel implementation
/// with the shared platform interface.
class ZuraffaNotificationsAndroid {
  static void registerWith() {
    ZuraffaNotificationsPlatform.instance =
        MethodChannelZuraffaNotifications();
  }
}
