import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holly_biz/screens/ai/ai_page.dart';
import 'package:holly_biz/services/ai_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

class MockFirebaseAuth extends Mock implements FirebaseAuth {}

class MockUser extends Mock implements User {}

void main() {
  late MockFirebaseAuth mockAuth;

  setUp(() {
    mockAuth = MockFirebaseAuth();
    final mockUser = MockUser();
    when(() => mockAuth.currentUser).thenReturn(mockUser);
    when(() => mockUser.getIdToken()).thenAnswer((_) async => 'test-token');
  });

  Widget testApp(MockClient client) {
    final aiService = AiService(
      endpoint: 'https://example.com/analyzeBusiness',
      auth: mockAuth,
      client: client,
    );
    return Provider<AiService>.value(
      value: aiService,
      child: const MaterialApp(home: AiInsightsPage(eventIds: [])),
    );
  }

  // Check the displayed text required by TC-AI-02.
  testWidgets('TC-AI-02: Message text is displayed', (tester) async {
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode({
          'summary': 'Sales were RM120.',
          'findings': ['Burger was the best seller.'],
          'recommendations': ['Prepare more buns.'],
          'generatedAt': '2026-12-20T10:00:00Z',
          'sources': ['receipts'],
        }),
        200,
      );
    });
    addTearDown(client.close);

    await tester.pumpWidget(testApp(client));
    await tester.enterText(find.byType(TextField), 'How are sales?');
    await tester.pump();
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();

    expect(find.text('Sales were RM120.'), findsOneWidget);
  });

  for (final failure in ['timeout', 'server error']) {
    testWidgets('TC-AI-03: Show error and Retry after $failure', (
      tester,
    ) async {
      final expectedMessage = failure == 'timeout'
          ? 'The AI request timed out. Please try again.'
          : 'Gemini is unavailable. Please try again later.';

      // Simulate a failed request and count each attempt.
      var requestCount = 0;
      final client = MockClient((request) async {
        requestCount++;
        if (failure == 'timeout') throw TimeoutException('Request timed out');
        return http.Response(
          '{"error":"Gemini is unavailable. Please try again later."}',
          502,
        );
      });
      addTearDown(client.close);

      await tester.pumpWidget(testApp(client));

      await tester.enterText(find.byType(TextField), 'How are sales?');
      await tester.pump();
      await tester.tap(find.byTooltip('Send message'));
      await tester.pumpAndSettle();

      expect(find.text(expectedMessage), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(requestCount, 1);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(requestCount, 2);
      expect(find.text(expectedMessage), findsOneWidget);
    });
  }

  // Check the warning and page state required by TC-AI-04.
  testWidgets('TC-AI-04: Show a back-off message without crashing', (
    tester,
  ) async {
    const message =
        'Gemini quota is exhausted or busy. Check AI Studio usage and try later.';
    final client = MockClient((request) async {
      return http.Response(jsonEncode({'error': message}), 429);
    });
    addTearDown(client.close);

    await tester.pumpWidget(testApp(client));
    await tester.enterText(find.byType(TextField), 'How are sales?');
    await tester.pump();
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();

    expect(find.text(message), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.byType(AiInsightsPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
