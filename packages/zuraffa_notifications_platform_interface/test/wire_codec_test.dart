import 'package:flutter_test/flutter_test.dart';
import 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_platform_interface.dart';

import 'package:zuraffa_notifications_platform_interface/src/notification_wire_codec.dart';

void main() {
  group('toWireMap', () {
    test('rides actions onto the showNotification wire map', () {
      final wire = NotificationWireCodec.toWireMap(
        const PendingNotification(
          id: 'n1',
          title: 'Pierre',
          body: 'needs your ATTENTION',
          actions: [
            NotificationAction(
              id: 'reply',
              title: 'Reply',
              textInput: true,
              placeholder: 'Type a reply',
            ),
            NotificationAction(id: 'ack', title: 'Ack', opensApp: false),
          ],
        ),
      );

      expect(wire['id'], 'n1');
      expect(wire['importance'], 'default');
      final actions = (wire['actions'] as List).cast<Map<Object?, Object?>>();
      expect(actions, hasLength(2));

      final reply = Map<String, Object?>.from(actions.first);
      expect(reply['id'], 'reply');
      expect(reply['title'], 'Reply');
      expect(reply['opensApp'], true);
      expect(reply['textInput'], true);
      expect(reply['placeholder'], 'Type a reply');

      final ack = Map<String, Object?>.from(actions.last);
      expect(ack['id'], 'ack');
      expect(ack['title'], 'Ack');
      expect(ack['opensApp'], false);
      expect(ack['textInput'], false);
      expect(ack.containsKey('placeholder'), isFalse);
    });

    test('omits the actions key for a plain notification', () {
      final wire = NotificationWireCodec.toWireMap(
        const PendingNotification(id: 'n2', title: 't', body: 'b'),
      );
      expect(wire.containsKey('actions'), isFalse);
      expect(wire.containsKey('subtitle'), isFalse);
      expect(wire.containsKey('scheduledAt'), isFalse);
    });
  });

  group('fromWireMap', () {
    test('round-trips actions including text-input fields', () {
      const notification = PendingNotification(
        id: 'n3',
        title: 'Loop',
        body: 'blocked',
        subtitle: 'escalation',
        deeplink: 'zikzak://inbox',
        actions: [
          NotificationAction(
            id: 'reply',
            title: 'Reply',
            textInput: true,
            placeholder: 'Answer the agent',
          ),
          NotificationAction(id: 'ack', title: 'Ack', opensApp: false),
        ],
      );
      final parsed = NotificationWireCodec.fromWireMap(
        NotificationWireCodec.toWireMap(notification),
      );
      // PendingNotification has no value equality yet: field-by-field.
      expect(parsed.id, notification.id);
      expect(parsed.title, notification.title);
      expect(parsed.body, notification.body);
      expect(parsed.subtitle, notification.subtitle);
      expect(parsed.category, notification.category);
      expect(parsed.deeplink, notification.deeplink);
      expect(parsed.payload, notification.payload);
      expect(parsed.importance, notification.importance);
      expect(parsed.scheduledAt, notification.scheduledAt);
      expect(parsed.actions, notification.actions);
    });

    test('silently skips non-map entries in the actions list', () {
      final parsed = NotificationWireCodec.fromWireMap(const <String, Object?>{
        'id': 'n-skip',
        'title': 't',
        'body': 'b',
        'importance': 'default',
        'actions': <Object?>[
          {'id': 'reply', 'title': 'Reply', 'textInput': true},
          'garbage-string',
          42,
        ],
      });
      expect(parsed.actions, hasLength(1));
      expect(parsed.actions.single.id, 'reply');
      expect(parsed.actions.single.textInput, isTrue);
    });

    test('parses a wire map without actions into empty actions', () {
      final parsed = NotificationWireCodec.fromWireMap(const <String, Object?>{
        'id': 'n4',
        'title': 't',
        'body': 'b',
        'importance': 'high',
      });
      expect(parsed.actions, isEmpty);
      expect(parsed.id, 'n4');
      expect(parsed.importance, NotificationImportance.high);
    });
  });

  group('tapFromMap', () {
    test('surfaces the typed text from a text-input action', () {
      final tap = NotificationWireCodec.tapFromMap(const <Object?, Object?>{
        'id': 'n5',
        'actionId': 'reply',
        'deeplink': 'zikzak://inbox',
        'text': 'Ship it',
      }, timestampMillis: 1731000000000);
      expect(tap.notificationId, 'n5');
      expect(tap.actionId, 'reply');
      expect(tap.deeplink, 'zikzak://inbox');
      expect(tap.text, 'Ship it');
      expect(tap.timestamp, 1731000000000);
    });

    test('an empty typed reply rides through as an empty string', () {
      final tap = NotificationWireCodec.tapFromMap(const <Object?, Object?>{
        'id': 'n-empty-text',
        'actionId': 'reply',
        'text': '',
      }, timestampMillis: 7);
      expect(tap.notificationId, 'n-empty-text');
      expect(tap.actionId, 'reply');
      expect(tap.text, '');
    });

    test('plain body taps keep text null and actionId default', () {
      final tap = NotificationWireCodec.tapFromMap(const <Object?, Object?>{
        'id': 'n6',
      }, timestampMillis: 0);
      expect(tap.notificationId, 'n6');
      expect(tap.actionId, 'default');
      expect(tap.deeplink, isNull);
      expect(tap.text, isNull);
    });
  });
}
