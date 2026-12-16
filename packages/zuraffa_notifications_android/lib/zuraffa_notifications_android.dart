import 'package:zuraffa_notifications/zuraffa_notifications.dart';
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart';

/// The android entrypoint.
class ZuraffaNotificationsAndroid {
  static void registerWith() {
    final platform = MethodChannelZuraffaNotifications();
    ZuraffaNotificationsPlatform.instance = platform;
    platformNotificationPorts.register(
      MethodChannelNotificationAdapter(platform: platform),
    );
    // listenForTaps is NOT called here: it needs the Flutter binding, so the
    // app calls ZuraffaNotificationsPlatform.instance.listenForTaps() from
    // main() after WidgetsFlutterBinding.ensureInitialized().
  }
}
