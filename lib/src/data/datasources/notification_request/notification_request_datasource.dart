// GENERATED - DO NOT EDIT
import 'package:zuraffa/zuraffa.dart';

import '../../../domain/entities/notification_request/notification_request.dart';

abstract class NotificationRequestDataSource with Loggable, FailureHandler {
  Future<NotificationRequest> create(NotificationRequest notificationRequest);
  Future<NotificationRequest> get(QueryParams<NotificationRequest> params);
  Future<List<NotificationRequest>> getList(
    ListQueryParams<NotificationRequest> params,
  );
  Future<void> delete(DeleteParams<String> params);
}

// END GENERATED
