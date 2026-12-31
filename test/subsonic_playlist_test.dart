import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:music_player/services/music_server_service.dart';
import 'package:music_player/services/subsonic_service.dart';

void main() {
  SubsonicService serviceWith(
    Future<http.Response> Function(http.Request) handler,
  ) {
    return SubsonicService(
      baseUrl: 'http://127.0.0.1:4533',
      username: 'kunam',
      password: 'rahasia',
      client: MockClient(handler),
    );
  }

  group('Playlist Server Subsonic (v26)', () {
    test(
        'getPlaylists: endpoint, auth c=Noctune, parse id/nama/'
        'songCount/coverArt', () async {
      late Uri requested;
      final service = serviceWith((request) async {
        requested = request.url;
        return http.Response(
          jsonEncode({
            'subsonic-response': {
              'status': 'ok',
              'version': '1.16.1',
              'playlists': {
                'playlist': [
                  {
                    'id': 'pl-1',
                    'name': 'Jepun',
                    'songCount': 25,
                    'coverArt': 'pl-1',
                  },
                  {'id': 2, 'name': 'Santai', 'songCount': '3'},
                ],
              },
            },
          }),
          200,
        );
      });

      final playlists = await service.fetchPlaylists();

      expect(requested.path, '/rest/getPlaylists.view');
      expect(requested.queryParameters['u'], 'kunam');
      expect(requested.queryParameters['v'], '1.16.1');
      expect(requested.queryParameters['c'], 'Noctune');
      expect(requested.queryParameters['f'], 'json');
      expect(requested.queryParameters['t'], isNotEmpty);
      expect(requested.queryParameters['s'], isNotEmpty);
      expect(playlists, hasLength(2));
      expect(playlists.first.id, 'pl-1');
      expect(playlists.first.name, 'Jepun');
      expect(playlists.first.songCount, 25);
      expect(playlists.first.coverId, 'pl-1');
      expect(playlists.first.subtitle, '25 lagu');
      expect(playlists[1].id, '2');
      expect(playlists[1].songCount, 3);
      expect(playlists[1].coverId, isNull);
    });

    test('getPlaylists: satu playlist sebagai objek, bukan array', () async {
      final service = serviceWith((request) async {
        return http.Response(
          jsonEncode({
            'subsonic-response': {
              'status': 'ok',
              'playlists': {
                'playlist': {'id': 'pl-9', 'name': 'Satu', 'songCount': 1},
              },
            },
          }),
          200,
        );
      });
      final playlists = await service.fetchPlaylists();
      expect(playlists.single.name, 'Satu');
    });

    test('getPlaylists: tidak ada playlist -> daftar kosong', () async {
      final service = serviceWith((request) async {
        return http.Response(
          jsonEncode({
            'subsonic-response': {'status': 'ok', 'playlists': {}},
          }),
          200,
        );
      });
      expect(await service.fetchPlaylists(), isEmpty);
    });

    test('getPlaylist: parse entry jadi lagu server urut', () async {
      late Uri requested;
      final service = serviceWith((request) async {
        requested = request.url;
        return http.Response(
          jsonEncode({
            'subsonic-response': {
              'status': 'ok',
              'playlist': {
                'id': 'pl-1',
                'name': 'Jepun',
                'songCount': 2,
                'entry': [
                  {
                    'id': 'song-1',
                    'title': 'Lagu Satu',
                    'artist': 'Artis A',
                    'album': 'Album A',
                    'duration': 214,
                    'suffix': 'flac',
                    'bitRate': 1411,
                    'coverArt': 'al-1',
                  },
                  {
                    'id': 'song-2',
                    'title': 'Lagu Dua',
                    'artist': 'Artis B',
                    'album': 'Album B',
                    'suffix': 'mp3',
                    'bitRate': 320,
                  },
                ],
              },
            },
          }),
          200,
        );
      });

      final songs = await service.fetchPlaylistSongs('pl-1');

      expect(requested.path, '/rest/getPlaylist.view');
      expect(requested.queryParameters['id'], 'pl-1');
      expect(songs, hasLength(2));
      expect(songs.first.title, 'Lagu Satu');
      expect(songs.first.qualityLabel, 'FLAC • Lossless');
      expect(songs.first.duration, const Duration(seconds: 214));
      expect(songs[1].qualityLabel, 'MP3 • 320 kbps');
      // Stream memakai stream.view + format raw (file asli).
      final stream = service.streamUri(songs.first);
      expect(stream.path, '/rest/stream.view');
      expect(stream.queryParameters['id'], 'song-1');
      expect(stream.queryParameters['format'], 'raw');
    });

    test('cover playlist: getCoverArt dengan auth, null tanpa cover', () async {
      final service = serviceWith((request) async => http.Response('{}', 200));
      final playlists = await serviceWith((request) async {
        return http.Response(
          jsonEncode({
            'subsonic-response': {
              'status': 'ok',
              'playlists': {
                'playlist': [
                  {'id': 'pl-1', 'name': 'Ada Cover', 'coverArt': 'pl-1'},
                  {'id': 'pl-2', 'name': 'Tanpa Cover'},
                ],
              },
            },
          }),
          200,
        );
      }).fetchPlaylists();

      final cover = service.playlistCoverUri(playlists.first);
      expect(cover, isNotNull);
      expect(cover!.path, '/rest/getCoverArt.view');
      expect(cover.queryParameters['id'], 'pl-1');
      expect(cover.queryParameters['c'], 'Noctune');
      expect(service.playlistCoverUri(playlists[1]), isNull);
    });

    test('error server diteruskan sebagai ServerException', () async {
      final service = serviceWith((request) async {
        return http.Response(
          jsonEncode({
            'subsonic-response': {
              'status': 'failed',
              'error': {'code': 40, 'message': 'Wrong username or password'},
            },
          }),
          200,
        );
      });
      await expectLater(
        service.fetchPlaylists(),
        throwsA(
          isA<ServerException>().having(
            (e) => e.message,
            'message',
            contains('Wrong username or password'),
          ),
        ),
      );
    });
  });
}
