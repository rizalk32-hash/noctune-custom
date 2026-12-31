import 'queue_entry.dart';
import 'song_item.dart';

/// Lagu yang sudah diunduh ke HP untuk diputar offline.
///
/// Sumbernya hanya file milik user sendiri: server pribadi
/// (Navidrome/Jellyfin) atau URL file langsung yang user masukkan
/// (mis. link unduhan pembelian Bandcamp/Qobuz/HDtracks, cloud
/// sendiri, Internet Archive public domain).
class DownloadedTrack {
  const DownloadedTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.path,
    required this.extension,
    required this.sizeBytes,
    required this.downloadedAtMs,
    required this.source,
    required this.qualityLabel,
    this.durationMs,
    this.bitDepth,
    this.sampleRateHz,
  });

  final String id;
  final String title;
  final String artist;
  final String album;

  /// Path file di folder unduhan aplikasi.
  final String path;

  /// flac / wav / mp3 / ...
  final String extension;
  final int sizeBytes;
  final int downloadedAtMs;

  /// 'Navidrome', 'Jellyfin', atau 'URL'.
  final String source;
  final String qualityLabel;
  final int? durationMs;
  final int? bitDepth;
  final int? sampleRateHz;

  bool get isLossless => extension == 'flac' || extension == 'wav';

  String get sizeLabel {
    final mb = sizeBytes / (1024 * 1024);
    return mb >= 100
        ? '${mb.toStringAsFixed(0)} MB'
        : '${mb.toStringAsFixed(1)} MB';
  }

  QueueEntry toQueueEntry() {
    return QueueEntry(
      id: path,
      title: title,
      artist: artist,
      album: album,
      uri: Uri.file(path),
      sourceType: SourceType.local,
      qualityLabel: qualityLabel,
      duration: durationMs == null ? null : Duration(milliseconds: durationMs!),
    );
  }

  /// Sebagai kandidat lokal untuk pencocokan import Spotify.
  /// ID negatif supaya tidak bentrok dengan ID MediaStore.
  SongItem toSongItem() {
    return SongItem(
      id: -path.hashCode.abs(),
      title: title,
      artist: artist,
      album: album,
      path: path,
      extension: extension,
      durationMs: durationMs,
      sizeBytes: sizeBytes,
      bitDepth: bitDepth,
      sampleRateHz: sampleRateHz,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'artist': artist,
        'album': album,
        'path': path,
        'extension': extension,
        'sizeBytes': sizeBytes,
        'downloadedAtMs': downloadedAtMs,
        'source': source,
        'qualityLabel': qualityLabel,
        if (durationMs != null) 'durationMs': durationMs,
        if (bitDepth != null) 'bitDepth': bitDepth,
        if (sampleRateHz != null) 'sampleRateHz': sampleRateHz,
      };

  factory DownloadedTrack.fromJson(Map<String, dynamic> json) {
    return DownloadedTrack(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      artist: (json['artist'] as String?) ?? '',
      album: (json['album'] as String?) ?? '',
      path: (json['path'] as String?) ?? '',
      extension: (json['extension'] as String?) ?? '',
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      downloadedAtMs: (json['downloadedAtMs'] as num?)?.toInt() ?? 0,
      source: (json['source'] as String?) ?? 'URL',
      qualityLabel: (json['qualityLabel'] as String?) ?? '',
      durationMs: (json['durationMs'] as num?)?.toInt(),
      bitDepth: (json['bitDepth'] as num?)?.toInt(),
      sampleRateHz: (json['sampleRateHz'] as num?)?.toInt(),
    );
  }
}
