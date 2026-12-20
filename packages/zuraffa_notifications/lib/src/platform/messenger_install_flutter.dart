import 'package:flutter/services.dart';
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart';

/// The `MethodChannel` binding of the platform interface's messenger seam.
class FlutterNotificationMessenger implements NotificationMessenger {
  /// Creates the messenger on [channel], defaulting to the family's shared
  /// channel.
  FlutterNotificationMessenger([MethodChannel? channel])
    : _channel =
          channel ??
          const MethodChannel(MethodChannelZuraffaNotifications.channelName);

  final MethodChannel _channel;

  @override
  Future<T?> invokeMethod<T>(String method, [Object? arguments]) =>
      _channel.invokeMethod<T>(method, arguments);

  @override
  void setMethodCallHandler(
    Future<Object?> Function(String method, Object? arguments)? handler,
  ) {
    _channel.setMethodCallHandler(
      handler == null ? null : (call) => handler(call.method, call.arguments),
    );
  }
}

bool _installed = false;

/// Installs the Flutter messenger once, keeping any messenger a test (or the
/// host) already installed.
void installNotificationMessenger() {
  if (_installed || notificationMessenger is FlutterNotificationMessenger) {
    return;
  }
  _installed = true;
  notificationMessenger = FlutterNotificationMessenger();
}
