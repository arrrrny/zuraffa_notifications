import '../../domain/entities/enums/notification_importance.dart';
import '../../domain/permission/notification_port.dart';
import '../permission/in_memory_notification_adapter.dart';

/// A tappable action button on a notification (v2).
class NotificationAction {
  /// The action id delivered back on tap.
  final String id;

  /// The button label.
  final String title;

  /// Whether tapping the action opens the app (false = background).
  final bool opensApp;

  const NotificationAction({
    required this.id,
    required this.title,
    this.opensApp = true,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NotificationAction &&
          other.id == id &&
          other.title == title &&
          other.opensApp == opensApp;

  @override
  int get hashCode => Object.hash(id, title, opensApp);
}

/// A user interaction with a notification (v2 callback surface).
class NotificationInteraction {
  /// The id of the notification interacted with.
  final String notificationId;

  /// The action id tapped, or `'default'` for the notification body.
  final String actionId;

  /// The deeplink the notification carries (what the app should
  /// navigate to); null when the notification had none.
  final String? deeplink;

  /// Epoch-ms of the interaction.
  final int timestamp;

  const NotificationInteraction({
    required this.notificationId,
    required this.actionId,
    this.deeplink,
    required this.timestamp,
  });
}

/// A delivery channel/grouping (Android channels, iOS categories).
class NotificationChannel {
  /// The channel id.
  final String id;

  /// Human-readable channel name.
  final String name;

  /// Channel description.
  final String? description;

  /// The importance the channel registers with.
  final NotificationImportance importance;

  const NotificationChannel({
    required this.id,
    required this.name,
    this.description,
    this.importance = NotificationImportance.default_,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NotificationChannel &&
          other.id == id &&
          other.name == name &&
          other.importance == importance;

  @override
  int get hashCode => Object.hash(id, name, importance);
}

/// v2 extension of the notification port: actions, channels, and a
/// stream of user interactions. Adapters implement [NotificationPortV2];
/// the in-memory default covers everything for tests.
abstract class NotificationPortV2 implements NotificationPort {
  /// Registers [channel] so notifications can target it (idempotent).
  Future<void> registerChannel(NotificationChannel channel);

  /// Channels registered so far.
  Future<List<NotificationChannel>> channels();

  /// Delivers [interaction] into the interaction stream (adapter-side
  /// OS callback; tests call this to simulate taps).
  void emitInteraction(NotificationInteraction interaction);

  /// Subscribes to user interactions; returns the unsubscribe function.
  void Function() onInteraction(
    void Function(NotificationInteraction interaction) listener,
  );
}

/// Pure-Dart v2 adapter: everything [InMemoryNotificationAdapter] does,
/// plus channels and the interaction stream.
class InMemoryNotificationAdapterV2 extends InMemoryNotificationAdapter
    implements NotificationPortV2 {
  final Map<String, NotificationChannel> _channels = {};
  final List<void Function(NotificationInteraction)> _interactionListeners = [];

  /// Every interaction emitted, in order (introspection).
  final List<NotificationInteraction> interactions = [];

  @override
  Future<void> registerChannel(NotificationChannel channel) async {
    _channels[channel.id] = channel;
  }

  @override
  Future<List<NotificationChannel>> channels() async =>
      List.unmodifiable(_channels.values);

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
