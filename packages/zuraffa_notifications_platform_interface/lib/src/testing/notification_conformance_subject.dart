import 'package:zuraffa_core/testing.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../method_channel_notification_adapter.dart';
import '../notification_messenger.dart';
import '../notification_tap_router.dart';
import '../platform_notification_ports.dart';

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
       _module = module ?? NotificationPlatformLifecycleModule();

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

/// The module an OS package's conformance run tears down.
///
/// In the endorsed federated layout the app-facing `NotificationsModule`
/// lives ABOVE the platform interface (the app-facing package depends on the
/// OS packages), so an OS package cannot import it without a dependency
/// cycle. This module pins the same resource contract the OS package owns:
/// [start] binds the registered platform port and the shared tap router,
/// [stop] releases the router only when this module created it — the same
/// refcount intent as `NotificationsModule.stop()`, read from
/// [NotificationTapRouter.liveCount] so a process that also runs the
/// app-facing module keeps its tap stream.
final class NotificationPlatformLifecycleModule extends ZfaModule {
  /// Whether [start] created the process-wide tap router (no other live
  /// router existed at that moment), and so whether [stop] may release it.
  bool _ownsTapRouter = false;

  @override
  String get id => 'zuraffa_notifications_platform_lifecycle';

  @override
  Future<Result<void, AppFailure>> start(ZfaContext context) async {
    _ownsTapRouter = NotificationTapRouter.liveCount == 0;
    platformNotificationPorts.port;
    notificationTapRouter;
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<void> stop() async {
    if (!_ownsTapRouter) return;
    _ownsTapRouter = false;
    await notificationTapRouters.resetForTesting();
  }
}
