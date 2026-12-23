import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holly_biz/services/ai_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mocktail/mocktail.dart';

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

  // TC-AI-02: The response model in this app is AiResult.
  test('TC-AI-02: Valid API response is parsed into a message', () async {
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

    final aiService = AiService(
      endpoint: 'https://example.com/analyzeBusiness',
      auth: mockAuth,
      client: client,
    );

    final result = await aiService.chat('How are sales?');

    expect(result.summary, 'Sales were RM120.');
    expect(result.findings, ['Burger was the best seller.']);
    expect(result.recommendations, ['Prepare more buns.']);
    expect(result.generatedAt, DateTime.utc(2026, 12, 20, 10));
    expect(result.sources, ['receipts']);
  });

  for (final failure in ['timeout', 'server error']) {
    test('TC-AI-03: Return the fallback message after $failure', () async {
      final expectedMessage = failure == 'timeout'
          ? 'The AI request timed out. Please try again.'
          : 'Gemini is unavailable. Please try again later.';

      final client = MockClient((request) async {
        if (failure == 'timeout') throw TimeoutException('Request timed out');
        return http.Response(
          '{"error":"Gemini is unavailable. Please try again later."}',
          502,
        );
      });
      addTearDown(client.close);

      final aiService = AiService(
        endpoint: 'https://example.com/analyzeBusiness',
        auth: mockAuth,
        client: client,
      );

      // Check the message for each failure.
      await expectLater(
        aiService.chat('How are sales?'),
        throwsA(
          isA<Exception>().having(
            (error) => error.toString().replaceFirst('Exception: ', ''),
            'message',
            expectedMessage,
          ),
        ),
      );
    });
  }

  test('TC-AI-04: Rate limit (429) is handled', () async {
    const message =
        'Gemini quota is exhausted or busy. Check AI Studio usage and try later.';
    final client = MockClient((request) async {
      return http.Response(jsonEncode({'error': message}), 429);
    });
    addTearDown(client.close);

    final aiService = AiService(
      endpoint: 'https://example.com/analyzeBusiness',
      auth: mockAuth,
      client: client,
    );

    await expectLater(
      aiService.chat('How are sales?'),
      throwsA(
        isA<Exception>().having(
          (error) => error.toString().replaceFirst('Exception: ', ''),
          'message',
          message,
        ),
      ),
    );
  });
}
