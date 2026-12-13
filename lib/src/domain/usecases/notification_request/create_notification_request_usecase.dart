import 'package:zuraffa_core/zuraffa_core.dart';

import '../../../domain/entities/notification_request/notification_request.dart';
import '../../repositories/notification_request_repository.dart';

class CreateNotificationRequestUseCase {
  CreateNotificationRequestUseCase(this._repository);

  final NotificationRequestRepository _repository;

  Future<Result<NotificationRequest, AppFailure>> execute(
    NotificationRequest params,
    ZfaContext context,
  ) => _repository.create(params, context);
}
