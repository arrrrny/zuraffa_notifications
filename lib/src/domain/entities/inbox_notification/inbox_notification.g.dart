// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'inbox_notification.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

InboxNotification _$InboxNotificationFromJson(Map<String, dynamic> json) =>
    $checkedCreate('InboxNotification', json, ($checkedConvert) {
      final val = InboxNotification(
        id: $checkedConvert('id', (v) => v as String),
        title: $checkedConvert('title', (v) => v as String),
        body: $checkedConvert('body', (v) => v as String),
        subtitle: $checkedConvert('subtitle', (v) => v as String?),
        category: $checkedConvert('category', (v) => v as String?),
        deeplink: $checkedConvert('deeplink', (v) => v as String?),
        payload: $checkedConvert('payload', (v) => v as Map<String, dynamic>),
        importance: $checkedConvert(
          'importance',
          (v) => $enumDecode(_$NotificationImportanceEnumMap, v),
        ),
        receivedAt: $checkedConvert('receivedAt', (v) => (v as num).toInt()),
        readAt: $checkedConvert('readAt', (v) => (v as num?)?.toInt()),
      );
      return val;
    });

Map<String, dynamic> _$InboxNotificationToJson(InboxNotification instance) =>
    <String, dynamic>{
      'id': instance.id,
      'title': instance.title,
      'body': instance.body,
      'subtitle': ?instance.subtitle,
      'category': ?instance.category,
      'deeplink': ?instance.deeplink,
      'payload': instance.payload,
      'importance': _$NotificationImportanceEnumMap[instance.importance]!,
      'receivedAt': instance.receivedAt,
      'readAt': ?instance.readAt,
    };

const _$NotificationImportanceEnumMap = {
  NotificationImportance.unspecified: 'unspecified',
  NotificationImportance.low: 'low',
  NotificationImportance.default_: 'default',
  NotificationImportance.high: 'high',
};
