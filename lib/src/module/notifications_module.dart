import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_permissions/zuraffa_permissions.dart';

import '../domain/entities/inbox_notification/inbox_notification.dart';
import '../domain/entities/notification_request/notification_request.dart';
import '../domain/entities/scheduled_notification/scheduled_notification.dart';
import '../notification_service.dart';

/// The `zuraffa_notifications` composition module (3-phase [ZfaModule]).
///
/// It owns no service locator: every dependency is a constructor-injected
/// port, store or service exposed by a typed getter. [start] builds the
/// default wiring (in-memory port, the platform port if one registered, the
/// permission service and the inbox) and [stop] releases it idempotently.
class NotificationsModule extends ZfaModule {
  NotificationsModule({
    NotificationPort? port,
    PermissionService? permissions,
    NotificationInboxService? inbox,
    NotificationInboxStore? inboxStore,
    NotificationEngagementReporter? engagement,
    ZfaContext? context,
  }) : _port = port,
       _permissions = permissions,
       _inbox = inbox,
       _inboxStore = inboxStore,
       _engagement = engagement,
       _context = context;

  NotificationPort? _port;
  PermissionService? _permissions;
  NotificationInboxService? _inbox;
  final NotificationInboxStore? _inboxStore;
  final NotificationEngagementReporter? _engagement;
  ZfaContext? _context;

  NotificationService? _service;
  bool _started = false;

  @override
  String get id => 'zuraffa_notifications';

  @override
  Set<String> get dependsOn => const <String>{'zuraffa_permissions'};

  @override
  void registerDescriptors(ZfaTypeRegistry registry) {
    registry
      ..register(InboxNotification.descriptor)
      ..register(NotificationRequest.descriptor)
      ..register(ScheduledNotification.descriptor);
  }

  @override
  void configure(ZfaBootstrapBuilder builder) {}

  @override
  Future<Result<void, AppFailure>> start(ZfaContext context) async {
    context.throwIfCancelled();
    if (_started) return const Ok<void, AppFailure>(null);

    _context = context;
    final port = _port ??= defaultNotificationPort();
    final permissions = _permissions ??= PermissionService();
    final inbox = _inbox ??= NotificationInboxService(
      store: _inboxStore,
      port: port,
      engagement: _engagement,
      context: context,
    );
    _service = NotificationService(
      port: port,
      permissions: permissions,
      inbox: inbox,
      context: context,
    );
    _started = true;
    return const Ok<void, AppFailure>(null);
  }

  /// Releases the started stack.
  ///
  /// The constructor dependencies are configuration, not state: they are
  /// kept so a later [start] re-wires with the same inputs. The typed
  /// getters rebuild lazily after [stop] — [isStarted] says whether [start]
  /// has run.
  @override
  Future<void> stop() async {
    _service = null;
    _started = false;
  }

  /// Whether [start] completed.
  bool get isStarted => _started;

  /// The ambient context (a fresh root before [start], the started one after).
  ZfaContext get context => _context ??= ZfaContext.root();

  /// The notification port (available after [start]).
  NotificationPort get port => _port ??= defaultNotificationPort();

  /// The permission service (available after [start]).
  PermissionService get permissions => _permissions ??= PermissionService();

  /// The inbox engine (available after [start]).
  NotificationInboxService get inbox => _inbox ??= NotificationInboxService(
    store: _inboxStore,
    port: port,
    engagement: _engagement,
    context: context,
  );

  /// The app-facing notification service (available after [start]).
  NotificationService get service => _service ??= NotificationService(
    port: port,
    permissions: permissions,
    inbox: inbox,
    context: context,
  );
}
