import 'package:zuraffa_core/zuraffa_core.dart';

import '../entities/notification_request/notification_request.dart';
import '../query/entity_query.dart';

abstract class NotificationRequestRepository {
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
