import 'package:audio_service/audio_service.dart';

/// Jenis sumber audio dalam antrean putar.
enum SourceType {
  /// File lagu di HP.
  local,

  /// Radio internet live (tanpa durasi, tidak bisa di-seek).
  liveRadio,

  /// Lagu dari server pribadi user (Subsonic/Jellyfin) atau URL stream
  /// yang bisa di-seek karena durasinya diketahui.
  server,

  /// Lagu YouTube: diputar player embed resmi YouTube (terlihat di
  /// Now Playing/mini melayang), BUKAN just_audio. Tidak ada
  /// background/lock-screen/audio-only untuk sumber ini.
  youtube,
}

/// Satu item dalam antrean putar, apa pun sumbernya.
///
/// Ini generalisasi supaya handler audio yang sama bisa memutar lagu lokal,
/// radio live, dan stream dari server pribadi.
class QueueEntry {
  const QueueEntry({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.uri,
    required this.sourceType,
    required this.qualityLabel,
    this.duration,
    this.artUri,
    this.localSongId,
    this.codec,
    this.bitDepth,
    this.sampleRateHz,
    this.channels,
    this.bitRateKbps,
    this.sourceLabel,
    this.youtubeVideoId,
  });

  /// ID unik dalam antrean (path file / URL stasiun / ID lagu server).
  final String id;
  final String title;
  final String artist;
  final String album;

  /// URI yang diputar just_audio (file:// untuk lokal, http(s):// stream).
  final Uri uri;

  final SourceType sourceType;

  /// Label badge kualitas, mis. "FLAC • Lossless" atau "LIVE".
  final String qualityLabel;

  /// Null untuk live radio.
  final Duration? duration;

  /// Cover dari server (getCoverArt / Images/Primary). Null untuk lokal,
  /// karena cover lokal diambil dari MediaStore lewat [localSongId].
  final Uri? artUri;

  /// ID lagu di MediaStore, hanya untuk sumber lokal.
  final int? localSongId;

  /// Codec dari metadata sumber (flac/mp3/...), bila diketahui.
  final String? codec;
  final int? bitDepth;
  final int? sampleRateHz;

  /// Channel & bitrate dari metadata sumber (mis. Jellyfin
  /// MediaStreams), bila dilaporkan; tampil di info lagu.
  final int? channels;
  final int? bitRateKbps;

  /// Badge sumber, mis. "Jellyfin" untuk lagu dari server
  /// Jellyfin user. Null untuk lokal/radio.
  final String? sourceLabel;

  /// VideoId YouTube bila sudah diketahui; null untuk lagu impor
  /// badge YouTube Music yang videonya dicarikan lazy saat diputar.
  final String? youtubeVideoId;

  bool get isYouTube => sourceType == SourceType.youtube;

  /// Entri antrean terpadu untuk lagu YouTube (hasil pencarian Data
  /// API atau lagu impor badge YouTube Music). [uri] hanya URL resmi
  /// untuk dibuka manual; pemutaran lewat player embed resmi.
  factory QueueEntry.youtube({
    String? videoId,
    required String title,
    required String artist,
    String album = '',
    Duration? duration,
    Uri? thumbnailUri,
  }) {
    final query = Uri.encodeQueryComponent('$artist $title'.trim());
    return QueueEntry(
      id: 'youtube:${videoId ?? '$artist|$title'}',
      title: title,
      artist: artist,
      album: album,
      uri: videoId != null && videoId.isNotEmpty
          ? Uri.parse('https://music.youtube.com/watch?v=$videoId')
          : Uri.parse('https://music.youtube.com/search?q=$query'),
      sourceType: SourceType.youtube,
      qualityLabel: 'YouTube • bukan hi-res',
      duration: duration,
      artUri: thumbnailUri,
      sourceLabel: 'YouTube Music',
      youtubeVideoId: videoId,
    );
  }

  bool get isLive => sourceType == SourceType.liveRadio;

  /// URI dokumen SAF bila lagu ini dari folder pilihan; sampulnya
  /// diambil native dari URI ini, bukan QueryArtworkWidget
  /// (localSongId lagu folder adalah hash, bukan ID MediaStore).
  String? get artworkContentUri =>
      uri.scheme == 'content' ? uri.toString() : null;

  MediaItem toMediaItem() {
    return MediaItem(
      id: id,
      title: title,
      artist: artist,
      album: album,
      duration: duration,
      artUri: artUri,
      playable: true,
      extras: <String, dynamic>{
        'sourceType': sourceType.name,
        'isLive': isLive,
        'qualityLabel': qualityLabel,
        if (localSongId != null) 'localSongId': localSongId,
        // Catatan: URI stream server bisa berisi token di query string,
        // jadi sengaja TIDAK disimpan di extras dan tidak pernah di-log.
      },
    );
  }
}

/// Logika murni antrean campuran (lokal/Jellyfin/YouTube), dipisah
/// agar bisa diuji tanpa platform player.
class MixedQueueLogic {
  const MixedQueueLogic._();

  /// Indeks berikutnya: shuffle memilih acak selain saat ini,
  /// selain itu berurutan; di akhir hanya lanjut bila repeat-all.
  /// Null berarti antrean habis.
  static int? nextIndex({
    required int length,
    required int current,
    required bool shuffle,
    required bool repeatAll,
    required int Function(int max) randomBelow,
  }) {
    if (length == 0) return null;
    if (shuffle && length > 1) {
      var candidate = current;
      while (candidate == current) {
        candidate = randomBelow(length);
      }
      return candidate;
    }
    if (current + 1 < length) return current + 1;
    if (repeatAll) return 0;
    return null;
  }

  /// Akhir (eksklusif) segmen non-YouTube berurutan mulai [start]:
  /// segmen ini dimuat sekaligus ke just_audio; item YouTube
  /// berikutnya ditangani embed saat segmen habis.
  static int segmentEnd(List<QueueEntry> entries, int start) {
    var end = start;
    while (end < entries.length && !entries[end].isYouTube) {
      end++;
    }
    return end;
  }
}
