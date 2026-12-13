/// A technology-agnostic query over a repository or datasource.
///
/// Replaces the v7 query wrappers: [params] is a map of field filters, and
/// [limit]/[offset] page a list query.
class EntityQuery {
  const EntityQuery({
    this.params = const <String, Object?>{},
    this.limit,
    this.offset,
  });

  /// Field filters: every entry must match the entity's field value.
  final Map<String, Object?> params;

  /// Maximum number of rows for a list query.
  final int? limit;

  /// Number of rows to skip for a list query.
  final int? offset;
}
