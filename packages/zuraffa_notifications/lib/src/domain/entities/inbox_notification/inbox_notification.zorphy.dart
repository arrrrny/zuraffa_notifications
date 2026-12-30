// dart format width=80
part of 'inbox_notification.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class InboxNotification
    implements ZorphyEntityBase<String>, ZorphyBoundedWireEncodable {
  InboxNotification.fromTrusted({
    required this.id,
    required this.title,
    required this.body,
    this.subtitle,
    this.category,
    this.deeplink,
    required Map<String, Object?> payload,
    required this.importance,
    required this.receivedAt,
    this.readAt,
  }) : payload = Map<String, Object?>.unmodifiable(payload);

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

  static const InboxNotificationLenses lenses = InboxNotificationLenses();

  static const ZorphySingleKeyDescriptor<InboxNotification> descriptor =
      _InboxNotificationDescriptor._();

  static const String idPointer = '/id';

  static const String titlePointer = '/title';

  static const String bodyPointer = '/body';

  static const String subtitlePointer = '/subtitle';

  static const String categoryPointer = '/category';

  static const String deeplinkPointer = '/deeplink';

  static const String payloadPointer = '/payload';

  static const String importancePointer = '/importance';

  static const String receivedAtPointer = '/receivedAt';

  static const String readAtPointer = '/readAt';

  InboxNotificationCopyWith get copyWith => _InboxNotificationCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is InboxNotification &&
        this.id == other.id &&
        this.title == other.title &&
        this.body == other.body &&
        this.subtitle == other.subtitle &&
        this.category == other.category &&
        this.deeplink == other.deeplink &&
        ZorphyCollections.equals(this.payload, other.payload) &&
        this.importance == other.importance &&
        this.receivedAt == other.receivedAt &&
        this.readAt == other.readAt;
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    title,
    body,
    subtitle,
    category,
    deeplink,
    ZorphyCollections.hash(payload),
    importance,
    receivedAt,
    readAt,
  ]);

  @override
  String toString() =>
      'InboxNotification(id: ${id}, title: ${title}, body: ${body}, subtitle: ${subtitle}, category: ${category}, deeplink: ${deeplink}, payload: ${payload}, importance: ${importance}, receivedAt: ${receivedAt}, readAt: ${readAt})';

  String get principalKey => id;

  static ZorphyBoundaryResult<InboxNotification> fromWire(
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
      return BoundaryErr<InboxNotification>(
        targetType: 'InboxNotification',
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
          'deeplink',
          'payload',
          'importance',
          'receivedAt',
          'readAt',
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
    final Object? raw_deeplink = rawMap['deeplink'];
    String? _deeplink;
    if (raw_deeplink != null) {
      _deeplink = _boundaryAs<String>(
        raw_deeplink,
        deeplinkPointer,
        violations,
      );
    }
    final Object? raw_payload = rawMap['payload'];
    Map<String, Object?>? _payload;
    final map_payload = _boundaryObject(
      raw_payload,
      payloadPointer,
      violations,
    );
    if (map_payload != null) {
      final decoded_payload = <String, Object?>{};
      for (final entry in map_payload.entries) {
        final path_payload =
            payloadPointer + '/' + ZorphyPatchWire.pointerToken(entry.key);
        if (map_payload[entry.key] == null) {
          decoded_payload[entry.key] = null;
        } else {
          final element_payload = _boundaryAs<Object?>(
            map_payload[entry.key],
            path_payload,
            violations,
          );
          if (element_payload != null) {
            decoded_payload[entry.key] = element_payload;
          }
        }
      }
      _payload = decoded_payload;
    }
    final Object? raw_importance = rawMap['importance'];
    final NotificationImportance? _importance =
        ZorphyPatchWire.enumByName<NotificationImportance>(
          NotificationImportance.values,
          raw_importance,
          importancePointer,
          violations,
        );
    final Object? raw_receivedAt = rawMap['receivedAt'];
    final int? _receivedAt = _boundaryAs<int>(
      raw_receivedAt,
      receivedAtPointer,
      violations,
    );
    final Object? raw_readAt = rawMap['readAt'];
    int? _readAt;
    if (raw_readAt != null) {
      _readAt = _boundaryAs<int>(raw_readAt, readAtPointer, violations);
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<InboxNotification>(
        targetType: 'InboxNotification',
        violations: violations,
      );
    }
    return BoundaryOk<InboxNotification>(
      InboxNotification.fromTrusted(
        id: _id!,
        title: _title!,
        body: _body!,
        subtitle: _subtitle,
        category: _category,
        deeplink: _deeplink,
        payload: _payload!,
        importance: _importance!,
        receivedAt: _receivedAt!,
        readAt: _readAt,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding InboxNotification',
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
    final _deeplink = this.deeplink;
    if (_deeplink != null) {
      map['deeplink'] = _deeplink;
    }
    map['payload'] = this.payload;
    map['importance'] = this.importance.name;
    map['receivedAt'] = this.receivedAt;
    final _readAt = this.readAt;
    if (_readAt != null) {
      map['readAt'] = _readAt;
    }
    return map;
  }

  static ZorphyBoundaryResult<InboxNotification> fromJson(
    Map<String, dynamic> json,
  ) {
    return InboxNotification.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [InboxNotification].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<InboxNotification, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      idPointer => ZorphyLens<InboxNotification, Object?>(
        path: idPointer,
        get: (root) => root.id,
        set: (root, value) => root.copyWith(id: value as String),
      ),
      titlePointer => ZorphyLens<InboxNotification, Object?>(
        path: titlePointer,
        get: (root) => root.title,
        set: (root, value) => root.copyWith(title: value as String),
      ),
      bodyPointer => ZorphyLens<InboxNotification, Object?>(
        path: bodyPointer,
        get: (root) => root.body,
        set: (root, value) => root.copyWith(body: value as String),
      ),
      subtitlePointer => ZorphyLens<InboxNotification, Object?>(
        path: subtitlePointer,
        get: (root) => root.subtitle,
        set: (root, value) => root.copyWith(subtitle: value as String?),
      ),
      categoryPointer => ZorphyLens<InboxNotification, Object?>(
        path: categoryPointer,
        get: (root) => root.category,
        set: (root, value) => root.copyWith(category: value as String?),
      ),
      deeplinkPointer => ZorphyLens<InboxNotification, Object?>(
        path: deeplinkPointer,
        get: (root) => root.deeplink,
        set: (root, value) => root.copyWith(deeplink: value as String?),
      ),
      payloadPointer => ZorphyLens<InboxNotification, Object?>(
        path: payloadPointer,
        get: (root) => root.payload,
        set: (root, value) =>
            root.copyWith(payload: value as Map<String, Object?>),
      ),
      importancePointer => ZorphyLens<InboxNotification, Object?>(
        path: importancePointer,
        get: (root) => root.importance,
        set: (root, value) =>
            root.copyWith(importance: value as NotificationImportance),
      ),
      receivedAtPointer => ZorphyLens<InboxNotification, Object?>(
        path: receivedAtPointer,
        get: (root) => root.receivedAt,
        set: (root, value) => root.copyWith(receivedAt: value as int),
      ),
      readAtPointer => ZorphyLens<InboxNotification, Object?>(
        path: readAtPointer,
        get: (root) => root.readAt,
        set: (root, value) => root.copyWith(readAt: value as int?),
      ),
      _ => null,
    };
  }
}

abstract interface class InboxNotificationCopyWith {
  InboxNotification call({
    String? id,
    String? title,
    String? body,
    Object? subtitle = _sentinel,
    Object? category = _sentinel,
    Object? deeplink = _sentinel,
    Map<String, Object?>? payload,
    NotificationImportance? importance,
    int? receivedAt,
    Object? readAt = _sentinel,
  });
}

final class _InboxNotificationCopyWith implements InboxNotificationCopyWith {
  const _InboxNotificationCopyWith(this._value);

  final InboxNotification _value;

  @override
  InboxNotification call({
    Object? id,
    Object? title,
    Object? body,
    Object? subtitle = _sentinel,
    Object? category = _sentinel,
    Object? deeplink = _sentinel,
    Object? payload,
    Object? importance,
    Object? receivedAt,
    Object? readAt = _sentinel,
  }) {
    _value;
    return InboxNotification.fromTrusted(
      id: id == null ? _value.id : id as String,
      title: title == null ? _value.title : title as String,
      body: body == null ? _value.body : body as String,
      subtitle: _zorphyCopyWithIdentical(subtitle, _sentinel)
          ? _value.subtitle
          : subtitle as String?,
      category: _zorphyCopyWithIdentical(category, _sentinel)
          ? _value.category
          : category as String?,
      deeplink: _zorphyCopyWithIdentical(deeplink, _sentinel)
          ? _value.deeplink
          : deeplink as String?,
      payload: payload == null
          ? _value.payload
          : payload as Map<String, Object?>,
      importance: importance == null
          ? _value.importance
          : importance as NotificationImportance,
      receivedAt: receivedAt == null ? _value.receivedAt : receivedAt as int,
      readAt: _zorphyCopyWithIdentical(readAt, _sentinel)
          ? _value.readAt
          : readAt as int?,
    );
  }
}

final class InboxNotificationPatch implements ZorphyPatch<InboxNotification> {
  InboxNotificationPatch({
    PatchValue<String> id = const PatchValue.unchanged(),
    PatchValue<String> title = const PatchValue.unchanged(),
    PatchValue<String> body = const PatchValue.unchanged(),
    PatchValue<String?> subtitle = const PatchValue.unchanged(),
    PatchValue<String?> category = const PatchValue.unchanged(),
    PatchValue<String?> deeplink = const PatchValue.unchanged(),
    PatchValue<Map<String, Object?>> payload = const PatchValue.unchanged(),
    PatchValue<NotificationImportance> importance =
        const PatchValue.unchanged(),
    PatchValue<int> receivedAt = const PatchValue.unchanged(),
    PatchValue<int?> readAt = const PatchValue.unchanged(),
  }) : id = id,
       title = title,
       body = body,
       subtitle = subtitle,
       category = category,
       deeplink = deeplink,
       payload = payload,
       importance = importance,
       receivedAt = receivedAt,
       readAt = readAt;

  final PatchValue<String> id;

  final PatchValue<String> title;

  final PatchValue<String> body;

  final PatchValue<String?> subtitle;

  final PatchValue<String?> category;

  final PatchValue<String?> deeplink;

  final PatchValue<Map<String, Object?>> payload;

  final PatchValue<NotificationImportance> importance;

  final PatchValue<int> receivedAt;

  final PatchValue<int?> readAt;

  InboxNotificationPatch withId(String value) {
    return InboxNotificationPatch(
      id: PatchValue.set(value),
      title: this.title,
      body: this.body,
      subtitle: this.subtitle,
      category: this.category,
      deeplink: this.deeplink,
      payload: this.payload,
      importance: this.importance,
      receivedAt: this.receivedAt,
      readAt: this.readAt,
    );
  }

  InboxNotificationPatch withTitle(String value) {
    return InboxNotificationPatch(
      id: this.id,
      title: PatchValue.set(value),
      body: this.body,
      subtitle: this.subtitle,
      category: this.category,
      deeplink: this.deeplink,
      payload: this.payload,
      importance: this.importance,
      receivedAt: this.receivedAt,
      readAt: this.readAt,
    );
  }

  InboxNotificationPatch withBody(String value) {
    return InboxNotificationPatch(
      id: this.id,
      title: this.title,
      body: PatchValue.set(value),
      subtitle: this.subtitle,
      category: this.category,
      deeplink: this.deeplink,
      payload: this.payload,
      importance: this.importance,
      receivedAt: this.receivedAt,
      readAt: this.readAt,
    );
  }

  InboxNotificationPatch withSubtitle(String? value) {
    return InboxNotificationPatch(
      id: this.id,
      title: this.title,
      body: this.body,
      subtitle: PatchValue.set(value),
      category: this.category,
      deeplink: this.deeplink,
      payload: this.payload,
      importance: this.importance,
      receivedAt: this.receivedAt,
      readAt: this.readAt,
    );
  }

  InboxNotificationPatch withCategory(String? value) {
    return InboxNotificationPatch(
      id: this.id,
      title: this.title,
      body: this.body,
      subtitle: this.subtitle,
      category: PatchValue.set(value),
      deeplink: this.deeplink,
      payload: this.payload,
      importance: this.importance,
      receivedAt: this.receivedAt,
      readAt: this.readAt,
    );
  }

  InboxNotificationPatch withDeeplink(String? value) {
    return InboxNotificationPatch(
      id: this.id,
      title: this.title,
      body: this.body,
      subtitle: this.subtitle,
      category: this.category,
      deeplink: PatchValue.set(value),
      payload: this.payload,
      importance: this.importance,
      receivedAt: this.receivedAt,
      readAt: this.readAt,
    );
  }

  InboxNotificationPatch withPayload(Map<String, Object?> value) {
    return InboxNotificationPatch(
      id: this.id,
      title: this.title,
      body: this.body,
      subtitle: this.subtitle,
      category: this.category,
      deeplink: this.deeplink,
      payload: PatchValue.set(value),
      importance: this.importance,
      receivedAt: this.receivedAt,
      readAt: this.readAt,
    );
  }

  InboxNotificationPatch withImportance(NotificationImportance value) {
    return InboxNotificationPatch(
      id: this.id,
      title: this.title,
      body: this.body,
      subtitle: this.subtitle,
      category: this.category,
      deeplink: this.deeplink,
      payload: this.payload,
      importance: PatchValue.set(value),
      receivedAt: this.receivedAt,
      readAt: this.readAt,
    );
  }

  InboxNotificationPatch withReceivedAt(int value) {
    return InboxNotificationPatch(
      id: this.id,
      title: this.title,
      body: this.body,
      subtitle: this.subtitle,
      category: this.category,
      deeplink: this.deeplink,
      payload: this.payload,
      importance: this.importance,
      receivedAt: PatchValue.set(value),
      readAt: this.readAt,
    );
  }

  InboxNotificationPatch withReadAt(int? value) {
    return InboxNotificationPatch(
      id: this.id,
      title: this.title,
      body: this.body,
      subtitle: this.subtitle,
      category: this.category,
      deeplink: this.deeplink,
      payload: this.payload,
      importance: this.importance,
      receivedAt: this.receivedAt,
      readAt: PatchValue.set(value),
    );
  }

  @override
  bool get isEmpty {
    return id.isUnchanged &&
        title.isUnchanged &&
        body.isUnchanged &&
        subtitle.isUnchanged &&
        category.isUnchanged &&
        deeplink.isUnchanged &&
        payload.isUnchanged &&
        importance.isUnchanged &&
        receivedAt.isUnchanged &&
        readAt.isUnchanged;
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
            ? InboxNotification.idPointer
            : '${InboxNotification.idPointer}$pointer',
      );
    }
    for (final pointer in this.title.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? InboxNotification.titlePointer
            : '${InboxNotification.titlePointer}$pointer',
      );
    }
    for (final pointer in this.body.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? InboxNotification.bodyPointer
            : '${InboxNotification.bodyPointer}$pointer',
      );
    }
    for (final pointer in this.subtitle.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? InboxNotification.subtitlePointer
            : '${InboxNotification.subtitlePointer}$pointer',
      );
    }
    for (final pointer in this.category.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? InboxNotification.categoryPointer
            : '${InboxNotification.categoryPointer}$pointer',
      );
    }
    for (final pointer in this.deeplink.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? InboxNotification.deeplinkPointer
            : '${InboxNotification.deeplinkPointer}$pointer',
      );
    }
    for (final pointer in this.payload.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? InboxNotification.payloadPointer
            : '${InboxNotification.payloadPointer}$pointer',
      );
    }
    for (final pointer in this.importance.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? InboxNotification.importancePointer
            : '${InboxNotification.importancePointer}$pointer',
      );
    }
    for (final pointer in this.receivedAt.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? InboxNotification.receivedAtPointer
            : '${InboxNotification.receivedAtPointer}$pointer',
      );
    }
    for (final pointer in this.readAt.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? InboxNotification.readAtPointer
            : '${InboxNotification.readAtPointer}$pointer',
      );
    }
    return paths;
  }

  @override
  InboxNotification apply(covariant InboxNotification target) {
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
      deeplink: this.deeplink.isUnchanged
          ? target.deeplink
          : this.deeplink.valueOrNull,
      payload: this.payload.isUnchanged
          ? target.payload
          : this.payload.isDelta
          ? this.payload.deltaOrNull!.apply(target.payload)
          : this.payload.valueOrNull,
      importance: this.importance.isUnchanged
          ? target.importance
          : this.importance.valueOrNull,
      receivedAt: this.receivedAt.isUnchanged
          ? target.receivedAt
          : this.receivedAt.valueOrNull,
      readAt: this.readAt.isUnchanged ? target.readAt : this.readAt.valueOrNull,
    );
  }

  @override
  InboxNotificationPatch compose(ZorphyPatch<InboxNotification> next) {
    if (next.isEmpty) return this;
    if (next is! InboxNotificationPatch) {
      throw ArgumentError.value(
        next,
        'next',
        'InboxNotificationPatch cannot compose ${next.runtimeType}',
      );
    }
    if (isEmpty) return next;
    return InboxNotificationPatch(
      id: next.id.isUnchanged ? this.id : next.id,
      title: next.title.isUnchanged ? this.title : next.title,
      body: next.body.isUnchanged ? this.body : next.body,
      subtitle: next.subtitle.isUnchanged ? this.subtitle : next.subtitle,
      category: next.category.isUnchanged ? this.category : next.category,
      deeplink: next.deeplink.isUnchanged ? this.deeplink : next.deeplink,
      payload: next.payload.isUnchanged
          ? this.payload
          : next.payload.isSet
          ? next.payload
          : this.payload.isUnchanged
          ? next.payload
          : this.payload.isDelta
          ? PatchValue.delta(
              this.payload.deltaOrNull!.compose(next.payload.deltaOrNull!),
            )
          : PatchValue.set(
              next.payload.deltaOrNull!.apply(this.payload.valueOrNull!),
            ),
      importance: next.importance.isUnchanged
          ? this.importance
          : next.importance,
      receivedAt: next.receivedAt.isUnchanged
          ? this.receivedAt
          : next.receivedAt,
      readAt: next.readAt.isUnchanged ? this.readAt : next.readAt,
    );
  }

  @override
  InboxNotificationPatch invert(InboxNotification before) {
    return InboxNotificationPatch(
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
      deeplink: this.deeplink.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.deeplink),
      payload: this.payload.isUnchanged
          ? const PatchValue.unchanged()
          : this.payload.isDelta
          ? PatchValue.delta(this.payload.deltaOrNull!.invert(before.payload))
          : PatchValue.set(before.payload),
      importance: this.importance.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.importance),
      receivedAt: this.receivedAt.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.receivedAt),
      readAt: this.readAt.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.readAt),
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
    if (this.deeplink.isSet) wire['deeplink'] = this.deeplink.valueOrNull;
    if (this.payload.isSet)
      wire['payload'] = this.payload.valueOrNull?.map(
        (key, value) => MapEntry(key, value),
      );
    if (this.payload.isDelta)
      wire['payload'] =
          (this.payload.deltaOrNull! as MapPatchDelta<String, Object?>)
              .mapEntries(key: (key) => key, value: (value) => value)
              .toWireSteps();
    if (this.importance.isSet)
      wire['importance'] = this.importance.valueOrNull == null
          ? null
          : EnumName(this.importance.valueOrNull!).name;
    if (this.receivedAt.isSet) wire['receivedAt'] = this.receivedAt.valueOrNull;
    if (this.readAt.isSet) wire['readAt'] = this.readAt.valueOrNull;
    return wire;
  }

  Map<String, Object?> toEnvelope({Object? principalKey}) {
    return <String, Object?>{
      'entityType': 'InboxNotification',
      'patchKind': 'InboxNotification',
      'principalKey': principalKey,
      'ops': toWire(),
    };
  }

  static InboxNotificationPatch diff(
    InboxNotification previous,
    InboxNotification next,
  ) {
    if (identical(previous, next)) return InboxNotificationPatch();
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
    final patch_deeplink = previous.deeplink != next.deeplink
        ? PatchValue<String?>.set(next.deeplink)
        : const PatchValue<String?>.unchanged();
    final patch_payload =
        !zorphyCollectionEquals(previous.payload, next.payload)
        ? PatchValue<Map<String, Object?>>.delta(
            MapPatchDelta.diff(previous.payload, next.payload),
          )
        : const PatchValue<Map<String, Object?>>.unchanged();
    final patch_importance = previous.importance != next.importance
        ? PatchValue<NotificationImportance>.set(next.importance)
        : const PatchValue<NotificationImportance>.unchanged();
    final patch_receivedAt = previous.receivedAt != next.receivedAt
        ? PatchValue<int>.set(next.receivedAt)
        : const PatchValue<int>.unchanged();
    final patch_readAt = previous.readAt != next.readAt
        ? PatchValue<int?>.set(next.readAt)
        : const PatchValue<int?>.unchanged();
    return InboxNotificationPatch(
      id: patch_id,
      title: patch_title,
      body: patch_body,
      subtitle: patch_subtitle,
      category: patch_category,
      deeplink: patch_deeplink,
      payload: patch_payload,
      importance: patch_importance,
      receivedAt: patch_receivedAt,
      readAt: patch_readAt,
    );
  }

  static ZorphyBoundaryResult<InboxNotificationPatch> fromWire(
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
    PatchValue<String?>? deeplinkValue;
    if (ops != null && ops.containsKey('deeplink')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['deeplink'],
        '$prefix/deeplink',
        violations,
      );
      deeplinkValue = (() {
        if (rawValue == null) return PatchValue<String?>.set(null);
        final deeplinkDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/deeplink',
          violations,
        );
        return deeplinkDecoded == null
            ? null
            : PatchValue<String?>.set(deeplinkDecoded);
      })();
    }
    PatchValue<Map<String, Object?>>? payloadValue;
    if (ops != null && ops.containsKey('payload')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['payload'],
        '$prefix/payload',
        violations,
      );
      payloadValue = (() {
        if (rawValue is Map) {
          final decoded = ZorphyPatchWire.mapValue<String, Object?>(
            rawValue,
            '$prefix/payload',
            violations,
            decodeKey: (key, keyPath, violations) =>
                ZorphyPatchWire.as<String>(key, keyPath, violations),
            decodeValue: (entry, entryPath, violations) => (entry == null
                ? null
                : ZorphyPatchWire.as<Object>(entry, entryPath, violations)),
          );
          return decoded == null
              ? null
              : PatchValue<Map<String, Object?>>.set(decoded);
        }
        if (rawValue is List) {
          final decoded = ZorphyPatchWire.mapDelta<String, Object?>(
            rawValue,
            '$prefix/payload',
            violations,
            decodeKey: (key, keyPath, violations) =>
                ZorphyPatchWire.as<String>(key, keyPath, violations),
            decodeValue: (entry, entryPath, violations) => (entry == null
                ? null
                : ZorphyPatchWire.as<Object>(entry, entryPath, violations)),
          );
          return decoded == null
              ? null
              : PatchValue<Map<String, Object?>>.delta(decoded);
        }
        violations.add(
          FieldViolation(
            path: '$prefix/payload',
            expected: 'Map<Object?, Object?> or a map delta',
            actual: ZorphyPatchWire.describe(rawValue),
          ),
        );
        return null;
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
    PatchValue<int>? receivedAtValue;
    if (ops != null && ops.containsKey('receivedAt')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['receivedAt'],
        '$prefix/receivedAt',
        violations,
      );
      receivedAtValue = (() {
        final receivedAtDecoded = ZorphyPatchWire.as<int>(
          rawValue,
          '$prefix/receivedAt',
          violations,
        );
        return receivedAtDecoded == null
            ? null
            : PatchValue<int>.set(receivedAtDecoded);
      })();
    }
    PatchValue<int?>? readAtValue;
    if (ops != null && ops.containsKey('readAt')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['readAt'],
        '$prefix/readAt',
        violations,
      );
      readAtValue = (() {
        if (rawValue == null) return PatchValue<int?>.set(null);
        final readAtDecoded = ZorphyPatchWire.as<int>(
          rawValue,
          '$prefix/readAt',
          violations,
        );
        return readAtDecoded == null
            ? null
            : PatchValue<int?>.set(readAtDecoded);
      })();
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<InboxNotificationPatch>(
        targetType: 'InboxNotificationPatch',
        violations: violations,
      );
    }
    return BoundaryOk<InboxNotificationPatch>(
      InboxNotificationPatch(
        id: idValue ?? const PatchValue<String>.unchanged(),
        title: titleValue ?? const PatchValue<String>.unchanged(),
        body: bodyValue ?? const PatchValue<String>.unchanged(),
        subtitle: subtitleValue ?? const PatchValue<String?>.unchanged(),
        category: categoryValue ?? const PatchValue<String?>.unchanged(),
        deeplink: deeplinkValue ?? const PatchValue<String?>.unchanged(),
        payload:
            payloadValue ?? const PatchValue<Map<String, Object?>>.unchanged(),
        importance:
            importanceValue ??
            const PatchValue<NotificationImportance>.unchanged(),
        receivedAt: receivedAtValue ?? const PatchValue<int>.unchanged(),
        readAt: readAtValue ?? const PatchValue<int?>.unchanged(),
      ),
    );
  }
}

class InboxNotificationMockData {
  InboxNotificationMockData._();

  static InboxNotification single({int seed = 0, int depth = 0}) {
    return InboxNotification.fromTrusted(
      id: 'id-${seed}',
      title: 'title-${seed}',
      body: 'body-${seed}',
      subtitle: 'subtitle-${seed}',
      category: 'category-${seed}',
      deeplink: 'deeplink-${seed}',
      payload: {},
      importance: NotificationImportance
          .values[seed % NotificationImportance.values.length],
      receivedAt: seed % 97 + 260,
      readAt: seed % 97 + 793,
    );
  }

  static InboxNotification? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<InboxNotification> list({int count = 10}) {
    return List<InboxNotification>.generate(
      count,
      (index) => single(seed: index),
    );
  }

  static InboxNotificationPatch samplePatch() {
    var patch = InboxNotificationPatch();
    patch = patch.withId('id-${0}');
    patch = patch.withTitle('title-${0}');
    patch = patch.withBody('body-${0}');
    patch = patch.withSubtitle('subtitle-${0}');
    patch = patch.withCategory('category-${0}');
    patch = patch.withDeeplink('deeplink-${0}');
    patch = patch.withPayload({});
    patch = patch.withImportance(
      NotificationImportance.values[0 % NotificationImportance.values.length],
    );
    patch = patch.withReceivedAt(0 % 97 + 260);
    patch = patch.withReadAt(0 % 97 + 793);
    return patch;
  }
}

class InboxNotificationWireFixtures {
  InboxNotificationWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return InboxNotificationMockData.single(seed: seed).toWire();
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
    maps.add(Map<String, Object?>.of(base)..['deeplink'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('payload'));
    maps.add(Map<String, Object?>.of(base)..['payload'] = 'not-a-map');
    maps.add(Map<String, Object?>.of(base)..remove('importance'));
    maps.add(Map<String, Object?>.of(base)..remove('receivedAt'));
    maps.add(Map<String, Object?>.of(base)..['receivedAt'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..['readAt'] = 'not-an-int');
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

Map<String, Object?>? _boundaryObject(
  Object? value,
  String path,
  List<FieldViolation> violations,
) {
  if (value is Map<String, Object?>) {
    return value;
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: 'Map<String, Object?>',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

/// Typed lenses over [InboxNotification] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `InboxNotification.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class InboxNotificationLenses {
  const InboxNotificationLenses();

  ZorphyLens<InboxNotification, String> get id =>
      const ZorphyLens<InboxNotification, String>(
        path: InboxNotification.idPointer,
        get: _getId,
        set: _setId,
      );

  static String _getId(InboxNotification root) => root.id;

  static InboxNotification _setId(InboxNotification root, String value) =>
      root.copyWith(id: value);

  ZorphyLens<InboxNotification, String> get title =>
      const ZorphyLens<InboxNotification, String>(
        path: InboxNotification.titlePointer,
        get: _getTitle,
        set: _setTitle,
      );

  static String _getTitle(InboxNotification root) => root.title;

  static InboxNotification _setTitle(InboxNotification root, String value) =>
      root.copyWith(title: value);

  ZorphyLens<InboxNotification, String> get body =>
      const ZorphyLens<InboxNotification, String>(
        path: InboxNotification.bodyPointer,
        get: _getBody,
        set: _setBody,
      );

  static String _getBody(InboxNotification root) => root.body;

  static InboxNotification _setBody(InboxNotification root, String value) =>
      root.copyWith(body: value);

  ZorphyLens<InboxNotification, String?> get subtitle =>
      const ZorphyLens<InboxNotification, String?>(
        path: InboxNotification.subtitlePointer,
        get: _getSubtitle,
        set: _setSubtitle,
      );

  static String? _getSubtitle(InboxNotification root) => root.subtitle;

  static InboxNotification _setSubtitle(
    InboxNotification root,
    String? value,
  ) => root.copyWith(subtitle: value);

  ZorphyLens<InboxNotification, String?> get category =>
      const ZorphyLens<InboxNotification, String?>(
        path: InboxNotification.categoryPointer,
        get: _getCategory,
        set: _setCategory,
      );

  static String? _getCategory(InboxNotification root) => root.category;

  static InboxNotification _setCategory(
    InboxNotification root,
    String? value,
  ) => root.copyWith(category: value);

  ZorphyLens<InboxNotification, String?> get deeplink =>
      const ZorphyLens<InboxNotification, String?>(
        path: InboxNotification.deeplinkPointer,
        get: _getDeeplink,
        set: _setDeeplink,
      );

  static String? _getDeeplink(InboxNotification root) => root.deeplink;

  static InboxNotification _setDeeplink(
    InboxNotification root,
    String? value,
  ) => root.copyWith(deeplink: value);

  ZorphyLens<InboxNotification, Map<String, Object?>> get payload =>
      const ZorphyLens<InboxNotification, Map<String, Object?>>(
        path: InboxNotification.payloadPointer,
        get: _getPayload,
        set: _setPayload,
      );

  static Map<String, Object?> _getPayload(InboxNotification root) =>
      root.payload;

  static InboxNotification _setPayload(
    InboxNotification root,
    Map<String, Object?> value,
  ) => root.copyWith(payload: value);

  ZorphyLens<InboxNotification, NotificationImportance> get importance =>
      const ZorphyLens<InboxNotification, NotificationImportance>(
        path: InboxNotification.importancePointer,
        get: _getImportance,
        set: _setImportance,
      );

  static NotificationImportance _getImportance(InboxNotification root) =>
      root.importance;

  static InboxNotification _setImportance(
    InboxNotification root,
    NotificationImportance value,
  ) => root.copyWith(importance: value);

  ZorphyLens<InboxNotification, int> get receivedAt =>
      const ZorphyLens<InboxNotification, int>(
        path: InboxNotification.receivedAtPointer,
        get: _getReceivedAt,
        set: _setReceivedAt,
      );

  static int _getReceivedAt(InboxNotification root) => root.receivedAt;

  static InboxNotification _setReceivedAt(InboxNotification root, int value) =>
      root.copyWith(receivedAt: value);

  ZorphyLens<InboxNotification, int?> get readAt =>
      const ZorphyLens<InboxNotification, int?>(
        path: InboxNotification.readAtPointer,
        get: _getReadAt,
        set: _setReadAt,
      );

  static int? _getReadAt(InboxNotification root) => root.readAt;

  static InboxNotification _setReadAt(InboxNotification root, int? value) =>
      root.copyWith(readAt: value);
}

/// Typed field descriptors over [InboxNotification] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `InboxNotificationFields.all`.
abstract final class InboxNotificationFields {
  static const ZorphyField<InboxNotification, String> id =
      ZorphyField<InboxNotification, String>(
        name: 'id',
        jsonKey: 'id',
        pointer: InboxNotification.idPointer,
        get: _getId,
        set: _setId,
      );

  static const ZorphyField<InboxNotification, String> title =
      ZorphyField<InboxNotification, String>(
        name: 'title',
        jsonKey: 'title',
        pointer: InboxNotification.titlePointer,
        get: _getTitle,
        set: _setTitle,
      );

  static const ZorphyField<InboxNotification, String> body =
      ZorphyField<InboxNotification, String>(
        name: 'body',
        jsonKey: 'body',
        pointer: InboxNotification.bodyPointer,
        get: _getBody,
        set: _setBody,
      );

  static const ZorphyField<InboxNotification, String?> subtitle =
      ZorphyField<InboxNotification, String?>(
        name: 'subtitle',
        jsonKey: 'subtitle',
        pointer: InboxNotification.subtitlePointer,
        get: _getSubtitle,
        set: _setSubtitle,
      );

  static const ZorphyField<InboxNotification, String?> category =
      ZorphyField<InboxNotification, String?>(
        name: 'category',
        jsonKey: 'category',
        pointer: InboxNotification.categoryPointer,
        get: _getCategory,
        set: _setCategory,
      );

  static const ZorphyField<InboxNotification, String?> deeplink =
      ZorphyField<InboxNotification, String?>(
        name: 'deeplink',
        jsonKey: 'deeplink',
        pointer: InboxNotification.deeplinkPointer,
        get: _getDeeplink,
        set: _setDeeplink,
      );

  static const ZorphyField<InboxNotification, Map<String, Object?>> payload =
      ZorphyField<InboxNotification, Map<String, Object?>>(
        name: 'payload',
        jsonKey: 'payload',
        pointer: InboxNotification.payloadPointer,
        get: _getPayload,
        set: _setPayload,
      );

  static const ZorphyField<InboxNotification, NotificationImportance>
  importance = ZorphyField<InboxNotification, NotificationImportance>(
    name: 'importance',
    jsonKey: 'importance',
    pointer: InboxNotification.importancePointer,
    get: _getImportance,
    set: _setImportance,
  );

  static const ZorphyField<InboxNotification, int> receivedAt =
      ZorphyField<InboxNotification, int>(
        name: 'receivedAt',
        jsonKey: 'receivedAt',
        pointer: InboxNotification.receivedAtPointer,
        get: _getReceivedAt,
        set: _setReceivedAt,
      );

  static const ZorphyField<InboxNotification, int?> readAt =
      ZorphyField<InboxNotification, int?>(
        name: 'readAt',
        jsonKey: 'readAt',
        pointer: InboxNotification.readAtPointer,
        get: _getReadAt,
        set: _setReadAt,
      );

  static final List<ZorphyField<InboxNotification, Object?>> all =
      List.unmodifiable([
        id.asObject,
        title.asObject,
        body.asObject,
        subtitle.asObject,
        category.asObject,
        deeplink.asObject,
        payload.asObject,
        importance.asObject,
        receivedAt.asObject,
        readAt.asObject,
      ]);

  static String _getId(InboxNotification root) => root.id;

  static InboxNotification _setId(InboxNotification root, String value) =>
      root.copyWith(id: value);

  static String _getTitle(InboxNotification root) => root.title;

  static InboxNotification _setTitle(InboxNotification root, String value) =>
      root.copyWith(title: value);

  static String _getBody(InboxNotification root) => root.body;

  static InboxNotification _setBody(InboxNotification root, String value) =>
      root.copyWith(body: value);

  static String? _getSubtitle(InboxNotification root) => root.subtitle;

  static InboxNotification _setSubtitle(
    InboxNotification root,
    String? value,
  ) => root.copyWith(subtitle: value);

  static String? _getCategory(InboxNotification root) => root.category;

  static InboxNotification _setCategory(
    InboxNotification root,
    String? value,
  ) => root.copyWith(category: value);

  static String? _getDeeplink(InboxNotification root) => root.deeplink;

  static InboxNotification _setDeeplink(
    InboxNotification root,
    String? value,
  ) => root.copyWith(deeplink: value);

  static Map<String, Object?> _getPayload(InboxNotification root) =>
      root.payload;

  static InboxNotification _setPayload(
    InboxNotification root,
    Map<String, Object?> value,
  ) => root.copyWith(payload: value);

  static NotificationImportance _getImportance(InboxNotification root) =>
      root.importance;

  static InboxNotification _setImportance(
    InboxNotification root,
    NotificationImportance value,
  ) => root.copyWith(importance: value);

  static int _getReceivedAt(InboxNotification root) => root.receivedAt;

  static InboxNotification _setReceivedAt(InboxNotification root, int value) =>
      root.copyWith(receivedAt: value);

  static int? _getReadAt(InboxNotification root) => root.readAt;

  static InboxNotification _setReadAt(InboxNotification root, int? value) =>
      root.copyWith(readAt: value);
}

/// The reflection-free descriptor for [InboxNotification] (issue #251).
final class _InboxNotificationDescriptor
    implements
        ZorphySingleKeyDescriptor<InboxNotification>,
        ZorphyPatchWireDecodable<InboxNotification>,
        ZorphyKeyMapDigestible<InboxNotification>,
        ZorphySingleKeyDigestible<InboxNotification> {
  const _InboxNotificationDescriptor._();

  String get typeName {
    return 'InboxNotification';
  }

  int get schemaVersion {
    return 1;
  }

  Map<String, Object?> Function(Map<String, Object?> raw, int fromVersion)?
  get migrateWire {
    return null;
  }

  List<Field<InboxNotification, Object?>> get principalKeyFields {
    return [
      Field<InboxNotification, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
    ];
  }

  Field<InboxNotification, Object?> get principalKeyField {
    return principalKeyFields.single;
  }

  Map<String, Object?> encodeKey(InboxNotification entity) {
    return <String, Object?>{'id': entity.id};
  }

  ZorphyBoundaryResult<void> validateKey(InboxNotification entity) {
    final violations = <FieldViolation>[];
    if (violations.isEmpty) return const BoundaryOk<void>(null);
    return BoundaryErr<void>(
      targetType: 'InboxNotification',
      violations: List<FieldViolation>.unmodifiable(violations),
    );
  }

  String keyDigest(InboxNotification entity) {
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

  Object? keyComponent(InboxNotification entity, String field) {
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
          path: InboxNotification.idPointer,
          expected: 'String',
          actual: c0 == null ? 'null' : c0.runtimeType.toString(),
          code: c0 == null ? 'missing_principal_key' : 'invalid_principal_key',
        ),
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr(
        targetType: 'InboxNotification',
        violations: List<FieldViolation>.unmodifiable(violations),
      );
    }
    return BoundaryOk(c0 as String);
  }

  List<Field<InboxNotification, Object?>> get fields {
    return [
      Field<InboxNotification, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
      Field<InboxNotification, Object?>(
        'title',
        (entity) => entity.title,
        (entity, value) => entity.copyWith(title: value as String),
      ),
      Field<InboxNotification, Object?>(
        'body',
        (entity) => entity.body,
        (entity, value) => entity.copyWith(body: value as String),
      ),
      Field<InboxNotification, Object?>(
        'subtitle',
        (entity) => entity.subtitle,
        (entity, value) => entity.copyWith(subtitle: value as String?),
      ),
      Field<InboxNotification, Object?>(
        'category',
        (entity) => entity.category,
        (entity, value) => entity.copyWith(category: value as String?),
      ),
      Field<InboxNotification, Object?>(
        'deeplink',
        (entity) => entity.deeplink,
        (entity, value) => entity.copyWith(deeplink: value as String?),
      ),
      Field<InboxNotification, Object?>(
        'payload',
        (entity) => entity.payload,
        (entity, value) =>
            entity.copyWith(payload: value as Map<String, Object?>),
      ),
      Field<InboxNotification, Object?>(
        'importance',
        (entity) => entity.importance,
        (entity, value) =>
            entity.copyWith(importance: value as NotificationImportance),
      ),
      Field<InboxNotification, Object?>(
        'receivedAt',
        (entity) => entity.receivedAt,
        (entity, value) => entity.copyWith(receivedAt: value as int),
      ),
      Field<InboxNotification, Object?>(
        'readAt',
        (entity) => entity.readAt,
        (entity, value) => entity.copyWith(readAt: value as int?),
      ),
    ];
  }

  List<ZorphyIndex<InboxNotification>> get indexes {
    return const <ZorphyIndex<InboxNotification>>[];
  }

  ZorphyPatch<InboxNotification> diff(
    InboxNotification previous,
    InboxNotification next,
  ) {
    return InboxNotificationPatch.diff(previous, next);
  }

  InboxNotification applyPatch(
    InboxNotification entity,
    ZorphyPatch<InboxNotification> patch,
  ) {
    return patch.apply(entity);
  }

  Map<String, Object?> toWire(InboxNotification entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<InboxNotification> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return InboxNotification.fromWire(raw, mode: mode);
  }

  ZorphyBoundaryResult<ZorphyPatch<InboxNotification>> patchFromWire(
    Map<String, Object?> raw,
  ) {
    return InboxNotificationPatch.fromWire(
      raw,
    ).fold<ZorphyBoundaryResult<ZorphyPatch<InboxNotification>>>(
      (value) => BoundaryOk<ZorphyPatch<InboxNotification>>(value),
      (error) => BoundaryErr<ZorphyPatch<InboxNotification>>(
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

  Object principalKeyOf(InboxNotification entity) {
    return entity.id;
  }

  Field<InboxNotification, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }

  Set<String> conflictingPaths(
    ZorphyPatch<InboxNotification> a,
    ZorphyPatch<InboxNotification> b,
  ) {
    final mine = a.toWire().keys.toSet();
    final theirs = b.toWire().keys.toSet();
    return <String>{for (final key in mine.intersection(theirs)) '/$key'};
  }

  ZorphyPatch<InboxNotification> composePatches(
    ZorphyPatch<InboxNotification> base,
    ZorphyPatch<InboxNotification> next,
  ) {
    return base.compose(next);
  }
}
