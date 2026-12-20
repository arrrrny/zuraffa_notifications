import 'package:zuraffa_core/zuraffa_core.dart';

import '../../../domain/entities/notification_request/notification_request.dart';
import '../../../domain/query/entity_query.dart';
import '../../../domain/repositories/notification_request_repository.dart';
import 'notification_request_datasource.dart';

/// Adapts the domain [NotificationRequestRepository] contract onto a
/// [NotificationRequestDataSource] implementation.
///
/// The CRUD axis runs Repository (domain interface) → DataSource (data
/// implementation): a concrete class that implements a `*Repository`
/// interface belongs in `data/datasources/` and carries the `DataSource`
/// role suffix, so this delegation lives here rather than in
/// `data/repositories/`.
class DelegatingNotificationRequestDataSource
    implements NotificationRequestRepository {
  DelegatingNotificationRequestDataSource(this._dataSource);

  final NotificationRequestDataSource _dataSource;

  @override
  Future<Result<NotificationRequest, AppFailure>> create(
    NotificationRequest notificationRequest,
    ZfaContext context,
  ) => _dataSource.create(notificationRequest, context);

  @override
  Future<Result<NotificationRequest, AppFailure>> get(
    EntityQuery query,
    ZfaContext context,
  ) => _dataSource.get(query, context);

  @override
  Future<Result<List<NotificationRequest>, AppFailure>> getList(
    EntityQuery query,
    ZfaContext context,
  ) => _dataSource.getList(query, context);

  @override
  Future<Result<void, AppFailure>> delete(
    EntityQuery query,
    ZfaContext context,
  ) => _dataSource.delete(query, context);
}
