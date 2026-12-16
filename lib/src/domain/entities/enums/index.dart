// Enum barrel for the app-facing entity libraries.
//
// The generated entity sources import this barrel to reach their enum types.
// `NotificationImportance` now lives with the shared notification contract in
// the platform interface (the OS packages depend on it, so it cannot live
// above them), and is forwarded here so the generated imports keep working.

// ignore_for_file: unnecessary_library_name (generated barrel; remove once the generator emits no library directive)

library enums;

export 'notification_permission_outcome.dart';
export 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_contract.dart'
    show NotificationImportance;
