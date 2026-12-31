import 'package:flutter/services.dart';

import '../models/scan_settings.dart';
import '../models/song_item.dart';

/// Hasil pemindaian folder pilihan dari sisi native.
class FolderScanResult {
  const FolderScanResult({required this.songs, required this.failedFolderUris});

  /// Lagu yang ditemukan (sebelum filter durasi/dedupe di Dart;
  /// format sudah disaring native sesuai ekstensi yang diminta).
  final List<SongItem> songs;

  /// Folder yang tidak bisa dibaca (izin persisten hilang, mis.
  /// setelah install ulang / restore cadangan di HP lain).
  /// Folder ini perlu ditambah lagi lewat pemilih folder.
  final List<String> failedFolderUris;
}

/// Jembatan Dart ke pemilih folder SAF + pemindai folder native
/// di NoctuneAudioPlugin (channel yang sama dengan equalizer):
/// - pickScanFolder: ACTION_OPEN_DOCUMENT_TREE +
///   takePersistableUriPermission.
/// - scanFolders: traversal rekursif DocumentsContract +
///   MediaMetadataRetriever per file.
/// - getFolderArtwork: sampul tertanam, diperkecil native.
/// - releaseScanFolder: lepas izin persisten.
class FolderScanService {
  FolderScanService([MethodChannel? channel])
      : _channel = channel ?? const MethodChannel(_channelName);

  static const String _channelName = 'com.kunam.noctune/audio_fx';

  final MethodChannel _channel;

  /// Cache sampul lagu folder per URI dokumen (termasuk hasil
  /// null, supaya lagu tanpa sampul tidak ditanya berulang).
  static final Map<String, Future<Uint8List?>> _artworkCache =
      <String, Future<Uint8List?>>{};

  /// Buka pemilih folder sistem. Null bila user membatalkan.
  /// Folder yang dipilih langsung mendapat izin persisten.
  Future<ScanFolder?> pickFolder() async {
    final raw = await _channel.invokeMethod<dynamic>('pickScanFolder');
    if (raw is! Map) return null;
    return ScanFolder.fromJson(raw);
  }

  /// Lepas izin persisten folder (saat folder dihapus dari daftar).
  Future<void> releaseFolder(String uri) async {
    try {
      await _channel.invokeMethod<dynamic>(
        'releaseScanFolder',
        <String, dynamic>{'uri': uri},
      );
    } catch (_) {
      // Izin mungkin sudah tidak ada; penghapusan dari daftar
      // tetap berlaku.
    }
  }

  /// Pindai rekursif semua [folders] untuk file berekstensi
  /// [extensions]. Filter durasi diterapkan pemanggil di Dart.
  Future<FolderScanResult> scanFolders(
    List<ScanFolder> folders,
    Set<String> extensions,
  ) async {
    if (folders.isEmpty || extensions.isEmpty) {
      return const FolderScanResult(
        songs: <SongItem>[],
        failedFolderUris: <String>[],
      );
    }
    final raw = await _channel.invokeMethod<dynamic>(
      'scanFolders',
      <String, dynamic>{
        'folders': folders.map((f) => f.uri).toList(),
        'extensions': extensions.toList(),
      },
    );
    final songs = <SongItem>[];
    final failed = <String>[];
    if (raw is Map) {
      final rawSongs = raw['songs'];
      if (rawSongs is List) {
        for (final item in rawSongs) {
          if (item is Map) {
            final song = SongItem.fromFolderMap(item);
            if (song.contentUri != null) songs.add(song);
          }
        }
      }
      final rawErrors = raw['errors'];
      if (rawErrors is List) {
        for (final item in rawErrors) {
          if (item is Map && item['folderUri'] is String) {
            failed.add(item['folderUri'] as String);
          }
        }
      }
    }
    return FolderScanResult(songs: songs, failedFolderUris: failed);
  }

  /// Sampul tertanam lagu folder (JPEG diperkecil native), atau
  /// null bila tidak ada/gagal. Hasil di-cache per URI.
  Future<Uint8List?> artwork(String contentUri) {
    if (_artworkCache.length > 200) _artworkCache.clear();
    return _artworkCache.putIfAbsent(contentUri, () async {
      try {
        final bytes = await _channel.invokeMethod<Uint8List>(
          'getFolderArtwork',
          <String, dynamic>{'uri': contentUri},
        );
        return (bytes == null || bytes.isEmpty) ? null : bytes;
      } catch (_) {
        return null;
      }
    });
  }

  /// Dedupe lagu antar folder yang tumpang tindih: URI dokumen
  /// yang sama hanya masuk sekali (kemunculan pertama menang).
  static List<SongItem> dedupeSongs(List<SongItem> songs) {
    final seen = <String>{};
    final result = <SongItem>[];
    for (final song in songs) {
      if (seen.add(song.path)) result.add(song);
    }
    return result;
  }
}
