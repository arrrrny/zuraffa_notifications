import 'dart:async';

import 'package:zuraffa_core/zuraffa_core.dart';

import 'notification_port_v2.dart';

/// Owns the native→Dart notification tap stream as a disposable resource.
///
/// The platform interface's method-channel handler forwards every
/// `onNotificationTap` invocation here; apps subscribe to [taps] and route
/// each [NotificationInteraction] into `NotificationInboxService.handleTap`.
///
/// The stream used to be a static `StreamController.broadcast()` that nothing
/// ever closed, leaking for the life of the process. A [NotificationTapRouter]
/// is a [ZfaPlatformPort]: [dispose] closes the controller exactly once, and
/// `NotificationsModule.stop()` releases the process-wide router through
/// [notificationTapRouters], so a stopped module leaves no live stream behind
/// and a later start gets a fresh one.
class NotificationTapRouter implements ZfaPlatformPort {
  NotificationTapRouter() {
    _live.add(this);
  }

  static final Set<NotificationTapRouter> _live = <NotificationTapRouter>{};

  /// How many routers are live (created and not yet disposed) right now.
  static int get liveCount => _live.length;

  StreamController<NotificationInteraction>? _controller =
      StreamController<NotificationInteraction>.broadcast();

  /// The broadcast tap stream (a closed empty stream after [dispose]).
  Stream<NotificationInteraction> get taps =>
      _controller?.stream ?? Stream<NotificationInteraction>.empty();

  /// Whether [dispose] has released the stream.
  bool get isClosed => _controller == null;

  /// Forwards one native tap to every listener (a no-op after [dispose]).
  void add(NotificationInteraction interaction) {
    final controller = _controller;
    if (controller == null || controller.isClosed) return;
    controller.add(interaction);
  }

  /// Closes the tap stream. Idempotent, and never throws.
  @override
  Future<void> dispose() async {
    final controller = _controller;
    _controller = null;
    _live.remove(this);
    await controller?.close();
  }
}

/// The process-wide tap-router slot.
///
/// A [ZfaPlatformPortRegistry] instead of a mutable static so the state is
/// resettable: `NotificationsModule.stop()` calls
/// `notificationTapRouters.resetForTesting()`, which disposes the current
/// router (closing its stream) and lets the next read create a fresh one.
final ZfaPlatformPortRegistry<NotificationTapRouter> notificationTapRouters =
    ZfaPlatformPortRegistry<NotificationTapRouter>(NotificationTapRouter.new);

/// The current tap router (created on first read).
NotificationTapRouter get notificationTapRouter => notificationTapRouters.port;
