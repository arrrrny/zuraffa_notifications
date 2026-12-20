import 'package:zuraffa_core/zuraffa_core.dart';

import '../../../domain/entities/notification_request/notification_request.dart';
import '../../query/entity_query.dart';
import '../../repositories/notification_request_repository.dart';

class GetNotificationRequestUseCase {
  GetNotificationRequestUseCase(this._repository);

  final NotificationRequestRepository _repository;

  Future<Result<NotificationRequest, AppFailure>> execute(
    EntityQuery params,
    ZfaContext context,
  ) => _repository.get(params, context);
}
