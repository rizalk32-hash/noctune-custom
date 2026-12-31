import 'queue_entry.dart';
import 'song_item.dart' show formatSampleRate;

/// Lagu dari server pribadi user (Navidrome/Subsonic atau Jellyfin).
///
/// Satu model bersama supaya UI pencarian & pemutaran tidak diduplikasi
/// untuk dua tipe server. URL stream/cover dibangun oleh service masing-
/// masing server karena format auth-nya berbeda.
class ServerSong {
  const ServerSong({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    this.duration,
    this.codec,
    this.bitRateKbps,
    this.bitDepth,
    this.sampleRateHz,
    this.channels,
    this.sourceName,
    this.coverId,
    this.playCount,
  });

  /// ID lagu di server (Subsonic id / Jellyfin item Id).
  final String id;
  final String title;
  final String artist;
  final String album;
  final Duration? duration;

  /// Codec/suffix dari metadata server: flac, mp3, alac, wav, opus, ...
  final String? codec;

  /// Bitrate kbps dari metadata server (bila ada).
  final int? bitRateKbps;

  /// Hanya terisi bila server memang melaporkan (Jellyfin MediaStreams,
  /// atau OpenSubsonic samplingRate/bitDepth). Tidak pernah dikarang.
  final int? bitDepth;
  final int? sampleRateHz;

  /// Jumlah channel dari metadata server (Jellyfin
  /// MediaStreams.Channels), bila dilaporkan. Ditampilkan di
  /// info lagu, tidak dikarang.
  final int? channels;

  /// Nama sumber untuk badge, mis. "Jellyfin" / "Navidrome".
  final String? sourceName;

  /// ID cover art (Subsonic coverArt / Jellyfin albumId atau itemId).
  final String? coverId;

  /// Jumlah putar menurut server (Jellyfin UserData.PlayCount),
  /// hanya terisi pada request statistik. Null berarti server
  /// tidak melaporkannya pada response tersebut.
  final int? playCount;

  bool get isLossless {
    final c = codec?.toLowerCase();
    return c == 'flac' || c == 'alac' || c == 'wav' || c == 'aiff';
  }

  /// Hi-res hanya di atas kualitas CD (16bit/44.1kHz): bit depth
  /// > 16 atau sample rate > 44100, dari metadata nyata server.
  bool get isHiRes =>
      isLossless && ((bitDepth ?? 0) > 16 || (sampleRateHz ?? 0) > 44100);

  /// Badge kualitas jujur (v20):
  /// - "FLAC • 24bit/96kHz" (bitDepth + sampleRate dari server)
  /// - "FLAC • Lossless" (tanpa bitDepth/sampleRate; tidak
  ///   mengarang angka)
  /// - "MP3 • 320 kbps"
  String get qualityLabel {
    final c = (codec ?? '').toUpperCase();
    if (isLossless) {
      final bd = bitDepth;
      final sr = sampleRateHz;
      if (bd != null && sr != null) {
        return '$c • ${bd}bit/${formatSampleRate(sr)}';
      }
      if (bd != null) return '$c • ${bd}bit';
      if (sr != null) return '$c • ${formatSampleRate(sr)}';
      return c.isEmpty ? 'Lossless' : '$c • Lossless';
    }
    if (c.isNotEmpty && bitRateKbps != null) {
      return '$c • $bitRateKbps kbps';
    }
    if (c.isNotEmpty) return c;
    if (bitRateKbps != null) return '$bitRateKbps kbps';
    return 'Stream Server';
  }

  QueueEntry toQueueEntry({
    required Uri streamUri,
    Uri? coverUri,
    String? sourceLabel,
  }) {
    return QueueEntry(
      id: 'server:$id',
      title: title,
      artist: artist,
      album: album,
      uri: streamUri,
      sourceType: SourceType.server,
      qualityLabel: qualityLabel,
      duration: duration,
      artUri: coverUri,
      codec: codec,
      bitDepth: bitDepth,
      sampleRateHz: sampleRateHz,
      channels: channels,
      bitRateKbps: bitRateKbps,
      sourceLabel: sourceLabel ?? sourceName,
    );
  }
}
