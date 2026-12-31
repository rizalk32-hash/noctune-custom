import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../models/server_playlist.dart';
import '../models/server_song.dart';
import 'music_server_service.dart';

/// Klien Subsonic API untuk server milik user sendiri
/// (Navidrome, Airsonic, Gonic, dan server kompatibel Subsonic lain).
///
/// Auth memakai skema token resmi Subsonic:
/// t = md5(password + salt), s = salt acak, u = username.
/// Password tidak pernah dikirim apa adanya, dan URL hasil
/// (yang berisi token) tidak pernah di-log.
class SubsonicService implements MusicServerService {
  SubsonicService({
    required this.baseUrl,
    required this.username,
    required this.password,
    http.Client? client,
  }) : _client = client ?? http.Client();

  @override
  final String baseUrl;
  final String username;
  final String password;
  final http.Client _client;

  static const String _apiVersion = '1.16.1';
  static const String _clientName = 'Noctune';

  @override
  ServerType get type => ServerType.subsonic;

  String _randomSalt() {
    final random = Random.secure();
    const chars =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    return List<String>.generate(
      12,
      (_) => chars[random.nextInt(chars.length)],
    ).join();
  }

  Uri _buildUri(String endpoint, [Map<String, String> extra = const {}]) {
    final salt = _randomSalt();
    final token = md5.convert(utf8.encode('$password$salt')).toString();
    final base = Uri.parse(baseUrl);
    return base.replace(
      path: '${base.path}/rest/$endpoint',
      queryParameters: <String, String>{
        'u': username,
        't': token,
        's': salt,
        'v': _apiVersion,
        'c': _clientName,
        'f': 'json',
        ...extra,
      },
    );
  }

  Future<Map<String, dynamic>> _getJson(
    String endpoint, [
    Map<String, String> extra = const {},
  ]) async {
    final http.Response response;
    try {
      response = await _client
          .get(_buildUri(endpoint, extra))
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw const ServerException(
        'Tidak bisa menghubungi server. Periksa URL, '
        'pastikan HP dan server satu jaringan (atau server bisa diakses '
        'dari internet lewat HTTPS), lalu coba lagi.',
      );
    }
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const ServerException(
        'Login ditolak server (401). Periksa username dan password.',
      );
    }
    if (response.statusCode != 200) {
      throw ServerException(
        'Server membalas HTTP ${response.statusCode}. '
        'Periksa URL server (apakah ini server Navidrome/Subsonic?).',
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw const ServerException(
        'Balasan server bukan JSON Subsonic. Periksa URL server.',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw const ServerException('Balasan server tidak dikenali.');
    }
    final root = decoded['subsonic-response'];
    if (root is! Map<String, dynamic>) {
      throw const ServerException(
        'Balasan server bukan format Subsonic. Periksa URL server.',
      );
    }
    if (root['status'] != 'ok') {
      final error = root['error'];
      final message =
          error is Map<String, dynamic> ? (error['message'] as String?) : null;
      throw ServerException(
        message == null || message.isEmpty
            ? 'Server menolak permintaan. Periksa username/password.'
            : 'Server menolak: $message',
      );
    }
    return root;
  }

  @override
  Future<void> ping() async {
    await _getJson('ping.view');
  }

  @override
  Future<List<ServerSong>> searchSongs(String query) async {
    final root = await _getJson('search3.view', <String, String>{
      'query': query.trim().isEmpty ? ' ' : query.trim(),
      'songCount': '100',
      'albumCount': '0',
      'artistCount': '0',
    });
    final result = root['searchResult3'];
    if (result is! Map<String, dynamic>) return const <ServerSong>[];
    return _asList(result['song']).map(_parseSong).toList();
  }

  /// Daftar playlist di server (getPlaylists.view).
  Future<List<ServerPlaylist>> fetchPlaylists() async {
    final root = await _getJson('getPlaylists.view');
    final playlists = root['playlists'];
    if (playlists is! Map<String, dynamic>) {
      return const <ServerPlaylist>[];
    }
    return _asList(playlists['playlist']).map(_parsePlaylist).toList();
  }

  /// Isi satu playlist (getPlaylist.view?id=...), urutan server.
  Future<List<ServerSong>> fetchPlaylistSongs(String playlistId) async {
    final root = await _getJson('getPlaylist.view', <String, String>{
      'id': playlistId,
    });
    final playlist = root['playlist'];
    if (playlist is! Map<String, dynamic>) return const <ServerSong>[];
    return _asList(playlist['entry']).map(_parseSong).toList();
  }

  ServerPlaylist _parsePlaylist(Map<String, dynamic> json) {
    int? asInt(Object? v) => v is num ? v.toInt() : int.tryParse('$v');
    return ServerPlaylist(
      id: '${json['id'] ?? ''}',
      name: (json['name'] as String?) ?? 'Tanpa Nama',
      songCount: asInt(json['songCount']),
      coverId: json['coverArt'] as String?,
    );
  }

  /// URL cover playlist (getCoverArt.view + auth), atau null.
  Uri? playlistCoverUri(ServerPlaylist playlist) {
    final coverId = playlist.coverId;
    if (coverId == null || coverId.isEmpty) return null;
    return _buildUri('getCoverArt.view', <String, String>{
      'id': coverId,
      'size': '600',
    });
  }

  /// Beberapa server mengembalikan satu objek, bukan array, untuk
  /// hasil tunggal. Normalisasi keduanya menjadi List.
  List<Map<String, dynamic>> _asList(Object? value) {
    if (value is List) {
      return value.whereType<Map<String, dynamic>>().toList();
    }
    if (value is Map<String, dynamic>) return <Map<String, dynamic>>[value];
    return const <Map<String, dynamic>>[];
  }

  ServerSong _parseSong(Map<String, dynamic> json) {
    int? asInt(Object? v) => v is num ? v.toInt() : int.tryParse('$v');
    final durationSec = asInt(json['duration']);
    return ServerSong(
      id: '${json['id'] ?? ''}',
      title: (json['title'] as String?) ?? 'Tanpa Judul',
      artist: (json['artist'] as String?) ?? 'Artis Tidak Diketahui',
      album: (json['album'] as String?) ?? 'Album Tidak Diketahui',
      duration: durationSec == null ? null : Duration(seconds: durationSec),
      codec: (json['suffix'] as String?) ??
          (json['contentType'] as String?)?.split('/').last,
      bitRateKbps: asInt(json['bitRate']),
      // OpenSubsonic (Navidrome baru) bisa melaporkan dua field ini.
      bitDepth: asInt(json['bitDepth']),
      sampleRateHz: asInt(json['samplingRate']),
      sourceName: 'Navidrome',
      coverId: json['coverArt'] as String?,
    );
  }

  @override
  Uri streamUri(ServerSong song) {
    // format=raw = file asli dari server user, tanpa transcode,
    // jadi FLAC hi-res tetap hi-res.
    return _buildUri('stream.view', <String, String>{
      'id': song.id,
      'format': 'raw',
    });
  }

  @override
  Uri? coverUri(ServerSong song) {
    final coverId = song.coverId;
    if (coverId == null || coverId.isEmpty) return null;
    return _buildUri('getCoverArt.view', <String, String>{
      'id': coverId,
      'size': '600',
    });
  }
}
