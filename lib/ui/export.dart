import 'dart:convert';

import 'package:flo_playlists/data/models.dart';
import 'package:flo_playlists/l10n/app_localizations.dart';
import 'package:flo_playlists/ui/common.dart';
import 'package:flo_playlists/ui/playlist_view_model.dart';
import 'package:flo_playlists/ui/strings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Export formats for a track list. Every format numbers tracks by their
/// place in the original list ([PositionedTrack.position] + 1), so a
/// filtered or sorted chart keeps its ranks.
class PlaylistExport {
  PlaylistExport._();

  /// "Name", the FLO web link, a blank line, then "1. Artist - Title".
  static String plainText(Playlist playlist, List<PositionedTrack> tracks) {
    final b = StringBuffer()
      ..writeln(playlist.name)
      ..writeln(playlist.link.webUrl)
      ..writeln();
    for (final t in tracks) {
      b.writeln('${t.position + 1}. ${_artistTitle(t.track)}');
    }
    return b.toString().trimRight();
  }

  /// A heading with the link and a table: number, title, artist, album,
  /// duration. A table keeps chart numbers that a Markdown ordered list
  /// would renumber.
  static String markdown(
    Playlist playlist,
    List<PositionedTrack> tracks,
    AppLocalizations l10n,
  ) {
    final b = StringBuffer()
      ..writeln('## ${_md(playlist.name)}')
      ..writeln()
      ..writeln(playlist.link.webUrl)
      ..writeln()
      ..writeln(
        '| # | ${_md(l10n.sortTitle)} | ${_md(l10n.trackArtist)} '
        '| ${_md(l10n.trackAlbum)} | ${_md(l10n.trackDuration)} |',
      )
      ..writeln('|--:|---|---|---|--:|');
    for (final t in tracks) {
      final track = t.track;
      b.writeln(
        '| ${t.position + 1} | ${_md(track.title)} | ${_md(track.artist)} '
        '| ${_md(track.album)} | ${_duration(track)} |',
      );
    }
    return b.toString().trimRight();
  }

  /// RFC 4180 CSV with CRLF line ends and a localized header row.
  /// See [csvBytes] for the file encoding.
  static String csv(List<PositionedTrack> tracks, AppLocalizations l10n) {
    final rows = <List<String>>[
      [
        '#',
        l10n.sortTitle,
        l10n.trackArtist,
        l10n.trackAlbum,
        l10n.trackDuration,
      ],
      for (final t in tracks)
        [
          '${t.position + 1}',
          t.track.title,
          t.track.artist,
          t.track.album,
          _duration(t.track),
        ],
    ];
    return '${rows.map((r) => r.map(csvField).join(',')).join('\r\n')}\r\n';
  }

  /// UTF-8 with a byte order mark: without it Excel opens the file in the
  /// system code page and Korean titles turn into garbage.
  static Uint8List csvBytes(String csv) =>
      Uint8List.fromList(utf8.encode('\uFEFF$csv'));

  /// Quotes a field that holds a quote, comma or line break, doubling the
  /// quotes inside. A field starting with =, +, - or @ (or a tab or CR)
  /// gets a leading apostrophe so spreadsheets don't run it as a formula.
  @visibleForTesting
  static String csvField(String value) {
    var v = value;
    if (v.isNotEmpty && '=+-@\t\r'.contains(v[0])) v = "'$v";
    if (v.contains(RegExp('[",\r\n]'))) {
      return '"${v.replaceAll('"', '""')}"';
    }
    return v;
  }

  /// Playlist name without characters that file systems reject, at most 80
  /// code points, or "flo-chart-3550" when nothing is left.
  static String fileName(Playlist playlist) {
    var name = playlist.name
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F\x7F]'), '_')
        .trim();
    // Hidden files on Unix, trailing dots are dropped on Windows.
    name = name.replaceAll(RegExp(r'^\.+|\.+$'), '').trim();
    // Cut by code points, so an emoji's surrogate pair is never split.
    if (name.runes.length > 80) {
      name = String.fromCharCodes(name.runes.take(80)).trim();
    }
    if (name.isEmpty) {
      name = 'flo-${playlist.link.kind.name}-${playlist.link.id}';
    }
    return '$name.csv';
  }

  static String _artistTitle(Track t) =>
      t.artist.trim().isEmpty ? t.title : '${t.artist} - ${t.title}';

  static String _duration(Track t) =>
      t.duration == null ? '' : formatTrackDuration(t.duration!);

  // Escapes Markdown inline syntax and the table cell separator, and keeps
  // a cell on one line.
  static String _md(String s) => s
      .replaceAll(RegExp(r'[\r\n]+'), ' ')
      .replaceAllMapped(RegExp(r'[\\`*_{}\[\]<>()#+!|~]'), (m) => '\\${m[0]}');
}

enum ExportAction { copyText, copyMarkdown, csv, share }

/// Signature of [SharePlus.share], replaceable in tests.
typedef ShareCallback = Future<ShareResult> Function(ShareParams params);

/// App bar menu that exports [tracks] of [playlist]: copy as text or
/// Markdown, save as CSV (share sheet on mobile and desktop, a download on
/// web browsers without file sharing, the clipboard on Linux) or share as
/// text.
class ExportMenuButton extends StatelessWidget {
  const ExportMenuButton({
    super.key,
    required this.playlist,
    required this.tracks,
    @visibleForTesting this.share,
  });

  final Playlist playlist;

  /// The tracks to export, usually what the list shows right now.
  final List<PositionedTrack> tracks;

  /// Defaults to [SharePlus.share].
  final ShareCallback? share;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopupMenuButton<ExportAction>(
      tooltip: l10n.exportTooltip,
      icon: const Icon(Icons.ios_share_rounded),
      enabled: tracks.isNotEmpty,
      onSelected: (action) => _run(context, action),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: ExportAction.copyText,
          child: ListTile(
            leading: const Icon(Icons.content_copy_rounded),
            title: Text(l10n.exportCopyText),
          ),
        ),
        PopupMenuItem(
          value: ExportAction.copyMarkdown,
          child: ListTile(
            leading: const Icon(Icons.code_rounded),
            title: Text(l10n.exportCopyMarkdown),
          ),
        ),
        PopupMenuItem(
          value: ExportAction.csv,
          child: ListTile(
            leading: const Icon(Icons.table_view_rounded),
            title: Text(l10n.exportCsv),
          ),
        ),
        PopupMenuItem(
          value: ExportAction.share,
          child: ListTile(
            leading: const Icon(Icons.share_rounded),
            title: Text(l10n.exportShare),
          ),
        ),
      ],
    );
  }

  Future<void> _run(BuildContext context, ExportAction action) async {
    final l10n = context.l10n;
    final origin = _origin(context);
    final shareFn = share ?? SharePlus.instance.share;
    String? message;
    try {
      switch (action) {
        case ExportAction.copyText:
          await Clipboard.setData(
            ClipboardData(text: PlaylistExport.plainText(playlist, tracks)),
          );
          message = l10n.exportCopied;
        case ExportAction.copyMarkdown:
          await Clipboard.setData(
            ClipboardData(
              text: PlaylistExport.markdown(playlist, tracks, l10n),
            ),
          );
          message = l10n.exportCopied;
        case ExportAction.csv:
          final csv = PlaylistExport.csv(tracks, l10n);
          if (!canShareFiles) {
            await Clipboard.setData(ClipboardData(text: csv));
            message = l10n.exportCsvCopied;
            break;
          }
          final name = PlaylistExport.fileName(playlist);
          final bytes = PlaylistExport.csvBytes(csv);
          final result = await shareFn(
            ShareParams(
              files: [XFile.fromData(bytes, mimeType: 'text/csv', name: name)],
              fileNameOverrides: [name],
              subject: playlist.name,
              sharePositionOrigin: origin,
            ),
          );
          // The web download fallback reports "unavailable" after saving.
          if (result.status != ShareResultStatus.dismissed) {
            message = l10n.exportSaved;
          }
        case ExportAction.share:
          await shareFn(
            ShareParams(
              text: PlaylistExport.plainText(playlist, tracks),
              subject: playlist.name,
              sharePositionOrigin: origin,
            ),
          );
      }
    } on Object {
      message = l10n.exportFailed;
    }
    if (message != null && context.mounted) showSnack(context, message);
  }

  /// False on Linux desktop, where share_plus throws UnimplementedError
  /// for files, so Save as CSV copies the CSV text to the clipboard there.
  /// Web builds share or download files on any OS.
  @visibleForTesting
  static bool get canShareFiles =>
      kIsWeb || defaultTargetPlatform != TargetPlatform.linux;

  // iPad and macOS anchor the share popover to this rectangle.
  static Rect? _origin(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }
}
