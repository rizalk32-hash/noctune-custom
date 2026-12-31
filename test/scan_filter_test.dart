import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/l10n/app_strings.dart';
import 'package:music_player/models/scan_settings.dart';
import 'package:music_player/models/song_item.dart';
import 'package:music_player/services/folder_scan_service.dart';
import 'package:music_player/state/settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

SongItem folderSong(String uri, {String? folderUri}) => SongItem(
      id: stableSongIdForUri(uri),
      title: 'Lagu',
      artist: 'Artis',
      album: 'Album',
      path: uri,
      extension: 'flac',
      contentUri: uri,
      folderUri: folderUri,
    );

void main() {
  group('ScanFilter format', () {
    test('default semua format tercentang, semua durasi', () {
      const filter = ScanFilter();
      expect(filter.formats, ScanFormat.values.toSet());
      expect(filter.minDurationSeconds, 0);
      for (final ext in <String>[
        'flac',
        'wav',
        'mp3',
        'aac',
        'm4a',
        'ogg',
        'oga',
        'opus',
      ]) {
        expect(filter.accepts(ext, 1000), isTrue, reason: ext);
      }
      expect(filter.accepts('txt', 1000), isFalse);
      expect(filter.accepts('', 1000), isFalse);
    });

    test('format yang dimatikan tersaring, kelompok AAC/M4A & OGG/Opus', () {
      const filter = ScanFilter(
        formats: <ScanFormat>{ScanFormat.flac, ScanFormat.aacM4a},
      );
      expect(filter.accepts('flac', 60000), isTrue);
      expect(filter.accepts('aac', 60000), isTrue);
      expect(filter.accepts('m4a', 60000), isTrue);
      expect(filter.accepts('mp3', 60000), isFalse);
      expect(filter.accepts('ogg', 60000), isFalse);
      expect(filter.accepts('opus', 60000), isFalse);
      expect(filter.accepts('wav', 60000), isFalse);
      // Ekstensi tidak peka huruf besar/kecil.
      expect(filter.accepts('FLAC', 60000), isTrue);
    });

    test('tidak ada format dipilih = tidak ada yang lolos', () {
      const filter = ScanFilter(formats: <ScanFormat>{});
      expect(filter.accepts('flac', 60000), isFalse);
      expect(filter.acceptedExtensions, isEmpty);
    });
  });

  group('ScanFilter durasi minimal', () {
    test('>30 detik: tepat 30 detik tersaring, di atasnya lolos', () {
      const filter = ScanFilter(minDurationSeconds: 30);
      expect(filter.accepts('mp3', 5000), isFalse);
      expect(filter.accepts('mp3', 30000), isFalse);
      expect(filter.accepts('mp3', 30001), isTrue);
      expect(filter.accepts('mp3', null), isFalse);
      expect(filter.accepts('mp3', 0), isFalse);
    });

    test('pilihan menit menyaring rekaman pendek', () {
      for (final entry in <int, int>{
        60: 45000,
        120: 90000,
        180: 150000,
        300: 240000,
      }.entries) {
        final filter = ScanFilter(minDurationSeconds: entry.key);
        expect(filter.accepts('flac', entry.value), isFalse);
        expect(
          filter.accepts('flac', entry.key * 1000 + 1),
          isTrue,
        );
      }
    });

    test('semua durasi menerima durasi tak diketahui', () {
      const filter = ScanFilter();
      expect(filter.accepts('flac', null), isTrue);
      expect(filter.accepts('flac', 0), isTrue);
    });
  });

  group('ScanSettings JSON', () {
    test('round-trip mode, folder, filter', () {
      const settings = ScanSettings(
        mode: ScanMode.folders,
        folders: <ScanFolder>[
          ScanFolder(uri: 'content://tree/Music', name: 'Music'),
          ScanFolder(uri: 'content://tree/FLAC', name: 'FLAC'),
        ],
        filter: ScanFilter(
          formats: <ScanFormat>{ScanFormat.flac, ScanFormat.oggOpus},
          minDurationSeconds: 60,
        ),
      );
      final restored = ScanSettings.fromJson(settings.toJson());
      expect(restored, settings);
      expect(restored.folders.map((f) => f.name), <String>['Music', 'FLAC']);
    });

    test('parse defensif: folder rusak/ganda dilewati, durasi dibulatkan', () {
      final restored = ScanSettings.fromJson(<String, dynamic>{
        'mode': 'folders',
        'folders': <Object?>[
          <String, dynamic>{'uri': 'content://tree/A', 'name': 'A'},
          <String, dynamic>{'uri': 'content://tree/A', 'name': 'A lagi'},
          <String, dynamic>{'name': 'Tanpa URI'},
          'bukan-map',
          <String, dynamic>{'uri': 'content://tree/B'},
        ],
        'filter': <String, dynamic>{
          'formats': <String>['flac', 'tidak-ada', 'mp3'],
          'minDurationSeconds': 90,
        },
      });
      expect(restored.mode, ScanMode.folders);
      expect(restored.folders.length, 2);
      expect(restored.folders.last.name, 'Folder');
      expect(
        restored.filter.formats,
        <ScanFormat>{ScanFormat.flac, ScanFormat.mp3},
      );
      // 90 bukan pilihan UI: turun ke pilihan terdekat di bawahnya.
      expect(restored.filter.minDurationSeconds, 60);
    });

    test('field hilang = default semua audio/semua format', () {
      final restored = ScanSettings.fromJson(const <String, dynamic>{});
      expect(restored.mode, ScanMode.all);
      expect(restored.folders, isEmpty);
      expect(restored.filter, const ScanFilter());
    });
  });

  group('lagu folder', () {
    test('dedupe antar folder berdasarkan URI dokumen', () {
      final songs = <SongItem>[
        folderSong('content://doc/1', folderUri: 'content://tree/A'),
        folderSong('content://doc/2', folderUri: 'content://tree/A'),
        folderSong('content://doc/1', folderUri: 'content://tree/B'),
      ];
      final deduped = FolderScanService.dedupeSongs(songs);
      expect(deduped.length, 2);
      expect(deduped.first.folderUri, 'content://tree/A');
    });

    test('fromFolderMap: metadata nyata, badge jujur, URI content', () {
      final song = SongItem.fromFolderMap(<dynamic, dynamic>{
        'uri': 'content://com.android.externalstorage.documents/tree/'
            'primary%3AMusic/document/primary%3AMusic%2Fhi.flac',
        'folderUri': 'content://tree/Music',
        'name': 'hi.flac',
        'title': 'Hi Res Song',
        'artist': 'Artis',
        'album': 'Album',
        'extension': 'flac',
        'durationMs': 200000,
        'sizeBytes': 30000000,
        'lastModifiedMs': 1700000000000,
        'bitrateKbps': 2800,
        'sampleRateHz': 96000,
        'bitDepth': 24,
      });
      expect(song.isFolderSong, isTrue);
      expect(song.qualityLabel, 'Hi-Res Lossless 24bit 96kHz');
      expect(song.toQueueEntry().uri.scheme, 'content');
      expect(song.toQueueEntry().artworkContentUri, song.contentUri);
      expect(song.id, stableSongIdForUri(song.path));
      expect(song.id, greaterThan(0));
    });

    test('fromFolderMap tanpa metadata: fallback nama file, tanpa karangan',
        () {
      final song = SongItem.fromFolderMap(<dynamic, dynamic>{
        'uri': 'content://doc/x',
        'name': 'rekaman.m4a',
        'extension': 'm4a',
      });
      expect(song.title, 'rekaman');
      expect(song.artist, 'Artis Tidak Diketahui');
      expect(song.bitDepth, isNull);
      expect(song.sampleRateHz, isNull);
      expect(song.qualityLabel, 'M4A');
    });

    test('badge format baru memakai bitrate laporan/estimasi bertanda ~', () {
      const reported = SongItem(
        id: 1,
        title: 'A',
        artist: 'B',
        album: 'C',
        path: 'content://doc/a',
        extension: 'opus',
        durationMs: 180000,
        sizeBytes: 3000000,
        contentUri: 'content://doc/a',
        bitrateKbps: 160,
      );
      expect(reported.qualityLabel, 'Opus • 160 kbps');
      const estimated = SongItem(
        id: 2,
        title: 'A',
        artist: 'B',
        album: 'C',
        path: '/music/a.ogg',
        extension: 'ogg',
        durationMs: 180000,
        sizeBytes: 7200000,
      );
      expect(estimated.qualityLabel, startsWith('OGG • ~'));
    });
  });

  group('cadangan pengaturan scan + bahasa', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('ekspor lalu impor memulihkan scan dan bahasa', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final source = SettingsController();
      await source.load();
      await source.setLanguage(AppLanguage.en);
      await source.addScanFolder(
        const ScanFolder(uri: 'content://tree/Music', name: 'Music'),
      );
      await source.setScanFormatEnabled(ScanFormat.mp3, false);
      await source.setScanMinDuration(120);
      final exported = source.exportJson();
      expect(exported['language'], 'en');
      expect(exported['scan'], isA<Map<String, dynamic>>());

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final restored = SettingsController();
      await restored.load();
      expect(restored.language, AppLanguage.id);
      expect(restored.scanSettings.mode, ScanMode.all);
      await restored.importJson(exported);
      expect(restored.language, AppLanguage.en);
      expect(restored.scanSettings, source.scanSettings);
      expect(restored.scanSettings.mode, ScanMode.folders);
      expect(
        restored.scanSettings.filter.formats.contains(ScanFormat.mp3),
        isFalse,
      );
      expect(restored.scanSettings.filter.minDurationSeconds, 120);
    });

    test('cadangan lama tanpa scan/bahasa tetap bisa diimpor', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final controller = SettingsController();
      await controller.load();
      await controller.setLanguage(AppLanguage.ja);
      await controller.importJson(<String, dynamic>{
        'theme': 'emerald',
        'autoplaySimilar': false,
      });
      // Bahasa & scan saat ini dipertahankan, bukan direset.
      expect(controller.language, AppLanguage.ja);
      expect(controller.scanSettings, const ScanSettings());
      expect(controller.autoplaySimilar, isFalse);
    });

    test('pengaturan scan + bahasa persisten lewat load ulang', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final first = SettingsController();
      await first.load();
      await first.setLanguage(AppLanguage.ko);
      await first.addScanFolder(
        const ScanFolder(uri: 'content://tree/FLAC', name: 'FLAC'),
      );
      await first.setScanMinDuration(30);

      final second = SettingsController();
      await second.load();
      expect(second.language, AppLanguage.ko);
      expect(second.scanSettings.mode, ScanMode.folders);
      expect(second.scanSettings.folders.single.name, 'FLAC');
      expect(second.scanSettings.filter.minDurationSeconds, 30);
      expect(
        second.scanSettings.filter.formats,
        ScanFormat.values.toSet(),
      );
    });
  });

  group('AppStrings', () {
    test('semua kunci lengkap ID/EN/JA/KO', () {
      for (final key in AppStrings.keys) {
        final entry = AppStrings.rawEntry(key)!;
        expect(entry.length, 4, reason: key);
        for (final text in entry) {
          expect(text.trim(), isNotEmpty, reason: key);
        }
      }
    });

    test('placeholder diganti, kunci tak dikenal apa adanya', () {
      const en = AppStrings(AppLanguage.en);
      expect(en.t('songs_count', <String, Object?>{'n': 12}), '12 songs');
      expect(en.t('kunci-tidak-ada'), 'kunci-tidak-ada');
      const ja = AppStrings(AppLanguage.ja);
      expect(ja.t('nav_home'), 'ホーム');
      const ko = AppStrings(AppLanguage.ko);
      expect(ko.t('nav_collection'), '컬렉션');
    });

    test('label pemilih bahasa jujur cakupan sebagian', () {
      expect(AppLanguage.id.pickerLabel, 'Bahasa Indonesia');
      expect(AppLanguage.en.pickerLabel, contains('sebagian layar'));
      expect(AppLanguage.ja.pickerLabel, contains('sebagian layar'));
      expect(AppLanguage.ko.pickerLabel, contains('sebagian layar'));
      expect(AppLanguage.fromCode('xx'), AppLanguage.id);
      expect(AppLanguage.fromCode(null), AppLanguage.id);
    });
  });
}
