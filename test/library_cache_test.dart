import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/models/scan_settings.dart';
import 'package:music_player/models/song_item.dart';
import 'package:music_player/services/library_cache_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

SongItem song(int id, String title) => SongItem(
      id: id,
      title: title,
      artist: 'Artis $id',
      album: 'Album $id',
      path: '/storage/emulated/0/Music/$title.flac',
      extension: 'flac',
      durationMs: 200000,
      sizeBytes: 30000000,
      dateAdded: 1700000000,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Cache perpustakaan lokal (v24)', () {
    test('round-trip lagu utuh', () {
      const settings = ScanSettings();
      final songs = <SongItem>[song(1, 'Satu'), song(2, 'Dua')];
      final decoded = LibraryCacheService.decode(
        LibraryCacheService.encode(songs, settings),
        settings,
      );
      expect(decoded, isNotNull);
      expect(decoded!.length, 2);
      expect(decoded.first.title, 'Satu');
      expect(decoded.first.artist, 'Artis 1');
      expect(decoded.first.qualityLabel, 'FLAC • Lossless');
      expect(decoded.last.path, '/storage/emulated/0/Music/Dua.flac');
    });

    test('cache ditolak bila pengaturan scan berubah', () {
      const settings = ScanSettings();
      final raw = LibraryCacheService.encode(
        <SongItem>[song(1, 'Satu')],
        settings,
      );
      const folderSettings = ScanSettings(mode: ScanMode.folders);
      expect(LibraryCacheService.decode(raw, folderSettings), isNull);
      const filtered = ScanSettings(
        filter: ScanFilter(minDurationSeconds: 60),
      );
      expect(LibraryCacheService.decode(raw, filtered), isNull);
    });

    test('cache rusak/kosong menghasilkan null, bukan crash', () {
      const settings = ScanSettings();
      expect(LibraryCacheService.decode(null, settings), isNull);
      expect(LibraryCacheService.decode('', settings), isNull);
      expect(LibraryCacheService.decode('bukan json', settings), isNull);
      expect(LibraryCacheService.decode('[]', settings), isNull);
    });

    test('simpan lalu muat lewat SharedPreferences', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final cache = LibraryCacheService();
      const settings = ScanSettings();
      expect(await cache.load(settings), isNull);
      await cache.save(<SongItem>[song(7, 'Tujuh')], settings);
      final loaded = await cache.load(settings);
      expect(loaded, isNotNull);
      expect(loaded!.single.title, 'Tujuh');
    });
  });
}
