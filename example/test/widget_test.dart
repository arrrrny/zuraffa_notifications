// Smoke test for the zuraffa_notifications example app: the home surface
// renders its title and the action buttons, and the startup permission
// request rides mocked method channels (no native plugins in widget tests).
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zuraffa_notifications_example/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('zuraffa_permissions'),
      (call) async {
        if (call.method == 'requestPermissions' ||
            call.method == 'checkPermissions') {
          return {'notifications': 'granted'};
        }
        return null;
      },
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('zuraffa_notifications'),
      (call) async {
        return null;
      },
    );
  });

  testWidgets('home renders the title and action buttons', (tester) async {
    await tester.pumpWidget(const NotifExampleApp());
    await tester.pump();

    expect(find.text('Zuraffa Notifications'), findsWidgets);
    expect(find.text('Request Permission'), findsOneWidget);
    expect(find.text('Send Now'), findsOneWidget);
    expect(find.text('Schedule +5s'), findsOneWidget);
  });
}
