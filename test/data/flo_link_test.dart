import 'package:flo_playlists/data/flo_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const chart = FloLink(FloLinkKind.chart, '3550');
  const channel = FloLink(FloLinkKind.channel, '51438');

  group('FloLink.tryParse', () {
    test('accepts http, https and no scheme', () {
      expect(
        FloLink.tryParse('https://www.music-flo.com/detail/chart/3550'),
        chart,
      );
      expect(
        FloLink.tryParse('http://www.music-flo.com/detail/chart/3550'),
        chart,
      );
      expect(
        FloLink.tryParse('HTTPS://www.music-flo.com/detail/chart/3550'),
        chart,
      );
      expect(FloLink.tryParse('music-flo.com/detail/chart/3550'), chart);
      expect(FloLink.tryParse('  music-flo.com/detail/chart/3550/ '), chart);
    });

    test('accepts the apex domain and any subdomain', () {
      expect(
        FloLink.tryParse('https://music-flo.com/detail/chart/3550'),
        chart,
      );
      expect(
        FloLink.tryParse('https://m.music-flo.com/detail/chart/3550'),
        chart,
      );
      expect(
        FloLink.tryParse('https://a.b.music-flo.com/detail/chart/3550'),
        chart,
      );
      expect(
        FloLink.tryParse('https://WWW.Music-Flo.COM/detail/chart/3550'),
        chart,
      );
    });

    test('path is case-insensitive, trailing slash optional', () {
      expect(
        FloLink.tryParse('https://www.music-flo.com/Detail/CHART/3550'),
        chart,
      );
      expect(
        FloLink.tryParse('https://www.music-flo.com/detail/chart/3550/'),
        chart,
      );
      expect(
        FloLink.tryParse('www.music-flo.com/DETAIL/Channel/51438'),
        channel,
      );
    });

    test('allows query and fragment', () {
      expect(
        FloLink.tryParse('https://m.music-flo.com/detail/chart/3550?x=1#top'),
        chart,
      );
      expect(FloLink.tryParse('music-flo.com/detail/chart/3550/?a=b'), chart);
      expect(FloLink.tryParse('music-flo.com/detail/channel/51438#x'), channel);
    });

    test('rejects other schemes, ports, hosts, kinds and ids', () {
      for (final input in [
        '',
        '   ',
        'hello',
        'ftp://www.music-flo.com/detail/chart/3550',
        'javascript://music-flo.com/detail/chart/3550',
        'https://www.music-flo.com:8080/detail/chart/3550',
        'https://www.music-flo.com:443/detail/chart/3550',
        'music-flo.com:8080/detail/chart/3550',
        'https://user@music-flo.com/detail/chart/3550',
        'https://music-flo.com@evil.com/detail/chart/3550',
        'https://evil.com/detail/chart/3550',
        'https://evilmusic-flo.com/detail/chart/3550',
        'https://music-flo.com.evil.com/detail/chart/3550',
        'https://www.music-flo.com/detail/album/123',
        'https://www.music-flo.com/detail/chart/abc',
        'https://www.music-flo.com/detail/chart/35a50',
        'https://www.music-flo.com/detail/chart/',
        'https://www.music-flo.com/detail/chart/3550/extra',
        'https://www.music-flo.com/x/detail/chart/3550',
        'https://www.music-flo.com/detail/chart/3550 trailing',
      ]) {
        expect(FloLink.tryParse(input), isNull, reason: input);
      }
    });
  });

  group('FloLink.extract', () {
    test('finds a link inside share text', () {
      expect(
        FloLink.extract(
          'FLO 국내 발라드 차트 https://www.music-flo.com/detail/chart/3550',
        ),
        chart,
      );
    });

    test('finds a link across newlines', () {
      expect(
        FloLink.extract(
          '국내 발라드 차트\nFLO에서 들어보세요\nhttps://www.music-flo.com/detail/chart/3550\n',
        ),
        chart,
      );
    });

    test('finds a bare link without scheme', () {
      expect(FloLink.extract('music-flo.com/detail/chart/3550'), chart);
      expect(
        FloLink.extract('look: music-flo.com/detail/channel/51438 nice'),
        channel,
      );
    });

    test('ignores trailing punctuation and glued text', () {
      expect(
        FloLink.extract('see https://www.music-flo.com/detail/chart/3550.'),
        chart,
      );
      expect(
        FloLink.extract('(https://www.music-flo.com/detail/chart/3550)'),
        chart,
      );
      expect(
        FloLink.extract('https://www.music-flo.com/detail/chart/3550에서 듣기'),
        chart,
      );
    });

    test('finds a link with a scheme glued to a colon', () {
      expect(
        FloLink.extract('FLO:https://www.music-flo.com/detail/chart/3550'),
        chart,
      );
      expect(
        FloLink.extract('차트:https://www.music-flo.com/detail/chart/3550'),
        chart,
      );
      expect(
        FloLink.extract('채널:http://music-flo.com/detail/channel/51438 듣기'),
        channel,
      );
    });

    test('a scheme glued to a letter or digit is not a link start', () {
      for (final input in [
        'xhttps://www.music-flo.com/detail/chart/3550',
        '1https://www.music-flo.com/detail/chart/3550',
        'FLO:ftp://www.music-flo.com/detail/chart/3550',
        'FLO:https://evilmusic-flo.com/detail/chart/3550',
        'FLO:https://music-flo.com.evil.com/detail/chart/3550',
      ]) {
        expect(FloLink.extract(input), isNull, reason: input);
      }
    });

    test('a link nested inside another URL is not a link start', () {
      for (final input in [
        'https://evil.com/?u=https://music-flo.com/detail/chart/1',
        'https://evil.com/r/https://music-flo.com/detail/chart/1',
        'https://evil.com/?a=1&https://music-flo.com/detail/chart/1',
        'https://evil.com/?u=https%3Ahttps://music-flo.com/detail/chart/1',
        'https://evil.com/#https://music-flo.com/detail/chart/1',
        'https://evil.com/?u=music-flo.com/detail/chart/1',
        'https://evil.com/?a=1&music-flo.com/detail/chart/1',
        'https://evil.com/x,https://music-flo.com/detail/chart/1',
        'https://evil.com/x;https://music-flo.com/detail/chart/1',
        'https://evil.com/?u=x!https://music-flo.com/detail/chart/1',
        "https://evil.com/'https://music-flo.com/detail/chart/1",
        'https://evil.com/x,music-flo.com/detail/chart/1',
        'https://evil.com/#x;music-flo.com/detail/chart/1',
      ]) {
        expect(FloLink.extract(input), isNull, reason: input);
      }
    });

    test('a delimiter in plain text still allows a link start', () {
      for (final input in [
        'FLO,https://www.music-flo.com/detail/chart/3550',
        '차트;https://www.music-flo.com/detail/chart/3550',
        'see https://evil.com/x and https://www.music-flo.com/detail/chart/3550',
      ]) {
        expect(FloLink.extract(input), chart, reason: input);
      }
    });

    test('returns the first supported link', () {
      expect(
        FloLink.extract(
          'https://evil.com/detail/chart/1 '
          'https://www.music-flo.com/detail/album/9 '
          'https://www.music-flo.com/detail/channel/51438 '
          'https://www.music-flo.com/detail/chart/3550',
        ),
        channel,
      );
    });

    test('falls back to tryParse on the whole text', () {
      expect(
        FloLink.extract('  https://music-flo.com/detail/chart/3550  '),
        chart,
      );
    });

    test('returns null when no supported link is present', () {
      for (final input in [
        '',
        'no links here',
        'ftp://www.music-flo.com/detail/chart/3550',
        'https://www.music-flo.com:8080/detail/chart/3550',
        'https://evil.com/detail/chart/3550',
        'https://evilmusic-flo.com/detail/chart/3550',
        'https://music-flo.com.evil.com/detail/chart/3550',
        'share https://www.music-flo.com/detail/album/123',
        'share https://www.music-flo.com/detail/chart/abc',
      ]) {
        expect(FloLink.extract(input), isNull, reason: input);
      }
    });
  });

  group('FloLink.appPath and fromAppPath', () {
    test('appPath', () {
      expect(chart.appPath, '/detail/chart/3550');
      expect(channel.appPath, '/detail/channel/51438');
    });

    test('fromAppPath parses router params', () {
      expect(FloLink.fromAppPath('chart', '3550'), chart);
      expect(FloLink.fromAppPath('CHANNEL', '51438'), channel);
      expect(FloLink.fromAppPath('Chart', '3550'), chart);
    });

    test('fromAppPath rejects unknown kinds and non-digit ids', () {
      expect(FloLink.fromAppPath('album', '3550'), isNull);
      expect(FloLink.fromAppPath('', '3550'), isNull);
      expect(FloLink.fromAppPath('chart', ''), isNull);
      expect(FloLink.fromAppPath('chart', 'abc'), isNull);
      expect(FloLink.fromAppPath('chart', '35 50'), isNull);
      expect(FloLink.fromAppPath('chart', '-1'), isNull);
    });

    test('leading zeros in the id normalize to one link', () {
      final padded = FloLink.fromAppPath('chart', '03550')!;
      expect(padded, chart);
      expect(padded.id, '3550');
      expect(padded.appPath, '/detail/chart/3550');
      expect(padded.hashCode, chart.hashCode);
      expect(FloLink.fromAppPath('channel', '0051438'), channel);
      expect(FloLink.fromAppPath('chart', '0')!.id, '0');
      expect(FloLink.fromAppPath('chart', '000')!.id, '0');
      expect(
        FloLink.tryParse('https://www.music-flo.com/detail/chart/003550'),
        chart,
      );
      expect(
        FloLink.extract('see music-flo.com/detail/channel/051438 now'),
        channel,
      );
      expect(
        FloLink.tryParse('https://www.music-flo.com/detail/chart/03550')!.webUrl
            .toString(),
        'https://www.music-flo.com/detail/chart/3550',
      );
    });

    test('appPath round-trips through fromAppPath', () {
      for (final link in [chart, channel]) {
        final parts = link.appPath.split('/');
        expect(FloLink.fromAppPath(parts[2], parts[3]), link);
      }
    });
  });

  group('FloLink value semantics', () {
    test('webUrl, equality and hashCode', () {
      expect(
        chart.webUrl.toString(),
        'https://www.music-flo.com/detail/chart/3550',
      );
      expect(FloLink.tryParse('music-flo.com/detail/chart/3550'), chart);
      expect(const FloLink(FloLinkKind.chart, '3550').hashCode, chart.hashCode);
      expect(chart == channel, isFalse);
    });
  });
}
