/// Delivery importance of a notification.
///
/// `NotificationImportance` lives with the shared notification contract in
/// `zuraffa_notifications_platform_interface` (the OS packages depend on it,
/// so it cannot live above them). The generated entity sources import the
/// local enum barrel, so this file forwards the contract enum there — a real
/// source file the generator keeps in the barrel, unlike a hand-edited barrel.
library;

export 'package:zuraffa_notifications_platform_interface/zuraffa_notifications_contract.dart'
    show NotificationImportance;
