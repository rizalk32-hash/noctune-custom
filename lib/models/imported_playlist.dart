import 'queue_entry.dart';
import 'server_song.dart';
import 'song_item.dart';

/// Satu lagu dari playlist Spotify yang diimpor (METADATA saja).
///
/// Audio Spotify tidak pernah diunduh/di-stream oleh aplikasi ini:
/// lagu ini hanya dicocokkan ke file lokal / server pribadi user.
class ImportedTrack {
  const ImportedTrack({
    required this.title,
    required this.artist,
    this.album = '',
    this.durationMs,
    this.isrc,
    this.spotifyId,
    this.youtubeVideoId,
  });

  final String title;
  final String artist;
  final String album;
  final int? durationMs;
  final String? isrc;
  final String? spotifyId;

  /// ID video YouTube untuk lagu hasil import playlist YouTube.
  /// Dipakai untuk player embed resmi; null pada import Spotify
  /// dan data lama (tetap terbaca, JSON backward-compatible).
  final String? youtubeVideoId;

  Duration? get duration =>
      durationMs == null ? null : Duration(milliseconds: durationMs!);

  Map<String, dynamic> toJson() => <String, dynamic>{
        'title': title,
        'artist': artist,
        'album': album,
        if (durationMs != null) 'durationMs': durationMs,
        if (isrc != null) 'isrc': isrc,
        if (spotifyId != null) 'spotifyId': spotifyId,
        if (youtubeVideoId != null) 'youtubeVideoId': youtubeVideoId,
      };

  factory ImportedTrack.fromJson(Map<String, dynamic> json) {
    return ImportedTrack(
      title: (json['title'] as String?) ?? '',
      artist: (json['artist'] as String?) ?? '',
      album: (json['album'] as String?) ?? '',
      durationMs: (json['durationMs'] as num?)?.toInt(),
      isrc: json['isrc'] as String?,
      spotifyId: json['spotifyId'] as String?,
      youtubeVideoId: json['youtubeVideoId'] as String?,
    );
  }
}

/// Referensi lagu hasil cocok yang disimpan bersama playlist impor.
///
/// Untuk lokal disimpan path + ID MediaStore; untuk server disimpan ID
/// lagu di server + metadata kualitasnya. URL stream TIDAK disimpan
/// karena bisa berisi token — URL dibangun ulang saat diputar lewat
/// koneksi server yang sedang aktif.
class SavedPlaylistEntry {
  const SavedPlaylistEntry({
    required this.source,
    required this.title,
    required this.artist,
    required this.album,
    required this.qualityLabel,
    this.durationMs,
    this.localPath,
    this.localSongId,
    this.serverSongId,
    this.serverType,
    this.codec,
    this.bitRateKbps,
    this.bitDepth,
    this.sampleRateHz,
    this.coverId,
  });

  /// 'local' atau 'server'.
  final String source;
  final String title;
  final String artist;
  final String album;
  final String qualityLabel;
  final int? durationMs;

  final String? localPath;
  final int? localSongId;

  final String? serverSongId;

  /// 'subsonic' atau 'jellyfin'.
  final String? serverType;
  final String? codec;
  final int? bitRateKbps;
  final int? bitDepth;
  final int? sampleRateHz;
  final String? coverId;

  /// URI dokumen SAF bila lagu lokal ini dari folder pilihan.
  String? get artworkContentUri =>
      (localPath?.startsWith('content://') ?? false) ? localPath : null;

  String get sourceLabel => source == 'local'
      ? 'Lokal'
      : (serverType == 'jellyfin' ? 'Jellyfin' : 'Navidrome');

  factory SavedPlaylistEntry.fromLocal(SongItem song) {
    return SavedPlaylistEntry(
      source: 'local',
      title: song.title,
      artist: song.artist,
      album: song.album,
      qualityLabel: song.qualityLabel,
      durationMs: song.durationMs,
      localPath: song.path,
      localSongId: song.id,
      codec: song.extension,
      bitDepth: song.bitDepth,
      sampleRateHz: song.sampleRateHz,
    );
  }

  factory SavedPlaylistEntry.fromServer(ServerSong song, String serverType) {
    return SavedPlaylistEntry(
      source: 'server',
      title: song.title,
      artist: song.artist,
      album: song.album,
      qualityLabel: song.qualityLabel,
      durationMs: song.duration?.inMilliseconds,
      serverSongId: song.id,
      serverType: serverType,
      codec: song.codec,
      bitRateKbps: song.bitRateKbps,
      bitDepth: song.bitDepth,
      sampleRateHz: song.sampleRateHz,
      coverId: song.coverId,
    );
  }

  /// Rekonstruksi [ServerSong] untuk membangun URL stream/cover lewat
  /// service server yang sedang terhubung. Null bila bukan lagu server.
  ServerSong? toServerSong() {
    final id = serverSongId;
    if (source != 'server' || id == null) return null;
    return ServerSong(
      id: id,
      title: title,
      artist: artist,
      album: album,
      duration: durationMs == null ? null : Duration(milliseconds: durationMs!),
      codec: codec,
      bitRateKbps: bitRateKbps,
      bitDepth: bitDepth,
      sampleRateHz: sampleRateHz,
      coverId: coverId,
    );
  }

  /// Antrean putar untuk lagu lokal. Lagu server dibangun di halaman
  /// playlist karena butuh service yang sedang terhubung.
  QueueEntry? toLocalQueueEntry() {
    final path = localPath;
    if (source != 'local' || path == null) return null;
    return QueueEntry(
      id: path,
      title: title,
      artist: artist,
      album: album,
      // Lagu folder tersimpan sebagai URI dokumen content://.
      uri: path.startsWith('content://') ? Uri.parse(path) : Uri.file(path),
      sourceType: SourceType.local,
      qualityLabel: qualityLabel,
      duration: durationMs == null ? null : Duration(milliseconds: durationMs!),
      localSongId: localSongId,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'source': source,
        'title': title,
        'artist': artist,
        'album': album,
        'qualityLabel': qualityLabel,
        if (durationMs != null) 'durationMs': durationMs,
        if (localPath != null) 'localPath': localPath,
        if (localSongId != null) 'localSongId': localSongId,
        if (serverSongId != null) 'serverSongId': serverSongId,
        if (serverType != null) 'serverType': serverType,
        if (codec != null) 'codec': codec,
        if (bitRateKbps != null) 'bitRateKbps': bitRateKbps,
        if (bitDepth != null) 'bitDepth': bitDepth,
        if (sampleRateHz != null) 'sampleRateHz': sampleRateHz,
        if (coverId != null) 'coverId': coverId,
      };

  factory SavedPlaylistEntry.fromJson(Map<String, dynamic> json) {
    return SavedPlaylistEntry(
      source: (json['source'] as String?) ?? 'local',
      title: (json['title'] as String?) ?? '',
      artist: (json['artist'] as String?) ?? '',
      album: (json['album'] as String?) ?? '',
      qualityLabel: (json['qualityLabel'] as String?) ?? '',
      durationMs: (json['durationMs'] as num?)?.toInt(),
      localPath: json['localPath'] as String?,
      localSongId: (json['localSongId'] as num?)?.toInt(),
      serverSongId: json['serverSongId'] as String?,
      serverType: json['serverType'] as String?,
      codec: json['codec'] as String?,
      bitRateKbps: (json['bitRateKbps'] as num?)?.toInt(),
      bitDepth: (json['bitDepth'] as num?)?.toInt(),
      sampleRateHz: (json['sampleRateHz'] as num?)?.toInt(),
      coverId: json['coverId'] as String?,
    );
  }
}

/// Playlist hasil import Spotify yang disimpan di aplikasi.
class SavedImportedPlaylist {
  const SavedImportedPlaylist({
    required this.id,
    required this.name,
    required this.createdAtMs,
    required this.entries,
    required this.missing,
    this.tracks = const <ImportedTrack>[],
  });

  final String id;
  final String name;
  final int createdAtMs;

  /// Lagu yang ketemu di perpustakaan user, urutan asli playlist.
  final List<SavedPlaylistEntry> entries;

  /// Lagu yang belum ketemu di HP/server user. Lagu ini tetap tampil
  /// utuh di playlist; yang punya youtubeVideoId bisa diputar di
  /// player embed resmi YouTube di dalam Noctune (layar terbuka).
  final List<ImportedTrack> missing;

  /// Seluruh lagu playlist dalam urutan asli (untuk tampilan utuh).
  /// Kosong pada data lama; UI merekonstruksinya dari entries+missing.
  final List<ImportedTrack> tracks;

  List<ImportedTrack> get allTracks => tracks.isNotEmpty
      ? tracks
      : <ImportedTrack>[
          ...entries.map(
            (e) => ImportedTrack(
              title: e.title,
              artist: e.artist,
              album: e.album,
              durationMs: e.durationMs,
            ),
          ),
          ...missing,
        ];

  int get totalCount => entries.length + missing.length;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'createdAtMs': createdAtMs,
        'entries': entries.map((e) => e.toJson()).toList(),
        'missing': missing.map((e) => e.toJson()).toList(),
        'tracks': tracks.map((e) => e.toJson()).toList(),
      };

  factory SavedImportedPlaylist.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> maps(Object? raw) => raw is List
        ? raw.whereType<Map<String, dynamic>>().toList()
        : const <Map<String, dynamic>>[];
    return SavedImportedPlaylist(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? 'Playlist Impor',
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
      entries: maps(json['entries']).map(SavedPlaylistEntry.fromJson).toList(),
      missing: maps(json['missing']).map(ImportedTrack.fromJson).toList(),
      tracks: maps(json['tracks']).map(ImportedTrack.fromJson).toList(),
    );
  }
}
