// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'notification_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

NotificationRequest _$NotificationRequestFromJson(Map<String, dynamic> json) =>
    $checkedCreate('NotificationRequest', json, ($checkedConvert) {
      final val = NotificationRequest(
        id: $checkedConvert('id', (v) => v as String),
        title: $checkedConvert('title', (v) => v as String),
        body: $checkedConvert('body', (v) => v as String),
        subtitle: $checkedConvert('subtitle', (v) => v as String?),
        category: $checkedConvert('category', (v) => v as String?),
        importance: $checkedConvert(
          'importance',
          (v) => $enumDecode(_$NotificationImportanceEnumMap, v),
        ),
        scheduledAt: $checkedConvert(
          'scheduledAt',
          (v) => (v as num?)?.toInt(),
        ),
      );
      return val;
    });

Map<String, dynamic> _$NotificationRequestToJson(
  NotificationRequest instance,
) => <String, dynamic>{
  'id': instance.id,
  'title': instance.title,
  'body': instance.body,
  'subtitle': ?instance.subtitle,
  'category': ?instance.category,
  'importance': _$NotificationImportanceEnumMap[instance.importance]!,
  'scheduledAt': ?instance.scheduledAt,
};

const _$NotificationImportanceEnumMap = {
  NotificationImportance.unspecified: 'unspecified',
  NotificationImportance.low: 'low',
  NotificationImportance.default_: 'default',
  NotificationImportance.high: 'high',
};
