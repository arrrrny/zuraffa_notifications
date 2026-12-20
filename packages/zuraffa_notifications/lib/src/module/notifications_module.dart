import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_contract.dart';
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

  /// Whether [_port] was created by this module rather than injected: only
  /// an owned port is disposed on [stop].
  bool _ownsPort = false;
  PermissionService? _permissions;
  NotificationInboxService? _inbox;

  /// Whether [_inbox] was created by this module (getter or [start])
  /// rather than constructor-injected: only an owned inbox is released
  /// on [stop] and rebuilt when the context changes.
  bool _ownsInbox = false;
  final NotificationInboxStore? _inboxStore;
  final NotificationEngagementReporter? _engagement;
  ZfaContext? _context;

  NotificationService? _service;
  bool _started = false;

  /// Started instances, process-wide: the tap router is a shared resource,
  /// so [stop] releases it only when the last started module stops.
  static final Set<NotificationsModule> _startedModules =
      <NotificationsModule>{};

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
    final port = _ensurePort();
    final permissions = _permissions ??= PermissionService();
    // A module-created inbox is state and is rebuilt on start; an injected
    // inbox is configuration and is kept as-is. The inbox stores no
    // context: every call carries the caller's, so there is nothing to
    // rebind when start() runs with a new one.
    if (_inbox == null) {
      _inbox = NotificationInboxService(
        store: _inboxStore,
        port: port,
        engagement: _engagement,
      );
      _ownsInbox = true;
    }
    _service = NotificationService(
      port: port,
      permissions: permissions,
      inbox: _inbox,
    );
    _started = true;
    _startedModules.add(this);
    return const Ok<void, AppFailure>(null);
  }

  /// Releases the started stack.
  ///
  /// The constructor dependencies are configuration, not state: they are
  /// kept so a later [start] re-wires with the same inputs. A
  /// module-created inbox is state and is released with the stack; an
  /// injected one is configuration and survives. The tap stream is a live
  /// resource owned by this module, so [stop] closes it (a later start reads
  /// a fresh router). The typed getters rebuild lazily after [stop] —
  /// [isStarted] says whether [start] has run.
  @override
  Future<void> stop() async {
    _service = null;
    if (_ownsInbox) {
      _inbox = null;
      _ownsInbox = false;
    }
    _started = false;
    _startedModules.remove(this);
    if (_startedModules.isEmpty) {
      await notificationTapRouters.resetForTesting();
    }
    // The platform contract is a live native resource: a port this module
    // created is state and is disposed with the stack (an injected port is
    // configuration and is kept). A later start builds a fresh one.
    if (_ownsPort) {
      await _port?.dispose();
      _port = null;
      _ownsPort = false;
    }
  }

  /// Whether [start] completed.
  bool get isStarted => _started;

  /// The ambient context (a fresh root before [start], the started one after).
  ZfaContext get context => _context ??= ZfaContext.root();

  /// The notification port (available after [start]).
  NotificationPort get port => _ensurePort();

  NotificationPort _ensurePort() {
    final existing = _port;
    if (existing != null) return existing;
    final created = defaultNotificationPort();
    _port = created;
    _ownsPort = true;
    return created;
  }

  /// The permission service (available after [start]).
  PermissionService get permissions => _permissions ??= PermissionService();

  /// The inbox engine (available after [start]).
  NotificationInboxService get inbox {
    final existing = _inbox;
    if (existing != null) return existing;
    final created = NotificationInboxService(
      store: _inboxStore,
      port: port,
      engagement: _engagement,
    );
    _inbox = created;
    _ownsInbox = true;
    return created;
  }

  /// The app-facing notification service (available after [start]).
  NotificationService get service => _service ??= NotificationService(
    port: port,
    permissions: permissions,
    inbox: inbox,
  );
}
