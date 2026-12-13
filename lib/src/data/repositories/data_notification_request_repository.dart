import 'package:zuraffa_core/zuraffa_core.dart';

import '../../domain/entities/notification_request/notification_request.dart';
import '../../domain/query/entity_query.dart';
import '../../domain/repositories/notification_request_repository.dart';
import '../datasources/notification_request/notification_request_datasource.dart';

class DataNotificationRequestRepository
    implements NotificationRequestRepository {
  DataNotificationRequestRepository(this._dataSource);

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
