import 'dart:async';
import 'dart:convert';
import 'dart:io';

class PronunciationTransport {
  final _client = HttpClient();

  Future<(int, String)> send(Uri uri, String? body) async {
    try {
      final request = await _client
          .openUrl(body == null ? 'GET' : 'POST', uri)
          .timeout(const Duration(seconds: 8));
      if (body != null) {
        final bytes = utf8.encode(body);
        request.headers.contentType = ContentType.json;
        request.contentLength = bytes.length;
        request.add(bytes);
      }
      final response = await request.close().timeout(
        const Duration(seconds: 90),
      );
      final text = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 10));
      return (response.statusCode, text);
    } on SocketException {
      throw StateError(
        'Could not connect to the pronunciation service. Start it on this computer and retry.',
      );
    } on TimeoutException {
      throw StateError(
        'The pronunciation check timed out. Retry this recording to recover its result.',
      );
    }
  }

  void dispose() => _client.close(force: true);
}
