import 'package:flutter/services.dart' as services;
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart';

/// The `MethodChannel` binding of the platform interface's messenger seam.
class FlutterNotificationMessenger implements NotificationMessenger {
  /// Creates the messenger on [channel], defaulting to the family's shared
  /// channel.
  FlutterNotificationMessenger([services.MethodChannel? channel])
    : _channel =
          channel ??
          const services.MethodChannel(
            MethodChannelZuraffaNotifications.channelName,
          );

  final services.MethodChannel _channel;

  @override
  Future<T?> invokeMethod<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on services.MissingPluginException {
      // The interface is kernel-only, so the seam speaks the kernel's error
      // types: translate the host's same-named exception into them, or an
      // `on MissingPluginException` at the seam never matches on Flutter.
      throw MissingPluginException(method);
    }
  }

  @override
  void setMethodCallHandler(
    Future<Object?> Function(String method, Object? arguments)? handler,
  ) {
    _channel.setMethodCallHandler(
      handler == null ? null : (call) => handler(call.method, call.arguments),
    );
  }
}

/// Installs the Flutter messenger over the unavailable default, keeping any
/// messenger a test (or the host) already installed.
void installNotificationMessenger() {
  if (notificationMessenger is! UnavailableNotificationMessenger) {
    return;
  }
  notificationMessenger = FlutterNotificationMessenger();
}
