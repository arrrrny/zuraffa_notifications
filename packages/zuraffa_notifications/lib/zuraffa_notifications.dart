/// zuraffa_notifications — typed local notifications for the Zuraffa
/// ecosystem.
///
/// A [NotificationPort] (show/cancel/cancelAll/pending/delivered/
/// setBadgeCount) behind a [NotificationService] that gates delivery
/// behind the notifications permission (via zuraffa_permissions) and
/// feeds the profile-tab inbox: notifications accumulate with their
/// deeplinks, read/unread state, delete/delete-all, click-to-navigate,
/// the iOS/Android badge count, and engagement events reported back to
/// Vendure. The default [InMemoryNotificationAdapter] records delivery
/// so notification logic is testable in pure Dart; platform adapters
/// implement the port as federated siblings.
library;

// ── shared contract (owned by the platform interface) ─────────────────
// The port family and its value types live in the platform interface: the
// OS packages must depend on it, never on this app-facing package, or the
// endorsed `default_package` layout is a dependency cycle. Re-exported here
// so the app-facing API stays exactly what it was.
export 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_contract.dart'
    show
        NotificationAction,
        NotificationChannel,
        NotificationImportance,
        NotificationInteraction,
        NotificationPort,
        NotificationPortV2,
        NotificationTapRouter,
        PendingNotification,
        notificationTapRouter,
        notificationTapRouters,
        platformNotificationPorts;
export 'src/data/permission/in_memory_notification_adapter.dart';
export 'src/platform/messenger_install.dart';

// ── inbox: accumulate, read/unread, delete, deeplinks, badge,
//    engagement ──────────────────────────────────────────────────────
export 'src/domain/entities/inbox_notification/inbox_notification.dart';
export 'src/domain/entities/inbox_notification/inbox_notification_read_state.dart';
export 'src/data/inbox/notification_inbox_store.dart';
export 'src/data/inbox/notification_inbox_service.dart';
export 'src/data/engagement/notification_engagement_reporter.dart';

// ── v2: actions, channels, interaction stream ─────────────────────────
export 'src/data/v2/notification_port_v2.dart';
export 'src/domain/entities/notification_request/notification_request.dart';
export 'src/domain/entities/scheduled_notification/scheduled_notification.dart';
export 'src/notification_service.dart';
export 'src/module/notifications_module.dart';
export 'src/domain/query/entity_query.dart';
export 'src/domain/repositories/notification_request_repository.dart';
export 'src/domain/usecases/notification_request/create_notification_request_usecase.dart';
export 'src/domain/usecases/notification_request/delete_notification_request_usecase.dart';
export 'src/domain/usecases/notification_request/get_notification_request_list_usecase.dart';
export 'src/domain/usecases/notification_request/get_notification_request_usecase.dart';
