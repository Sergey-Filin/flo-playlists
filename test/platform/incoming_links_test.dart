import 'dart:async';

import 'package:flo_playlists/data/flo_link.dart';
import 'package:flo_playlists/platform/incoming_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

const _url = 'https://www.music-flo.com/detail/channel/51438';
const _channel = FloLink(FloLinkKind.channel, '51438');

SharedMediaFile _text(String text) =>
    SharedMediaFile(path: text, type: SharedMediaType.text);

SharedMediaFile _urlItem(String url) =>
    SharedMediaFile(path: url, type: SharedMediaType.url);

IncomingLinks _links({
  List<SharedMediaFile> initial = const [],
  Stream<List<SharedMediaFile>> stream = const Stream.empty(),
}) {
  ReceiveSharingIntent.setMockValues(
    initialMedia: initial,
    mediaStream: stream,
  );
  return IncomingLinks.platform();
}

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  group('iOS', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.iOS);

    // PROBE A: launch share with a title item and a separate url item.
    test('initial text+url batch keeps the link', () async {
      final links = _links(initial: [_text('Weekly top 100'), _urlItem(_url)]);
      final text = await links.initialText();
      expect(text, isNotNull);
      expect(FloLink.extract(text!), _channel);
      links.dispose();
    });

    // PROBE B: the same pair while running must be one event, not a
    // "no link" text followed by the link.
    test('stream text+url batch is one event with the link', () async {
      final controller = StreamController<List<SharedMediaFile>>();
      final links = _links(stream: controller.stream);
      final received = <String>[];
      final sub = links.texts.listen(received.add);

      controller.add([_text('Weekly top 100'), _urlItem(_url)]);
      await pumpEventQueue();

      expect(received, hasLength(1));
      expect(FloLink.extract(received.single), _channel);
      await sub.cancel();
      await controller.close();
      links.dispose();
    });

    test('url item before text item still wins', () async {
      final links = _links(initial: [_urlItem(_url), _text('Weekly top 100')]);
      expect(FloLink.extract((await links.initialText())!), _channel);
      links.dispose();
    });

    test('batch without a link yields joined texts once', () async {
      final controller = StreamController<List<SharedMediaFile>>();
      final links = _links(stream: controller.stream);
      final received = <String>[];
      final sub = links.texts.listen(received.add);

      controller.add([_text('hello'), _urlItem('https://example.com/x')]);
      await pumpEventQueue();

      expect(received, ['hello\nhttps://example.com/x']);
      await sub.cancel();
      await controller.close();
      links.dispose();
    });

    test('batch with only files yields nothing', () async {
      final links = _links(
        initial: [
          SharedMediaFile(path: '/tmp/a.jpg', type: SharedMediaType.image),
        ],
      );
      expect(await links.initialText(), isNull);
      links.dispose();
    });
  });

  group('Android', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);

    test('VIEW url items are ignored', () async {
      final links = _links(initial: [_urlItem(_url)]);
      expect(await links.initialText(), isNull);
      links.dispose();
    });

    test('SEND text with a link is kept', () async {
      final links = _links(initial: [_text('Listen: $_url')]);
      expect(FloLink.extract((await links.initialText())!), _channel);
      links.dispose();
    });
  });
}
