// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'scheduled_notification.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ScheduledNotification _$ScheduledNotificationFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('ScheduledNotification', json, ($checkedConvert) {
  final val = ScheduledNotification(
    id: $checkedConvert('id', (v) => v as String),
    title: $checkedConvert('title', (v) => v as String),
    body: $checkedConvert('body', (v) => v as String),
    scheduledAt: $checkedConvert('scheduledAt', (v) => (v as num).toInt()),
    importance: $checkedConvert(
      'importance',
      (v) => $enumDecode(_$NotificationImportanceEnumMap, v),
    ),
    deliveredAt: $checkedConvert('deliveredAt', (v) => (v as num?)?.toInt()),
  );
  return val;
});

Map<String, dynamic> _$ScheduledNotificationToJson(
  ScheduledNotification instance,
) => <String, dynamic>{
  'id': instance.id,
  'title': instance.title,
  'body': instance.body,
  'scheduledAt': instance.scheduledAt,
  'importance': _$NotificationImportanceEnumMap[instance.importance]!,
  'deliveredAt': ?instance.deliveredAt,
};

const _$NotificationImportanceEnumMap = {
  NotificationImportance.unspecified: 'unspecified',
  NotificationImportance.low: 'low',
  NotificationImportance.default_: 'default',
  NotificationImportance.high: 'high',
};
