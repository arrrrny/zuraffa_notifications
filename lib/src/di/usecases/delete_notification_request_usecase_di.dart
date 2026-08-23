// GENERATED - DO NOT EDIT
import 'package:zuraffa/zuraffa.dart';

import '../../domain/repositories/notification_request_repository.dart';
import '../../domain/usecases/notification_request/delete_notification_request_usecase.dart';

void registerDeleteNotificationRequestUseCase(GetIt getIt) {
  getIt.registerLazySingleton<DeleteNotificationRequestUseCase>(
    () => DeleteNotificationRequestUseCase(
      getIt<NotificationRequestRepository>(),
    ),
  );
}

// END GENERATED
