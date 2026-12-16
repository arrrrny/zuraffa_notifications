import 'package:flutter_test/flutter_test.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zuraffa_notifications_platform_interface/testing.dart';
import 'package:zuraffa_notifications_android/zuraffa_notifications_android.dart';

/// The Android implementation runs the family's canonical platform
/// conformance checklist: `registerWith()` must bind the real port, a
/// cancelled context must answer a typed failure, every platform error must
/// map into the taxonomy, and `ZfaModule.stop()` must release everything.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const harness = ZfaConformanceHarness(
    group: group,
    test: test,
    expectEqual: expect,
    fail: fail,
    addTearDown: addTearDown,
  );

  ZfaPlatformConformanceSuite(
    harness: harness,
    subject: NotificationPlatformConformanceSubject(
      name: 'zuraffa_notifications_android',
      register: ZuraffaNotificationsAndroid.registerWith,
    ),
  ).run();
}
