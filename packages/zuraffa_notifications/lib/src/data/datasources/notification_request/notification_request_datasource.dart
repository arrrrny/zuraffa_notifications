import 'package:zuraffa_core/zuraffa_core.dart';

import '../../../domain/entities/notification_request/notification_request.dart';
import '../../../domain/query/entity_query.dart';

abstract class NotificationRequestDataSource {
  Future<Result<NotificationRequest, AppFailure>> create(
    NotificationRequest notificationRequest,
    ZfaContext context,
  );
  Future<Result<NotificationRequest, AppFailure>> get(
    EntityQuery query,
    ZfaContext context,
  );
  Future<Result<List<NotificationRequest>, AppFailure>> getList(
    EntityQuery query,
    ZfaContext context,
  );
  Future<Result<void, AppFailure>> delete(
    EntityQuery query,
    ZfaContext context,
  );
}
