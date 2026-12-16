/// Delivery importance of a notification.
///
/// Part of the shared notification contract: the port, the wire codec and
/// every OS implementation speak the same four levels.
enum NotificationImportance { unspecified, low, default_, high }
