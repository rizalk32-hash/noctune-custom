import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:music_player/models/server_song.dart';
import 'package:music_player/services/jellyfin_service.dart';
import 'package:music_player/services/music_server_service.dart';

void main() {
  group('header auth Jellyfin', () {
    test('login: Authorization MediaBrowser persis spesifikasi', () {
      expect(
        JellyfinService.authHeaderValue(),
        'MediaBrowser Client="Noctune", Device="Android", '
        'DeviceId="noctune-android", Version="1.0"',
      );
    });

    test('request setelah login: MediaBrowser Token', () {
      expect(
        JellyfinService.tokenHeaderValue('abc'),
        'MediaBrowser Token="abc"',
      );
    });
  });

  group('URL Jellyfin', () {
    test('normalisasi trailing slash', () {
      expect(
        JellyfinService.stripTrailingSlashes('http://127.0.0.1:8096///'),
        'http://127.0.0.1:8096',
      );
      expect(
        JellyfinService.loginUri('http://127.0.0.1:8096/').toString(),
        'http://127.0.0.1:8096/Users/AuthenticateByName',
      );
    });

    test('pencarian persis spesifikasi', () {
      final uri = JellyfinService.searchUri(
        'http://127.0.0.1:8096/',
        'user-1',
        'lagu saya',
      );
      expect(uri.path, '/Items');
      expect(uri.queryParameters['userId'], 'user-1');
      expect(uri.queryParameters['Recursive'], 'true');
      expect(uri.queryParameters['IncludeItemTypes'], 'Audio');
      expect(uri.queryParameters['SearchTerm'], 'lagu saya');
      expect(uri.queryParameters['Fields'], 'MediaStreams,Album,Artists');
      expect(uri.queryParameters['Limit'], '50');
    });

    test('stream static=true + api_key', () {
      expect(
        JellyfinService.streamUriFor(
          'http://127.0.0.1:8096',
          'item-9',
          'token-xyz',
        ).toString(),
        'http://127.0.0.1:8096/Audio/item-9/stream'
        '?static=true&api_key=token-xyz',
      );
    });

    test('cover maxWidth=500 quality=90', () {
      final uri = JellyfinService.coverUriFor(
        'http://127.0.0.1:8096/',
        'item-9',
        'token-xyz',
      );
      expect(uri.path, '/Items/item-9/Images/Primary');
      expect(uri.queryParameters['maxWidth'], '500');
      expect(uri.queryParameters['quality'], '90');
      expect(uri.queryParameters['api_key'], 'token-xyz');
    });
  });

  group('login Jellyfin', () {
    test('parse balasan login: AccessToken + User.Id', () {
      final parsed = JellyfinService.parseLoginResponse(
        jsonEncode(<String, dynamic>{
          'AccessToken': 'token-xyz',
          'User': <String, dynamic>{'Id': 'user-1', 'Name': 'Kunam'},
        }),
      );
      expect(parsed.accessToken, 'token-xyz');
      expect(parsed.userId, 'user-1');
    });

    test('balasan login tanpa token ditolak', () {
      expect(
        () => JellyfinService.parseLoginResponse('{"User":{"Id":"u"}}'),
        throwsA(isA<ServerException>()),
      );
      expect(
        () => JellyfinService.parseLoginResponse('bukan json'),
        throwsA(isA<ServerException>()),
      );
    });

    test('POST login: endpoint, header, body Username/Pw', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'AccessToken': 'token-xyz',
            'User': <String, dynamic>{'Id': 'user-1'},
          }),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      });
      final service = await JellyfinService.login(
        baseUrl: 'http://127.0.0.1:8096/',
        username: '  Kunam  ',
        password: ' rahasia ',
        client: client,
      );
      expect(service.baseUrl, 'http://127.0.0.1:8096');
      expect(service.accessToken, 'token-xyz');
      expect(service.userId, 'user-1');
      expect(captured.method, 'POST');
      expect(
        captured.url.toString(),
        'http://127.0.0.1:8096/Users/AuthenticateByName',
      );
      expect(captured.headers['content-type'], contains('application/json'));
      expect(captured.headers['accept'], 'application/json');
      expect(
        captured.headers['authorization'],
        'MediaBrowser Client="Noctune", Device="Android", '
        'DeviceId="noctune-android", Version="1.0"',
      );
      expect(
        captured.headers['x-emby-authorization'],
        'MediaBrowser Client="Noctune", Device="Android", '
        'DeviceId="noctune-android", Version="1.0"',
      );
      expect(
        jsonDecode(captured.body),
        <String, dynamic>{'Username': 'Kunam', 'Pw': ' rahasia '},
      );
    });

    test('error login menampilkan status + body asli, tanpa password',
        () async {
      final client = MockClient(
        (request) async => http.Response('Invalid user or password', 401),
      );
      await expectLater(
        JellyfinService.login(
          baseUrl: 'http://127.0.0.1:8096',
          username: 'Kunam',
          password: 'rahasia',
          client: client,
        ),
        throwsA(
          isA<ServerException>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('HTTP 401'),
              contains('Invalid user or password'),
              isNot(contains('rahasia')),
            ),
          ),
        ),
      );
    });

    test('body error yang memuat password disensor + dipotong', () {
      final message = JellyfinService.httpErrorMessage(
        'Login Jellyfin',
        500,
        'gagal untuk rahasia ${'x' * 500}',
        secrets: const <String>['rahasia'],
      );
      expect(message, contains('HTTP 500'));
      expect(message, isNot(contains('rahasia')));
      expect(message.length, lessThan(360));
    });
  });

  group('item + badge MediaStreams', () {
    test('FLAC 24bit/96kHz dari MediaStreams top-level', () {
      final song = JellyfinService.parseItemJson(<String, dynamic>{
        'Id': 'item-1',
        'Name': 'Lagu Hi-Res',
        'Album': 'Album A',
        'Artists': <String>['Artis A'],
        'RunTimeTicks': 1800000000,
        'MediaStreams': <Map<String, dynamic>>[
          <String, dynamic>{
            'Type': 'Audio',
            'Codec': 'flac',
            'SampleRate': 96000,
            'BitDepth': 24,
            'Channels': 2,
            'BitRate': 4608000,
          },
        ],
      });
      expect(song.title, 'Lagu Hi-Res');
      expect(song.artist, 'Artis A');
      expect(song.album, 'Album A');
      expect(song.duration, const Duration(minutes: 3));
      expect(song.codec, 'flac');
      expect(song.bitDepth, 24);
      expect(song.sampleRateHz, 96000);
      expect(song.channels, 2);
      expect(song.bitRateKbps, 4608);
      expect(song.sourceName, 'Jellyfin');
      expect(song.coverId, 'item-1');
      expect(song.qualityLabel, 'FLAC • 24bit/96kHz');
      expect(song.isHiRes, isTrue);
    });

    test('tanpa BitDepth/SampleRate: FLAC • Lossless, tidak mengarang', () {
      final song = JellyfinService.parseItemJson(<String, dynamic>{
        'Id': 'item-2',
        'Name': 'Lagu FLAC',
        'Artists': <String>['Artis B'],
        'MediaStreams': <Map<String, dynamic>>[
          <String, dynamic>{'Type': 'Audio', 'Codec': 'flac'},
        ],
      });
      expect(song.bitDepth, isNull);
      expect(song.sampleRateHz, isNull);
      expect(song.qualityLabel, 'FLAC • Lossless');
      expect(song.isHiRes, isFalse);
    });

    test('kualitas CD bukan hi-res', () {
      const song = ServerSong(
        id: 'x',
        title: 'CD',
        artist: 'A',
        album: 'B',
        codec: 'flac',
        bitDepth: 16,
        sampleRateHz: 44100,
      );
      expect(song.qualityLabel, 'FLAC • 16bit/44.1kHz');
      expect(song.isHiRes, isFalse);
    });

    test('fallback MediaSources lama tetap terbaca', () {
      final song = JellyfinService.parseItemJson(<String, dynamic>{
        'Id': 'item-3',
        'Name': 'Lagu Lama',
        'AlbumArtist': 'Artis C',
        'MediaSources': <Map<String, dynamic>>[
          <String, dynamic>{
            'Container': 'flac',
            'Bitrate': 1411200,
            'MediaStreams': <Map<String, dynamic>>[
              <String, dynamic>{
                'Type': 'Audio',
                'Codec': 'flac',
                'SampleRate': 48000,
                'BitDepth': 24,
                'Channels': 2,
              },
            ],
          },
        ],
      });
      expect(song.qualityLabel, 'FLAC • 24bit/48kHz');
      expect(song.channels, 2);
      expect(song.bitRateKbps, 1411);
    });

    test('MP3 memakai bitrate MediaStreams', () {
      final song = JellyfinService.parseItemJson(<String, dynamic>{
        'Id': 'item-4',
        'Name': 'Lagu MP3',
        'MediaStreams': <Map<String, dynamic>>[
          <String, dynamic>{
            'Type': 'Audio',
            'Codec': 'mp3',
            'BitRate': 320000,
            'Channels': 2,
          },
        ],
      });
      expect(song.qualityLabel, 'MP3 • 320 kbps');
    });

    test('QueueEntry membawa badge sumber + channel', () {
      final song = JellyfinService.parseItemJson(<String, dynamic>{
        'Id': 'item-5',
        'Name': 'Lagu',
        'MediaStreams': <Map<String, dynamic>>[
          <String, dynamic>{
            'Type': 'Audio',
            'Codec': 'flac',
            'SampleRate': 96000,
            'BitDepth': 24,
            'Channels': 2,
            'BitRate': 4608000,
          },
        ],
      });
      final entry = song.toQueueEntry(
        streamUri: Uri.parse('http://127.0.0.1:8096/Audio/item-5/stream'),
      );
      expect(entry.sourceLabel, 'Jellyfin');
      expect(entry.channels, 2);
      expect(entry.bitRateKbps, 4608);
      expect(entry.qualityLabel, 'FLAC • 24bit/96kHz');
    });
  });

  group('pencarian Jellyfin', () {
    test('GET /Items dengan X-Emby-Token, hasil terparse', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'Items': <Map<String, dynamic>>[
              <String, dynamic>{
                'Id': 'item-1',
                'Name': 'Hasil',
                'Artists': <String>['Artis'],
                'MediaStreams': <Map<String, dynamic>>[
                  <String, dynamic>{'Type': 'Audio', 'Codec': 'flac'},
                ],
              },
            ],
          }),
          200,
        );
      });
      final service = JellyfinService(
        baseUrl: 'http://127.0.0.1:8096/',
        accessToken: 'token-xyz',
        userId: 'user-1',
        client: client,
      );
      final results = await service.searchSongs('hasil');
      expect(results, hasLength(1));
      expect(results.first.qualityLabel, 'FLAC • Lossless');
      expect(captured.method, 'GET');
      expect(captured.url.path, '/Items');
      expect(captured.headers['x-emby-token'], 'token-xyz');
      expect(
        captured.headers['authorization'],
        'MediaBrowser Token="token-xyz"',
      );
    });

    test('401 pencarian: sesi kedaluwarsa, minta login ulang', () async {
      final client = MockClient(
        (request) async => http.Response('Unauthorized', 401),
      );
      final service = JellyfinService(
        baseUrl: 'http://127.0.0.1:8096',
        accessToken: 'token-lama',
        userId: 'user-1',
        client: client,
      );
      await expectLater(
        service.searchSongs('x'),
        throwsA(
          isA<ServerException>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('kedaluwarsa'),
              contains('login ulang'),
              isNot(contains('token-lama')),
            ),
          ),
        ),
      );
    });
  });

  group('daftar Semua Lagu Jellyfin (pagination v22)', () {
    Map<String, dynamic> pageJson(int start, int count, int total) {
      return <String, dynamic>{
        'Items': <Map<String, dynamic>>[
          for (var i = start; i < start + count; i++)
            <String, dynamic>{
              'Id': 'item-$i',
              'Name': 'Lagu ${i.toString().padLeft(3, '0')}',
              'Artists': <String>['Artis'],
              'MediaStreams': <Map<String, dynamic>>[
                <String, dynamic>{'Type': 'Audio', 'Codec': 'flac'},
              ],
            },
        ],
        'TotalRecordCount': total,
        'StartIndex': start,
      };
    }

    test('179 lagu: 2 halaman 100+79 terkumpul semua berurutan', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        final start =
            int.parse(request.url.queryParameters['StartIndex'] ?? '0');
        final count = start == 0 ? 100 : 79;
        return http.Response(jsonEncode(pageJson(start, count, 179)), 200);
      });
      final service = JellyfinService(
        baseUrl: 'http://127.0.0.1:8096',
        accessToken: 'token-xyz',
        userId: 'user-1',
        client: client,
      );
      final results = await service.searchSongs('');
      expect(results, hasLength(179));
      expect(results.first.id, 'item-0');
      expect(results[99].id, 'item-99');
      expect(results[100].id, 'item-100');
      expect(results.last.id, 'item-178');
      // Berhenti tepat di TotalRecordCount: hanya 2 request.
      expect(requests, hasLength(2));
      expect(requests[0].url.path, '/Items');
      expect(requests[0].url.queryParameters['StartIndex'], '0');
      expect(requests[1].url.queryParameters['StartIndex'], '100');
      for (final request in requests) {
        expect(request.url.queryParameters['Limit'], '100');
        expect(request.url.queryParameters['SortBy'], 'SortName');
        expect(request.url.queryParameters['SortOrder'], 'Ascending');
        expect(request.url.queryParameters.containsKey('SearchTerm'), isFalse);
        expect(request.headers['x-emby-token'], 'token-xyz');
        expect(
          request.headers['authorization'],
          'MediaBrowser Token="token-xyz"',
        );
      }
    });

    test('halaman kosong berhenti (tidak loop selamanya)', () async {
      var calls = 0;
      final client = MockClient((request) async {
        calls++;
        final start =
            int.parse(request.url.queryParameters['StartIndex'] ?? '0');
        if (start == 0) {
          return http.Response(jsonEncode(pageJson(0, 100, 179)), 200);
        }
        return http.Response(jsonEncode(pageJson(start, 0, 179)), 200);
      });
      final service = JellyfinService(
        baseUrl: 'http://127.0.0.1:8096',
        accessToken: 'token-xyz',
        userId: 'user-1',
        client: client,
      );
      final results = await service.searchSongs('   ');
      expect(results, hasLength(100));
      expect(calls, 2);
    });

    test('halaman tumpang tindih di-dedupe per Id', () async {
      final client = MockClient((request) async {
        final start =
            int.parse(request.url.queryParameters['StartIndex'] ?? '0');
        // Halaman kedua mengulang 10 item terakhir halaman pertama.
        final from = start == 0 ? 0 : 90;
        final count = start == 0 ? 100 : 89;
        return http.Response(jsonEncode(pageJson(from, count, 179)), 200);
      });
      final service = JellyfinService(
        baseUrl: 'http://127.0.0.1:8096',
        accessToken: 'token-xyz',
        userId: 'user-1',
        client: client,
      );
      final results = await service.searchSongs('');
      expect(results, hasLength(179));
      expect(results.map((song) => song.id).toSet(), hasLength(179));
    });
  });

  group('statistik Jellyfin', () {
    Map<String, dynamic> statItem(
      String id,
      String title,
      List<String> artists,
      int playCount,
    ) {
      return <String, dynamic>{
        'Id': id,
        'Name': title,
        'Album': 'Album $id',
        'Artists': artists,
        'MediaStreams': <Map<String, dynamic>>[
          <String, dynamic>{'Type': 'Audio', 'Codec': 'flac'},
        ],
        'UserData': <String, dynamic>{'PlayCount': playCount},
      };
    }

    test('parse PlayCount dari UserData, absen berarti null/0', () {
      final withCount = JellyfinService.parseItemJson(
        statItem('s1', 'Sering', <String>['Artis A'], 42),
      );
      expect(withCount.playCount, 42);
      expect(
        JellyfinService.parsePlayCount(
          statItem('s1', 'Sering', <String>['Artis A'], 42),
        ),
        42,
      );

      final without = JellyfinService.parseItemJson(<String, dynamic>{
        'Id': 's2',
        'Name': 'Biasa',
        'Artists': <String>['Artis B'],
      });
      expect(without.playCount, isNull);
      expect(
        JellyfinService.parsePlayCount(<String, dynamic>{'Id': 's2'}),
        0,
      );
    });

    test('agregasi artis: total PlayCount, seri urut nama, maks 5', () {
      final artists = JellyfinService.aggregateArtistPlayCounts(
        <Map<String, dynamic>>[
          statItem('1', 'A', <String>['Beta'], 10),
          statItem('2', 'B', <String>['Alpha', 'Beta'], 5),
          statItem('3', 'C', <String>['Alpha'], 7),
          statItem('4', 'D', <String>[], 3),
          <String, dynamic>{
            'Id': '5',
            'Name': 'E',
            'AlbumArtist': 'Gamma',
            'UserData': <String, dynamic>{'PlayCount': 12},
          },
          statItem('6', 'F', <String>['Delta'], 1),
          statItem('7', 'G', <String>['Epsilon'], 1),
          statItem('8', 'H', <String>['Zeta'], 1),
        ],
      );
      expect(
        artists.map((a) => (a.name, a.playCount)).toList(),
        <(String, int)>[
          ('Beta', 15),
          ('Alpha', 12),
          ('Gamma', 12),
          ('Delta', 1),
          ('Epsilon', 1),
        ],
      );
    });

    test('total dari TotalRecordCount, fallback jumlah Items', () {
      expect(
        JellyfinService.parseTotalRecordCount(<String, dynamic>{
          'Items': <dynamic>[],
          'TotalRecordCount': 179,
        }),
        179,
      );
      expect(
        JellyfinService.parseTotalRecordCount(<String, dynamic>{
          'Items': <Map<String, dynamic>>[
            <String, dynamic>{'Id': '1'},
            <String, dynamic>{'Id': '2'},
          ],
        }),
        2,
      );
    });

    test('fetchStatistics: endpoint PlayCount + total library', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        final params = request.url.queryParameters;
        if (params['SortBy'] == 'PlayCount') {
          final limit = int.parse(params['Limit'] ?? '0');
          final items = limit == 10
              ? <Map<String, dynamic>>[
                  statItem('top-1', 'Teratas', <String>['Artis A'], 30),
                  statItem('top-2', 'Kedua', <String>['Artis B'], 20),
                ]
              : <Map<String, dynamic>>[
                  statItem('top-1', 'Teratas', <String>['Artis A'], 30),
                  statItem('top-2', 'Kedua', <String>['Artis B'], 20),
                  statItem('top-3', 'Ketiga', <String>['Artis A'], 10),
                ];
          return http.Response(
            jsonEncode(<String, dynamic>{
              'Items': items,
              'TotalRecordCount': 179,
            }),
            200,
          );
        }
        final total = switch (params['IncludeItemTypes']) {
          'Audio' => 179,
          'MusicAlbum' => 25,
          'MusicArtist' => 12,
          _ => 0,
        };
        return http.Response(
          jsonEncode(<String, dynamic>{
            'Items': <dynamic>[],
            'TotalRecordCount': total,
          }),
          200,
        );
      });
      final service = JellyfinService(
        baseUrl: 'http://127.0.0.1:8096',
        accessToken: 'token-xyz',
        userId: 'user-1',
        client: client,
      );
      final stats = await service.fetchStatistics();

      expect(stats.topSongs.map((s) => s.title), <String>['Teratas', 'Kedua']);
      expect(stats.topSongs.first.playCount, 30);
      expect(
        stats.topArtists.map((a) => (a.name, a.playCount)).toList(),
        <(String, int)>[('Artis A', 40), ('Artis B', 20)],
      );
      expect(stats.totalSongs, 179);
      expect(stats.totalAlbums, 25);
      expect(stats.totalArtists, 12);
      expect(stats.artistSampleSize, 3);
      expect(stats.artistSampleIsPartial, isTrue);

      final topRequest = requests.first;
      expect(topRequest.url.path, '/Users/user-1/Items');
      expect(topRequest.url.queryParameters['SortBy'], 'PlayCount');
      expect(topRequest.url.queryParameters['SortOrder'], 'Descending');
      expect(topRequest.url.queryParameters['IncludeItemTypes'], 'Audio');
      expect(topRequest.url.queryParameters['Recursive'], 'true');
      expect(
        topRequest.url.queryParameters['Fields'],
        'MediaStreams,Album,Artists,UserData',
      );
      expect(topRequest.url.queryParameters['Limit'], '10');
      expect(requests[1].url.queryParameters['Limit'], '200');
      expect(
        requests.skip(2).map((r) => r.url.queryParameters['Limit']),
        everyElement('0'),
      );
      for (final request in requests) {
        expect(request.headers['x-emby-token'], 'token-xyz');
        expect(
          request.headers['authorization'],
          'MediaBrowser Token="token-xyz"',
        );
      }
    });
  });
}
