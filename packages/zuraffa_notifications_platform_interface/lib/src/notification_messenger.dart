/// The method-channel seam between this contract and the OS.
///
/// This package is kernel-only (`zuraffa_core`): it never imports Flutter. A
/// host that runs on Flutter installs a `MethodChannel`-backed implementation
/// into [notificationMessenger] (the app-facing package does it for you); a
/// test installs a fake.
library;

/// The narrow messenger surface the platform interface speaks.
abstract interface class NotificationMessenger {
  /// Invokes [method] on the native side with [arguments].
  Future<T?> invokeMethod<T>(String method, [Object? arguments]);

  /// Registers the native→Dart [handler], or clears it with null.
  void setMethodCallHandler(
    Future<Object?> Function(String method, Object? arguments)? handler,
  );
}

/// The error shape a messenger throws when no native implementation is
/// registered for [method].
///
/// The class name is deliberate: [ZfaPlatformFailureMapper] classifies
/// platform errors by exact runtime type name, and `MissingPluginException`
/// is the name it maps to `zfaPlatformMissingPluginCode`.
class MissingPluginException implements Exception {
  /// Creates the error for [method].
  MissingPluginException(this.method);

  /// The method that had no native implementation.
  final String method;

  @override
  String toString() =>
      'MissingPluginException(No implementation found for method $method)';
}

/// The error shape a messenger throws when the native side answers an error.
///
/// Named for the same reason as [MissingPluginException]: the kernel mapper
/// recognizes `PlatformException` by its runtime type name.
class PlatformException implements Exception {
  /// Creates the error with the native [code] and optional [message].
  PlatformException({required this.code, this.message});

  /// The native error code.
  final String code;

  /// The native error message, when one was sent.
  final String? message;

  @override
  String toString() => 'PlatformException($code, $message)';
}

/// The messenger in force before a host provides one: every invocation is a
/// [MissingPluginException], exactly like a Flutter channel with no plugin
/// registered, and no handler is ever attached.
class UnavailableNotificationMessenger implements NotificationMessenger {
  /// Creates the unavailable messenger.
  const UnavailableNotificationMessenger();

  @override
  Future<T?> invokeMethod<T>(String method, [Object? arguments]) =>
      Future<T?>.error(MissingPluginException(method));

  @override
  void setMethodCallHandler(
    Future<Object?> Function(String method, Object? arguments)? handler,
  ) {}
}

/// The process-wide messenger. A Flutter host replaces the default with its
/// method-channel implementation; tests replace it with a fake.
NotificationMessenger notificationMessenger =
    const UnavailableNotificationMessenger();
