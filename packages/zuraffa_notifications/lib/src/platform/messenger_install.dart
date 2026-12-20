/// Installs the host's binding of the platform interface's messenger seam.
///
/// The platform interface is kernel-only; this package is the Flutter host,
/// so the `MethodChannel` implementation lives here. A host without Flutter
/// (a pure-Dart test, a CLI) gets the no-op stub: the conditional export is
/// resolved at compile time, so `dart:ui` is never reached there.
library;

export 'messenger_install_stub.dart'
    if (dart.library.ui) 'messenger_install_flutter.dart';
