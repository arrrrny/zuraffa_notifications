import 'notification_action.dart';
import 'notification_importance.dart';
import 'notification_platform_interface.dart';
import 'notification_port.dart';
import 'notification_port_v2.dart';

/// Pure-Dart codec for the `zuraffa_notifications` MethodChannel
/// payload — the single source of truth for the wire shape both
/// directions:
///
/// - `showNotification` map built from a [PendingNotification]
///   (including its `actions` list when non-empty).
/// - pending/delivered maps parsed back into [PendingNotification].
/// - native tap payloads parsed into [NotificationInteraction]
///   (including the `text` a user typed into a text-input action).
///
/// Kept free of Flutter imports on purpose: the method-channel
/// classes are thin delegates over this codec, so the wire contract
/// is verifiable with plain Dart tooling; the mock binary-messenger
/// tests in `test/` exercise the same codec through the real
/// adapter.
abstract final class NotificationWireCodec {
  /// Builds the `showNotification` wire map for [notification].
  static Map<String, Object?> toWireMap(PendingNotification notification) {
    return {
      'id': notification.id,
      'title': notification.title,
      'body': notification.body,
      if (notification.subtitle != null) 'subtitle': notification.subtitle,
      if (notification.category != null) 'category': notification.category,
      if (notification.deeplink != null) 'deeplink': notification.deeplink,
      if (notification.payload.isNotEmpty) 'payload': notification.payload,
      'importance': NotificationImportanceWire.fromIndex(
        notification.importance.index,
      ),
      if (notification.scheduledAt != null)
        'scheduledAt': notification.scheduledAt,
      if (notification.actions.isNotEmpty)
        'actions': [
          for (final action in notification.actions) _actionToWireMap(action),
        ],
    };
  }

  static Map<String, Object?> _actionToWireMap(NotificationAction action) {
    return {
      'id': action.id,
      'title': action.title,
      'opensApp': action.opensApp,
      'textInput': action.textInput,
      if (action.placeholder != null) 'placeholder': action.placeholder,
    };
  }

  /// Parses a wire action map (from pending/delivered lists) back
  /// into a [NotificationAction].
  static NotificationAction actionFromMap(Map<Object?, Object?> map) {
    return NotificationAction(
      id: '${map['id'] ?? ''}',
      title: '${map['title'] ?? ''}',
      opensApp: map['opensApp'] == true,
      textInput: map['textInput'] == true,
      placeholder: map['placeholder'] == null ? null : '${map['placeholder']}',
    );
  }

  /// Parses a pending/delivered wire map back into a
  /// [PendingNotification] (actions included when present).
  static PendingNotification fromWireMap(Map<String, Object?> map) {
    return PendingNotification(
      id: '${map['id'] ?? ''}',
      title: '${map['title'] ?? ''}',
      body: '${map['body'] ?? ''}',
      subtitle: map['subtitle'] == null ? null : '${map['subtitle']}',
      category: map['category'] == null ? null : '${map['category']}',
      deeplink: map['deeplink'] == null ? null : '${map['deeplink']}',
      payload: map['payload'] is Map
          ? Map<String, Object?>.from(map['payload'] as Map)
          : const {},
      importance:
          NotificationImportance.values[NotificationImportanceWire.toIndex(
            '${map['importance'] ?? 'default'}',
          )],
      scheduledAt: map['scheduledAt'] is int ? map['scheduledAt'] as int : null,
      actions: map['actions'] is List
          ? [
              for (final entry in map['actions'] as List)
                if (entry is Map) actionFromMap(entry),
            ]
          : const [],
    );
  }

  /// Parses a native tap payload (`onNotificationTap` arguments) into
  /// a [NotificationInteraction]. [timestampMillis] is supplied by
  /// the caller so the codec stays deterministic in tests.
  static NotificationInteraction tapFromMap(
    Map<Object?, Object?> rawArgs, {
    required int timestampMillis,
  }) {
    final map = <String, Object?>{
      for (final entry in rawArgs.entries) '${entry.key}': entry.value,
    };
    return NotificationInteraction(
      notificationId: '${map['id'] ?? ''}',
      actionId: '${map['actionId'] ?? 'default'}',
      deeplink: map['deeplink'] == null ? null : '${map['deeplink']}',
      text: map['text'] == null ? null : '${map['text']}',
      timestamp: timestampMillis,
    );
  }
}
