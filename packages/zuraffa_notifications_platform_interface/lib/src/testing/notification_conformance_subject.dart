import 'package:flutter/services.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_notifications/zuraffa_notifications.dart';

import '../method_channel_notification_adapter.dart';

/// The reusable [ZfaPlatformConformanceSubject] for an OS implementation of
/// zuraffa_notifications.
///
/// An `_android` / `_ios` / `_macos` package supplies only its `registerWith`
/// entrypoint and its name; the rest of the contract (which port the
/// registration must bind, which errors the taxonomy must classify, what
/// counts as a live resource) is the family's, so it lives here once:
///
/// ```dart
/// ZfaPlatformConformanceSuite(
///   harness: harness,
///   subject: NotificationPlatformConformanceSubject(
///     name: 'zuraffa_notifications_android',
///     register: ZuraffaNotificationsAndroid.registerWith,
///   ),
/// ).run();
/// ```
class NotificationPlatformConformanceSubject
    implements ZfaPlatformConformanceSubject {
  NotificationPlatformConformanceSubject({
    required this.name,
    required void Function() register,
    ZfaModule? module,
  }) : _register = register,
       _module = module ?? NotificationsModule();

  @override
  final String name;

  final void Function() _register;
  final ZfaModule _module;

  @override
  ZfaModule get module => _module;

  @override
  ZfaContext liveContext() => ZfaContext.root();

  @override
  ZfaContext cancelledContext() =>
      ZfaContext.root(cancellation: CancellationToken()..cancel('conformance'));

  @override
  Future<Result<Object?, AppFailure>> invoke(ZfaContext context) async {
    final adapter = MethodChannelNotificationAdapter();
    return (await adapter.cancel(
      'conformance',
      context,
    )).map<Object?>((removed) => removed);
  }

  @override
  Map<Object, String> get platformErrors => <Object, String>{
    PlatformException(code: 'channel-error'): zfaPlatformChannelErrorCode,
    MissingPluginException('no implementation'): zfaPlatformMissingPluginCode,
  };

  @override
  ZfaPlatformPort? registerWith() {
    _register();
    return platformNotificationPorts.port;
  }

  @override
  int get liveResourceCount => NotificationTapRouter.liveCount;
}
