// GENERATED - DO NOT EDIT
import 'package:zuraffa/zuraffa.dart';

import '../../../domain/entities/notification_request/notification_request.dart';
import 'notification_request_datasource.dart';

class NotificationRequestRemoteDataSource
    with Loggable, FailureHandler
    implements NotificationRequestDataSource {
  @override
  Future<NotificationRequest> create(
    NotificationRequest notificationRequest,
  ) async {
    throw UnimplementedError('Implement remote create');
  }

  @override
  Future<NotificationRequest> get(
    QueryParams<NotificationRequest> params,
  ) async {
    throw UnimplementedError('Implement remote get');
  }

  @override
  Future<List<NotificationRequest>> getList(
    ListQueryParams<NotificationRequest> params,
  ) async {
    throw UnimplementedError('Implement remote getList');
  }

  @override
  Future<void> delete(DeleteParams<String> params) async {
    throw UnimplementedError('Implement remote delete');
  }
}

// END GENERATED
