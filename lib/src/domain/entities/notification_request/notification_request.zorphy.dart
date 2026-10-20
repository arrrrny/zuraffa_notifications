// dart format width=80
// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint

part of 'notification_request.dart';

// **************************************************************************
// ZorphyGenerator
// **************************************************************************

@JsonSerializable(explicitToJson: true, checked: true)
class NotificationRequest {
  NotificationRequest({
    required String this.id,
    required String this.title,
    required String this.body,
    String? this.subtitle,
    String? this.category,
    required NotificationImportance this.importance,
    int? this.scheduledAt,
  });

  factory NotificationRequest.fromJson(Map<String, dynamic> json) =>
      _$NotificationRequestFromJson(json);

  final String id;

  final String title;

  final String body;

  final String? subtitle;

  final String? category;

  final NotificationImportance importance;

  final int? scheduledAt;

  NotificationRequest copyWith({
    String? id,
    String? title,
    String? body,
    String? subtitle,
    String? category,
    NotificationImportance? importance,
    int? scheduledAt,
  }) {
    return NotificationRequest(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      subtitle: subtitle ?? this.subtitle,
      category: category ?? this.category,
      importance: importance ?? this.importance,
      scheduledAt: scheduledAt ?? this.scheduledAt,
    );
  }

  /// Returns a copy of this entity with [field] set to [value].
  ///
  /// Delegates to [copyWith]: the receiver is never mutated and a
  /// null [value] keeps the current field value.
  NotificationRequest copyWithField<T>(
    Field<NotificationRequest, T> field,
    T value,
  ) {
    switch (field.name) {
      case 'id':
        return copyWith(id: value as String);
      case 'title':
        return copyWith(title: value as String);
      case 'body':
        return copyWith(body: value as String);
      case 'subtitle':
        return copyWith(subtitle: value as String?);
      case 'category':
        return copyWith(category: value as String?);
      case 'importance':
        return copyWith(importance: value as NotificationImportance);
      case 'scheduledAt':
        return copyWith(scheduledAt: value as int?);
      default:
        throw ArgumentError.value(
          field.name,
          'field',
          'NotificationRequest has no settable field with this name',
        );
    }
  }

  NotificationRequest copyWithNotificationRequest({
    String? id,
    String? title,
    String? body,
    String? subtitle,
    String? category,
    NotificationImportance? importance,
    int? scheduledAt,
  }) {
    return copyWith(
      id: id,
      title: title,
      body: body,
      subtitle: subtitle,
      category: category,
      importance: importance,
      scheduledAt: scheduledAt,
    );
  }

  NotificationRequest patchWithNotificationRequest([
    NotificationRequestPatch? patchInput,
  ]) {
    final _patcher = patchInput ?? NotificationRequestPatch();
    final _patchMap = _patcher.patchMap;
    return NotificationRequest(
      id: _patchMap.containsKey(NotificationRequest$.id)
          ? ((_patchMap[NotificationRequest$.id] is Function)
                    ? _patchMap[NotificationRequest$.id](this.id)
                    : (_patchMap[NotificationRequest$.id] is Patch)
                    ? _patchMap[NotificationRequest$.id].applyTo(this.id)
                    : _patchMap[NotificationRequest$.id])
                as String
          : this.id,
      title: _patchMap.containsKey(NotificationRequest$.title)
          ? ((_patchMap[NotificationRequest$.title] is Function)
                    ? _patchMap[NotificationRequest$.title](this.title)
                    : (_patchMap[NotificationRequest$.title] is Patch)
                    ? _patchMap[NotificationRequest$.title].applyTo(this.title)
                    : _patchMap[NotificationRequest$.title])
                as String
          : this.title,
      body: _patchMap.containsKey(NotificationRequest$.body)
          ? ((_patchMap[NotificationRequest$.body] is Function)
                    ? _patchMap[NotificationRequest$.body](this.body)
                    : (_patchMap[NotificationRequest$.body] is Patch)
                    ? _patchMap[NotificationRequest$.body].applyTo(this.body)
                    : _patchMap[NotificationRequest$.body])
                as String
          : this.body,
      subtitle: _patchMap.containsKey(NotificationRequest$.subtitle)
          ? ((_patchMap[NotificationRequest$.subtitle] is Function)
                    ? _patchMap[NotificationRequest$.subtitle](this.subtitle)
                    : (_patchMap[NotificationRequest$.subtitle] is Patch)
                    ? _patchMap[NotificationRequest$.subtitle].applyTo(
                        this.subtitle,
                      )
                    : _patchMap[NotificationRequest$.subtitle])
                as String?
          : this.subtitle,
      category: _patchMap.containsKey(NotificationRequest$.category)
          ? ((_patchMap[NotificationRequest$.category] is Function)
                    ? _patchMap[NotificationRequest$.category](this.category)
                    : (_patchMap[NotificationRequest$.category] is Patch)
                    ? _patchMap[NotificationRequest$.category].applyTo(
                        this.category,
                      )
                    : _patchMap[NotificationRequest$.category])
                as String?
          : this.category,
      importance: _patchMap.containsKey(NotificationRequest$.importance)
          ? ((_patchMap[NotificationRequest$.importance] is Function)
                    ? _patchMap[NotificationRequest$.importance](
                        this.importance,
                      )
                    : (_patchMap[NotificationRequest$.importance] is Patch)
                    ? _patchMap[NotificationRequest$.importance].applyTo(
                        this.importance,
                      )
                    : _patchMap[NotificationRequest$.importance])
                as NotificationImportance
          : this.importance,
      scheduledAt: _patchMap.containsKey(NotificationRequest$.scheduledAt)
          ? ((_patchMap[NotificationRequest$.scheduledAt] is Function)
                    ? _patchMap[NotificationRequest$.scheduledAt](
                        this.scheduledAt,
                      )
                    : (_patchMap[NotificationRequest$.scheduledAt] is Patch)
                    ? _patchMap[NotificationRequest$.scheduledAt].applyTo(
                        this.scheduledAt,
                      )
                    : _patchMap[NotificationRequest$.scheduledAt])
                as int?
          : this.scheduledAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NotificationRequest &&
        id == other.id &&
        title == other.title &&
        body == other.body &&
        subtitle == other.subtitle &&
        category == other.category &&
        importance == other.importance &&
        scheduledAt == other.scheduledAt;
  }

  @override
  int get hashCode {
    return Object.hash(
      this.id,
      this.title,
      this.body,
      this.subtitle,
      this.category,
      this.importance,
      this.scheduledAt,
    );
  }

  @override
  String toString() {
    return 'NotificationRequest(' +
        'id: ${id}' +
        ', ' +
        'title: ${title}' +
        ', ' +
        'body: ${body}' +
        ', ' +
        'subtitle: ${subtitle}' +
        ', ' +
        'category: ${category}' +
        ', ' +
        'importance: ${importance}' +
        ', ' +
        'scheduledAt: ${scheduledAt})';
  }

  Map<String, dynamic> toJsonLean() {
    final Map<String, dynamic> data = _$NotificationRequestToJson(this);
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

extension NotificationRequestPropertyHelpers on NotificationRequest {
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

  bool get hasSubtitle {
    return this.subtitle?.isNotEmpty == true;
  }

  bool get noSubtitle {
    return this.subtitle?.isEmpty ?? true;
  }

  String get subtitleRequired {
    return this.subtitle ??
        (throw StateError('subtitle is required but was null'));
  }

  bool get hasCategory {
    return this.category?.isNotEmpty == true;
  }

  bool get noCategory {
    return this.category?.isEmpty ?? true;
  }

  String get categoryRequired {
    return this.category ??
        (throw StateError('category is required but was null'));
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

  bool get hasScheduledAt {
    return this.scheduledAt != null;
  }

  bool get noScheduledAt {
    return this.scheduledAt == null;
  }

  int get scheduledAtRequired {
    return this.scheduledAt ??
        (throw StateError('scheduledAt is required but was null'));
  }
}

extension NotificationRequestSerialization on NotificationRequest {
  Map<String, dynamic> toJson() {
    return _$NotificationRequestToJson(this);
  }
}

enum NotificationRequest$ {
  id,
  title,
  body,
  subtitle,
  category,
  importance,
  scheduledAt,
}

class NotificationRequestPatch
    extends PatchBase<NotificationRequest, NotificationRequest$> {
  NotificationRequest applyTo(NotificationRequest entity) {
    return entity.patchWithNotificationRequest(this);
  }

  NotificationRequestPatch withId(String? value) {
    patchMap[NotificationRequest$.id] = value;
    return this;
  }

  NotificationRequestPatch withTitle(String? value) {
    patchMap[NotificationRequest$.title] = value;
    return this;
  }

  NotificationRequestPatch withBody(String? value) {
    patchMap[NotificationRequest$.body] = value;
    return this;
  }

  NotificationRequestPatch withSubtitle(String? value) {
    patchMap[NotificationRequest$.subtitle] = value;
    return this;
  }

  NotificationRequestPatch withCategory(String? value) {
    patchMap[NotificationRequest$.category] = value;
    return this;
  }

  NotificationRequestPatch withImportance(NotificationImportance? value) {
    patchMap[NotificationRequest$.importance] = value;
    return this;
  }

  NotificationRequestPatch withScheduledAt(int? value) {
    patchMap[NotificationRequest$.scheduledAt] = value;
    return this;
  }
}

/// Field descriptors for [NotificationRequest] query construction
abstract final class NotificationRequestFields {
  static const id = Field<NotificationRequest, String>('id', _$id);

  static const title = Field<NotificationRequest, String>('title', _$title);

  static const body = Field<NotificationRequest, String>('body', _$body);

  static const subtitle = Field<NotificationRequest, String?>(
    'subtitle',
    _$subtitle,
  );

  static const category = Field<NotificationRequest, String?>(
    'category',
    _$category,
  );

  static const importance = Field<NotificationRequest, NotificationImportance>(
    'importance',
    _$importance,
  );

  static const scheduledAt = Field<NotificationRequest, int?>(
    'scheduledAt',
    _$scheduledAt,
  );

  static String _$id(NotificationRequest e) {
    return e.id;
  }

  static String _$title(NotificationRequest e) {
    return e.title;
  }

  static String _$body(NotificationRequest e) {
    return e.body;
  }

  static String? _$subtitle(NotificationRequest e) {
    return e.subtitle;
  }

  static String? _$category(NotificationRequest e) {
    return e.category;
  }

  static NotificationImportance _$importance(NotificationRequest e) {
    return e.importance;
  }

  static int? _$scheduledAt(NotificationRequest e) {
    return e.scheduledAt;
  }
}

extension NotificationRequestCompareE on NotificationRequest {
  Map<String, dynamic> compareToNotificationRequest(NotificationRequest other) {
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

    if (subtitle != other.subtitle) {
      diff['subtitle'] = () => other.subtitle;
    }

    if (category != other.category) {
      diff['category'] = () => other.category;
    }

    if (importance != other.importance) {
      diff['importance'] = () => other.importance;
    }

    if (scheduledAt != other.scheduledAt) {
      diff['scheduledAt'] = () => other.scheduledAt;
    }
    return diff;
  }
}
