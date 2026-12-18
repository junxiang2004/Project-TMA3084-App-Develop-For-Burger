import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/ai_result.dart';

class AiService {
  final String endpoint;
  final FirebaseAuth? auth;
  final http.Client? client;
  const AiService({
    this.endpoint = const String.fromEnvironment('AI_ENDPOINT'),
    this.auth,
    this.client,
  });

  String get requestEndpoint {
    if (endpoint.isNotEmpty) return endpoint;
    if (!kDebugMode) return '';
    final host = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? '10.0.2.2'
        : '127.0.0.1';
    return 'http://$host:5001/hollybiz-43e61/asia-southeast1/analyzeBusiness';
  }

  Future<AiResult> analyze(List<String> eventIds) async {
    if (eventIds.isEmpty) throw Exception('Select an event first.');
    return chat(
      'Analyse the financial performance of the selected events.',
      eventIds: eventIds,
    );
  }

  Future<AiResult> chat(
    String message, {
    List<Map<String, String>> history = const [],
    List<String> eventIds = const [],
  }) async {
    if (message.trim().isEmpty) throw Exception('Enter a question first.');
    if (requestEndpoint.isEmpty) {
      throw Exception('The AI backend is not configured.');
    }
    final token = await (auth ?? FirebaseAuth.instance).currentUser
        ?.getIdToken();
    if (token == null) throw Exception('Please sign in again.');
    try {
      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };
      final body = jsonEncode({
        'message': message.trim(),
        'history': history,
        'eventIds': eventIds,
      });
      final uri = Uri.parse(requestEndpoint);
      final response =
          await (client == null
                  ? http.post(uri, headers: headers, body: body)
                  : client!.post(uri, headers: headers, body: body))
              .timeout(const Duration(seconds: 100));
      final json = jsonDecode(response.body);
      if (json is! Map<String, dynamic>) throw const FormatException();
      if (response.statusCode != 200) {
        throw Exception(
          json['error'] is String ? json['error'] : 'AI request failed.',
        );
      }
      return AiResult.fromJson(json);
    } on TimeoutException {
      throw Exception('The AI request timed out. Please try again.');
    } on http.ClientException {
      throw Exception(
        'Cannot reach the AI backend. Start it and check the connection.',
      );
    } on FormatException {
      throw Exception('The AI backend returned an invalid response.');
    }
  }
}
