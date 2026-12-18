import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'jev_config.dart';

/// Thrown for any failure talking to Jev. Callers (the repository) are
/// expected to catch this and fall back to normal Sudoku behavior — it
/// should never reach the UI as a raw exception.
class JevException implements Exception {
  JevException(this.message);

  final String message;

  @override
  String toString() => 'JevException: $message';
}

/// Raw HTTP client for TypeSafe's System One API
/// (`POST /v1/systemone`), per the official docs at docs.typesafe.ai.
///
/// This is intentionally a thin, generic "ask questions about a state"
/// client — it knows nothing about Sudoku. The Sudoku-specific request
/// shapes live in `SudokuAiRepository`.
class JevService {
  /// [apiKey]/[baseUrl]/[model]/[timeout] default to [JevConfig] so
  /// production code never has to think about them; tests override them
  /// directly instead of depending on `--dart-define` being set for the
  /// test runner.
  JevService({
    http.Client? client,
    String? apiKey,
    String? baseUrl,
    String? model,
    Duration? timeout,
  }) : _client = client ?? http.Client(),
       _apiKey = apiKey ?? JevConfig.apiKey,
       _baseUrl = baseUrl ?? JevConfig.baseUrl,
       _model = model ?? JevConfig.model,
       _timeout = timeout ?? JevConfig.requestTimeout;

  final http.Client _client;
  final String _apiKey;
  final String _baseUrl;
  final String _model;
  final Duration _timeout;

  Uri get _endpoint => Uri.parse('$_baseUrl/v1/systemone');

  /// Sends [state] plus a map of [questions] (Jev's Choice/Score/Noul
  /// primitives) and returns the decoded `answers` map from the response.
  ///
  /// [timeout] overrides the instance's default deadline for this one call
  /// — e.g. a latency-sensitive, user-triggered request (the hint button)
  /// wants a much shorter budget than an ambient background one.
  ///
  /// Throws [JevException] on any missing key, network/timeout, non-2xx
  /// HTTP status, or malformed JSON. Never returns a partially-parsed body.
  Future<Map<String, dynamic>> ask({
    required Object state,
    required Map<String, dynamic> questions,
    Duration? timeout,
  }) async {
    if (_apiKey.isEmpty) {
      throw JevException('JEV_API_KEY is not configured');
    }
    final effectiveTimeout = timeout ?? _timeout;

    final body = jsonEncode({
      'state': state,
      'model': _model,
      'questions': questions,
    });

    // State here is only gameplay counters/flags (see SudokuAiState) — never
    // the board or solution — so it's safe to print in full for debugging.
    _log(
      'Jev request → POST $_endpoint\n'
      '           questions: ${questions.keys.join(', ')}\n'
      '           state: $state',
    );

    final stopwatch = Stopwatch()..start();
    final http.Response response;
    try {
      response = await _client
          .post(
            _endpoint,
            headers: {
              'Authorization': 'Bearer $_apiKey',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: body,
          )
          .timeout(effectiveTimeout);
    } on TimeoutException {
      _log('Jev request failed: timed out after ${effectiveTimeout.inMilliseconds}ms');
      throw JevException('Request timed out');
    } catch (e) {
      _log('Jev request failed: connection error: $e');
      throw JevException('Connection error: $e');
    }
    stopwatch.stop();

    if (response.statusCode < 200 || response.statusCode >= 300) {
      _log(
        'Jev request failed: HTTP ${response.statusCode} '
        '(${stopwatch.elapsedMilliseconds}ms) — ${response.body}',
      );
      throw JevException('HTTP ${response.statusCode}');
    }

    _log(
      'Jev response ← HTTP ${response.statusCode} in '
      '${stopwatch.elapsedMilliseconds}ms',
    );

    final Map<String, dynamic> decoded;
    try {
      final parsed = jsonDecode(response.body);
      if (parsed is! Map<String, dynamic>) {
        throw const FormatException('Response body is not a JSON object');
      }
      decoded = parsed;
    } catch (e) {
      _log('Jev response malformed: $e\n           raw body: ${response.body}');
      throw JevException('Malformed response: $e');
    }

    final answers = decoded['answers'];
    if (answers is! Map<String, dynamic>) {
      _log('Jev response malformed: missing "answers" key in $decoded');
      throw JevException('Malformed response: missing "answers"');
    }

    _log('Jev decision parsed: $answers');
    return answers;
  }

  void _log(String message) {
    if (kDebugMode) {
      // Never include the API key or full request/response bodies here.
      debugPrint('[Jev] $message');
    }
  }

  void dispose() => _client.close();
}
