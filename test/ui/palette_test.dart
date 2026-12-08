import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flo_playlists/ui/playlist_page.dart';
import 'package:flutter/painting.dart' as painting;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

// The page decodes the cover with this width (see _coverDecodeWidth in
// playlist_page.dart); the expected scheme uses the same provider shape.
const _decodeWidth = 600;

/// Solid [color] square encoded as PNG. Needs real async (runAsync).
Future<Uint8List> _png(Color color) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
      .drawRect(const Rect.fromLTWH(0, 0, 32, 32), Paint()..color = color);
  final image = await recorder.endRecording().toImage(32, 32);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// Minimal HttpClient for NetworkImage: every GET answers [status] with
/// [body]. Members NetworkImage doesn't touch fall through to noSuchMethod.
class _FakeHttpClient implements HttpClient {
  _FakeHttpClient(this.status, this.body);

  final int status;
  final Uint8List body;
  final requested = <Uri>[];

  @override
  bool autoUncompress = false;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    requested.add(url);
    return _FakeRequest(_FakeResponse(status, body));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRequest implements HttpClientRequest {
  _FakeRequest(this.response);

  final _FakeResponse response;

  @override
  final HttpHeaders headers = _FakeHeaders();

  @override
  Future<HttpClientResponse> close() async => response;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHeaders implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeResponse extends Stream<List<int>> implements HttpClientResponse {
  _FakeResponse(this.statusCode, this.body);

  @override
  final int statusCode;
  final Uint8List body;

  @override
  int get contentLength => body.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.value(body).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Scheme the page should end up with for [bytes] at [brightness].
Future<ColorScheme> _expectedScheme(Uint8List bytes, Brightness brightness) =>
    ColorScheme.fromImageProvider(
      provider: ResizeImage(MemoryImage(bytes), width: _decodeWidth),
      brightness: brightness,
    );

ColorScheme _pageScheme(WidgetTester tester) =>
    Theme.of(tester.element(find.text('FLO chart'))).colorScheme;

/// App scheme above the page, i.e. without the cover palette.
ColorScheme _appScheme(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(PlaylistPage))).colorScheme;

/// Image decode and palette extraction run on real async, so alternate
/// real waits with frames until [done] or the attempts run out.
Future<void> _waitFor(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 40 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  // Let AnimatedTheme finish its transition.
  await settle(tester);
}

void main() {
  late _FakeHttpClient client;

  setUp(() {
    painting.imageCache
      ..clear()
      ..clearLiveImages();
  });

  // The binding checks painting debug variables before tearDown runs, so
  // each test body resets the provider itself.
  void coverTest(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(name, (tester) async {
        try {
          await body(tester);
        } finally {
          painting.debugNetworkImageHttpClientProvider = null;
        }
      });

  Future<Uint8List> serveCover(WidgetTester tester, {int status = 200}) async {
    final bytes = (await tester.runAsync(() => _png(const Color(0xFF1B8A2E))))!;
    client = _FakeHttpClient(status, bytes);
    painting.debugNetworkImageHttpClientProvider = () => client;
    return bytes;
  }

  coverTest('page takes its palette from the cover', (tester) async {
    final bytes = await serveCover(tester);
    final expected = (await tester.runAsync(
      () => _expectedScheme(bytes, Brightness.light),
    ))!;

    await pumpApp(
      tester,
      repository: FakeRepository(),
      defaultRoute: '/detail/chart/3550',
    );
    await _waitFor(
      tester,
      () => _pageScheme(tester).primary == expected.primary,
    );

    expect(client.requested, contains(Uri.parse(samplePlaylist().coverUrl!)));
    expect(_pageScheme(tester).brightness, Brightness.light);
    expect(_pageScheme(tester).primary, expected.primary);
    expect(_pageScheme(tester).primary, isNot(_appScheme(tester).primary));
  });

  coverTest('switching to dark drops the light palette and builds a dark '
      'one from the cover', (tester) async {
    final bytes = await serveCover(tester);
    final (light, dark) = (await tester.runAsync(
      () async => (
        await _expectedScheme(bytes, Brightness.light),
        await _expectedScheme(bytes, Brightness.dark),
      ),
    ))!;
    expect(dark.primary, isNot(light.primary));

    await pumpApp(
      tester,
      repository: FakeRepository(),
      defaultRoute: '/detail/chart/3550',
    );
    await _waitFor(tester, () => _pageScheme(tester).primary == light.primary);
    expect(_pageScheme(tester).primary, light.primary);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    // Walk through the app theme transition frame by frame: once the page
    // sees the dark theme, the light cover palette must never be its target,
    // not even before the dark palette is ready. (The page's own
    // AnimatedTheme still lerps from the old colors; that is the transition,
    // so only its target is checked.)
    var sawDark = false;
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      final animated = tester.widget<AnimatedTheme>(
        find
            .ancestor(
              of: find.text('FLO chart'),
              matching: find.byType(AnimatedTheme),
            )
            .first,
      );
      final appBrightness = Theme.of(tester.element(find.byType(PlaylistPage)))
          .brightness;
      if (appBrightness != Brightness.dark) continue;
      sawDark = true;
      expect(animated.data.colorScheme.primary, isNot(light.primary));
      expect(animated.data.colorScheme.brightness, Brightness.dark);
    }
    expect(sawDark, isTrue);

    await _waitFor(tester, () => _pageScheme(tester).primary == dark.primary);
    expect(_pageScheme(tester).brightness, Brightness.dark);
    expect(_pageScheme(tester).primary, dark.primary);
    expect(_pageScheme(tester).primary, isNot(_appScheme(tester).primary));
  });

  coverTest('cover that fails to load keeps the app palette', (tester) async {
    await serveCover(tester, status: 404);
    await pumpApp(
      tester,
      repository: FakeRepository(),
      defaultRoute: '/detail/chart/3550',
    );
    await _waitFor(tester, () => false);

    expect(client.requested, isNotEmpty);
    expect(_pageScheme(tester), _appScheme(tester));
  });
}
