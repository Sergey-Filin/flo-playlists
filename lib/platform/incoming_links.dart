import 'dart:async';

import 'package:flo_playlists/data/flo_link.dart';
import 'package:flutter/foundation.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

/// Text shared into the app from other apps (Android share sheet etc).
abstract class IncomingLinks {
  /// Real implementation on Android and iOS, a silent no-op elsewhere.
  factory IncomingLinks.platform() {
    if (kIsWeb) return _NoIncomingLinks();
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
      case TargetPlatform.iOS:
        return _SharingIntentLinks(ReceiveSharingIntent.instance);
      case TargetPlatform.fuchsia:
      case TargetPlatform.linux:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
        return _NoIncomingLinks();
    }
  }

  /// No-op implementation for web, desktop and tests.
  factory IncomingLinks.none() = _NoIncomingLinks;

  /// Text the app was launched with, if any. Called once at startup.
  Future<String?> initialText();

  /// Texts shared while the app is running. One share (one batch of items
  /// from the plugin) produces at most one text.
  Stream<String> get texts;

  void dispose();
}

class _NoIncomingLinks implements IncomingLinks {
  @override
  Future<String?> initialText() async => null;

  @override
  Stream<String> get texts => const Stream.empty();

  @override
  void dispose() {}
}

/// Backed by receive_sharing_intent. Only text and url items are surfaced;
/// shared files, images and videos are ignored.
///
/// The plugin delivers one share as a list of items. An iOS Share Extension
/// often sends the page title and the link as separate items, so the whole
/// list is reduced to one text by [_textOfBatch].
class _SharingIntentLinks implements IncomingLinks {
  _SharingIntentLinks(this._plugin);

  final ReceiveSharingIntent _plugin;
  StreamSubscription<List<SharedMediaFile>>? _sub;
  late final StreamController<String> _controller =
      StreamController<String>.broadcast(
        onListen: _startListening,
        onCancel: _stopListening,
      );

  @override
  Future<String?> initialText() async {
    try {
      // Copy first: reset() may clear the list it handed out (the plugin's
      // own test mock does).
      final media = List.of(await _plugin.getInitialMedia());
      // Clear the stored intent so a later call (or hot restart) does not
      // replay the same share.
      await _plugin.reset();
      return _textOfBatch(media);
    } on Exception catch (e) {
      debugPrint('IncomingLinks.initialText failed: $e');
    }
    return null;
  }

  @override
  Stream<String> get texts => _controller.stream;

  void _startListening() {
    _sub ??= _plugin.getMediaStream().listen((media) {
      final text = _textOfBatch(media);
      if (text != null) _controller.add(text);
    }, onError: (Object e) => debugPrint('IncomingLinks stream error: $e'));
  }

  Future<void> _stopListening() async {
    await _sub?.cancel();
    _sub = null;
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    _sub = null;
    unawaited(_controller.close());
  }

  /// The first item text that holds a FLO link, otherwise all item texts
  /// joined by newlines, or null when the batch has no usable text.
  static String? _textOfBatch(List<SharedMediaFile> media) {
    final texts = <String>[];
    for (final item in media) {
      final text = _textOf(item);
      if (text == null) continue;
      if (FloLink.extract(text) != null) return text;
      texts.add(text);
    }
    return texts.isEmpty ? null : texts.join('\n');
  }

  static String? _textOf(SharedMediaFile item) {
    if (item.type != SharedMediaType.text && item.type != SharedMediaType.url) {
      return null;
    }
    // On Android the plugin also reports ACTION_VIEW links as url items, but
    // those already reach go_router via flutter_deeplinking_enabled; emitting
    // them here would navigate twice. On iOS url items come from the Share
    // Extension, so they are kept.
    if (item.type == SharedMediaType.url &&
        defaultTargetPlatform == TargetPlatform.android) {
      return null;
    }
    // Android puts EXTRA_TEXT / the VIEW url into path; iOS may carry the
    // post text in message instead.
    for (final candidate in [item.path, item.message]) {
      final trimmed = candidate?.trim();
      if (trimmed != null && trimmed.isNotEmpty) return trimmed;
    }
    return null;
  }
}
