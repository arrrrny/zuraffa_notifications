// dart format width=80
part of 'notification_content.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class NotificationContent
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  const NotificationContent.fromTrusted({
    required this.title,
    required this.body,
    this.subtitle,
    this.category,
  });

  final String title;

  final String body;

  final String? subtitle;

  final String? category;

  static const NotificationContentLenses lenses = NotificationContentLenses();

  static const ZorphyValueDescriptor<NotificationContent> descriptor =
      _NotificationContentDescriptor._();

  static const String titlePointer = '/title';

  static const String bodyPointer = '/body';

  static const String subtitlePointer = '/subtitle';

  static const String categoryPointer = '/category';

  NotificationContentCopyWith get copyWith =>
      _NotificationContentCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NotificationContent &&
        this.title == other.title &&
        this.body == other.body &&
        this.subtitle == other.subtitle &&
        this.category == other.category;
  }

  @override
  int get hashCode => Object.hashAll([title, body, subtitle, category]);

  @override
  String toString() =>
      'NotificationContent(title: ${title}, body: ${body}, subtitle: ${subtitle}, category: ${category})';

  static ZorphyBoundaryResult<NotificationContent> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    final persistedVersion = rawMap['schemaVersion'] ?? 1;
    if (persistedVersion is! int) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion > 1) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int <= 1',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion < 1) {
      rawMap = rawMap;
    }
    if (rawMap.containsKey('schemaVersion')) {
      rawMap = Map<String, Object?>.of(rawMap)..remove('schemaVersion');
    }
    if (depth > maxDepth) {
      return BoundaryErr<NotificationContent>(
        targetType: 'NotificationContent',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{'title', 'body', 'subtitle', 'category'}.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_title = rawMap['title'];
    final String? _title = _boundaryAs<String>(
      raw_title,
      titlePointer,
      violations,
    );
    final Object? raw_body = rawMap['body'];
    final String? _body = _boundaryAs<String>(
      raw_body,
      bodyPointer,
      violations,
    );
    final Object? raw_subtitle = rawMap['subtitle'];
    String? _subtitle;
    if (raw_subtitle != null) {
      _subtitle = _boundaryAs<String>(
        raw_subtitle,
        subtitlePointer,
        violations,
      );
    }
    final Object? raw_category = rawMap['category'];
    String? _category;
    if (raw_category != null) {
      _category = _boundaryAs<String>(
        raw_category,
        categoryPointer,
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<NotificationContent>(
        targetType: 'NotificationContent',
        violations: violations,
      );
    }
    return BoundaryOk<NotificationContent>(
      NotificationContent.fromTrusted(
        title: _title!,
        body: _body!,
        subtitle: _subtitle,
        category: _category,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding NotificationContent',
      );
    }
    final map = <String, Object?>{};
    map['title'] = this.title;
    map['body'] = this.body;
    final _subtitle = this.subtitle;
    if (_subtitle != null) {
      map['subtitle'] = _subtitle;
    }
    final _category = this.category;
    if (_category != null) {
      map['category'] = _category;
    }
    return map;
  }

  static ZorphyBoundaryResult<NotificationContent> fromJson(
    Map<String, dynamic> json,
  ) {
    return NotificationContent.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [NotificationContent].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<NotificationContent, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      titlePointer => ZorphyLens<NotificationContent, Object?>(
        path: titlePointer,
        get: (root) => root.title,
        set: (root, value) => root.copyWith(title: value as String),
      ),
      bodyPointer => ZorphyLens<NotificationContent, Object?>(
        path: bodyPointer,
        get: (root) => root.body,
        set: (root, value) => root.copyWith(body: value as String),
      ),
      subtitlePointer => ZorphyLens<NotificationContent, Object?>(
        path: subtitlePointer,
        get: (root) => root.subtitle,
        set: (root, value) => root.copyWith(subtitle: value as String?),
      ),
      categoryPointer => ZorphyLens<NotificationContent, Object?>(
        path: categoryPointer,
        get: (root) => root.category,
        set: (root, value) => root.copyWith(category: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class NotificationContentCopyWith {
  NotificationContent call({
    String? title,
    String? body,
    Object? subtitle = _sentinel,
    Object? category = _sentinel,
  });
}

final class _NotificationContentCopyWith
    implements NotificationContentCopyWith {
  const _NotificationContentCopyWith(this._value);

  final NotificationContent _value;

  @override
  NotificationContent call({
    Object? title,
    Object? body,
    Object? subtitle = _sentinel,
    Object? category = _sentinel,
  }) {
    _value;
    return NotificationContent.fromTrusted(
      title: title == null ? _value.title : title as String,
      body: body == null ? _value.body : body as String,
      subtitle: _zorphyCopyWithIdentical(subtitle, _sentinel)
          ? _value.subtitle
          : subtitle as String?,
      category: _zorphyCopyWithIdentical(category, _sentinel)
          ? _value.category
          : category as String?,
    );
  }
}

class NotificationContentMockData {
  NotificationContentMockData._();

  static NotificationContent single({int seed = 0, int depth = 0}) {
    return NotificationContent.fromTrusted(
      title: 'title-${seed}',
      body: 'body-${seed}',
      subtitle: 'subtitle-${seed}',
      category: 'category-${seed}',
    );
  }

  static NotificationContent? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<NotificationContent> list({int count = 10}) {
    return List<NotificationContent>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

String _boundaryDescribe(Object? value) {
  if (value == null) {
    return 'null';
  }
  final text = value.toString();
  final clipped = text.length > 60 ? '${text.substring(0, 60)}…' : text;
  return '${value.runtimeType} ("$clipped")';
}

T? _boundaryAs<T>(Object? value, String path, List<FieldViolation> violations) {
  if (value is T) {
    return value;
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: '$T',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

/// Typed lenses over [NotificationContent] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `NotificationContent.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class NotificationContentLenses {
  const NotificationContentLenses();

  ZorphyLens<NotificationContent, String> get title =>
      const ZorphyLens<NotificationContent, String>(
        path: NotificationContent.titlePointer,
        get: _getTitle,
        set: _setTitle,
      );

  static String _getTitle(NotificationContent root) => root.title;

  static NotificationContent _setTitle(
    NotificationContent root,
    String value,
  ) => root.copyWith(title: value);

  ZorphyLens<NotificationContent, String> get body =>
      const ZorphyLens<NotificationContent, String>(
        path: NotificationContent.bodyPointer,
        get: _getBody,
        set: _setBody,
      );

  static String _getBody(NotificationContent root) => root.body;

  static NotificationContent _setBody(NotificationContent root, String value) =>
      root.copyWith(body: value);

  ZorphyLens<NotificationContent, String?> get subtitle =>
      const ZorphyLens<NotificationContent, String?>(
        path: NotificationContent.subtitlePointer,
        get: _getSubtitle,
        set: _setSubtitle,
      );

  static String? _getSubtitle(NotificationContent root) => root.subtitle;

  static NotificationContent _setSubtitle(
    NotificationContent root,
    String? value,
  ) => root.copyWith(subtitle: value);

  ZorphyLens<NotificationContent, String?> get category =>
      const ZorphyLens<NotificationContent, String?>(
        path: NotificationContent.categoryPointer,
        get: _getCategory,
        set: _setCategory,
      );

  static String? _getCategory(NotificationContent root) => root.category;

  static NotificationContent _setCategory(
    NotificationContent root,
    String? value,
  ) => root.copyWith(category: value);
}

/// Typed field descriptors over [NotificationContent] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `NotificationContentFields.all`.
abstract final class NotificationContentFields {
  static const ZorphyField<NotificationContent, String> title =
      ZorphyField<NotificationContent, String>(
        name: 'title',
        jsonKey: 'title',
        pointer: NotificationContent.titlePointer,
        get: _getTitle,
        set: _setTitle,
      );

  static const ZorphyField<NotificationContent, String> body =
      ZorphyField<NotificationContent, String>(
        name: 'body',
        jsonKey: 'body',
        pointer: NotificationContent.bodyPointer,
        get: _getBody,
        set: _setBody,
      );

  static const ZorphyField<NotificationContent, String?> subtitle =
      ZorphyField<NotificationContent, String?>(
        name: 'subtitle',
        jsonKey: 'subtitle',
        pointer: NotificationContent.subtitlePointer,
        get: _getSubtitle,
        set: _setSubtitle,
      );

  static const ZorphyField<NotificationContent, String?> category =
      ZorphyField<NotificationContent, String?>(
        name: 'category',
        jsonKey: 'category',
        pointer: NotificationContent.categoryPointer,
        get: _getCategory,
        set: _setCategory,
      );

  static final List<ZorphyField<NotificationContent, Object?>> all =
      List.unmodifiable([
        title.asObject,
        body.asObject,
        subtitle.asObject,
        category.asObject,
      ]);

  static String _getTitle(NotificationContent root) => root.title;

  static NotificationContent _setTitle(
    NotificationContent root,
    String value,
  ) => root.copyWith(title: value);

  static String _getBody(NotificationContent root) => root.body;

  static NotificationContent _setBody(NotificationContent root, String value) =>
      root.copyWith(body: value);

  static String? _getSubtitle(NotificationContent root) => root.subtitle;

  static NotificationContent _setSubtitle(
    NotificationContent root,
    String? value,
  ) => root.copyWith(subtitle: value);

  static String? _getCategory(NotificationContent root) => root.category;

  static NotificationContent _setCategory(
    NotificationContent root,
    String? value,
  ) => root.copyWith(category: value);
}

/// The reflection-free value descriptor for [NotificationContent] (arrrrny/zorphy#1167).
final class _NotificationContentDescriptor
    implements ZorphyValueDescriptor<NotificationContent> {
  const _NotificationContentDescriptor._();

  String get typeName {
    return 'NotificationContent';
  }

  List<Field<NotificationContent, Object?>> get fields {
    return [
      Field<NotificationContent, Object?>(
        'title',
        (entity) => entity.title,
        (entity, value) => entity.copyWith(title: value as String),
      ),
      Field<NotificationContent, Object?>(
        'body',
        (entity) => entity.body,
        (entity, value) => entity.copyWith(body: value as String),
      ),
      Field<NotificationContent, Object?>(
        'subtitle',
        (entity) => entity.subtitle,
        (entity, value) => entity.copyWith(subtitle: value as String?),
      ),
      Field<NotificationContent, Object?>(
        'category',
        (entity) => entity.category,
        (entity, value) => entity.copyWith(category: value as String?),
      ),
    ];
  }

  Map<String, Object?> toWire(NotificationContent entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<NotificationContent> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return NotificationContent.fromWire(raw, mode: mode);
  }

  Field<NotificationContent, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }
}
