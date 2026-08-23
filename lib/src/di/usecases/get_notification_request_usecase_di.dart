// GENERATED - DO NOT EDIT
import 'package:zuraffa/zuraffa.dart';

import '../../domain/repositories/notification_request_repository.dart';
import '../../domain/usecases/notification_request/get_notification_request_usecase.dart';

void registerGetNotificationRequestUseCase(GetIt getIt) {
  getIt.registerLazySingleton<GetNotificationRequestUseCase>(
    () => GetNotificationRequestUseCase(getIt<NotificationRequestRepository>()),
  );
}

// END GENERATED
