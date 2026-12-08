import 'dart:async';

import 'package:flo_playlists/data/flo_api.dart';
import 'package:flo_playlists/data/flo_link.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _timeout = Duration(milliseconds: 50);
const _chart = FloLink(FloLinkKind.chart, '3550');

final Uri _url = Uri.parse('https://www.music-flo.com/api/x');

/// How the mock server answers one attempt.
typedef _Attempt = Future<http.StreamedResponse> Function(
  http.BaseRequest request,
);

Future<http.StreamedResponse> _ok(http.BaseRequest _) async =>
    http.StreamedResponse(Stream.value('ok'.codeUnits), 200);

Future<http.StreamedResponse> _hang(http.BaseRequest _) =>
    Completer<http.StreamedResponse>().future;

/// Headers come at once, then the body stalls after a few bytes.
Future<http.StreamedResponse> _hangBody(http.BaseRequest _) async {
  final body = StreamController<List<int>>()..add('{"co'.codeUnits);
  return http.StreamedResponse(body.stream, 200);
}

void main() {
  group('retryingClient', () {
    late List<http.BaseRequest> requests;

    http.Client client(List<_Attempt> attempts) {
      requests = [];
      return FloApi.retryingClient(
        MockClient.streaming((request, body) {
          requests.add(request);
          return attempts.removeAt(0)(request);
        }),
        timeout: _timeout,
        delay: (_) => Duration.zero,
      );
    }

    test('a hung first attempt times out and is retried', () async {
      final c = client([_hang, _ok]);
      final res = await c.get(_url);
      expect(res.statusCode, 200);
      expect(res.body, 'ok');
      expect(requests, hasLength(2));
    });

    test('the timed-out attempt gets its abort trigger fired', () async {
      final c = client([_hang, _ok]);
      await c.get(_url);
      final first = requests.first;
      expect(first, isA<http.Abortable>());
      final trigger = (first as http.Abortable).abortTrigger!;
      await expectLater(trigger, completes);
      // The successful attempt is never aborted.
      var secondAborted = false;
      unawaited(
        (requests.last as http.Abortable).abortTrigger!.then(
          (_) => secondAborted = true,
        ),
      );
      await Future<void>.delayed(_timeout * 2);
      expect(secondAborted, isFalse);
    });

    test('each attempt has its own budget', () async {
      // Two attempts that each take 70% of the timeout: with one shared
      // budget the second would be cut off.
      Future<http.StreamedResponse> slow503(http.BaseRequest _) async {
        await Future<void>.delayed(_timeout * 0.7);
        return http.StreamedResponse(const Stream.empty(), 503);
      }

      Future<http.StreamedResponse> slowOk(http.BaseRequest r) async {
        await Future<void>.delayed(_timeout * 0.7);
        return await _ok(r);
      }

      final c = client([slow503, slowOk]);
      final res = await c.get(_url);
      expect(res.statusCode, 200);
      expect(requests, hasLength(2));
    });

    test('three hung attempts end in a TimeoutException', () async {
      final c = client([_hang, _hang, _hang]);
      await expectLater(c.get(_url), throwsA(isA<TimeoutException>()));
      expect(requests, hasLength(3));
    });

    test('a body that hangs after the headers is retried', () async {
      final c = client([_hangBody, _ok]);
      final res = await c.get(_url);
      expect(res.statusCode, 200);
      expect(res.body, 'ok');
      expect(requests, hasLength(2));
      // The hung attempt was aborted so its connection can go.
      await expectLater(
        (requests.first as http.Abortable).abortTrigger,
        completes,
      );
    });

    test('three hung bodies end in a TimeoutException', () async {
      final c = client([_hangBody, _hangBody, _hangBody]);
      await expectLater(c.get(_url), throwsA(isA<TimeoutException>()));
      expect(requests, hasLength(3));
    });

    test('a caller abort during the body is not retried', () async {
      requests = [];
      final abort = Completer<void>();
      final c = FloApi.retryingClient(
        MockClient.streaming((request, _) async {
          requests.add(request);
          final body = StreamController<List<int>>();
          // Like IOClient: an abort ends the body with an abort error.
          unawaited(
            (request as http.Abortable).abortTrigger!.then((_) {
              body.addError(http.RequestAbortedException(request.url));
              return body.close();
            }),
          );
          body.add('{"co'.codeUnits);
          return http.StreamedResponse(body.stream, 200);
        }),
        timeout: const Duration(seconds: 10),
        delay: (_) => Duration.zero,
      );
      final future = c.send(
        http.AbortableRequest('GET', _url, abortTrigger: abort.future),
      );
      await Future<void>.delayed(Duration.zero);
      abort.complete();
      await expectLater(future, throwsA(isA<http.RequestAbortedException>()));
      expect(requests, hasLength(1));
    });
  });

  group('AttemptTimeoutClient', () {
    test('a body that stalls after the headers times out', () async {
      final body = StreamController<List<int>>();
      addTearDown(body.close);
      final c = AttemptTimeoutClient(
        MockClient.streaming(
          (_, _) async => http.StreamedResponse(body.stream, 200),
        ),
        _timeout,
      );
      body.add('{"co'.codeUnits);
      await expectLater(c.get(_url), throwsA(isA<TimeoutException>()));
    });

    test('a caller abort is forwarded and stays an abort', () async {
      final abort = Completer<void>();
      final c = AttemptTimeoutClient(
        MockClient.streaming((request, _) async {
          await (request as http.Abortable).abortTrigger;
          throw http.RequestAbortedException(request.url);
        }),
        const Duration(seconds: 10),
      );
      final future = c.send(
        http.AbortableRequest('GET', _url, abortTrigger: abort.future),
      );
      abort.complete();
      await expectLater(future, throwsA(isA<http.RequestAbortedException>()));
    });

    test('a fast response passes through untouched', () async {
      final c = AttemptTimeoutClient(
        MockClient((req) async {
          expect(req.headers['Accept'], 'application/json');
          return http.Response('hello', 201, headers: {'x-a': 'b'});
        }),
        _timeout,
      );
      final res = await c.get(_url, headers: {'Accept': 'application/json'});
      expect(res.statusCode, 201);
      expect(res.body, 'hello');
      expect(res.headers['x-a'], 'b');
    });
  });

  test('FloApi maps a timed-out attempt to FloErrorKind.timeout', () async {
    final api = FloApi(
      timeout: _timeout,
      client: MockClient.streaming((_, _) => _hang(http.Request('GET', _url))),
    );
    await expectLater(
      api.fetch(_chart),
      throwsA(
        isA<FloException>().having((e) => e.kind, 'kind', FloErrorKind.timeout),
      ),
    );
  });
}
