// dart format width=80
part of 'notification_request.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class NotificationRequest
    implements ZorphyEntityBase<String>, ZorphyBoundedWireEncodable {
  const NotificationRequest.fromTrusted({
    required this.id,
    required this.title,
    required this.body,
    this.subtitle,
    this.category,
    required this.importance,
    this.scheduledAt,
  });

  final String id;

  final String title;

  final String body;

  final String? subtitle;

  final String? category;

  final NotificationImportance importance;

  final int? scheduledAt;

  static const NotificationRequestLenses lenses = NotificationRequestLenses();

  static const ZorphySingleKeyDescriptor<NotificationRequest> descriptor =
      _NotificationRequestDescriptor._();

  static const String idPointer = '/id';

  static const String titlePointer = '/title';

  static const String bodyPointer = '/body';

  static const String subtitlePointer = '/subtitle';

  static const String categoryPointer = '/category';

  static const String importancePointer = '/importance';

  static const String scheduledAtPointer = '/scheduledAt';

  NotificationRequestCopyWith get copyWith =>
      _NotificationRequestCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NotificationRequest &&
        this.id == other.id &&
        this.title == other.title &&
        this.body == other.body &&
        this.subtitle == other.subtitle &&
        this.category == other.category &&
        this.importance == other.importance &&
        this.scheduledAt == other.scheduledAt;
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    title,
    body,
    subtitle,
    category,
    importance,
    scheduledAt,
  ]);

  @override
  String toString() =>
      'NotificationRequest(id: ${id}, title: ${title}, body: ${body}, subtitle: ${subtitle}, category: ${category}, importance: ${importance}, scheduledAt: ${scheduledAt})';

  String get principalKey => id;

  static ZorphyBoundaryResult<NotificationRequest> fromWire(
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
      return BoundaryErr<NotificationRequest>(
        targetType: 'NotificationRequest',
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
        if (!<String>{
          'id',
          'title',
          'body',
          'subtitle',
          'category',
          'importance',
          'scheduledAt',
        }.contains(key)) {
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
    final Object? raw_id = rawMap['id'];
    final String? _id = _boundaryAs<String>(raw_id, idPointer, violations);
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
    final Object? raw_importance = rawMap['importance'];
    final NotificationImportance? _importance =
        ZorphyPatchWire.enumByName<NotificationImportance>(
          NotificationImportance.values,
          raw_importance,
          importancePointer,
          violations,
        );
    final Object? raw_scheduledAt = rawMap['scheduledAt'];
    int? _scheduledAt;
    if (raw_scheduledAt != null) {
      _scheduledAt = _boundaryAs<int>(
        raw_scheduledAt,
        scheduledAtPointer,
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<NotificationRequest>(
        targetType: 'NotificationRequest',
        violations: violations,
      );
    }
    return BoundaryOk<NotificationRequest>(
      NotificationRequest.fromTrusted(
        id: _id!,
        title: _title!,
        body: _body!,
        subtitle: _subtitle,
        category: _category,
        importance: _importance!,
        scheduledAt: _scheduledAt,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding NotificationRequest',
      );
    }
    final map = <String, Object?>{};
    map['id'] = this.id;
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
    map['importance'] = this.importance.name;
    final _scheduledAt = this.scheduledAt;
    if (_scheduledAt != null) {
      map['scheduledAt'] = _scheduledAt;
    }
    return map;
  }

  static ZorphyBoundaryResult<NotificationRequest> fromJson(
    Map<String, dynamic> json,
  ) {
    return NotificationRequest.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [NotificationRequest].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<NotificationRequest, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      idPointer => ZorphyLens<NotificationRequest, Object?>(
        path: idPointer,
        get: (root) => root.id,
        set: (root, value) => root.copyWith(id: value as String),
      ),
      titlePointer => ZorphyLens<NotificationRequest, Object?>(
        path: titlePointer,
        get: (root) => root.title,
        set: (root, value) => root.copyWith(title: value as String),
      ),
      bodyPointer => ZorphyLens<NotificationRequest, Object?>(
        path: bodyPointer,
        get: (root) => root.body,
        set: (root, value) => root.copyWith(body: value as String),
      ),
      subtitlePointer => ZorphyLens<NotificationRequest, Object?>(
        path: subtitlePointer,
        get: (root) => root.subtitle,
        set: (root, value) => root.copyWith(subtitle: value as String?),
      ),
      categoryPointer => ZorphyLens<NotificationRequest, Object?>(
        path: categoryPointer,
        get: (root) => root.category,
        set: (root, value) => root.copyWith(category: value as String?),
      ),
      importancePointer => ZorphyLens<NotificationRequest, Object?>(
        path: importancePointer,
        get: (root) => root.importance,
        set: (root, value) =>
            root.copyWith(importance: value as NotificationImportance),
      ),
      scheduledAtPointer => ZorphyLens<NotificationRequest, Object?>(
        path: scheduledAtPointer,
        get: (root) => root.scheduledAt,
        set: (root, value) => root.copyWith(scheduledAt: value as int?),
      ),
      _ => null,
    };
  }
}

abstract interface class NotificationRequestCopyWith {
  NotificationRequest call({
    String? id,
    String? title,
    String? body,
    Object? subtitle = _sentinel,
    Object? category = _sentinel,
    NotificationImportance? importance,
    Object? scheduledAt = _sentinel,
  });
}

final class _NotificationRequestCopyWith
    implements NotificationRequestCopyWith {
  const _NotificationRequestCopyWith(this._value);

  final NotificationRequest _value;

  @override
  NotificationRequest call({
    Object? id,
    Object? title,
    Object? body,
    Object? subtitle = _sentinel,
    Object? category = _sentinel,
    Object? importance,
    Object? scheduledAt = _sentinel,
  }) {
    _value;
    return NotificationRequest.fromTrusted(
      id: id == null ? _value.id : id as String,
      title: title == null ? _value.title : title as String,
      body: body == null ? _value.body : body as String,
      subtitle: _zorphyCopyWithIdentical(subtitle, _sentinel)
          ? _value.subtitle
          : subtitle as String?,
      category: _zorphyCopyWithIdentical(category, _sentinel)
          ? _value.category
          : category as String?,
      importance: importance == null
          ? _value.importance
          : importance as NotificationImportance,
      scheduledAt: _zorphyCopyWithIdentical(scheduledAt, _sentinel)
          ? _value.scheduledAt
          : scheduledAt as int?,
    );
  }
}

final class NotificationRequestPatch
    implements ZorphyPatch<NotificationRequest> {
  NotificationRequestPatch({
    PatchValue<String> id = const PatchValue.unchanged(),
    PatchValue<String> title = const PatchValue.unchanged(),
    PatchValue<String> body = const PatchValue.unchanged(),
    PatchValue<String?> subtitle = const PatchValue.unchanged(),
    PatchValue<String?> category = const PatchValue.unchanged(),
    PatchValue<NotificationImportance> importance =
        const PatchValue.unchanged(),
    PatchValue<int?> scheduledAt = const PatchValue.unchanged(),
  }) : id = id,
       title = title,
       body = body,
       subtitle = subtitle,
       category = category,
       importance = importance,
       scheduledAt = scheduledAt;

  final PatchValue<String> id;

  final PatchValue<String> title;

  final PatchValue<String> body;

  final PatchValue<String?> subtitle;

  final PatchValue<String?> category;

  final PatchValue<NotificationImportance> importance;

  final PatchValue<int?> scheduledAt;

  NotificationRequestPatch withId(String value) {
    return NotificationRequestPatch(
      id: PatchValue.set(value),
      title: this.title,
      body: this.body,
      subtitle: this.subtitle,
      category: this.category,
      importance: this.importance,
      scheduledAt: this.scheduledAt,
    );
  }

  NotificationRequestPatch withTitle(String value) {
    return NotificationRequestPatch(
      id: this.id,
      title: PatchValue.set(value),
      body: this.body,
      subtitle: this.subtitle,
      category: this.category,
      importance: this.importance,
      scheduledAt: this.scheduledAt,
    );
  }

  NotificationRequestPatch withBody(String value) {
    return NotificationRequestPatch(
      id: this.id,
      title: this.title,
      body: PatchValue.set(value),
      subtitle: this.subtitle,
      category: this.category,
      importance: this.importance,
      scheduledAt: this.scheduledAt,
    );
  }

  NotificationRequestPatch withSubtitle(String? value) {
    return NotificationRequestPatch(
      id: this.id,
      title: this.title,
      body: this.body,
      subtitle: PatchValue.set(value),
      category: this.category,
      importance: this.importance,
      scheduledAt: this.scheduledAt,
    );
  }

  NotificationRequestPatch withCategory(String? value) {
    return NotificationRequestPatch(
      id: this.id,
      title: this.title,
      body: this.body,
      subtitle: this.subtitle,
      category: PatchValue.set(value),
      importance: this.importance,
      scheduledAt: this.scheduledAt,
    );
  }

  NotificationRequestPatch withImportance(NotificationImportance value) {
    return NotificationRequestPatch(
      id: this.id,
      title: this.title,
      body: this.body,
      subtitle: this.subtitle,
      category: this.category,
      importance: PatchValue.set(value),
      scheduledAt: this.scheduledAt,
    );
  }

  NotificationRequestPatch withScheduledAt(int? value) {
    return NotificationRequestPatch(
      id: this.id,
      title: this.title,
      body: this.body,
      subtitle: this.subtitle,
      category: this.category,
      importance: this.importance,
      scheduledAt: PatchValue.set(value),
    );
  }

  @override
  bool get isEmpty {
    return id.isUnchanged &&
        title.isUnchanged &&
        body.isUnchanged &&
        subtitle.isUnchanged &&
        category.isUnchanged &&
        importance.isUnchanged &&
        scheduledAt.isUnchanged;
  }

  @override
  bool get isNotEmpty {
    return !isEmpty;
  }

  @override
  Set<String> get changedPaths {
    final paths = <String>{};
    for (final pointer in this.id.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? NotificationRequest.idPointer
            : '${NotificationRequest.idPointer}$pointer',
      );
    }
    for (final pointer in this.title.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? NotificationRequest.titlePointer
            : '${NotificationRequest.titlePointer}$pointer',
      );
    }
    for (final pointer in this.body.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? NotificationRequest.bodyPointer
            : '${NotificationRequest.bodyPointer}$pointer',
      );
    }
    for (final pointer in this.subtitle.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? NotificationRequest.subtitlePointer
            : '${NotificationRequest.subtitlePointer}$pointer',
      );
    }
    for (final pointer in this.category.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? NotificationRequest.categoryPointer
            : '${NotificationRequest.categoryPointer}$pointer',
      );
    }
    for (final pointer in this.importance.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? NotificationRequest.importancePointer
            : '${NotificationRequest.importancePointer}$pointer',
      );
    }
    for (final pointer in this.scheduledAt.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? NotificationRequest.scheduledAtPointer
            : '${NotificationRequest.scheduledAtPointer}$pointer',
      );
    }
    return paths;
  }

  @override
  NotificationRequest apply(covariant NotificationRequest target) {
    if (isEmpty) return target;
    return target.copyWith(
      id: this.id.isUnchanged ? target.id : this.id.valueOrNull,
      title: this.title.isUnchanged ? target.title : this.title.valueOrNull,
      body: this.body.isUnchanged ? target.body : this.body.valueOrNull,
      subtitle: this.subtitle.isUnchanged
          ? target.subtitle
          : this.subtitle.valueOrNull,
      category: this.category.isUnchanged
          ? target.category
          : this.category.valueOrNull,
      importance: this.importance.isUnchanged
          ? target.importance
          : this.importance.valueOrNull,
      scheduledAt: this.scheduledAt.isUnchanged
          ? target.scheduledAt
          : this.scheduledAt.valueOrNull,
    );
  }

  @override
  NotificationRequestPatch compose(ZorphyPatch<NotificationRequest> next) {
    if (next.isEmpty) return this;
    if (next is! NotificationRequestPatch) {
      throw ArgumentError.value(
        next,
        'next',
        'NotificationRequestPatch cannot compose ${next.runtimeType}',
      );
    }
    if (isEmpty) return next;
    return NotificationRequestPatch(
      id: next.id.isUnchanged ? this.id : next.id,
      title: next.title.isUnchanged ? this.title : next.title,
      body: next.body.isUnchanged ? this.body : next.body,
      subtitle: next.subtitle.isUnchanged ? this.subtitle : next.subtitle,
      category: next.category.isUnchanged ? this.category : next.category,
      importance: next.importance.isUnchanged
          ? this.importance
          : next.importance,
      scheduledAt: next.scheduledAt.isUnchanged
          ? this.scheduledAt
          : next.scheduledAt,
    );
  }

  @override
  NotificationRequestPatch invert(NotificationRequest before) {
    return NotificationRequestPatch(
      id: this.id.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.id),
      title: this.title.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.title),
      body: this.body.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.body),
      subtitle: this.subtitle.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.subtitle),
      category: this.category.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.category),
      importance: this.importance.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.importance),
      scheduledAt: this.scheduledAt.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.scheduledAt),
    );
  }

  @override
  Map<String, Object?> toWire() {
    final wire = <String, Object?>{};
    if (this.id.isSet) wire['id'] = this.id.valueOrNull;
    if (this.title.isSet) wire['title'] = this.title.valueOrNull;
    if (this.body.isSet) wire['body'] = this.body.valueOrNull;
    if (this.subtitle.isSet) wire['subtitle'] = this.subtitle.valueOrNull;
    if (this.category.isSet) wire['category'] = this.category.valueOrNull;
    if (this.importance.isSet)
      wire['importance'] = this.importance.valueOrNull == null
          ? null
          : EnumName(this.importance.valueOrNull!).name;
    if (this.scheduledAt.isSet)
      wire['scheduledAt'] = this.scheduledAt.valueOrNull;
    return wire;
  }

  Map<String, Object?> toEnvelope({Object? principalKey}) {
    return <String, Object?>{
      'entityType': 'NotificationRequest',
      'patchKind': 'NotificationRequest',
      'principalKey': principalKey,
      'ops': toWire(),
    };
  }

  static NotificationRequestPatch diff(
    NotificationRequest previous,
    NotificationRequest next,
  ) {
    if (identical(previous, next)) return NotificationRequestPatch();
    final patch_id = previous.id != next.id
        ? PatchValue<String>.set(next.id)
        : const PatchValue<String>.unchanged();
    final patch_title = previous.title != next.title
        ? PatchValue<String>.set(next.title)
        : const PatchValue<String>.unchanged();
    final patch_body = previous.body != next.body
        ? PatchValue<String>.set(next.body)
        : const PatchValue<String>.unchanged();
    final patch_subtitle = previous.subtitle != next.subtitle
        ? PatchValue<String?>.set(next.subtitle)
        : const PatchValue<String?>.unchanged();
    final patch_category = previous.category != next.category
        ? PatchValue<String?>.set(next.category)
        : const PatchValue<String?>.unchanged();
    final patch_importance = previous.importance != next.importance
        ? PatchValue<NotificationImportance>.set(next.importance)
        : const PatchValue<NotificationImportance>.unchanged();
    final patch_scheduledAt = previous.scheduledAt != next.scheduledAt
        ? PatchValue<int?>.set(next.scheduledAt)
        : const PatchValue<int?>.unchanged();
    return NotificationRequestPatch(
      id: patch_id,
      title: patch_title,
      body: patch_body,
      subtitle: patch_subtitle,
      category: patch_category,
      importance: patch_importance,
      scheduledAt: patch_scheduledAt,
    );
  }

  static ZorphyBoundaryResult<NotificationRequestPatch> fromWire(
    Map<String, Object?> raw,
  ) {
    final violations = <FieldViolation>[];
    final ops = ZorphyPatchWire.opsOf(raw, '', violations);
    final prefix = ZorphyPatchWire.opsPathOf(raw);
    PatchValue<String>? idValue;
    if (ops != null && ops.containsKey('id')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['id'],
        '$prefix/id',
        violations,
      );
      idValue = (() {
        final idDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/id',
          violations,
        );
        return idDecoded == null ? null : PatchValue<String>.set(idDecoded);
      })();
    }
    PatchValue<String>? titleValue;
    if (ops != null && ops.containsKey('title')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['title'],
        '$prefix/title',
        violations,
      );
      titleValue = (() {
        final titleDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/title',
          violations,
        );
        return titleDecoded == null
            ? null
            : PatchValue<String>.set(titleDecoded);
      })();
    }
    PatchValue<String>? bodyValue;
    if (ops != null && ops.containsKey('body')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['body'],
        '$prefix/body',
        violations,
      );
      bodyValue = (() {
        final bodyDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/body',
          violations,
        );
        return bodyDecoded == null ? null : PatchValue<String>.set(bodyDecoded);
      })();
    }
    PatchValue<String?>? subtitleValue;
    if (ops != null && ops.containsKey('subtitle')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['subtitle'],
        '$prefix/subtitle',
        violations,
      );
      subtitleValue = (() {
        if (rawValue == null) return PatchValue<String?>.set(null);
        final subtitleDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/subtitle',
          violations,
        );
        return subtitleDecoded == null
            ? null
            : PatchValue<String?>.set(subtitleDecoded);
      })();
    }
    PatchValue<String?>? categoryValue;
    if (ops != null && ops.containsKey('category')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['category'],
        '$prefix/category',
        violations,
      );
      categoryValue = (() {
        if (rawValue == null) return PatchValue<String?>.set(null);
        final categoryDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/category',
          violations,
        );
        return categoryDecoded == null
            ? null
            : PatchValue<String?>.set(categoryDecoded);
      })();
    }
    PatchValue<NotificationImportance>? importanceValue;
    if (ops != null && ops.containsKey('importance')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['importance'],
        '$prefix/importance',
        violations,
      );
      importanceValue = (() {
        final importanceDecoded =
            ZorphyPatchWire.enumByName<NotificationImportance>(
              NotificationImportance.values,
              rawValue,
              '$prefix/importance',
              violations,
            );
        return importanceDecoded == null
            ? null
            : PatchValue<NotificationImportance>.set(importanceDecoded);
      })();
    }
    PatchValue<int?>? scheduledAtValue;
    if (ops != null && ops.containsKey('scheduledAt')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['scheduledAt'],
        '$prefix/scheduledAt',
        violations,
      );
      scheduledAtValue = (() {
        if (rawValue == null) return PatchValue<int?>.set(null);
        final scheduledAtDecoded = ZorphyPatchWire.as<int>(
          rawValue,
          '$prefix/scheduledAt',
          violations,
        );
        return scheduledAtDecoded == null
            ? null
            : PatchValue<int?>.set(scheduledAtDecoded);
      })();
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<NotificationRequestPatch>(
        targetType: 'NotificationRequestPatch',
        violations: violations,
      );
    }
    return BoundaryOk<NotificationRequestPatch>(
      NotificationRequestPatch(
        id: idValue ?? const PatchValue<String>.unchanged(),
        title: titleValue ?? const PatchValue<String>.unchanged(),
        body: bodyValue ?? const PatchValue<String>.unchanged(),
        subtitle: subtitleValue ?? const PatchValue<String?>.unchanged(),
        category: categoryValue ?? const PatchValue<String?>.unchanged(),
        importance:
            importanceValue ??
            const PatchValue<NotificationImportance>.unchanged(),
        scheduledAt: scheduledAtValue ?? const PatchValue<int?>.unchanged(),
      ),
    );
  }
}

class NotificationRequestMockData {
  NotificationRequestMockData._();

  static NotificationRequest single({int seed = 0, int depth = 0}) {
    return NotificationRequest.fromTrusted(
      id: 'id-${seed}',
      title: 'title-${seed}',
      body: 'body-${seed}',
      subtitle: 'subtitle-${seed}',
      category: 'category-${seed}',
      importance: NotificationImportance
          .values[seed % NotificationImportance.values.length],
      scheduledAt: seed % 97 + 776,
    );
  }

  static NotificationRequest? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<NotificationRequest> list({int count = 10}) {
    return List<NotificationRequest>.generate(
      count,
      (index) => single(seed: index),
    );
  }

  static NotificationRequestPatch samplePatch() {
    var patch = NotificationRequestPatch();
    patch = patch.withId('id-${0}');
    patch = patch.withTitle('title-${0}');
    patch = patch.withBody('body-${0}');
    patch = patch.withSubtitle('subtitle-${0}');
    patch = patch.withCategory('category-${0}');
    patch = patch.withImportance(
      NotificationImportance.values[0 % NotificationImportance.values.length],
    );
    patch = patch.withScheduledAt(0 % 97 + 776);
    return patch;
  }
}

class NotificationRequestWireFixtures {
  NotificationRequestWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return NotificationRequestMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('id'));
    maps.add(Map<String, Object?>.of(base)..['id'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('title'));
    maps.add(Map<String, Object?>.of(base)..['title'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('body'));
    maps.add(Map<String, Object?>.of(base)..['body'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['subtitle'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['category'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('importance'));
    maps.add(Map<String, Object?>.of(base)..['scheduledAt'] = 'not-an-int');
    return maps;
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

/// Typed lenses over [NotificationRequest] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `NotificationRequest.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class NotificationRequestLenses {
  const NotificationRequestLenses();

  ZorphyLens<NotificationRequest, String> get id =>
      const ZorphyLens<NotificationRequest, String>(
        path: NotificationRequest.idPointer,
        get: _getId,
        set: _setId,
      );

  static String _getId(NotificationRequest root) => root.id;

  static NotificationRequest _setId(NotificationRequest root, String value) =>
      root.copyWith(id: value);

  ZorphyLens<NotificationRequest, String> get title =>
      const ZorphyLens<NotificationRequest, String>(
        path: NotificationRequest.titlePointer,
        get: _getTitle,
        set: _setTitle,
      );

  static String _getTitle(NotificationRequest root) => root.title;

  static NotificationRequest _setTitle(
    NotificationRequest root,
    String value,
  ) => root.copyWith(title: value);

  ZorphyLens<NotificationRequest, String> get body =>
      const ZorphyLens<NotificationRequest, String>(
        path: NotificationRequest.bodyPointer,
        get: _getBody,
        set: _setBody,
      );

  static String _getBody(NotificationRequest root) => root.body;

  static NotificationRequest _setBody(NotificationRequest root, String value) =>
      root.copyWith(body: value);

  ZorphyLens<NotificationRequest, String?> get subtitle =>
      const ZorphyLens<NotificationRequest, String?>(
        path: NotificationRequest.subtitlePointer,
        get: _getSubtitle,
        set: _setSubtitle,
      );

  static String? _getSubtitle(NotificationRequest root) => root.subtitle;

  static NotificationRequest _setSubtitle(
    NotificationRequest root,
    String? value,
  ) => root.copyWith(subtitle: value);

  ZorphyLens<NotificationRequest, String?> get category =>
      const ZorphyLens<NotificationRequest, String?>(
        path: NotificationRequest.categoryPointer,
        get: _getCategory,
        set: _setCategory,
      );

  static String? _getCategory(NotificationRequest root) => root.category;

  static NotificationRequest _setCategory(
    NotificationRequest root,
    String? value,
  ) => root.copyWith(category: value);

  ZorphyLens<NotificationRequest, NotificationImportance> get importance =>
      const ZorphyLens<NotificationRequest, NotificationImportance>(
        path: NotificationRequest.importancePointer,
        get: _getImportance,
        set: _setImportance,
      );

  static NotificationImportance _getImportance(NotificationRequest root) =>
      root.importance;

  static NotificationRequest _setImportance(
    NotificationRequest root,
    NotificationImportance value,
  ) => root.copyWith(importance: value);

  ZorphyLens<NotificationRequest, int?> get scheduledAt =>
      const ZorphyLens<NotificationRequest, int?>(
        path: NotificationRequest.scheduledAtPointer,
        get: _getScheduledAt,
        set: _setScheduledAt,
      );

  static int? _getScheduledAt(NotificationRequest root) => root.scheduledAt;

  static NotificationRequest _setScheduledAt(
    NotificationRequest root,
    int? value,
  ) => root.copyWith(scheduledAt: value);
}

/// Typed field descriptors over [NotificationRequest] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `NotificationRequestFields.all`.
abstract final class NotificationRequestFields {
  static const ZorphyField<NotificationRequest, String> id =
      ZorphyField<NotificationRequest, String>(
        name: 'id',
        jsonKey: 'id',
        pointer: NotificationRequest.idPointer,
        get: _getId,
        set: _setId,
      );

  static const ZorphyField<NotificationRequest, String> title =
      ZorphyField<NotificationRequest, String>(
        name: 'title',
        jsonKey: 'title',
        pointer: NotificationRequest.titlePointer,
        get: _getTitle,
        set: _setTitle,
      );

  static const ZorphyField<NotificationRequest, String> body =
      ZorphyField<NotificationRequest, String>(
        name: 'body',
        jsonKey: 'body',
        pointer: NotificationRequest.bodyPointer,
        get: _getBody,
        set: _setBody,
      );

  static const ZorphyField<NotificationRequest, String?> subtitle =
      ZorphyField<NotificationRequest, String?>(
        name: 'subtitle',
        jsonKey: 'subtitle',
        pointer: NotificationRequest.subtitlePointer,
        get: _getSubtitle,
        set: _setSubtitle,
      );

  static const ZorphyField<NotificationRequest, String?> category =
      ZorphyField<NotificationRequest, String?>(
        name: 'category',
        jsonKey: 'category',
        pointer: NotificationRequest.categoryPointer,
        get: _getCategory,
        set: _setCategory,
      );

  static const ZorphyField<NotificationRequest, NotificationImportance>
  importance = ZorphyField<NotificationRequest, NotificationImportance>(
    name: 'importance',
    jsonKey: 'importance',
    pointer: NotificationRequest.importancePointer,
    get: _getImportance,
    set: _setImportance,
  );

  static const ZorphyField<NotificationRequest, int?> scheduledAt =
      ZorphyField<NotificationRequest, int?>(
        name: 'scheduledAt',
        jsonKey: 'scheduledAt',
        pointer: NotificationRequest.scheduledAtPointer,
        get: _getScheduledAt,
        set: _setScheduledAt,
      );

  static final List<ZorphyField<NotificationRequest, Object?>> all =
      List.unmodifiable([
        id.asObject,
        title.asObject,
        body.asObject,
        subtitle.asObject,
        category.asObject,
        importance.asObject,
        scheduledAt.asObject,
      ]);

  static String _getId(NotificationRequest root) => root.id;

  static NotificationRequest _setId(NotificationRequest root, String value) =>
      root.copyWith(id: value);

  static String _getTitle(NotificationRequest root) => root.title;

  static NotificationRequest _setTitle(
    NotificationRequest root,
    String value,
  ) => root.copyWith(title: value);

  static String _getBody(NotificationRequest root) => root.body;

  static NotificationRequest _setBody(NotificationRequest root, String value) =>
      root.copyWith(body: value);

  static String? _getSubtitle(NotificationRequest root) => root.subtitle;

  static NotificationRequest _setSubtitle(
    NotificationRequest root,
    String? value,
  ) => root.copyWith(subtitle: value);

  static String? _getCategory(NotificationRequest root) => root.category;

  static NotificationRequest _setCategory(
    NotificationRequest root,
    String? value,
  ) => root.copyWith(category: value);

  static NotificationImportance _getImportance(NotificationRequest root) =>
      root.importance;

  static NotificationRequest _setImportance(
    NotificationRequest root,
    NotificationImportance value,
  ) => root.copyWith(importance: value);

  static int? _getScheduledAt(NotificationRequest root) => root.scheduledAt;

  static NotificationRequest _setScheduledAt(
    NotificationRequest root,
    int? value,
  ) => root.copyWith(scheduledAt: value);
}

/// The reflection-free descriptor for [NotificationRequest] (issue #251).
final class _NotificationRequestDescriptor
    implements
        ZorphySingleKeyDescriptor<NotificationRequest>,
        ZorphyPatchWireDecodable<NotificationRequest>,
        ZorphyKeyMapDigestible<NotificationRequest>,
        ZorphySingleKeyDigestible<NotificationRequest> {
  const _NotificationRequestDescriptor._();

  String get typeName {
    return 'NotificationRequest';
  }

  int get schemaVersion {
    return 1;
  }

  Map<String, Object?> Function(Map<String, Object?> raw, int fromVersion)?
  get migrateWire {
    return null;
  }

  List<Field<NotificationRequest, Object?>> get principalKeyFields {
    return [
      Field<NotificationRequest, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
    ];
  }

  Field<NotificationRequest, Object?> get principalKeyField {
    return principalKeyFields.single;
  }

  Map<String, Object?> encodeKey(NotificationRequest entity) {
    return <String, Object?>{'id': entity.id};
  }

  ZorphyBoundaryResult<void> validateKey(NotificationRequest entity) {
    final violations = <FieldViolation>[];
    if (violations.isEmpty) return const BoundaryOk<void>(null);
    return BoundaryErr<void>(
      targetType: 'NotificationRequest',
      violations: List<FieldViolation>.unmodifiable(violations),
    );
  }

  String keyDigest(NotificationRequest entity) {
    return _keySegment('id', entity.id);
  }

  static String _keySegment(String field, Object? value) {
    final text = value == null ? '' : value.toString();
    final tag = value == null ? '~' : '=';
    return '${field.length}:$field^@$tag${text.length}:$text|';
  }

  String keyDigestOf(Object key) {
    if (key is! String) {
      throw ArgumentError.value(key, 'id', 'expected String');
    }
    return _keySegment('id', key);
  }

  Object? keyComponent(NotificationRequest entity, String field) {
    switch (field) {
      case 'id':
        return entity.id;
    }
    return null;
  }

  ZorphyBoundaryResult<String> decodeKey(Map<String, Object?> key) {
    final violations = <FieldViolation>[];
    final c0 = key['id'];
    if (c0 is! String) {
      violations.add(
        FieldViolation(
          path: NotificationRequest.idPointer,
          expected: 'String',
          actual: c0 == null ? 'null' : c0.runtimeType.toString(),
          code: c0 == null ? 'missing_principal_key' : 'invalid_principal_key',
        ),
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr(
        targetType: 'NotificationRequest',
        violations: List<FieldViolation>.unmodifiable(violations),
      );
    }
    return BoundaryOk(c0 as String);
  }

  List<Field<NotificationRequest, Object?>> get fields {
    return [
      Field<NotificationRequest, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
      Field<NotificationRequest, Object?>(
        'title',
        (entity) => entity.title,
        (entity, value) => entity.copyWith(title: value as String),
      ),
      Field<NotificationRequest, Object?>(
        'body',
        (entity) => entity.body,
        (entity, value) => entity.copyWith(body: value as String),
      ),
      Field<NotificationRequest, Object?>(
        'subtitle',
        (entity) => entity.subtitle,
        (entity, value) => entity.copyWith(subtitle: value as String?),
      ),
      Field<NotificationRequest, Object?>(
        'category',
        (entity) => entity.category,
        (entity, value) => entity.copyWith(category: value as String?),
      ),
      Field<NotificationRequest, Object?>(
        'importance',
        (entity) => entity.importance,
        (entity, value) =>
            entity.copyWith(importance: value as NotificationImportance),
      ),
      Field<NotificationRequest, Object?>(
        'scheduledAt',
        (entity) => entity.scheduledAt,
        (entity, value) => entity.copyWith(scheduledAt: value as int?),
      ),
    ];
  }

  List<ZorphyIndex<NotificationRequest>> get indexes {
    return const <ZorphyIndex<NotificationRequest>>[];
  }

  ZorphyPatch<NotificationRequest> diff(
    NotificationRequest previous,
    NotificationRequest next,
  ) {
    return NotificationRequestPatch.diff(previous, next);
  }

  NotificationRequest applyPatch(
    NotificationRequest entity,
    ZorphyPatch<NotificationRequest> patch,
  ) {
    return patch.apply(entity);
  }

  Map<String, Object?> toWire(NotificationRequest entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<NotificationRequest> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return NotificationRequest.fromWire(raw, mode: mode);
  }

  ZorphyBoundaryResult<ZorphyPatch<NotificationRequest>> patchFromWire(
    Map<String, Object?> raw,
  ) {
    return NotificationRequestPatch.fromWire(
      raw,
    ).fold<ZorphyBoundaryResult<ZorphyPatch<NotificationRequest>>>(
      (value) => BoundaryOk<ZorphyPatch<NotificationRequest>>(value),
      (error) => BoundaryErr<ZorphyPatch<NotificationRequest>>(
        targetType: error.targetType,
        violations: error.violations,
      ),
    );
  }

  ZorphyBoundaryResult<String> keyDigestFromMap(Map<String, Object?> key) {
    final decoded = decodeKey(key);
    return decoded.fold<ZorphyBoundaryResult<String>>(
      (value) => BoundaryOk<String>(_keySegment('id', value)),
      (error) => BoundaryErr<String>(
        targetType: error.targetType,
        violations: error.violations,
      ),
    );
  }

  Object principalKeyOf(NotificationRequest entity) {
    return entity.id;
  }

  Field<NotificationRequest, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  Set<String> conflictingPaths(
    ZorphyPatch<NotificationRequest> a,
    ZorphyPatch<NotificationRequest> b,
  ) {
    final mine = a.toWire().keys.toSet();
    final theirs = b.toWire().keys.toSet();
    return <String>{for (final key in mine.intersection(theirs)) '/$key'};
  }

  ZorphyPatch<NotificationRequest> composePatches(
    ZorphyPatch<NotificationRequest> base,
    ZorphyPatch<NotificationRequest> next,
  ) {
    return base.compose(next);
  }
}
