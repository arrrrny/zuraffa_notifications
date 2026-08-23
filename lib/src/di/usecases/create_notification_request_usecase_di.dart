// GENERATED - DO NOT EDIT
import 'package:zuraffa/zuraffa.dart';

import '../../domain/repositories/notification_request_repository.dart';
import '../../domain/usecases/notification_request/create_notification_request_usecase.dart';

void registerCreateNotificationRequestUseCase(GetIt getIt) {
  getIt.registerLazySingleton<CreateNotificationRequestUseCase>(
    () => CreateNotificationRequestUseCase(
      getIt<NotificationRequestRepository>(),
    ),
  );
}

// END GENERATED
