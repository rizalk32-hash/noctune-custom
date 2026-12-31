import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/models/imported_playlist.dart';
import 'package:music_player/models/stream_station.dart';
import 'package:music_player/services/backup_restore.dart';

SavedImportedPlaylist playlist(String id, String name) => SavedImportedPlaylist(
  id: id,
  name: name,
  createdAtMs: 1,
  entries: const <SavedPlaylistEntry>[],
  missing: const <ImportedTrack>[ImportedTrack(title: 'Lagu', artist: 'Artis')],
);

StreamStation station(String name, String url) =>
    StreamStation(name: name, url: url, qualityLabel: 'Stream', isCustom: true);

void main() {
  group('BackupRestore.merge', () {
    test('restore ke instalasi kosong memulihkan semuanya', () {
      final result = BackupRestore.merge(
        existingFavoriteIds: const <int>{},
        existingPlaylists: const <SavedImportedPlaylist>[],
        existingStations: const <StreamStation>[],
        backup: <String, dynamic>{
          'favoriteSongIds': <int>[3, 1, 3],
          'importedPlaylists': <Map<String, dynamic>>[
            playlist('a', 'Playlist A').toJson(),
            playlist('b', 'Playlist B').toJson(),
          ],
          'customStations': <Map<String, dynamic>>[
            station('Radio Saya', 'https://example.com/stream').toJson(),
          ],
        },
      );

      expect(result.favoriteIds, <int>{1, 3});
      expect(result.importedPlaylists.map((p) => p.id), <String>['a', 'b']);
      expect(result.importedPlaylists.first.missing.single.title, 'Lagu');
      expect(result.customStations.single.url, 'https://example.com/stream');
      expect(result.restoredFavoriteCount, 2);
      expect(result.restoredPlaylistCount, 2);
      expect(result.restoredStationCount, 1);
    });

    test('merge: favorit digabung, playlist cadangan menang per id, '
        'stasiun digabung per url', () {
      final result = BackupRestore.merge(
        existingFavoriteIds: const <int>{1, 2},
        existingPlaylists: <SavedImportedPlaylist>[
          playlist('a', 'Versi Lama'),
          playlist('c', 'Tetap Ada'),
        ],
        existingStations: <StreamStation>[
          station('Nama Lama', 'https://example.com/stream'),
          station('Lain', 'https://example.com/lain'),
        ],
        backup: <String, dynamic>{
          'favoriteSongIds': <int>[2, 5],
          'importedPlaylists': <Map<String, dynamic>>[
            playlist('a', 'Versi Cadangan').toJson(),
          ],
          'customStations': <Map<String, dynamic>>[
            station('Nama Cadangan', 'https://example.com/stream').toJson(),
            station('Baru', 'https://example.com/baru').toJson(),
          ],
        },
      );

      expect(result.favoriteIds, <int>{1, 2, 5});
      // Playlist cadangan di depan, yang lama tanpa padanan tetap ada.
      expect(result.importedPlaylists.map((p) => p.id), <String>['a', 'c']);
      expect(result.importedPlaylists.first.name, 'Versi Cadangan');
      // Stasiun URL sama diganti di posisi yang sama, baru di akhir.
      expect(result.customStations.map((s) => s.name), <String>[
        'Nama Cadangan',
        'Lain',
        'Baru',
      ]);
    });

    test('cadangan lama tanpa customStations tetap bisa diimpor', () {
      final result = BackupRestore.merge(
        existingFavoriteIds: const <int>{},
        existingPlaylists: const <SavedImportedPlaylist>[],
        existingStations: <StreamStation>[
          station('Tetap', 'https://example.com/tetap'),
        ],
        backup: <String, dynamic>{
          'version': 5,
          'settings': <String, dynamic>{'theme': 'emerald'},
          'favoriteSongIds': <int>[7],
          'importedPlaylists': <Map<String, dynamic>>[
            playlist('a', 'Playlist A').toJson(),
          ],
        },
      );

      expect(result.favoriteIds, <int>{7});
      expect(result.importedPlaylists.single.id, 'a');
      expect(result.customStations.single.name, 'Tetap');
      expect(result.restoredStationCount, 0);
    });

    test('field hilang/rusak tidak menggagalkan impor', () {
      final result = BackupRestore.merge(
        existingFavoriteIds: const <int>{9},
        existingPlaylists: const <SavedImportedPlaylist>[],
        existingStations: const <StreamStation>[],
        backup: <String, dynamic>{
          'favoriteSongIds': <Object?>['4', 5.0, 'bukan-angka', null, true],
          'importedPlaylists': <Object?>[
            'bukan-map',
            <String, dynamic>{'name': 'Tanpa ID'},
            <String, dynamic>{'id': 123, 'name': 'ID rusak'},
            playlist('ok', 'Playlist OK').toJson(),
          ],
          'customStations': 'bukan-list',
        },
      );

      expect(result.favoriteIds, <int>{4, 5, 9});
      expect(result.importedPlaylists.single.id, 'ok');
      expect(result.customStations, isEmpty);
      expect(result.restoredFavoriteCount, 2);
      expect(result.restoredPlaylistCount, 1);
      expect(result.restoredStationCount, 0);
    });

    test('cadangan kosong tidak menghapus data yang ada', () {
      final result = BackupRestore.merge(
        existingFavoriteIds: const <int>{1},
        existingPlaylists: <SavedImportedPlaylist>[playlist('a', 'A')],
        existingStations: <StreamStation>[
          station('S', 'https://example.com/s'),
        ],
        backup: const <String, dynamic>{},
      );

      expect(result.favoriteIds, <int>{1});
      expect(result.importedPlaylists.single.id, 'a');
      expect(result.customStations.single.name, 'S');
      expect(result.restoredFavoriteCount, 0);
      expect(result.restoredPlaylistCount, 0);
      expect(result.restoredStationCount, 0);
    });

    test('id playlist / url stasiun ganda di cadangan: terakhir menang', () {
      final result = BackupRestore.merge(
        existingFavoriteIds: const <int>{},
        existingPlaylists: const <SavedImportedPlaylist>[],
        existingStations: const <StreamStation>[],
        backup: <String, dynamic>{
          'importedPlaylists': <Map<String, dynamic>>[
            playlist('a', 'Pertama').toJson(),
            playlist('a', 'Terakhir').toJson(),
          ],
          'customStations': <Map<String, dynamic>>[
            station('Pertama', 'https://example.com/s').toJson(),
            station('Terakhir', 'https://example.com/s').toJson(),
            station('Tanpa URL', '').toJson(),
          ],
        },
      );

      expect(result.importedPlaylists.single.name, 'Terakhir');
      expect(result.customStations.single.name, 'Terakhir');
      expect(result.restoredPlaylistCount, 1);
      expect(result.restoredStationCount, 1);
    });
  });
}
