import '../models/imported_playlist.dart';
import '../models/stream_station.dart';

/// Hasil penggabungan (merge) data cadangan ke data yang sudah ada.
///
/// Logika di file ini murni (tanpa platform channel / penyimpanan)
/// supaya bisa diuji unit test. Penyimpanan persisten dilakukan
/// pemanggil (PlayerController). Cadangan tidak pernah berisi
/// token/API key/password — hanya pengaturan non-rahasia, ID favorit,
/// playlist impor, dan stasiun custom (URL stream buatan user).
class BackupMergeResult {
  const BackupMergeResult({
    required this.favoriteIds,
    required this.importedPlaylists,
    required this.customStations,
    required this.restoredFavoriteCount,
    required this.restoredPlaylistCount,
    required this.restoredStationCount,
  });

  /// Gabungan favorit lama + favorit dari cadangan.
  final Set<int> favoriteIds;

  /// Gabungan playlist impor; yang dari cadangan menang bila id sama.
  final List<SavedImportedPlaylist> importedPlaylists;

  /// Gabungan stasiun custom; digabung berdasarkan URL.
  final List<StreamStation> customStations;

  /// Jumlah entri valid dari cadangan yang diterapkan.
  final int restoredFavoriteCount;
  final int restoredPlaylistCount;
  final int restoredStationCount;
}

/// Parsing + merge cadangan JSON secara defensif.
///
/// Field yang hilang/rusak (termasuk cadangan lama tanpa
/// `customStations`) tidak membuat impor gagal total: bagian yang
/// rusak dilewati, bagian lain tetap dipulihkan.
class BackupRestore {
  const BackupRestore._();

  static BackupMergeResult merge({
    required Set<int> existingFavoriteIds,
    required List<SavedImportedPlaylist> existingPlaylists,
    required List<StreamStation> existingStations,
    required Map<String, dynamic> backup,
  }) {
    final backupFavorites = parseFavoriteIds(backup['favoriteSongIds']);
    final backupPlaylists = parseImportedPlaylists(backup['importedPlaylists']);
    final backupStations = parseCustomStations(backup['customStations']);

    // Playlist: urutan cadangan dipertahankan di depan (daftar playlist
    // impor memang urut terbaru-dulu), lalu playlist lama yang tidak
    // ada di cadangan. Bila id sama, versi cadangan yang menang.
    final backupPlaylistIds = backupPlaylists.map((p) => p.id).toSet();
    final mergedPlaylists = <SavedImportedPlaylist>[
      ...backupPlaylists,
      ...existingPlaylists.where((p) => !backupPlaylistIds.contains(p.id)),
    ];

    // Stasiun: urutan lama dipertahankan, yang URL-nya sama diganti
    // versi cadangan di posisi yang sama, yang baru ditambahkan di akhir.
    final mergedStations = List<StreamStation>.of(existingStations);
    for (final station in backupStations) {
      final index = mergedStations.indexWhere((s) => s.url == station.url);
      if (index >= 0) {
        mergedStations[index] = station;
      } else {
        mergedStations.add(station);
      }
    }

    return BackupMergeResult(
      favoriteIds: <int>{...existingFavoriteIds, ...backupFavorites},
      importedPlaylists: mergedPlaylists,
      customStations: mergedStations,
      restoredFavoriteCount: backupFavorites.length,
      restoredPlaylistCount: backupPlaylists.length,
      restoredStationCount: backupStations.length,
    );
  }

  /// ID favorit dari cadangan; menerima int/num/string numerik,
  /// entri lain dilewati. Hasil unik.
  static Set<int> parseFavoriteIds(Object? raw) {
    if (raw is! List) return const <int>{};
    final ids = <int>{};
    for (final item in raw) {
      final id = switch (item) {
        int value => value,
        num value => value.toInt(),
        String value => int.tryParse(value.trim()),
        _ => null,
      };
      if (id != null) ids.add(id);
    }
    return ids;
  }

  /// Playlist impor dari cadangan; entri rusak / tanpa id dilewati,
  /// id ganda: isi terakhir menang, posisi pertama dipertahankan.
  static List<SavedImportedPlaylist> parseImportedPlaylists(Object? raw) {
    if (raw is! List) return const <SavedImportedPlaylist>[];
    final byId = <String, SavedImportedPlaylist>{};
    for (final item in raw) {
      final map = _asStringMap(item);
      if (map == null) continue;
      try {
        final playlist = SavedImportedPlaylist.fromJson(map);
        if (playlist.id.isEmpty) continue;
        byId[playlist.id] = playlist;
      } catch (_) {
        // Satu playlist rusak tidak menggagalkan seluruh impor.
        continue;
      }
    }
    return byId.values.toList();
  }

  /// Stasiun custom dari cadangan; entri rusak / tanpa URL dilewati,
  /// URL ganda: isi terakhir menang, posisi pertama dipertahankan.
  static List<StreamStation> parseCustomStations(Object? raw) {
    if (raw is! List) return const <StreamStation>[];
    final byUrl = <String, StreamStation>{};
    for (final item in raw) {
      final map = _asStringMap(item);
      if (map == null) continue;
      try {
        final station = StreamStation.fromJson(map);
        if (station.url.trim().isEmpty) continue;
        byUrl[station.url] = station;
      } catch (_) {
        continue;
      }
    }
    return byUrl.values.toList();
  }

  static Map<String, dynamic>? _asStringMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) {
      return raw.map((key, value) => MapEntry(key.toString(), value));
    }
    return null;
  }
}
