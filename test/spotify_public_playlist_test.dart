import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:music_player/services/spotify_import_service.dart';

const _embedHtml = '''
<html><head><title>Embed</title></head><body>
<script id="__NEXT_DATA__" type="application/json">
{"props": {"pageProps": {"state": {"data": {"entity": {"name": "Jepun", "trackList": [{"title": "Lagu Satu", "subtitle": "Artis A", "duration": 213000, "uri": "spotify:track:abc123"}, {"title": "Lagu Dua", "subtitle": "Artis B, Artis C", "duration": 180000, "uri": "spotify:track:def456"}, {"title": "", "subtitle": "Tanpa Judul"}]}}}}}}
</script></body></html>
''';

void main() {
  group('extractPlaylistId', () {
    test('URL biasa dengan query', () {
      expect(
        SpotifyImportService.extractPlaylistId(
          'https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M?si=x',
        ),
        '37i9dQZF1DXcBWIGoYBM5M',
      );
    });
    test('URL locale intl', () {
      expect(
        SpotifyImportService.extractPlaylistId(
          'https://open.spotify.com/intl-id/playlist/37i9dQZF1DXcBWIGoYBM5M',
        ),
        '37i9dQZF1DXcBWIGoYBM5M',
      );
    });
    test('URI spotify:playlist', () {
      expect(
        SpotifyImportService.extractPlaylistId(
          'spotify:playlist:37i9dQZF1DXcBWIGoYBM5M',
        ),
        '37i9dQZF1DXcBWIGoYBM5M',
      );
    });
    test('invalid', () {
      expect(SpotifyImportService.extractPlaylistId('bukan url'), isNull);
      expect(SpotifyImportService.extractPlaylistId(''), isNull);
    });
  });

  test('parse __NEXT_DATA__ embed: nama, urutan, artis, durasi', () {
    final data = SpotifyImportService.parseEmbedHtml(_embedHtml);
    expect(data, isNotNull);
    expect(data!.name, 'Jepun');
    expect(data.tracks.length, 2);
    expect(data.tracks[0].title, 'Lagu Satu');
    expect(data.tracks[0].artist, 'Artis A');
    expect(data.tracks[0].durationMs, 213000);
    expect(data.tracks[0].spotifyId, 'abc123');
    expect(data.tracks[1].artist, 'Artis B, Artis C');
  });

  test('struktur __NEXT_DATA__ berubah: entity dicari rekursif', () {
    const html = '<script id="__NEXT_DATA__" type="application/json">'
        '{"x":{"y":[{"name":"Acak","trackList":'
        '[{"title":"T","subtitle":"A\u00a0B","duration":1000}]}]}}'
        '</script>';
    final data = SpotifyImportService.parseEmbedHtml(html);
    expect(data, isNotNull);
    expect(data!.name, 'Acak');
    expect(data.tracks.single.artist, 'A B');
  });

  test('fallback og:title + tautan track', () {
    const html = '''
<html><head>
<meta property="og:title" content="Playlist Cadangan">
</head><body>
<a href="https://open.spotify.com/track/xyz789">Judul X · Artis X</a>
<a href="/intl-id/track/xyz789">Judul X · Artis X</a>
<a href="/track/uvw111">Judul Y</a>
</body></html>
''';
    final data = SpotifyImportService.parseEmbedHtml(html);
    expect(data, isNotNull);
    expect(data!.name, 'Playlist Cadangan');
    expect(data.tracks.length, 2);
    expect(data.tracks[0].title, 'Judul X');
    expect(data.tracks[0].artist, 'Artis X');
    expect(data.tracks[1].title, 'Judul Y');
  });

  test('HTML tanpa lagu -> null', () {
    expect(
      SpotifyImportService.parseEmbedHtml('<html><body>kosong</body></html>'),
      isNull,
    );
  });

  test('fetchPublicPlaylist memakai embed tanpa kredensial', () async {
    Uri? seen;
    final service = SpotifyImportService(
      client: MockClient((request) async {
        seen = request.url;
        expect(request.headers['User-Agent'], contains('Mozilla'));
        return http.Response(_embedHtml, 200);
      }),
    );
    final data = await service.fetchPublicPlaylist(
      'https://open.spotify.com/intl-id/playlist/37i9dQZF1DXcBWIGoYBM5M?si=1',
    );
    expect(seen.toString(),
        'https://open.spotify.com/embed/playlist/37i9dQZF1DXcBWIGoYBM5M');
    expect(data.tracks.length, 2);
  });

  test('fetchPublicPlaylist 404 -> error jujur', () async {
    final service = SpotifyImportService(
      client: MockClient((_) async => http.Response('nope', 404)),
    );
    await expectLater(
      service.fetchPublicPlaylist('spotify:playlist:37i9dQZF1DXcBWIGoYBM5M'),
      throwsA(isA<SpotifyImportException>()),
    );
  });

  test('fetchPublicPlaylist gagal total menyarankan CSV', () async {
    final service = SpotifyImportService(
      client: MockClient((_) async => http.Response('<html></html>', 200)),
    );
    try {
      await service.fetchPublicPlaylist(
        'https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M',
      );
      fail('harusnya throw');
    } on SpotifyImportException catch (e) {
      expect(e.message, contains('Exportify'));
    }
  });

  test('fixture JSON valid', () {
    expect(jsonDecode('{"a":1}'), isA<Map<String, dynamic>>());
  });
}
