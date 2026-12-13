import 'package:zuraffa_core/zuraffa_core.dart';

import '../../query/entity_query.dart';
import '../../repositories/notification_request_repository.dart';

class DeleteNotificationRequestUseCase {
  DeleteNotificationRequestUseCase(this._repository);

  final NotificationRequestRepository _repository;

  Future<Result<void, AppFailure>> execute(
    EntityQuery params,
    ZfaContext context,
  ) => _repository.delete(params, context);
}
