// dart format width=80
// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint

part of 'inbox_notification.dart';

// **************************************************************************
// ZorphyGenerator
// **************************************************************************

@JsonSerializable(explicitToJson: true, checked: true)
class InboxNotification {
  InboxNotification({
    required String this.id,
    required String this.title,
    required String this.body,
    String? this.subtitle,
    String? this.category,
    String? this.deeplink,
    required Map<String, Object?> this.payload,
    required NotificationImportance this.importance,
    required int this.receivedAt,
    int? this.readAt,
  });

  factory InboxNotification.fromJson(Map<String, dynamic> json) =>
      _$InboxNotificationFromJson(json);

  final String id;

  final String title;

  final String body;

  final String? subtitle;

  final String? category;

  final String? deeplink;

  final Map<String, Object?> payload;

  final NotificationImportance importance;

  final int receivedAt;

  final int? readAt;

  InboxNotification copyWith({
    String? id,
    String? title,
    String? body,
    String? subtitle,
    String? category,
    String? deeplink,
    Map<String, Object?>? payload,
    NotificationImportance? importance,
    int? receivedAt,
    int? readAt,
  }) {
    return InboxNotification(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      subtitle: subtitle ?? this.subtitle,
      category: category ?? this.category,
      deeplink: deeplink ?? this.deeplink,
      payload: payload ?? this.payload,
      importance: importance ?? this.importance,
      receivedAt: receivedAt ?? this.receivedAt,
      readAt: readAt ?? this.readAt,
    );
  }

  /// Returns a copy of this entity with [field] set to [value].
  ///
  /// Delegates to [copyWith]: the receiver is never mutated and a
  /// null [value] keeps the current field value.
  InboxNotification copyWithField<T>(
    Field<InboxNotification, T> field,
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
      case 'deeplink':
        return copyWith(deeplink: value as String?);
      case 'payload':
        return copyWith(payload: value as Map<String, Object?>);
      case 'importance':
        return copyWith(importance: value as NotificationImportance);
      case 'receivedAt':
        return copyWith(receivedAt: value as int);
      case 'readAt':
        return copyWith(readAt: value as int?);
      default:
        throw ArgumentError.value(
          field.name,
          'field',
          'InboxNotification has no settable field with this name',
        );
    }
  }

  InboxNotification copyWithInboxNotification({
    String? id,
    String? title,
    String? body,
    String? subtitle,
    String? category,
    String? deeplink,
    Map<String, Object?>? payload,
    NotificationImportance? importance,
    int? receivedAt,
    int? readAt,
  }) {
    return copyWith(
      id: id,
      title: title,
      body: body,
      subtitle: subtitle,
      category: category,
      deeplink: deeplink,
      payload: payload,
      importance: importance,
      receivedAt: receivedAt,
      readAt: readAt,
    );
  }

  InboxNotification patchWithInboxNotification([
    InboxNotificationPatch? patchInput,
  ]) {
    final _patcher = patchInput ?? InboxNotificationPatch();
    final _patchMap = _patcher.patchMap;
    return InboxNotification(
      id: _patchMap.containsKey(InboxNotification$.id)
          ? ((_patchMap[InboxNotification$.id] is Function)
                    ? _patchMap[InboxNotification$.id](this.id)
                    : (_patchMap[InboxNotification$.id] is Patch)
                    ? _patchMap[InboxNotification$.id].applyTo(this.id)
                    : _patchMap[InboxNotification$.id])
                as String
          : this.id,
      title: _patchMap.containsKey(InboxNotification$.title)
          ? ((_patchMap[InboxNotification$.title] is Function)
                    ? _patchMap[InboxNotification$.title](this.title)
                    : (_patchMap[InboxNotification$.title] is Patch)
                    ? _patchMap[InboxNotification$.title].applyTo(this.title)
                    : _patchMap[InboxNotification$.title])
                as String
          : this.title,
      body: _patchMap.containsKey(InboxNotification$.body)
          ? ((_patchMap[InboxNotification$.body] is Function)
                    ? _patchMap[InboxNotification$.body](this.body)
                    : (_patchMap[InboxNotification$.body] is Patch)
                    ? _patchMap[InboxNotification$.body].applyTo(this.body)
                    : _patchMap[InboxNotification$.body])
                as String
          : this.body,
      subtitle: _patchMap.containsKey(InboxNotification$.subtitle)
          ? ((_patchMap[InboxNotification$.subtitle] is Function)
                    ? _patchMap[InboxNotification$.subtitle](this.subtitle)
                    : (_patchMap[InboxNotification$.subtitle] is Patch)
                    ? _patchMap[InboxNotification$.subtitle].applyTo(
                        this.subtitle,
                      )
                    : _patchMap[InboxNotification$.subtitle])
                as String?
          : this.subtitle,
      category: _patchMap.containsKey(InboxNotification$.category)
          ? ((_patchMap[InboxNotification$.category] is Function)
                    ? _patchMap[InboxNotification$.category](this.category)
                    : (_patchMap[InboxNotification$.category] is Patch)
                    ? _patchMap[InboxNotification$.category].applyTo(
                        this.category,
                      )
                    : _patchMap[InboxNotification$.category])
                as String?
          : this.category,
      deeplink: _patchMap.containsKey(InboxNotification$.deeplink)
          ? ((_patchMap[InboxNotification$.deeplink] is Function)
                    ? _patchMap[InboxNotification$.deeplink](this.deeplink)
                    : (_patchMap[InboxNotification$.deeplink] is Patch)
                    ? _patchMap[InboxNotification$.deeplink].applyTo(
                        this.deeplink,
                      )
                    : _patchMap[InboxNotification$.deeplink])
                as String?
          : this.deeplink,
      payload: _patchMap.containsKey(InboxNotification$.payload)
          ? ((_patchMap[InboxNotification$.payload] is Function)
                    ? _patchMap[InboxNotification$.payload](this.payload)
                    : (_patchMap[InboxNotification$.payload] is Patch)
                    ? _patchMap[InboxNotification$.payload].applyTo(
                        this.payload,
                      )
                    : _patchMap[InboxNotification$.payload])
                as Map<String, Object?>
          : this.payload,
      importance: _patchMap.containsKey(InboxNotification$.importance)
          ? ((_patchMap[InboxNotification$.importance] is Function)
                    ? _patchMap[InboxNotification$.importance](this.importance)
                    : (_patchMap[InboxNotification$.importance] is Patch)
                    ? _patchMap[InboxNotification$.importance].applyTo(
                        this.importance,
                      )
                    : _patchMap[InboxNotification$.importance])
                as NotificationImportance
          : this.importance,
      receivedAt: _patchMap.containsKey(InboxNotification$.receivedAt)
          ? ((_patchMap[InboxNotification$.receivedAt] is Function)
                    ? _patchMap[InboxNotification$.receivedAt](this.receivedAt)
                    : (_patchMap[InboxNotification$.receivedAt] is Patch)
                    ? _patchMap[InboxNotification$.receivedAt].applyTo(
                        this.receivedAt,
                      )
                    : _patchMap[InboxNotification$.receivedAt])
                as int
          : this.receivedAt,
      readAt: _patchMap.containsKey(InboxNotification$.readAt)
          ? ((_patchMap[InboxNotification$.readAt] is Function)
                    ? _patchMap[InboxNotification$.readAt](this.readAt)
                    : (_patchMap[InboxNotification$.readAt] is Patch)
                    ? _patchMap[InboxNotification$.readAt].applyTo(this.readAt)
                    : _patchMap[InboxNotification$.readAt])
                as int?
          : this.readAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is InboxNotification &&
        id == other.id &&
        title == other.title &&
        body == other.body &&
        subtitle == other.subtitle &&
        category == other.category &&
        deeplink == other.deeplink &&
        payload == other.payload &&
        importance == other.importance &&
        receivedAt == other.receivedAt &&
        readAt == other.readAt;
  }

  @override
  int get hashCode {
    return Object.hash(
      this.id,
      this.title,
      this.body,
      this.subtitle,
      this.category,
      this.deeplink,
      this.payload,
      this.importance,
      this.receivedAt,
      this.readAt,
    );
  }

  @override
  String toString() {
    return 'InboxNotification(' +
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
        'deeplink: ${deeplink}' +
        ', ' +
        'payload: ${payload}' +
        ', ' +
        'importance: ${importance}' +
        ', ' +
        'receivedAt: ${receivedAt}' +
        ', ' +
        'readAt: ${readAt})';
  }

  Map<String, dynamic> toJsonLean() {
    final Map<String, dynamic> data = _$InboxNotificationToJson(this);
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

extension InboxNotificationPropertyHelpers on InboxNotification {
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

  bool get hasDeeplink {
    return this.deeplink?.isNotEmpty == true;
  }

  bool get noDeeplink {
    return this.deeplink?.isEmpty ?? true;
  }

  String get deeplinkRequired {
    return this.deeplink ??
        (throw StateError('deeplink is required but was null'));
  }

  bool get hasPayload {
    return this.payload.isNotEmpty;
  }

  bool get noPayload {
    return this.payload.isEmpty;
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

  bool get hasReadAt {
    return this.readAt != null;
  }

  bool get noReadAt {
    return this.readAt == null;
  }

  int get readAtRequired {
    return this.readAt ?? (throw StateError('readAt is required but was null'));
  }
}

extension InboxNotificationSerialization on InboxNotification {
  Map<String, dynamic> toJson() {
    return _$InboxNotificationToJson(this);
  }
}

enum InboxNotification$ {
  id,
  title,
  body,
  subtitle,
  category,
  deeplink,
  payload,
  importance,
  receivedAt,
  readAt,
}

class InboxNotificationPatch
    extends PatchBase<InboxNotification, InboxNotification$> {
  InboxNotification applyTo(InboxNotification entity) {
    return entity.patchWithInboxNotification(this);
  }

  InboxNotificationPatch withId(String? value) {
    patchMap[InboxNotification$.id] = value;
    return this;
  }

  InboxNotificationPatch withTitle(String? value) {
    patchMap[InboxNotification$.title] = value;
    return this;
  }

  InboxNotificationPatch withBody(String? value) {
    patchMap[InboxNotification$.body] = value;
    return this;
  }

  InboxNotificationPatch withSubtitle(String? value) {
    patchMap[InboxNotification$.subtitle] = value;
    return this;
  }

  InboxNotificationPatch withCategory(String? value) {
    patchMap[InboxNotification$.category] = value;
    return this;
  }

  InboxNotificationPatch withDeeplink(String? value) {
    patchMap[InboxNotification$.deeplink] = value;
    return this;
  }

  InboxNotificationPatch withPayload(Map<String, Object?>? value) {
    patchMap[InboxNotification$.payload] = value;
    return this;
  }

  InboxNotificationPatch withImportance(NotificationImportance? value) {
    patchMap[InboxNotification$.importance] = value;
    return this;
  }

  InboxNotificationPatch withReceivedAt(int? value) {
    patchMap[InboxNotification$.receivedAt] = value;
    return this;
  }

  InboxNotificationPatch withReadAt(int? value) {
    patchMap[InboxNotification$.readAt] = value;
    return this;
  }
}

/// Field descriptors for [InboxNotification] query construction
abstract final class InboxNotificationFields {
  static const id = Field<InboxNotification, String>('id', _$id);

  static const title = Field<InboxNotification, String>('title', _$title);

  static const body = Field<InboxNotification, String>('body', _$body);

  static const subtitle = Field<InboxNotification, String?>(
    'subtitle',
    _$subtitle,
  );

  static const category = Field<InboxNotification, String?>(
    'category',
    _$category,
  );

  static const deeplink = Field<InboxNotification, String?>(
    'deeplink',
    _$deeplink,
  );

  static const payload = Field<InboxNotification, Map<String, Object?>>(
    'payload',
    _$payload,
  );

  static const importance = Field<InboxNotification, NotificationImportance>(
    'importance',
    _$importance,
  );

  static const receivedAt = Field<InboxNotification, int>(
    'receivedAt',
    _$receivedAt,
  );

  static const readAt = Field<InboxNotification, int?>('readAt', _$readAt);

  static String _$id(InboxNotification e) {
    return e.id;
  }

  static String _$title(InboxNotification e) {
    return e.title;
  }

  static String _$body(InboxNotification e) {
    return e.body;
  }

  static String? _$subtitle(InboxNotification e) {
    return e.subtitle;
  }

  static String? _$category(InboxNotification e) {
    return e.category;
  }

  static String? _$deeplink(InboxNotification e) {
    return e.deeplink;
  }

  static Map<String, Object?> _$payload(InboxNotification e) {
    return e.payload;
  }

  static NotificationImportance _$importance(InboxNotification e) {
    return e.importance;
  }

  static int _$receivedAt(InboxNotification e) {
    return e.receivedAt;
  }

  static int? _$readAt(InboxNotification e) {
    return e.readAt;
  }
}

extension InboxNotificationCompareE on InboxNotification {
  Map<String, dynamic> compareToInboxNotification(InboxNotification other) {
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

    if (deeplink != other.deeplink) {
      diff['deeplink'] = () => other.deeplink;
    }

    if (payload != other.payload) {
      diff['payload'] = () => other.payload;
    }

    if (importance != other.importance) {
      diff['importance'] = () => other.importance;
    }

    if (receivedAt != other.receivedAt) {
      diff['receivedAt'] = () => other.receivedAt;
    }

    if (readAt != other.readAt) {
      diff['readAt'] = () => other.readAt;
    }
    return diff;
  }
}
