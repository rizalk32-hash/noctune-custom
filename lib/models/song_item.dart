import 'package:on_audio_query_pluse/on_audio_query.dart';

import 'queue_entry.dart';
import 'scan_settings.dart';

/// Lagu lokal hasil scan: MediaStore (mode semua audio) atau
/// folder pilihan SAF (mode folder, [contentUri] terisi).
class SongItem {
  const SongItem({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.path,
    required this.extension,
    this.durationMs,
    this.sizeBytes = 0,
    this.dateAdded,
    this.bitDepth,
    this.sampleRateHz,
    this.contentUri,
    this.folderUri,
    this.bitrateKbps,
  });

  /// ID di MediaStore (dipakai QueryArtworkWidget untuk cover art).
  /// Lagu folder tidak punya ID MediaStore: nilainya hash stabil
  /// dari URI dokumen (lihat stableSongIdForUri), cukup untuk
  /// favorit/riwayat; sampulnya diambil lewat [contentUri].
  final int id;
  final String title;
  final String artist;
  final String album;

  /// Path file, mis. /storage/emulated/0/Music/lagu.flac.
  /// Lagu folder: URI dokumen content:// (sama dengan [contentUri]).
  final String path;

  /// Ekstensi huruf kecil tanpa titik: flac/wav/mp3/aac/m4a/ogg/opus.
  final String extension;

  /// URI dokumen SAF (content://...) untuk lagu folder pilihan;
  /// null untuk lagu MediaStore. Sumber putar lagu folder adalah
  /// URI ini (izin persisten dari pemilih folder sistem).
  final String? contentUri;

  /// URI tree folder asal lagu ini (mode folder), untuk hitungan
  /// jumlah lagu per folder. Null untuk lagu MediaStore.
  final String? folderUri;

  /// Bitrate yang dilaporkan metadata nyata (MediaMetadataRetriever
  /// untuk lagu folder), kbps. Null bila tidak dilaporkan.
  final int? bitrateKbps;

  final int? durationMs;
  final int sizeBytes;

  /// Epoch detik dari MediaStore, untuk urutan "terbaru".
  final int? dateAdded;

  /// Bit depth & sample rate ASLI file. MediaStore Android umumnya TIDAK
  /// menyediakan dua data ini, jadi biasanya null. Field ini adalah titik
  /// ekstensi: kalau nanti kamu menambahkan pembaca metadata FLAC
  /// (mis. package metadata_god / flutter_media_metadata), isi di sini dan
  /// badge otomatis menampilkan mis. "Lossless 24bit 96kHz".
  final int? bitDepth;
  final int? sampleRateHz;

  Duration? get duration =>
      durationMs == null ? null : Duration(milliseconds: durationMs!);

  bool get isLossless =>
      extension == 'flac' || extension == 'wav' || extension == 'wave';

  bool get isFolderSong => contentUri != null;

  /// Label badge kualitas yang jujur terhadap data yang tersedia:
  /// - Ada bitDepth+sampleRate  -> "Lossless 24bit 96kHz"
  /// - FLAC/WAV tanpa data itu  -> "FLAC • Lossless"
  /// - MP3                      -> "MP3 • ~320 kbps" (estimasi dari
  ///   ukuran file / durasi, ditandai "~" karena bukan data pasti)
  String get qualityLabel {
    final bd = bitDepth;
    final sr = sampleRateHz;
    if (isLossless && bd != null && sr != null) {
      final spec = '${bd}bit ${formatSampleRate(sr)}';
      if (bd > 16 || sr > 44100) return 'Hi-Res Lossless $spec';
      if (bd == 16 && sr == 44100) return 'Lossless $spec (kualitas CD)';
      return 'Lossless $spec';
    }
    if (extension == 'flac') return 'FLAC • Lossless';
    if (extension == 'wav' || extension == 'wave') return 'WAV • Lossless';
    final name = switch (extension) {
      'mp3' => 'MP3',
      'aac' => 'AAC',
      'm4a' => 'M4A',
      'ogg' || 'oga' => 'OGG',
      'opus' => 'Opus',
      _ => extension.toUpperCase(),
    };
    // Bitrate dari metadata nyata ditampilkan apa adanya; tanpa itu
    // estimasi ukuran/durasi ditandai "~" karena bukan data pasti.
    final reported = bitrateKbps;
    if (reported != null && reported > 0) return '$name • $reported kbps';
    final kbps = estimatedBitrateKbps;
    if (kbps != null) return '$name • ~$kbps kbps';
    return name;
  }

  int? get estimatedBitrateKbps {
    final ms = durationMs;
    if (ms == null || ms <= 0 || sizeBytes <= 0) return null;
    final kbps = (sizeBytes * 8) / (ms / 1000) / 1000;
    // Bulatkan ke bitrate umum terdekat supaya tampilannya masuk akal.
    const common = <int>[64, 96, 128, 160, 192, 256, 320];
    var best = common.first;
    for (final c in common) {
      if ((c - kbps).abs() < (best - kbps).abs()) best = c;
    }
    return best;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'artist': artist,
        'album': album,
        'path': path,
        'extension': extension,
        'durationMs': durationMs,
        'sizeBytes': sizeBytes,
        'dateAdded': dateAdded,
        'bitDepth': bitDepth,
        'sampleRateHz': sampleRateHz,
        'contentUri': contentUri,
        'folderUri': folderUri,
        'bitrateKbps': bitrateKbps,
      };

  /// Parse cache perpustakaan (v24). Null bila entri rusak.
  static SongItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    String text(String key) {
      final v = raw[key];
      return v is String ? v : '';
    }

    int? number(String key) {
      final v = raw[key];
      return v is num ? v.toInt() : null;
    }

    final path = text('path');
    final title = text('title');
    if (path.isEmpty || title.isEmpty) return null;
    return SongItem(
      id: number('id') ?? stableSongIdForUri(path),
      title: title,
      artist: text('artist').isEmpty ? 'Artis Tidak Diketahui' : text('artist'),
      album: text('album').isEmpty ? 'Album Tidak Diketahui' : text('album'),
      path: path,
      extension: text('extension').toLowerCase(),
      durationMs: number('durationMs'),
      sizeBytes: number('sizeBytes') ?? 0,
      dateAdded: number('dateAdded'),
      bitDepth: number('bitDepth'),
      sampleRateHz: number('sampleRateHz'),
      contentUri: text('contentUri').isEmpty ? null : text('contentUri'),
      folderUri: text('folderUri').isEmpty ? null : text('folderUri'),
      bitrateKbps: number('bitrateKbps'),
    );
  }

  QueueEntry toQueueEntry() {
    return QueueEntry(
      id: path,
      title: title,
      artist: artist,
      album: album,
      uri: contentUri != null ? Uri.parse(contentUri!) : Uri.file(path),
      sourceType: SourceType.local,
      qualityLabel: qualityLabel,
      duration: duration,
      localSongId: id,
      codec: extension,
      bitDepth: bitDepth,
      sampleRateHz: sampleRateHz,
    );
  }

  factory SongItem.fromSongModel(SongModel song) {
    String clean(String? value, String fallback) {
      if (value == null || value.trim().isEmpty || value == '<unknown>') {
        return fallback;
      }
      return value.trim();
    }

    return SongItem(
      id: song.id,
      title: clean(song.title, 'Tanpa Judul'),
      artist: clean(song.artist, 'Artis Tidak Diketahui'),
      album: clean(song.album, 'Album Tidak Diketahui'),
      path: song.data,
      extension: song.fileExtension.toLowerCase(),
      durationMs: song.duration,
      sizeBytes: song.size,
      dateAdded: song.dateAdded,
    );
  }

  /// Lagu folder dari map hasil pemindaian native (FolderScanService).
  /// Parsing defensif: field hilang/rusak diganti fallback jujur
  /// (judul dari nama file, artis/album tidak diketahui), bit
  /// depth/sample rate hanya terisi bila Android melaporkannya.
  factory SongItem.fromFolderMap(Map<dynamic, dynamic> map) {
    String text(String key) {
      final value = map[key];
      return value is String ? value.trim() : '';
    }

    int? number(String key) {
      final value = map[key];
      if (value is num && value > 0) return value.toInt();
      return null;
    }

    final uri = text('uri');
    final fileName = text('name');
    var title = text('title');
    if (title.isEmpty) {
      title = fileName;
      final dot = title.lastIndexOf('.');
      if (dot > 0) title = title.substring(0, dot);
    }
    if (title.isEmpty) title = 'Tanpa Judul';
    final artist = text('artist');
    final album = text('album');
    var extension = text('extension').toLowerCase();
    if (extension.isEmpty) extension = extensionOfFileName(fileName);
    final lastModifiedMs = number('lastModifiedMs');
    final bitrate = number('bitrateKbps');
    return SongItem(
      id: stableSongIdForUri(uri),
      title: title,
      artist: artist.isEmpty || artist == '<unknown>'
          ? 'Artis Tidak Diketahui'
          : artist,
      album: album.isEmpty || album == '<unknown>'
          ? 'Album Tidak Diketahui'
          : album,
      path: uri,
      extension: extension,
      durationMs: number('durationMs'),
      sizeBytes: number('sizeBytes') ?? 0,
      dateAdded: lastModifiedMs == null ? null : lastModifiedMs ~/ 1000,
      bitDepth: number('bitDepth'),
      sampleRateHz: number('sampleRateHz'),
      contentUri: uri.isEmpty ? null : uri,
      folderUri: text('folderUri').isEmpty ? null : text('folderUri'),
      bitrateKbps: bitrate,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SongItem && other.id == id && other.path == path;

  @override
  int get hashCode => Object.hash(id, path);
}

/// 44100 -> "44.1kHz", 96000 -> "96kHz", 192000 -> "192kHz".
String formatSampleRate(int hz) {
  final khz = hz / 1000;
  final text = khz == khz.roundToDouble()
      ? khz.toInt().toString()
      : khz.toStringAsFixed(1);
  return '${text}kHz';
}
