import 'package:zuraffa_core/zuraffa_core.dart';

import '../../../domain/entities/notification_request/notification_request.dart';
import '../../../domain/query/entity_query.dart';
import 'notification_request_datasource.dart';

/// The remote persistence seam for [NotificationRequest] entities.
///
/// This package ships the pure-Dart in-memory store; a host app supplies a
/// backed implementation of the same contract. Until one is wired, every
/// operation answers a typed `Err` instead of throwing.
class NotificationRequestRemoteDataSource
    implements NotificationRequestDataSource {
  @override
  Future<Result<NotificationRequest, AppFailure>> create(
    NotificationRequest notificationRequest,
    ZfaContext context,
  ) async => Err(_unimplemented('create'));

  @override
  Future<Result<NotificationRequest, AppFailure>> get(
    EntityQuery query,
    ZfaContext context,
  ) async => Err(_unimplemented('get'));

  @override
  Future<Result<List<NotificationRequest>, AppFailure>> getList(
    EntityQuery query,
    ZfaContext context,
  ) async => Err(_unimplemented('getList'));

  @override
  Future<Result<void, AppFailure>> delete(
    EntityQuery query,
    ZfaContext context,
  ) async => Err(_unimplemented('delete'));

  static AppFailure _unimplemented(String op) => AppFailure.unexpected(
    message: 'Implement remote $op',
    code: 'unimplemented_remote',
  );
}
