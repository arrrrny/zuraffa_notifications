// dart format width=80
part of 'scheduled_notification.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class ScheduledNotification
    implements ZorphyEntityBase<String>, ZorphyBoundedWireEncodable {
  const ScheduledNotification.fromTrusted({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledAt,
    required this.importance,
    this.deliveredAt,
  });

  final String id;

  final String title;

  final String body;

  final int scheduledAt;

  final NotificationImportance importance;

  final int? deliveredAt;

  static const ScheduledNotificationLenses lenses =
      ScheduledNotificationLenses();

  static const ZorphySingleKeyDescriptor<ScheduledNotification> descriptor =
      _ScheduledNotificationDescriptor._();

  static const String idPointer = '/id';

  static const String titlePointer = '/title';

  static const String bodyPointer = '/body';

  static const String scheduledAtPointer = '/scheduledAt';

  static const String importancePointer = '/importance';

  static const String deliveredAtPointer = '/deliveredAt';

  ScheduledNotificationCopyWith get copyWith =>
      _ScheduledNotificationCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ScheduledNotification &&
        this.id == other.id &&
        this.title == other.title &&
        this.body == other.body &&
        this.scheduledAt == other.scheduledAt &&
        this.importance == other.importance &&
        this.deliveredAt == other.deliveredAt;
  }

  @override
  int get hashCode =>
      Object.hashAll([id, title, body, scheduledAt, importance, deliveredAt]);

  @override
  String toString() =>
      'ScheduledNotification(id: ${id}, title: ${title}, body: ${body}, scheduledAt: ${scheduledAt}, importance: ${importance}, deliveredAt: ${deliveredAt})';

  String get principalKey => id;

  static ZorphyBoundaryResult<ScheduledNotification> fromWire(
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
      return BoundaryErr<ScheduledNotification>(
        targetType: 'ScheduledNotification',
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
          'scheduledAt',
          'importance',
          'deliveredAt',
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
    final Object? raw_scheduledAt = rawMap['scheduledAt'];
    final int? _scheduledAt = _boundaryAs<int>(
      raw_scheduledAt,
      scheduledAtPointer,
      violations,
    );
    final Object? raw_importance = rawMap['importance'];
    final NotificationImportance? _importance =
        ZorphyPatchWire.enumByName<NotificationImportance>(
          NotificationImportance.values,
          raw_importance,
          importancePointer,
          violations,
        );
    final Object? raw_deliveredAt = rawMap['deliveredAt'];
    int? _deliveredAt;
    if (raw_deliveredAt != null) {
      _deliveredAt = _boundaryAs<int>(
        raw_deliveredAt,
        deliveredAtPointer,
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ScheduledNotification>(
        targetType: 'ScheduledNotification',
        violations: violations,
      );
    }
    return BoundaryOk<ScheduledNotification>(
      ScheduledNotification.fromTrusted(
        id: _id!,
        title: _title!,
        body: _body!,
        scheduledAt: _scheduledAt!,
        importance: _importance!,
        deliveredAt: _deliveredAt,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ScheduledNotification',
      );
    }
    final map = <String, Object?>{};
    map['id'] = this.id;
    map['title'] = this.title;
    map['body'] = this.body;
    map['scheduledAt'] = this.scheduledAt;
    map['importance'] = this.importance.name;
    final _deliveredAt = this.deliveredAt;
    if (_deliveredAt != null) {
      map['deliveredAt'] = _deliveredAt;
    }
    return map;
  }

  static ZorphyBoundaryResult<ScheduledNotification> fromJson(
    Map<String, dynamic> json,
  ) {
    return ScheduledNotification.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ScheduledNotification].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ScheduledNotification, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      idPointer => ZorphyLens<ScheduledNotification, Object?>(
        path: idPointer,
        get: (root) => root.id,
        set: (root, value) => root.copyWith(id: value as String),
      ),
      titlePointer => ZorphyLens<ScheduledNotification, Object?>(
        path: titlePointer,
        get: (root) => root.title,
        set: (root, value) => root.copyWith(title: value as String),
      ),
      bodyPointer => ZorphyLens<ScheduledNotification, Object?>(
        path: bodyPointer,
        get: (root) => root.body,
        set: (root, value) => root.copyWith(body: value as String),
      ),
      scheduledAtPointer => ZorphyLens<ScheduledNotification, Object?>(
        path: scheduledAtPointer,
        get: (root) => root.scheduledAt,
        set: (root, value) => root.copyWith(scheduledAt: value as int),
      ),
      importancePointer => ZorphyLens<ScheduledNotification, Object?>(
        path: importancePointer,
        get: (root) => root.importance,
        set: (root, value) =>
            root.copyWith(importance: value as NotificationImportance),
      ),
      deliveredAtPointer => ZorphyLens<ScheduledNotification, Object?>(
        path: deliveredAtPointer,
        get: (root) => root.deliveredAt,
        set: (root, value) => root.copyWith(deliveredAt: value as int?),
      ),
      _ => null,
    };
  }
}

abstract interface class ScheduledNotificationCopyWith {
  ScheduledNotification call({
    String? id,
    String? title,
    String? body,
    int? scheduledAt,
    NotificationImportance? importance,
    Object? deliveredAt = _sentinel,
  });
}

final class _ScheduledNotificationCopyWith
    implements ScheduledNotificationCopyWith {
  const _ScheduledNotificationCopyWith(this._value);

  final ScheduledNotification _value;

  @override
  ScheduledNotification call({
    Object? id,
    Object? title,
    Object? body,
    Object? scheduledAt,
    Object? importance,
    Object? deliveredAt = _sentinel,
  }) {
    _value;
    return ScheduledNotification.fromTrusted(
      id: id == null ? _value.id : id as String,
      title: title == null ? _value.title : title as String,
      body: body == null ? _value.body : body as String,
      scheduledAt: scheduledAt == null
          ? _value.scheduledAt
          : scheduledAt as int,
      importance: importance == null
          ? _value.importance
          : importance as NotificationImportance,
      deliveredAt: _zorphyCopyWithIdentical(deliveredAt, _sentinel)
          ? _value.deliveredAt
          : deliveredAt as int?,
    );
  }
}

final class ScheduledNotificationPatch
    implements ZorphyPatch<ScheduledNotification> {
  ScheduledNotificationPatch({
    PatchValue<String> id = const PatchValue.unchanged(),
    PatchValue<String> title = const PatchValue.unchanged(),
    PatchValue<String> body = const PatchValue.unchanged(),
    PatchValue<int> scheduledAt = const PatchValue.unchanged(),
    PatchValue<NotificationImportance> importance =
        const PatchValue.unchanged(),
    PatchValue<int?> deliveredAt = const PatchValue.unchanged(),
  }) : id = id,
       title = title,
       body = body,
       scheduledAt = scheduledAt,
       importance = importance,
       deliveredAt = deliveredAt;

  final PatchValue<String> id;

  final PatchValue<String> title;

  final PatchValue<String> body;

  final PatchValue<int> scheduledAt;

  final PatchValue<NotificationImportance> importance;

  final PatchValue<int?> deliveredAt;

  ScheduledNotificationPatch withId(String value) {
    return ScheduledNotificationPatch(
      id: PatchValue.set(value),
      title: this.title,
      body: this.body,
      scheduledAt: this.scheduledAt,
      importance: this.importance,
      deliveredAt: this.deliveredAt,
    );
  }

  ScheduledNotificationPatch withTitle(String value) {
    return ScheduledNotificationPatch(
      id: this.id,
      title: PatchValue.set(value),
      body: this.body,
      scheduledAt: this.scheduledAt,
      importance: this.importance,
      deliveredAt: this.deliveredAt,
    );
  }

  ScheduledNotificationPatch withBody(String value) {
    return ScheduledNotificationPatch(
      id: this.id,
      title: this.title,
      body: PatchValue.set(value),
      scheduledAt: this.scheduledAt,
      importance: this.importance,
      deliveredAt: this.deliveredAt,
    );
  }

  ScheduledNotificationPatch withScheduledAt(int value) {
    return ScheduledNotificationPatch(
      id: this.id,
      title: this.title,
      body: this.body,
      scheduledAt: PatchValue.set(value),
      importance: this.importance,
      deliveredAt: this.deliveredAt,
    );
  }

  ScheduledNotificationPatch withImportance(NotificationImportance value) {
    return ScheduledNotificationPatch(
      id: this.id,
      title: this.title,
      body: this.body,
      scheduledAt: this.scheduledAt,
      importance: PatchValue.set(value),
      deliveredAt: this.deliveredAt,
    );
  }

  ScheduledNotificationPatch withDeliveredAt(int? value) {
    return ScheduledNotificationPatch(
      id: this.id,
      title: this.title,
      body: this.body,
      scheduledAt: this.scheduledAt,
      importance: this.importance,
      deliveredAt: PatchValue.set(value),
    );
  }

  @override
  bool get isEmpty {
    return id.isUnchanged &&
        title.isUnchanged &&
        body.isUnchanged &&
        scheduledAt.isUnchanged &&
        importance.isUnchanged &&
        deliveredAt.isUnchanged;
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
            ? ScheduledNotification.idPointer
            : '${ScheduledNotification.idPointer}$pointer',
      );
    }
    for (final pointer in this.title.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? ScheduledNotification.titlePointer
            : '${ScheduledNotification.titlePointer}$pointer',
      );
    }
    for (final pointer in this.body.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? ScheduledNotification.bodyPointer
            : '${ScheduledNotification.bodyPointer}$pointer',
      );
    }
    for (final pointer in this.scheduledAt.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? ScheduledNotification.scheduledAtPointer
            : '${ScheduledNotification.scheduledAtPointer}$pointer',
      );
    }
    for (final pointer in this.importance.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? ScheduledNotification.importancePointer
            : '${ScheduledNotification.importancePointer}$pointer',
      );
    }
    for (final pointer in this.deliveredAt.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? ScheduledNotification.deliveredAtPointer
            : '${ScheduledNotification.deliveredAtPointer}$pointer',
      );
    }
    return paths;
  }

  @override
  ScheduledNotification apply(covariant ScheduledNotification target) {
    if (isEmpty) return target;
    return target.copyWith(
      id: this.id.isUnchanged ? target.id : this.id.valueOrNull,
      title: this.title.isUnchanged ? target.title : this.title.valueOrNull,
      body: this.body.isUnchanged ? target.body : this.body.valueOrNull,
      scheduledAt: this.scheduledAt.isUnchanged
          ? target.scheduledAt
          : this.scheduledAt.valueOrNull,
      importance: this.importance.isUnchanged
          ? target.importance
          : this.importance.valueOrNull,
      deliveredAt: this.deliveredAt.isUnchanged
          ? target.deliveredAt
          : this.deliveredAt.valueOrNull,
    );
  }

  @override
  ScheduledNotificationPatch compose(ZorphyPatch<ScheduledNotification> next) {
    if (next.isEmpty) return this;
    if (next is! ScheduledNotificationPatch) {
      throw ArgumentError.value(
        next,
        'next',
        'ScheduledNotificationPatch cannot compose ${next.runtimeType}',
      );
    }
    if (isEmpty) return next;
    return ScheduledNotificationPatch(
      id: next.id.isUnchanged ? this.id : next.id,
      title: next.title.isUnchanged ? this.title : next.title,
      body: next.body.isUnchanged ? this.body : next.body,
      scheduledAt: next.scheduledAt.isUnchanged
          ? this.scheduledAt
          : next.scheduledAt,
      importance: next.importance.isUnchanged
          ? this.importance
          : next.importance,
      deliveredAt: next.deliveredAt.isUnchanged
          ? this.deliveredAt
          : next.deliveredAt,
    );
  }

  @override
  ScheduledNotificationPatch invert(ScheduledNotification before) {
    return ScheduledNotificationPatch(
      id: this.id.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.id),
      title: this.title.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.title),
      body: this.body.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.body),
      scheduledAt: this.scheduledAt.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.scheduledAt),
      importance: this.importance.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.importance),
      deliveredAt: this.deliveredAt.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.deliveredAt),
    );
  }

  @override
  Map<String, Object?> toWire() {
    final wire = <String, Object?>{};
    if (this.id.isSet) wire['id'] = this.id.valueOrNull;
    if (this.title.isSet) wire['title'] = this.title.valueOrNull;
    if (this.body.isSet) wire['body'] = this.body.valueOrNull;
    if (this.scheduledAt.isSet)
      wire['scheduledAt'] = this.scheduledAt.valueOrNull;
    if (this.importance.isSet)
      wire['importance'] = this.importance.valueOrNull == null
          ? null
          : EnumName(this.importance.valueOrNull!).name;
    if (this.deliveredAt.isSet)
      wire['deliveredAt'] = this.deliveredAt.valueOrNull;
    return wire;
  }

  Map<String, Object?> toEnvelope({Object? principalKey}) {
    return <String, Object?>{
      'entityType': 'ScheduledNotification',
      'patchKind': 'ScheduledNotification',
      'principalKey': principalKey,
      'ops': toWire(),
    };
  }

  static ScheduledNotificationPatch diff(
    ScheduledNotification previous,
    ScheduledNotification next,
  ) {
    if (identical(previous, next)) return ScheduledNotificationPatch();
    final patch_id = previous.id != next.id
        ? PatchValue<String>.set(next.id)
        : const PatchValue<String>.unchanged();
    final patch_title = previous.title != next.title
        ? PatchValue<String>.set(next.title)
        : const PatchValue<String>.unchanged();
    final patch_body = previous.body != next.body
        ? PatchValue<String>.set(next.body)
        : const PatchValue<String>.unchanged();
    final patch_scheduledAt = previous.scheduledAt != next.scheduledAt
        ? PatchValue<int>.set(next.scheduledAt)
        : const PatchValue<int>.unchanged();
    final patch_importance = previous.importance != next.importance
        ? PatchValue<NotificationImportance>.set(next.importance)
        : const PatchValue<NotificationImportance>.unchanged();
    final patch_deliveredAt = previous.deliveredAt != next.deliveredAt
        ? PatchValue<int?>.set(next.deliveredAt)
        : const PatchValue<int?>.unchanged();
    return ScheduledNotificationPatch(
      id: patch_id,
      title: patch_title,
      body: patch_body,
      scheduledAt: patch_scheduledAt,
      importance: patch_importance,
      deliveredAt: patch_deliveredAt,
    );
  }

  static ZorphyBoundaryResult<ScheduledNotificationPatch> fromWire(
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
    PatchValue<int>? scheduledAtValue;
    if (ops != null && ops.containsKey('scheduledAt')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['scheduledAt'],
        '$prefix/scheduledAt',
        violations,
      );
      scheduledAtValue = (() {
        final scheduledAtDecoded = ZorphyPatchWire.as<int>(
          rawValue,
          '$prefix/scheduledAt',
          violations,
        );
        return scheduledAtDecoded == null
            ? null
            : PatchValue<int>.set(scheduledAtDecoded);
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
    PatchValue<int?>? deliveredAtValue;
    if (ops != null && ops.containsKey('deliveredAt')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['deliveredAt'],
        '$prefix/deliveredAt',
        violations,
      );
      deliveredAtValue = (() {
        if (rawValue == null) return PatchValue<int?>.set(null);
        final deliveredAtDecoded = ZorphyPatchWire.as<int>(
          rawValue,
          '$prefix/deliveredAt',
          violations,
        );
        return deliveredAtDecoded == null
            ? null
            : PatchValue<int?>.set(deliveredAtDecoded);
      })();
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ScheduledNotificationPatch>(
        targetType: 'ScheduledNotificationPatch',
        violations: violations,
      );
    }
    return BoundaryOk<ScheduledNotificationPatch>(
      ScheduledNotificationPatch(
        id: idValue ?? const PatchValue<String>.unchanged(),
        title: titleValue ?? const PatchValue<String>.unchanged(),
        body: bodyValue ?? const PatchValue<String>.unchanged(),
        scheduledAt: scheduledAtValue ?? const PatchValue<int>.unchanged(),
        importance:
            importanceValue ??
            const PatchValue<NotificationImportance>.unchanged(),
        deliveredAt: deliveredAtValue ?? const PatchValue<int?>.unchanged(),
      ),
    );
  }
}

class ScheduledNotificationMockData {
  ScheduledNotificationMockData._();

  static ScheduledNotification single({int seed = 0, int depth = 0}) {
    return ScheduledNotification.fromTrusted(
      id: 'id-${seed}',
      title: 'title-${seed}',
      body: 'body-${seed}',
      scheduledAt: seed % 97 + 776,
      importance: NotificationImportance
          .values[seed % NotificationImportance.values.length],
      deliveredAt: seed % 97 + 279,
    );
  }

  static ScheduledNotification? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ScheduledNotification> list({int count = 10}) {
    return List<ScheduledNotification>.generate(
      count,
      (index) => single(seed: index),
    );
  }

  static ScheduledNotificationPatch samplePatch() {
    var patch = ScheduledNotificationPatch();
    patch = patch.withId('id-${0}');
    patch = patch.withTitle('title-${0}');
    patch = patch.withBody('body-${0}');
    patch = patch.withScheduledAt(0 % 97 + 776);
    patch = patch.withImportance(
      NotificationImportance.values[0 % NotificationImportance.values.length],
    );
    patch = patch.withDeliveredAt(0 % 97 + 279);
    return patch;
  }
}

class ScheduledNotificationWireFixtures {
  ScheduledNotificationWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ScheduledNotificationMockData.single(seed: seed).toWire();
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
    maps.add(Map<String, Object?>.of(base)..remove('scheduledAt'));
    maps.add(Map<String, Object?>.of(base)..['scheduledAt'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('importance'));
    maps.add(Map<String, Object?>.of(base)..['deliveredAt'] = 'not-an-int');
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

/// Typed lenses over [ScheduledNotification] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ScheduledNotification.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ScheduledNotificationLenses {
  const ScheduledNotificationLenses();

  ZorphyLens<ScheduledNotification, String> get id =>
      const ZorphyLens<ScheduledNotification, String>(
        path: ScheduledNotification.idPointer,
        get: _getId,
        set: _setId,
      );

  static String _getId(ScheduledNotification root) => root.id;

  static ScheduledNotification _setId(
    ScheduledNotification root,
    String value,
  ) => root.copyWith(id: value);

  ZorphyLens<ScheduledNotification, String> get title =>
      const ZorphyLens<ScheduledNotification, String>(
        path: ScheduledNotification.titlePointer,
        get: _getTitle,
        set: _setTitle,
      );

  static String _getTitle(ScheduledNotification root) => root.title;

  static ScheduledNotification _setTitle(
    ScheduledNotification root,
    String value,
  ) => root.copyWith(title: value);

  ZorphyLens<ScheduledNotification, String> get body =>
      const ZorphyLens<ScheduledNotification, String>(
        path: ScheduledNotification.bodyPointer,
        get: _getBody,
        set: _setBody,
      );

  static String _getBody(ScheduledNotification root) => root.body;

  static ScheduledNotification _setBody(
    ScheduledNotification root,
    String value,
  ) => root.copyWith(body: value);

  ZorphyLens<ScheduledNotification, int> get scheduledAt =>
      const ZorphyLens<ScheduledNotification, int>(
        path: ScheduledNotification.scheduledAtPointer,
        get: _getScheduledAt,
        set: _setScheduledAt,
      );

  static int _getScheduledAt(ScheduledNotification root) => root.scheduledAt;

  static ScheduledNotification _setScheduledAt(
    ScheduledNotification root,
    int value,
  ) => root.copyWith(scheduledAt: value);

  ZorphyLens<ScheduledNotification, NotificationImportance> get importance =>
      const ZorphyLens<ScheduledNotification, NotificationImportance>(
        path: ScheduledNotification.importancePointer,
        get: _getImportance,
        set: _setImportance,
      );

  static NotificationImportance _getImportance(ScheduledNotification root) =>
      root.importance;

  static ScheduledNotification _setImportance(
    ScheduledNotification root,
    NotificationImportance value,
  ) => root.copyWith(importance: value);

  ZorphyLens<ScheduledNotification, int?> get deliveredAt =>
      const ZorphyLens<ScheduledNotification, int?>(
        path: ScheduledNotification.deliveredAtPointer,
        get: _getDeliveredAt,
        set: _setDeliveredAt,
      );

  static int? _getDeliveredAt(ScheduledNotification root) => root.deliveredAt;

  static ScheduledNotification _setDeliveredAt(
    ScheduledNotification root,
    int? value,
  ) => root.copyWith(deliveredAt: value);
}

/// Typed field descriptors over [ScheduledNotification] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ScheduledNotificationFields.all`.
abstract final class ScheduledNotificationFields {
  static const ZorphyField<ScheduledNotification, String> id =
      ZorphyField<ScheduledNotification, String>(
        name: 'id',
        jsonKey: 'id',
        pointer: ScheduledNotification.idPointer,
        get: _getId,
        set: _setId,
      );

  static const ZorphyField<ScheduledNotification, String> title =
      ZorphyField<ScheduledNotification, String>(
        name: 'title',
        jsonKey: 'title',
        pointer: ScheduledNotification.titlePointer,
        get: _getTitle,
        set: _setTitle,
      );

  static const ZorphyField<ScheduledNotification, String> body =
      ZorphyField<ScheduledNotification, String>(
        name: 'body',
        jsonKey: 'body',
        pointer: ScheduledNotification.bodyPointer,
        get: _getBody,
        set: _setBody,
      );

  static const ZorphyField<ScheduledNotification, int> scheduledAt =
      ZorphyField<ScheduledNotification, int>(
        name: 'scheduledAt',
        jsonKey: 'scheduledAt',
        pointer: ScheduledNotification.scheduledAtPointer,
        get: _getScheduledAt,
        set: _setScheduledAt,
      );

  static const ZorphyField<ScheduledNotification, NotificationImportance>
  importance = ZorphyField<ScheduledNotification, NotificationImportance>(
    name: 'importance',
    jsonKey: 'importance',
    pointer: ScheduledNotification.importancePointer,
    get: _getImportance,
    set: _setImportance,
  );

  static const ZorphyField<ScheduledNotification, int?> deliveredAt =
      ZorphyField<ScheduledNotification, int?>(
        name: 'deliveredAt',
        jsonKey: 'deliveredAt',
        pointer: ScheduledNotification.deliveredAtPointer,
        get: _getDeliveredAt,
        set: _setDeliveredAt,
      );

  static final List<ZorphyField<ScheduledNotification, Object?>> all =
      List.unmodifiable([
        id.asObject,
        title.asObject,
        body.asObject,
        scheduledAt.asObject,
        importance.asObject,
        deliveredAt.asObject,
      ]);

  static String _getId(ScheduledNotification root) => root.id;

  static ScheduledNotification _setId(
    ScheduledNotification root,
    String value,
  ) => root.copyWith(id: value);

  static String _getTitle(ScheduledNotification root) => root.title;

  static ScheduledNotification _setTitle(
    ScheduledNotification root,
    String value,
  ) => root.copyWith(title: value);

  static String _getBody(ScheduledNotification root) => root.body;

  static ScheduledNotification _setBody(
    ScheduledNotification root,
    String value,
  ) => root.copyWith(body: value);

  static int _getScheduledAt(ScheduledNotification root) => root.scheduledAt;

  static ScheduledNotification _setScheduledAt(
    ScheduledNotification root,
    int value,
  ) => root.copyWith(scheduledAt: value);

  static NotificationImportance _getImportance(ScheduledNotification root) =>
      root.importance;

  static ScheduledNotification _setImportance(
    ScheduledNotification root,
    NotificationImportance value,
  ) => root.copyWith(importance: value);

  static int? _getDeliveredAt(ScheduledNotification root) => root.deliveredAt;

  static ScheduledNotification _setDeliveredAt(
    ScheduledNotification root,
    int? value,
  ) => root.copyWith(deliveredAt: value);
}

/// The reflection-free descriptor for [ScheduledNotification] (issue #251).
final class _ScheduledNotificationDescriptor
    implements
        ZorphySingleKeyDescriptor<ScheduledNotification>,
        ZorphyPatchWireDecodable<ScheduledNotification>,
        ZorphyKeyMapDigestible<ScheduledNotification>,
        ZorphySingleKeyDigestible<ScheduledNotification> {
  const _ScheduledNotificationDescriptor._();

  String get typeName {
    return 'ScheduledNotification';
  }

  int get schemaVersion {
    return 1;
  }

  Map<String, Object?> Function(Map<String, Object?> raw, int fromVersion)?
  get migrateWire {
    return null;
  }

  List<Field<ScheduledNotification, Object?>> get principalKeyFields {
    return [
      Field<ScheduledNotification, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
    ];
  }

  Field<ScheduledNotification, Object?> get principalKeyField {
    return principalKeyFields.single;
  }

  Map<String, Object?> encodeKey(ScheduledNotification entity) {
    return <String, Object?>{'id': entity.id};
  }

  ZorphyBoundaryResult<void> validateKey(ScheduledNotification entity) {
    final violations = <FieldViolation>[];
    if (violations.isEmpty) return const BoundaryOk<void>(null);
    return BoundaryErr<void>(
      targetType: 'ScheduledNotification',
      violations: List<FieldViolation>.unmodifiable(violations),
    );
  }

  String keyDigest(ScheduledNotification entity) {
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

  Object? keyComponent(ScheduledNotification entity, String field) {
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
          path: ScheduledNotification.idPointer,
          expected: 'String',
          actual: c0 == null ? 'null' : c0.runtimeType.toString(),
          code: c0 == null ? 'missing_principal_key' : 'invalid_principal_key',
        ),
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr(
        targetType: 'ScheduledNotification',
        violations: List<FieldViolation>.unmodifiable(violations),
      );
    }
    return BoundaryOk(c0 as String);
  }

  List<Field<ScheduledNotification, Object?>> get fields {
    return [
      Field<ScheduledNotification, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
      Field<ScheduledNotification, Object?>(
        'title',
        (entity) => entity.title,
        (entity, value) => entity.copyWith(title: value as String),
      ),
      Field<ScheduledNotification, Object?>(
        'body',
        (entity) => entity.body,
        (entity, value) => entity.copyWith(body: value as String),
      ),
      Field<ScheduledNotification, Object?>(
        'scheduledAt',
        (entity) => entity.scheduledAt,
        (entity, value) => entity.copyWith(scheduledAt: value as int),
      ),
      Field<ScheduledNotification, Object?>(
        'importance',
        (entity) => entity.importance,
        (entity, value) =>
            entity.copyWith(importance: value as NotificationImportance),
      ),
      Field<ScheduledNotification, Object?>(
        'deliveredAt',
        (entity) => entity.deliveredAt,
        (entity, value) => entity.copyWith(deliveredAt: value as int?),
      ),
    ];
  }

  List<ZorphyIndex<ScheduledNotification>> get indexes {
    return const <ZorphyIndex<ScheduledNotification>>[];
  }

  ZorphyPatch<ScheduledNotification> diff(
    ScheduledNotification previous,
    ScheduledNotification next,
  ) {
    return ScheduledNotificationPatch.diff(previous, next);
  }

  ScheduledNotification applyPatch(
    ScheduledNotification entity,
    ZorphyPatch<ScheduledNotification> patch,
  ) {
    return patch.apply(entity);
  }

  Map<String, Object?> toWire(ScheduledNotification entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ScheduledNotification> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ScheduledNotification.fromWire(raw, mode: mode);
  }

  ZorphyBoundaryResult<ZorphyPatch<ScheduledNotification>> patchFromWire(
    Map<String, Object?> raw,
  ) {
    return ScheduledNotificationPatch.fromWire(
      raw,
    ).fold<ZorphyBoundaryResult<ZorphyPatch<ScheduledNotification>>>(
      (value) => BoundaryOk<ZorphyPatch<ScheduledNotification>>(value),
      (error) => BoundaryErr<ZorphyPatch<ScheduledNotification>>(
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

  Object principalKeyOf(ScheduledNotification entity) {
    return entity.id;
  }

  Field<ScheduledNotification, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  Set<String> conflictingPaths(
    ZorphyPatch<ScheduledNotification> a,
    ZorphyPatch<ScheduledNotification> b,
  ) {
    final mine = a.toWire().keys.toSet();
    final theirs = b.toWire().keys.toSet();
    return <String>{for (final key in mine.intersection(theirs)) '/$key'};
  }

  ZorphyPatch<ScheduledNotification> composePatches(
    ZorphyPatch<ScheduledNotification> base,
    ZorphyPatch<ScheduledNotification> next,
  ) {
    return base.compose(next);
  }
}
