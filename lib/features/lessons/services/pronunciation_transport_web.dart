import 'dart:async';
import 'dart:js_interop';

@JS('fetch')
external JSPromise<_Response> _fetch(String url, _RequestOptions options);

extension type _Response._(JSObject _) implements JSObject {
  external int get status;
  external JSPromise<JSString> text();
}

extension type _RequestOptions._(JSObject _) implements JSObject {
  external factory _RequestOptions({
    required String method,
    String? body,
    JSObject? headers,
    required JSObject signal,
  });
}

@JS('AbortController')
extension type _AbortController._(JSObject _) implements JSObject {
  external factory _AbortController();
  external JSObject get signal;
  external void abort();
}

class PronunciationTransport {
  final _pending = <_AbortController>{};
  bool _disposed = false;

  Future<(int, String)> send(Uri uri, String? body) async {
    if (_disposed) {
      throw StateError('This pronunciation check has been closed.');
    }
    final controller = _AbortController();
    _pending.add(controller);
    var timedOut = false;
    final timer = Timer(const Duration(seconds: 90), () {
      timedOut = true;
      controller.abort();
    });
    try {
      // Browsers supply the Content-Length header.
      final options = body == null
          ? _RequestOptions(method: 'GET', signal: controller.signal)
          : _RequestOptions(
              method: 'POST',
              body: body,
              headers: {'Content-Type': 'application/json'}.jsify() as JSObject,
              signal: controller.signal,
            );
      final response = await _fetch(uri.toString(), options).toDart;
      return (response.status, (await response.text().toDart).toDart);
    } catch (_) {
      throw StateError(
        timedOut
            ? 'The pronunciation check timed out. Retry this recording to recover its result.'
            : 'Could not connect to the pronunciation service. Start it on this computer and retry.',
      );
    } finally {
      timer.cancel();
      _pending.remove(controller);
    }
  }

  void dispose() {
    _disposed = true;
    for (final request in _pending) {
      request.abort();
    }
    _pending.clear();
  }
}
