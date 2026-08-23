// GENERATED - DO NOT EDIT
import 'package:zuraffa/zuraffa.dart';

import '../../domain/repositories/notification_request_repository.dart';
import '../../domain/usecases/notification_request/get_notification_request_list_usecase.dart';

void registerGetNotificationRequestListUseCase(GetIt getIt) {
  getIt.registerLazySingleton<GetNotificationRequestListUseCase>(
    () => GetNotificationRequestListUseCase(
      getIt<NotificationRequestRepository>(),
    ),
  );
}

// END GENERATED
