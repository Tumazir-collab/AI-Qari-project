import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'pronunciation_transport_io.dart'
    if (dart.library.js_interop) 'pronunciation_transport_web.dart';

class LocalPronunciationService {
  LocalPronunciationService({
    Uri? endpoint,
    SupabaseClient? client,
    bool? hosted,
  }) : _endpoint = endpoint ?? Uri.parse('http://127.0.0.1:8765'),
       _client = client,
       isHosted = hosted ?? (endpoint == null && hostedEnabled);
  static const hostedEnabled = bool.fromEnvironment(
    'QAIDA_MODEL_HOSTED',
    defaultValue: true,
  );
  static const enabled = bool.fromEnvironment('QAIDA_PRONUNCIATION_CHECK');
  static const comparisonEnabled = bool.fromEnvironment(
    'QAIDA_MODEL_COMPARISON',
  );
  final _transport = PronunciationTransport();
  final Uri _endpoint;
  final SupabaseClient? _client;
  final bool isHosted;

  Future<Map<String, dynamic>> _request(
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    if (isHosted) {
      final client = _client ?? Supabase.instance.client;
      if (client.auth.currentSession == null) {
        throw StateError('Sign in to check your pronunciation.');
      }
      try {
        final response = await client.functions
            .invoke(
              'model-pronunciation',
              body: {'action': path.substring(1), ...?body},
            )
            .timeout(const Duration(seconds: 125));
        return Map<String, dynamic>.from(response.data as Map);
      } on FunctionException catch (error) {
        final details = error.details;
        throw StateError(
          details is Map && details['error'] is String
              ? details['error'] as String
              : 'The pronunciation check could not finish. Retry this recording.',
        );
      } on TimeoutException {
        throw StateError(
          'The model is taking longer to start. Retry this recording.',
        );
      }
    }
    final (status, text) = await _transport.send(
      _endpoint.resolve(path),
      body == null ? null : jsonEncode(body),
    );
    final data = Map<String, dynamic>.from(jsonDecode(text) as Map);
    if (status != 200) {
      throw StateError(
        data['error'] as String? ?? 'The pronunciation check could not finish.',
      );
    }
    return data;
  }

  Future<Map<String, dynamic>> health() => _request('/health');
  Future<Map<String, dynamic>> assess({
    required String attemptId,
    required String itemId,
    required Uint8List audio,
    bool compareZipformer = false,
  }) => _request('/assess', {
    'attempt_id': attemptId,
    'item_id': itemId,
    'audio_base64': base64Encode(audio),
    if (compareZipformer) 'compare_zipformer': true,
  });
  Future<void> review(String attemptId, String verdict) async {
    await _request('/review', {
      'attempt_id': attemptId,
      'tester_verdict': verdict,
    });
  }

  void dispose() => _transport.dispose();
}
