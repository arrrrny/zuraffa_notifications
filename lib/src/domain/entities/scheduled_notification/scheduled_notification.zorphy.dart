// dart format width=80
// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint

part of 'scheduled_notification.dart';

// **************************************************************************
// ZorphyGenerator
// **************************************************************************

@JsonSerializable(explicitToJson: true, checked: true)
class ScheduledNotification {
  ScheduledNotification({
    required String this.id,
    required String this.title,
    required String this.body,
    required int this.scheduledAt,
    required NotificationImportance this.importance,
    int? this.deliveredAt,
  });

  factory ScheduledNotification.fromJson(Map<String, dynamic> json) =>
      _$ScheduledNotificationFromJson(json);

  final String id;

  final String title;

  final String body;

  final int scheduledAt;

  final NotificationImportance importance;

  final int? deliveredAt;

  ScheduledNotification copyWith({
    String? id,
    String? title,
    String? body,
    int? scheduledAt,
    NotificationImportance? importance,
    int? deliveredAt,
  }) {
    return ScheduledNotification(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      importance: importance ?? this.importance,
      deliveredAt: deliveredAt ?? this.deliveredAt,
    );
  }

  /// Returns a copy of this entity with [field] set to [value].
  ///
  /// Delegates to [copyWith]: the receiver is never mutated and a
  /// null [value] keeps the current field value.
  ScheduledNotification copyWithField<T>(
    Field<ScheduledNotification, T> field,
    T value,
  ) {
    switch (field.name) {
      case 'id':
        return copyWith(id: value as String);
      case 'title':
        return copyWith(title: value as String);
      case 'body':
        return copyWith(body: value as String);
      case 'scheduledAt':
        return copyWith(scheduledAt: value as int);
      case 'importance':
        return copyWith(importance: value as NotificationImportance);
      case 'deliveredAt':
        return copyWith(deliveredAt: value as int?);
      default:
        throw ArgumentError.value(
          field.name,
          'field',
          'ScheduledNotification has no settable field with this name',
        );
    }
  }

  ScheduledNotification copyWithScheduledNotification({
    String? id,
    String? title,
    String? body,
    int? scheduledAt,
    NotificationImportance? importance,
    int? deliveredAt,
  }) {
    return copyWith(
      id: id,
      title: title,
      body: body,
      scheduledAt: scheduledAt,
      importance: importance,
      deliveredAt: deliveredAt,
    );
  }

  ScheduledNotification patchWithScheduledNotification([
    ScheduledNotificationPatch? patchInput,
  ]) {
    final _patcher = patchInput ?? ScheduledNotificationPatch();
    final _patchMap = _patcher.patchMap;
    return ScheduledNotification(
      id: _patchMap.containsKey(ScheduledNotification$.id)
          ? ((_patchMap[ScheduledNotification$.id] is Function)
                    ? _patchMap[ScheduledNotification$.id](this.id)
                    : (_patchMap[ScheduledNotification$.id] is Patch)
                    ? _patchMap[ScheduledNotification$.id].applyTo(this.id)
                    : _patchMap[ScheduledNotification$.id])
                as String
          : this.id,
      title: _patchMap.containsKey(ScheduledNotification$.title)
          ? ((_patchMap[ScheduledNotification$.title] is Function)
                    ? _patchMap[ScheduledNotification$.title](this.title)
                    : (_patchMap[ScheduledNotification$.title] is Patch)
                    ? _patchMap[ScheduledNotification$.title].applyTo(
                        this.title,
                      )
                    : _patchMap[ScheduledNotification$.title])
                as String
          : this.title,
      body: _patchMap.containsKey(ScheduledNotification$.body)
          ? ((_patchMap[ScheduledNotification$.body] is Function)
                    ? _patchMap[ScheduledNotification$.body](this.body)
                    : (_patchMap[ScheduledNotification$.body] is Patch)
                    ? _patchMap[ScheduledNotification$.body].applyTo(this.body)
                    : _patchMap[ScheduledNotification$.body])
                as String
          : this.body,
      scheduledAt: _patchMap.containsKey(ScheduledNotification$.scheduledAt)
          ? ((_patchMap[ScheduledNotification$.scheduledAt] is Function)
                    ? _patchMap[ScheduledNotification$.scheduledAt](
                        this.scheduledAt,
                      )
                    : (_patchMap[ScheduledNotification$.scheduledAt] is Patch)
                    ? _patchMap[ScheduledNotification$.scheduledAt].applyTo(
                        this.scheduledAt,
                      )
                    : _patchMap[ScheduledNotification$.scheduledAt])
                as int
          : this.scheduledAt,
      importance: _patchMap.containsKey(ScheduledNotification$.importance)
          ? ((_patchMap[ScheduledNotification$.importance] is Function)
                    ? _patchMap[ScheduledNotification$.importance](
                        this.importance,
                      )
                    : (_patchMap[ScheduledNotification$.importance] is Patch)
                    ? _patchMap[ScheduledNotification$.importance].applyTo(
                        this.importance,
                      )
                    : _patchMap[ScheduledNotification$.importance])
                as NotificationImportance
          : this.importance,
      deliveredAt: _patchMap.containsKey(ScheduledNotification$.deliveredAt)
          ? ((_patchMap[ScheduledNotification$.deliveredAt] is Function)
                    ? _patchMap[ScheduledNotification$.deliveredAt](
                        this.deliveredAt,
                      )
                    : (_patchMap[ScheduledNotification$.deliveredAt] is Patch)
                    ? _patchMap[ScheduledNotification$.deliveredAt].applyTo(
                        this.deliveredAt,
                      )
                    : _patchMap[ScheduledNotification$.deliveredAt])
                as int?
          : this.deliveredAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ScheduledNotification &&
        id == other.id &&
        title == other.title &&
        body == other.body &&
        scheduledAt == other.scheduledAt &&
        importance == other.importance &&
        deliveredAt == other.deliveredAt;
  }

  @override
  int get hashCode {
    return Object.hash(
      this.id,
      this.title,
      this.body,
      this.scheduledAt,
      this.importance,
      this.deliveredAt,
    );
  }

  @override
  String toString() {
    return 'ScheduledNotification(' +
        'id: ${id}' +
        ', ' +
        'title: ${title}' +
        ', ' +
        'body: ${body}' +
        ', ' +
        'scheduledAt: ${scheduledAt}' +
        ', ' +
        'importance: ${importance}' +
        ', ' +
        'deliveredAt: ${deliveredAt})';
  }

  Map<String, dynamic> toJsonLean() {
    final Map<String, dynamic> data = _$ScheduledNotificationToJson(this);
    _sanitizeJson(data);
    return data;
  }

  dynamic _sanitizeJson(dynamic json) {
    if (json is Map<String, dynamic>) {
      json.remove('__typename');
      return json..forEach((key, value) {
        json[key] = _sanitizeJson(value);
      });
    } else if (json is List) {
      return json.map((e) => _sanitizeJson(e)).toList();
    }
    return json;
  }
}

extension ScheduledNotificationPropertyHelpers on ScheduledNotification {
  bool get hasId {
    return this.id.isNotEmpty;
  }

  bool get noId {
    return this.id.isEmpty;
  }

  bool get hasTitle {
    return this.title.isNotEmpty;
  }

  bool get noTitle {
    return this.title.isEmpty;
  }

  bool get hasBody {
    return this.body.isNotEmpty;
  }

  bool get noBody {
    return this.body.isEmpty;
  }

  bool get isImportanceUnspecified {
    return this.importance == NotificationImportance.unspecified;
  }

  bool get isImportanceLow {
    return this.importance == NotificationImportance.low;
  }

  bool get isImportanceDefault_ {
    return this.importance == NotificationImportance.default_;
  }

  bool get isImportanceHigh {
    return this.importance == NotificationImportance.high;
  }

  bool get hasDeliveredAt {
    return this.deliveredAt != null;
  }

  bool get noDeliveredAt {
    return this.deliveredAt == null;
  }

  int get deliveredAtRequired {
    return this.deliveredAt ??
        (throw StateError('deliveredAt is required but was null'));
  }
}

extension ScheduledNotificationSerialization on ScheduledNotification {
  Map<String, dynamic> toJson() {
    return _$ScheduledNotificationToJson(this);
  }
}

enum ScheduledNotification$ {
  id,
  title,
  body,
  scheduledAt,
  importance,
  deliveredAt,
}

class ScheduledNotificationPatch
    extends PatchBase<ScheduledNotification, ScheduledNotification$> {
  ScheduledNotification applyTo(ScheduledNotification entity) {
    return entity.patchWithScheduledNotification(this);
  }

  ScheduledNotificationPatch withId(String? value) {
    patchMap[ScheduledNotification$.id] = value;
    return this;
  }

  ScheduledNotificationPatch withTitle(String? value) {
    patchMap[ScheduledNotification$.title] = value;
    return this;
  }

  ScheduledNotificationPatch withBody(String? value) {
    patchMap[ScheduledNotification$.body] = value;
    return this;
  }

  ScheduledNotificationPatch withScheduledAt(int? value) {
    patchMap[ScheduledNotification$.scheduledAt] = value;
    return this;
  }

  ScheduledNotificationPatch withImportance(NotificationImportance? value) {
    patchMap[ScheduledNotification$.importance] = value;
    return this;
  }

  ScheduledNotificationPatch withDeliveredAt(int? value) {
    patchMap[ScheduledNotification$.deliveredAt] = value;
    return this;
  }
}

/// Field descriptors for [ScheduledNotification] query construction
abstract final class ScheduledNotificationFields {
  static const id = Field<ScheduledNotification, String>('id', _$id);

  static const title = Field<ScheduledNotification, String>('title', _$title);

  static const body = Field<ScheduledNotification, String>('body', _$body);

  static const scheduledAt = Field<ScheduledNotification, int>(
    'scheduledAt',
    _$scheduledAt,
  );

  static const importance =
      Field<ScheduledNotification, NotificationImportance>(
        'importance',
        _$importance,
      );

  static const deliveredAt = Field<ScheduledNotification, int?>(
    'deliveredAt',
    _$deliveredAt,
  );

  static String _$id(ScheduledNotification e) {
    return e.id;
  }

  static String _$title(ScheduledNotification e) {
    return e.title;
  }

  static String _$body(ScheduledNotification e) {
    return e.body;
  }

  static int _$scheduledAt(ScheduledNotification e) {
    return e.scheduledAt;
  }

  static NotificationImportance _$importance(ScheduledNotification e) {
    return e.importance;
  }

  static int? _$deliveredAt(ScheduledNotification e) {
    return e.deliveredAt;
  }
}

extension ScheduledNotificationCompareE on ScheduledNotification {
  Map<String, dynamic> compareToScheduledNotification(
    ScheduledNotification other,
  ) {
    final Map<String, dynamic> diff = {};

    if (id != other.id) {
      diff['id'] = () => other.id;
    }

    if (title != other.title) {
      diff['title'] = () => other.title;
    }

    if (body != other.body) {
      diff['body'] = () => other.body;
    }

    if (scheduledAt != other.scheduledAt) {
      diff['scheduledAt'] = () => other.scheduledAt;
    }

    if (importance != other.importance) {
      diff['importance'] = () => other.importance;
    }

    if (deliveredAt != other.deliveredAt) {
      diff['deliveredAt'] = () => other.deliveredAt;
    }
    return diff;
  }
}
