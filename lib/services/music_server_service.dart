import '../models/server_song.dart';

/// Tipe server pribadi yang didukung.
enum ServerType { subsonic, jellyfin, monochrome }

extension ServerTypeLabel on ServerType {
  String get label => switch (this) {
        ServerType.subsonic => 'Subsonic (Navidrome)',
        ServerType.jellyfin => 'Jellyfin',
        ServerType.monochrome => 'Monochrome (Hi-Fi)',
      };
}

/// Error server dengan pesan yang siap ditampilkan ke user.
/// Pesan tidak pernah berisi URL lengkap karena URL bisa mengandung token.
class ServerException implements Exception {
  const ServerException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Antarmuka bersama klien server pribadi (Subsonic & Jellyfin),
/// supaya UI pencarian dan pemutaran cukup ditulis sekali.
abstract class MusicServerService {
  ServerType get type;
  String get baseUrl;

  /// Tes koneksi + kredensial. Melempar [ServerException] bila gagal.
  Future<void> ping();

  /// Cari lagu di katalog server milik user.
  Future<List<ServerSong>> searchSongs(String query);

  /// URL stream kualitas asli (tanpa transcode) untuk [song].
  /// URL ini bisa berisi token: jangan pernah di-log.
  Uri streamUri(ServerSong song);

  /// URL cover art, atau null bila server tidak punya cover untuk lagu ini.
  Uri? coverUri(ServerSong song);
}

/// Normalisasi URL server dari input user:
/// "192.168.1.10:4533" -> "http://192.168.1.10:4533",
/// hilangkan "/" di akhir. Melempar [ServerException] bila tidak valid.
String normalizeServerUrl(String input) {
  var value = input.trim();
  if (value.isEmpty) {
    throw const ServerException('URL server masih kosong.');
  }
  if (!value.startsWith('http://') && !value.startsWith('https://')) {
    value = 'http://$value';
  }
  while (value.endsWith('/')) {
    value = value.substring(0, value.length - 1);
  }
  final uri = Uri.tryParse(value);
  if (uri == null || uri.host.isEmpty) {
    throw const ServerException(
      'URL server tidak valid. Contoh: http://127.0.0.1:8096',
    );
  }
  return value;
}
