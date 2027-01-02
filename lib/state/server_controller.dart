import '../services/monochrome_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/queue_entry.dart';
import '../models/server_playlist.dart';
import '../models/server_song.dart';
import '../services/jellyfin_service.dart';
import '../services/music_server_service.dart';
import '../services/subsonic_service.dart';

/// State mode "Server Saya": koneksi ke server pribadi user
/// (Navidrome/Subsonic atau Jellyfin) + pencarian katalognya.
///
/// Penyimpanan:
/// - URL server, username, tipe server: shared_preferences
///   (bukan rahasia).
/// - Password Subsonic (perlu untuk token md5 tiap request),
///   password + AccessToken + User.Id Jellyfin:
///   flutter_secure_storage. Password/token tidak pernah masuk
///   SharedPreferences, log, atau ekspor cadangan.
/// - Satu server aktif: menyimpan Jellyfin menggantikan koneksi
///   Navidrome/Subsonic yang tersimpan, dan sebaliknya.
class ServerController extends ChangeNotifier {
  ServerController({
    FlutterSecureStorage? secureStorage,
  }) : _secure = secureStorage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _secure;

  static const String _kType = 'server_type';
  static const String _kUrl = 'server_url';
  static const String _kUsername = 'server_username';
  static const String _kSubsonicPassword = 'subsonic_password';
  static const String _kJellyfinPassword = 'jellyfin_password';
  static const String _kJellyfinToken = 'jellyfin_access_token';
  static const String _kJellyfinUserId = 'jellyfin_user_id';

  MusicServerService? _service;
  ServerType _savedType = ServerType.subsonic;
  String _savedUrl = '';
  String _savedUsername = '';
  bool _busy = false;
  bool _searching = false;
  String? _error;
  String? _status;
  List<ServerSong> _results = const <ServerSong>[];
  List<ServerPlaylist> _serverPlaylists = const <ServerPlaylist>[];
  bool _playlistsLoading = false;
  bool _playlistsLoaded = false;
  String? _playlistsError;

  bool get connected => _service != null;

  /// Terhubung ke Jellyfin (untuk bagian Jellyfin di
  /// Pengaturan dan hasil Jellyfin di tab Cari).
  bool get jellyfinConnected => _service?.type == ServerType.jellyfin;
  bool get monochromeConnected => _service?.type == ServerType.monochrome;
  MonochromeService? get monochromeService => _service is MonochromeService ? _service as MonochromeService : null;
  String get monochromeUrl => _savedType == ServerType.monochrome && _savedUrl.isNotEmpty ? _savedUrl : MonochromeService.defaultServerUrl;

  /// Terhubung ke Navidrome/Subsonic (Playlist Server hanya
  /// untuk Subsonic; Jellyfin tidak memakai bagian ini).
  bool get subsonicConnected => _service?.type == ServerType.subsonic;

  /// URL Jellyfin tersimpan, atau default 127.0.0.1:8096 bila
  /// yang tersimpan bukan Jellyfin.
  String get jellyfinUrl =>
      _savedType == ServerType.jellyfin && _savedUrl.isNotEmpty
          ? _savedUrl
          : JellyfinService.defaultServerUrl;

  String get jellyfinUsername =>
      _savedType == ServerType.jellyfin ? _savedUsername : '';
  ServerType get savedType => _savedType;
  String get savedUrl => _savedUrl;
  String get savedUsername => _savedUsername;
  ServerType? get connectedType => _service?.type;
  bool get busy => _busy;
  bool get searching => _searching;
  String? get error => _error;
  String? get status => _status;
  List<ServerSong> get results => _results;
  List<ServerPlaylist> get serverPlaylists => _serverPlaylists;
  bool get playlistsLoading => _playlistsLoading;
  bool get playlistsLoaded => _playlistsLoaded;
  String? get playlistsError => _playlistsError;

  /// Muat koneksi tersimpan (bila ada) saat aplikasi dibuka.
  /// Tidak melakukan request jaringan; kegagalan koneksi baru ketahuan
  /// saat user menekan Tes Koneksi / mencari lagu.
  Future<void> loadSaved() async {
    try {
      await _loadSaved();
    } catch (e) {
      _error = 'Gagal memuat server tersimpan: $e';
      notifyListeners();
    }
  }

  Future<void> _loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    _savedType = prefs.getString(_kType) == ServerType.jellyfin.name
        ? ServerType.jellyfin
        : ServerType.subsonic;
    _savedUrl = prefs.getString(_kUrl) ?? '';
    _savedUsername = prefs.getString(_kUsername) ?? '';

    if (_savedUrl.isEmpty) {
      _savedType = ServerType.monochrome;
      _savedUrl = MonochromeService.defaultServerUrl;
      _savedUsername = "monochrome";
      _service = MonochromeService(baseUrl: _savedUrl);
      _status = "Tersambung ke $_savedUrl (Monochrome)";
      notifyListeners();
      return;
    }

    if (_savedType == ServerType.monochrome) {
      _service = MonochromeService(baseUrl: _savedUrl);
      _status = 'Terhubung ke $_savedUrl (Monochrome)';
    } else if (_savedType == ServerType.subsonic) {
      final password = await _secure.read(key: _kSubsonicPassword);
      if (password != null && _savedUsername.isNotEmpty) {
        _service = SubsonicService(
          baseUrl: _savedUrl,
          username: _savedUsername,
          password: password,
        );
        _status = 'Terhubung ke $_savedUrl (Subsonic)';
      }
    } else {
      final token = await _secure.read(key: _kJellyfinToken);
      final userId = await _secure.read(key: _kJellyfinUserId);
      if (token != null && userId != null) {
        _service = JellyfinService(
          baseUrl: _savedUrl,
          accessToken: token,
          userId: userId,
        );
        _status = 'Terhubung ke $_savedUrl (Jellyfin)';
      }
    }
    notifyListeners();
  }

  /// Tes koneksi lalu simpan bila berhasil.
  Future<bool> connect({
    required ServerType type,
    required String url,
    required String username,
    required String password,
  }) async {
    _busy = true;
    _error = null;
    _status = null;
    notifyListeners();
    try {
      final baseUrl = normalizeServerUrl(url);
      if (username.trim().isEmpty) {
        throw const ServerException('Username masih kosong.');
      }
      if (password.isEmpty) {
        throw const ServerException('Password masih kosong.');
      }

      final prefs = await SharedPreferences.getInstance();
      final MusicServerService service;
      if (type == ServerType.monochrome) {
        final mono = MonochromeService(baseUrl: baseUrl);
        await mono.ping();
        service = mono;
        await _secure.delete(key: _kSubsonicPassword);
        await _secure.delete(key: _kJellyfinPassword);
        await _secure.delete(key: _kJellyfinToken);
        await _secure.delete(key: _kJellyfinUserId);
      } else if (type == ServerType.subsonic) {
        final subsonic = SubsonicService(
          baseUrl: baseUrl,
          username: username.trim(),
          password: password,
        );
        await subsonic.ping();
        service = subsonic;
        await _secure.write(key: _kSubsonicPassword, value: password);
        await _secure.delete(key: _kJellyfinPassword);
        await _secure.delete(key: _kJellyfinToken);
        await _secure.delete(key: _kJellyfinUserId);
      } else {
        final jellyfin = await JellyfinService.login(
          baseUrl: baseUrl,
          username: username.trim(),
          password: password,
        );
        service = jellyfin;
        // Password + token + User.Id hanya di secure storage.
        await _secure.write(key: _kJellyfinPassword, value: password);
        await _secure.write(
          key: _kJellyfinToken,
          value: jellyfin.accessToken,
        );
        await _secure.write(key: _kJellyfinUserId, value: jellyfin.userId);
        await _secure.delete(key: _kSubsonicPassword);
      }

      await prefs.setString(_kType, type.name);
      await prefs.setString(_kUrl, baseUrl);
      await prefs.setString(_kUsername, username.trim());

      _service = service;
      _clearPlaylists();
      _savedType = type;
      _savedUrl = baseUrl;
      _savedUsername = username.trim();
      _status = 'Berhasil terhubung ke $baseUrl (${type.label})';
      return true;
    } on ServerException catch (e) {
      _error = e.message;
      return false;
    } catch (e) {
      _error = 'Gagal terhubung: $e';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Tes koneksi yang sudah tersimpan/terhubung.
  Future<bool> testConnection() async {
    final service = _service;
    if (service == null) {
      _error = 'Belum terhubung ke server. Isi form lalu tekan Hubungkan.';
      notifyListeners();
      return false;
    }
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await service.ping();
      _status = 'Koneksi OK ke ${service.baseUrl}';
      return true;
    } on ServerException catch (e) {
      _error = e.message;
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> disconnect() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kType);
    await prefs.remove(_kUrl);
    await prefs.remove(_kUsername);
    await _secure.delete(key: _kSubsonicPassword);
    await _secure.delete(key: _kJellyfinPassword);
    await _secure.delete(key: _kJellyfinToken);
    await _secure.delete(key: _kJellyfinUserId);
    _service = null;
    _savedUrl = '';
    _savedUsername = '';
    _results = const <ServerSong>[];
    _clearPlaylists();
    _status = 'Terputus dari server.';
    _error = null;
    notifyListeners();
  }

  Future<void> search(String query) async {
    final service = _service;
    if (service == null) {
      _error = 'Hubungkan dulu ke server kamu.';
      notifyListeners();
      return;
    }
    _searching = true;
    _error = null;
    notifyListeners();
    try {
      _results = await service.searchSongs(query);
      if (_results.isEmpty) {
        _status = 'Tidak ada lagu yang cocok di server kamu.';
      } else {
        _status = '${_results.length} lagu ditemukan.';
      }
    } on ServerException catch (e) {
      _error = e.message;
      _results = const <ServerSong>[];
    } finally {
      _searching = false;
      notifyListeners();
    }
  }

  void _clearPlaylists() {
    _serverPlaylists = const <ServerPlaylist>[];
    _playlistsLoaded = false;
    _playlistsError = null;
  }

  /// Muat daftar Playlist Server (Navidrome/Subsonic).
  /// No-op bila server aktif bukan Subsonic, sedang memuat, atau
  /// sudah pernah dimuat (kecuali [force] untuk Coba lagi/refresh).
  Future<void> loadServerPlaylists({bool force = false}) async {
    final service = _service;
    if (service is! SubsonicService) return;
    if (_playlistsLoading) return;
    if (_playlistsLoaded && !force) return;
    _playlistsLoading = true;
    _playlistsError = null;
    notifyListeners();
    try {
      _serverPlaylists = await service.fetchPlaylists();
      _playlistsLoaded = true;
    } on ServerException catch (e) {
      _playlistsError = e.message;
      _serverPlaylists = const <ServerPlaylist>[];
    } catch (e) {
      _playlistsError = 'Gagal memuat playlist server: $e';
      _serverPlaylists = const <ServerPlaylist>[];
    } finally {
      _playlistsLoading = false;
      notifyListeners();
    }
  }

  /// Isi satu Playlist Server; melempar [ServerException]
  /// dengan pesan siap tampil bila gagal.
  Future<List<ServerSong>> fetchPlaylistSongs(ServerPlaylist playlist) {
    final service = _service;
    if (service is! SubsonicService) {
      throw const ServerException(
        'Playlist Server hanya tersedia saat terhubung ke '
        'Navidrome/Subsonic.',
      );
    }
    return service.fetchPlaylistSongs(playlist.id);
  }

  Uri? playlistCoverUriFor(ServerPlaylist playlist) {
    final service = _service;
    if (service is! SubsonicService) return null;
    return service.playlistCoverUri(playlist);
  }

  /// Statistik Jellyfin untuk halaman Statistik; null bila
  /// server aktif bukan Jellyfin. Error server diteruskan apa
  /// adanya sebagai [ServerException].
  Future<JellyfinStatistics?> fetchJellyfinStatistics() async {
    final service = _service;
    if (service is! JellyfinService) return null;
    return service.fetchStatistics();
  }

  /// Antrean putar dari hasil pencarian saat ini.
  /// URL stream/cover dibangun di sini (berisi token, tidak di-log).
  List<QueueEntry> queueFromResults() => queueFromSongs(_results);

  /// Antrean putar dari daftar lagu server mana pun (mis. top 10
  /// statistik Jellyfin).
  List<QueueEntry> queueFromSongs(List<ServerSong> songs) {
    final service = _service;
    if (service == null) return const <QueueEntry>[];
    return songs
        .map(
          (song) => song.toQueueEntry(
            streamUri: service.streamUri(song),
            coverUri: service.coverUri(song),
            sourceLabel: _sourceLabelFor(service),
          ),
        )
        .toList();
  }

  Uri? coverUriFor(ServerSong song) => _service?.coverUri(song);

  /// URL file asli untuk download lagu server (berisi token, jangan di-log).
  Uri? streamUriFor(ServerSong song) => _service?.streamUri(song);

  /// Pencarian mentah untuk pencocokan playlist impor.
  /// Melempar bila belum terhubung; pemanggil menangani per lagu.
  Future<List<ServerSong>> searchSongsRaw(String query) {
    final service = _service;
    if (service == null) {
      throw const ServerException('Belum terhubung ke server.');
    }
    return service.searchSongs(query);
  }

  /// QueueEntry (URL stream kualitas asli) untuk satu lagu server.
  QueueEntry? entryFor(ServerSong song) {
    final service = _service;
    if (service == null) return null;
    return song.toQueueEntry(
      streamUri: service.streamUri(song),
      coverUri: service.coverUri(song),
      sourceLabel: _sourceLabelFor(service),
    );
  }

  String _sourceLabelFor(MusicServerService service) =>
      service.type == ServerType.jellyfin ? 'Jellyfin' : 'Navidrome';

  /// Tes Koneksi Jellyfin (Pengaturan > Jellyfin): login
  /// percobaan dengan kredensial yang diketik, menampilkan
  /// hasil/error asli server TANPA menyimpan apa pun dan tanpa
  /// mengubah koneksi yang sedang aktif. Password kosong +
  /// sudah terhubung ke URL/username yang sama = tes sesi
  /// tersimpan (ping).
  Future<bool> testJellyfinLogin({
    required String url,
    required String username,
    required String password,
  }) async {
    _busy = true;
    _error = null;
    _status = null;
    notifyListeners();
    try {
      final baseUrl = normalizeServerUrl(url);
      if (username.trim().isEmpty) {
        throw const ServerException('Username masih kosong.');
      }
      if (password.isEmpty) {
        if (jellyfinConnected &&
            baseUrl == _savedUrl &&
            username.trim() == _savedUsername) {
          await _service!.ping();
          _status = 'Koneksi Jellyfin OK ke $baseUrl '
              '(sesi tersimpan).';
          return true;
        }
        throw const ServerException(
          'Password masih kosong. Isi password untuk tes login.',
        );
      }
      await JellyfinService.login(
        baseUrl: baseUrl,
        username: username.trim(),
        password: password,
      );
      _status = 'Tes koneksi berhasil: login Jellyfin ke '
          '$baseUrl diterima. Belum disimpan — tekan Simpan '
          'untuk menyimpan kredensial.';
      return true;
    } on ServerException catch (e) {
      _error = e.message;
      return false;
    } catch (e) {
      _error = 'Tes koneksi Jellyfin gagal: $e';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Simpan Jellyfin (Pengaturan > Jellyfin): login dulu, lalu
  /// simpan URL/username (SharedPreferences) dan
  /// password/token/UserId (secure storage). Password kosong +
  /// URL/username sama dengan yang tersimpan = kredensial lama
  /// dipertahankan. Menggantikan koneksi Navidrome bila ada
  /// (satu server aktif).
  Future<bool> saveJellyfin({
    required String url,
    required String username,
    required String password,
  }) async {
    if (password.isEmpty) {
      String baseUrl;
      try {
        baseUrl = normalizeServerUrl(url);
      } on ServerException catch (e) {
        _error = e.message;
        _status = null;
        notifyListeners();
        return false;
      }
      if (jellyfinConnected &&
          baseUrl == _savedUrl &&
          username.trim() == _savedUsername) {
        _error = null;
        _status = 'Kredensial Jellyfin untuk $baseUrl sudah '
            'tersimpan.';
        notifyListeners();
        return true;
      }
      _error = 'Password masih kosong.';
      _status = null;
      notifyListeners();
      return false;
    }
    return connect(
      type: ServerType.jellyfin,
      url: url,
      username: username,
      password: password,
    );
  }

  /// Keluar dari Jellyfin + hapus kredensial tersimpan
  /// (password/token/UserId secure storage dan URL/username).
  Future<void> disconnectJellyfin() => disconnect();
  Future<bool> testMonochrome(String url) => connect(type: ServerType.monochrome, url: url, username: 'monochrome', password: 'monochrome');
  Future<bool> saveMonochrome(String url) => connect(type: ServerType.monochrome, url: url, username: 'monochrome', password: 'monochrome');
  Future<void> disconnectMonochrome() => disconnect();
}
