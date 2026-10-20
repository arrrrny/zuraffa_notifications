// dart format width=80
// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint

part of 'notification_content.dart';

// **************************************************************************
// ZorphyGenerator
// **************************************************************************

@JsonSerializable(explicitToJson: true, checked: true)
class NotificationContent {
  NotificationContent({
    required String this.title,
    required String this.body,
    String? this.subtitle,
    String? this.category,
  });

  factory NotificationContent.fromJson(Map<String, dynamic> json) =>
      _$NotificationContentFromJson(json);

  final String title;

  final String body;

  final String? subtitle;

  final String? category;

  NotificationContent copyWith({
    String? title,
    String? body,
    String? subtitle,
    String? category,
  }) {
    return NotificationContent(
      title: title ?? this.title,
      body: body ?? this.body,
      subtitle: subtitle ?? this.subtitle,
      category: category ?? this.category,
    );
  }

  /// Returns a copy of this entity with [field] set to [value].
  ///
  /// Delegates to [copyWith]: the receiver is never mutated and a
  /// null [value] keeps the current field value.
  NotificationContent copyWithField<T>(
    Field<NotificationContent, T> field,
    T value,
  ) {
    switch (field.name) {
      case 'title':
        return copyWith(title: value as String);
      case 'body':
        return copyWith(body: value as String);
      case 'subtitle':
        return copyWith(subtitle: value as String?);
      case 'category':
        return copyWith(category: value as String?);
      default:
        throw ArgumentError.value(
          field.name,
          'field',
          'NotificationContent has no settable field with this name',
        );
    }
  }

  NotificationContent copyWithNotificationContent({
    String? title,
    String? body,
    String? subtitle,
    String? category,
  }) {
    return copyWith(
      title: title,
      body: body,
      subtitle: subtitle,
      category: category,
    );
  }

  NotificationContent patchWithNotificationContent([
    NotificationContentPatch? patchInput,
  ]) {
    final _patcher = patchInput ?? NotificationContentPatch();
    final _patchMap = _patcher.patchMap;
    return NotificationContent(
      title: _patchMap.containsKey(NotificationContent$.title)
          ? ((_patchMap[NotificationContent$.title] is Function)
                    ? _patchMap[NotificationContent$.title](this.title)
                    : (_patchMap[NotificationContent$.title] is Patch)
                    ? _patchMap[NotificationContent$.title].applyTo(this.title)
                    : _patchMap[NotificationContent$.title])
                as String
          : this.title,
      body: _patchMap.containsKey(NotificationContent$.body)
          ? ((_patchMap[NotificationContent$.body] is Function)
                    ? _patchMap[NotificationContent$.body](this.body)
                    : (_patchMap[NotificationContent$.body] is Patch)
                    ? _patchMap[NotificationContent$.body].applyTo(this.body)
                    : _patchMap[NotificationContent$.body])
                as String
          : this.body,
      subtitle: _patchMap.containsKey(NotificationContent$.subtitle)
          ? ((_patchMap[NotificationContent$.subtitle] is Function)
                    ? _patchMap[NotificationContent$.subtitle](this.subtitle)
                    : (_patchMap[NotificationContent$.subtitle] is Patch)
                    ? _patchMap[NotificationContent$.subtitle].applyTo(
                        this.subtitle,
                      )
                    : _patchMap[NotificationContent$.subtitle])
                as String?
          : this.subtitle,
      category: _patchMap.containsKey(NotificationContent$.category)
          ? ((_patchMap[NotificationContent$.category] is Function)
                    ? _patchMap[NotificationContent$.category](this.category)
                    : (_patchMap[NotificationContent$.category] is Patch)
                    ? _patchMap[NotificationContent$.category].applyTo(
                        this.category,
                      )
                    : _patchMap[NotificationContent$.category])
                as String?
          : this.category,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NotificationContent &&
        title == other.title &&
        body == other.body &&
        subtitle == other.subtitle &&
        category == other.category;
  }

  @override
  int get hashCode {
    return Object.hash(this.title, this.body, this.subtitle, this.category);
  }

  @override
  String toString() {
    return 'NotificationContent(' +
        'title: ${title}' +
        ', ' +
        'body: ${body}' +
        ', ' +
        'subtitle: ${subtitle}' +
        ', ' +
        'category: ${category})';
  }

  Map<String, dynamic> toJsonLean() {
    final Map<String, dynamic> data = _$NotificationContentToJson(this);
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

extension NotificationContentPropertyHelpers on NotificationContent {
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
}

extension NotificationContentSerialization on NotificationContent {
  Map<String, dynamic> toJson() {
    return _$NotificationContentToJson(this);
  }
}

enum NotificationContent$ { title, body, subtitle, category }

class NotificationContentPatch
    extends PatchBase<NotificationContent, NotificationContent$> {
  NotificationContent applyTo(NotificationContent entity) {
    return entity.patchWithNotificationContent(this);
  }

  NotificationContentPatch withTitle(String? value) {
    patchMap[NotificationContent$.title] = value;
    return this;
  }

  NotificationContentPatch withBody(String? value) {
    patchMap[NotificationContent$.body] = value;
    return this;
  }

  NotificationContentPatch withSubtitle(String? value) {
    patchMap[NotificationContent$.subtitle] = value;
    return this;
  }

  NotificationContentPatch withCategory(String? value) {
    patchMap[NotificationContent$.category] = value;
    return this;
  }
}

/// Field descriptors for [NotificationContent] query construction
abstract final class NotificationContentFields {
  static const title = Field<NotificationContent, String>('title', _$title);

  static const body = Field<NotificationContent, String>('body', _$body);

  static const subtitle = Field<NotificationContent, String?>(
    'subtitle',
    _$subtitle,
  );

  static const category = Field<NotificationContent, String?>(
    'category',
    _$category,
  );

  static String _$title(NotificationContent e) {
    return e.title;
  }

  static String _$body(NotificationContent e) {
    return e.body;
  }

  static String? _$subtitle(NotificationContent e) {
    return e.subtitle;
  }

  static String? _$category(NotificationContent e) {
    return e.category;
  }
}

extension NotificationContentCompareE on NotificationContent {
  Map<String, dynamic> compareToNotificationContent(NotificationContent other) {
    final Map<String, dynamic> diff = {};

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
    return diff;
  }
}
