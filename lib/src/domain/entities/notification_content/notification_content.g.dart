// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'notification_content.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

NotificationContent _$NotificationContentFromJson(Map<String, dynamic> json) =>
    $checkedCreate('NotificationContent', json, ($checkedConvert) {
      final val = NotificationContent(
        title: $checkedConvert('title', (v) => v as String),
        body: $checkedConvert('body', (v) => v as String),
        subtitle: $checkedConvert('subtitle', (v) => v as String?),
        category: $checkedConvert('category', (v) => v as String?),
      );
      return val;
    });

Map<String, dynamic> _$NotificationContentToJson(
  NotificationContent instance,
) => <String, dynamic>{
  'title': instance.title,
  'body': instance.body,
  'subtitle': ?instance.subtitle,
  'category': ?instance.category,
};
