// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:holly_biz_demo/screens/FR-06/finance_pages.dart';

void setupFirebaseCoreMocks() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('plugins.flutter.io/firebase_core');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (MethodCall call) async {
        if (call.method == 'Firebase#initializeCore') {
          return [
            {
              'name': '[DEFAULT]',
              'options': {
                'apiKey': 'dummy-api-key',
                'appId': '1:000000000000:android:0000000000000000',
                'messagingSenderId': '000000000000',
                'projectId': 'dummy-project',
              },
              'pluginConstants': {},
            },
          ];
        }
        if (call.method == 'Firebase#initializeApp') {
          final args = Map<String, dynamic>.from(call.arguments as Map);
          return {
            'name': args['appName'] ?? '[DEFAULT]',
            'options':
                args['options'] ??
                {
                  'apiKey': 'dummy-api-key',
                  'appId': '1:000000000000:android:0000000000000000',
                  'messagingSenderId': '000000000000',
                  'projectId': 'dummy-project',
                },
            'pluginConstants': {},
          };
        }
        return null;
      });
}

void main() {
  setUpAll(() async {
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });

  testWidgets('EventFinancesPage renders', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: EventFinancesPage()));

    expect(find.byType(EventFinancesPage), findsOneWidget);
  });
}
