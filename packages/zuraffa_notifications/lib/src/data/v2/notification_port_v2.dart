import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_contract.dart';

import '../permission/in_memory_notification_adapter.dart';

/// Pure-Dart v2 adapter: everything [InMemoryNotificationAdapter] does,
/// plus channels and the interaction stream.
class InMemoryNotificationAdapterV2 extends InMemoryNotificationAdapter
    implements NotificationPortV2 {
  final Map<String, NotificationChannel> _channels = {};
  final List<void Function(NotificationInteraction)> _interactionListeners = [];

  /// Every interaction emitted, in order (introspection).
  final List<NotificationInteraction> interactions = [];

  @override
  Future<Result<void, AppFailure>> registerChannel(
    NotificationChannel channel,
    ZfaContext context,
  ) async {
    context.throwIfCancelled();
    _channels[channel.id] = channel;
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<Result<List<NotificationChannel>, AppFailure>> channels(
    ZfaContext context,
  ) async {
    context.throwIfCancelled();
    return Ok(List.unmodifiable(_channels.values));
  }

  @override
  void emitInteraction(NotificationInteraction interaction) {
    interactions.add(interaction);
    for (final listener in List.of(_interactionListeners)) {
      listener(interaction);
    }
  }

  @override
  void Function() onInteraction(
    void Function(NotificationInteraction interaction) listener,
  ) {
    _interactionListeners.add(listener);
    return () => _interactionListeners.remove(listener);
  }
}
