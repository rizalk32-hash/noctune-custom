import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/server_song.dart';
import 'music_server_service.dart';

/// Klien Jellyfin untuk server milik user sendiri (v22).
///
/// Spesifikasi persis:
/// - Login: POST {server}/Users/AuthenticateByName, body
///   {"Username","Pw"}, header Content-Type application/json dan
///   X-Emby-Authorization: MediaBrowser Client="Noctune",
///   Device="Android", DeviceId="noctune-android", Version="1.0".
/// - Pencarian: GET {server}/Items?userId=..&Recursive=true&
///   IncludeItemTypes=Audio&SearchTerm=..&
///   Fields=MediaStreams,Album,Artists&Limit=50,
///   header X-Emby-Token.
/// - Daftar Semua Lagu (kata kunci kosong): pagination
///   StartIndex + Limit=100, SortBy=SortName Ascending, sampai
///   terkumpul TotalRecordCount lagu.
/// - Stream file asli: {server}/Audio/{Id}/stream?static=true&
///   api_key={AccessToken} (tanpa transcode).
/// - Cover: {server}/Items/{Id}/Images/Primary?maxWidth=500&
///   quality=90 (+api_key karena Image.network tidak bisa
///   mengirim header auth).
///
/// Password hanya input user; penyimpanan (secure storage)
/// dilakukan ServerController. URL stream/cover berisi token:
/// jangan pernah di-log, dan pesan error tidak pernah memuat
/// password/token.
/// Satu artis pada statistik Jellyfin: nama + total PlayCount
/// lagu-lagunya pada sampel yang diagregasikan.
class JellyfinArtistStat {
  const JellyfinArtistStat({required this.name, required this.playCount});

  final String name;
  final int playCount;
}

/// Statistik library Jellyfin untuk halaman Statistik.
///
/// [topArtists] diagregasikan dari [artistSampleSize] lagu
/// teratas menurut PlayCount (maks
/// [JellyfinService.artistSampleLimit]); bila [totalSongs] lebih
/// besar dari sampel, UI wajib melabeli agregasi sampel itu.
class JellyfinStatistics {
  const JellyfinStatistics({
    required this.topSongs,
    required this.topArtists,
    required this.totalSongs,
    required this.totalAlbums,
    required this.totalArtists,
    required this.artistSampleSize,
  });

  final List<ServerSong> topSongs;
  final List<JellyfinArtistStat> topArtists;
  final int totalSongs;
  final int totalAlbums;
  final int totalArtists;
  final int artistSampleSize;

  bool get artistSampleIsPartial => artistSampleSize < totalSongs;
}

class JellyfinService implements MusicServerService {
  JellyfinService({
    required String baseUrl,
    required this.accessToken,
    required this.userId,
    http.Client? client,
  })  : baseUrl = stripTrailingSlashes(baseUrl),
        _client = client ?? http.Client();

  @override
  final String baseUrl;
  final String accessToken;
  final String userId;
  final http.Client _client;

  /// URL default form Pengaturan > Jellyfin: server di HP yang
  /// sama (cleartext http hanya diizinkan untuk localhost —
  /// lihat network_security_config.xml).
  static const String defaultServerUrl = 'http://127.0.0.1:8096';

  static const String clientName = 'Noctune';
  static const String deviceName = 'Android';
  static const String deviceId = 'noctune-android';
  static const String clientVersion = '1.0';

  /// Ukuran halaman daftar Semua Lagu Jellyfin (v22).
  static const int allSongsPageSize = 100;

  /// Pengaman loop pagination: maks 1000 halaman (100.000 lagu).
  static const int allSongsMaxPages = 1000;

  /// Jumlah lagu teratas pada halaman Statistik.
  static const int topSongsLimit = 10;

  /// Jumlah artis teratas pada halaman Statistik.
  static const int topArtistsLimit = 5;

  /// Sampel lagu terurut PlayCount untuk agregasi artis
  /// teratas. Diagregasikan apa adanya; UI melabeli bila
  /// sampel ini belum mencakup seluruh library.
  static const int artistSampleLimit = 200;

  @override
  ServerType get type => ServerType.jellyfin;

  /// Hilangkan "/" di akhir URL server (normalisasi trailing
  /// slash), mis. "http://127.0.0.1:8096/" -> tanpa slash.
  static String stripTrailingSlashes(String url) {
    var value = url.trim();
    while (value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    return value;
  }

  /// Nilai header Authorization MediaBrowser untuk login (v21).
  static String authHeaderValue() =>
      'MediaBrowser Client="$clientName", Device="$deviceName", '
      'DeviceId="$deviceId", Version="$clientVersion"';

  /// Header Authorization setelah login: MediaBrowser Token="...".
  static String tokenHeaderValue(String token) => 'MediaBrowser Token="$token"';

  static Uri loginUri(String baseUrl) =>
      Uri.parse('${stripTrailingSlashes(baseUrl)}/Users/AuthenticateByName');

  static Uri searchUri(String baseUrl, String userId, String query) {
    return Uri.parse('${stripTrailingSlashes(baseUrl)}/Items').replace(
      queryParameters: <String, String>{
        'userId': userId,
        'Recursive': 'true',
        'IncludeItemTypes': 'Audio',
        'SearchTerm': query.trim(),
        'Fields': 'MediaStreams,Album,Artists',
        'Limit': '50',
      },
    );
  }

  /// URI satu halaman daftar Semua Lagu (v22): tanpa SearchTerm,
  /// urut SortName Ascending, pagination StartIndex/Limit.
  static Uri allSongsUri(String baseUrl, String userId, int startIndex) {
    return Uri.parse('${stripTrailingSlashes(baseUrl)}/Items').replace(
      queryParameters: <String, String>{
        'userId': userId,
        'Recursive': 'true',
        'IncludeItemTypes': 'Audio',
        'Fields': 'MediaStreams,Album,Artists',
        'SortBy': 'SortName',
        'SortOrder': 'Ascending',
        'StartIndex': '$startIndex',
        'Limit': '$allSongsPageSize',
      },
    );
  }

  /// URI lagu terurut PlayCount untuk statistik:
  /// GET /Users/{userId}/Items?SortBy=PlayCount&SortOrder=
  /// Descending. Fields memuat UserData agar PlayCount terbaca.
  static Uri mostPlayedUri(String baseUrl, String userId, int limit) {
    return Uri.parse(
      '${stripTrailingSlashes(baseUrl)}/Users/$userId/Items',
    ).replace(
      queryParameters: <String, String>{
        'Recursive': 'true',
        'IncludeItemTypes': 'Audio',
        'Fields': 'MediaStreams,Album,Artists,UserData',
        'SortBy': 'PlayCount',
        'SortOrder': 'Descending',
        'Limit': '$limit',
      },
    );
  }

  /// URI hitung total satu tipe item library (lagu/album/artis)
  /// dari TotalRecordCount, tanpa mengambil itemnya.
  static Uri libraryCountUri(String baseUrl, String userId, String itemType) {
    return Uri.parse(
      '${stripTrailingSlashes(baseUrl)}/Users/$userId/Items',
    ).replace(
      queryParameters: <String, String>{
        'Recursive': 'true',
        'IncludeItemTypes': itemType,
        'Limit': '0',
      },
    );
  }

  static Uri streamUriFor(String baseUrl, String itemId, String token) {
    return Uri.parse(
      '${stripTrailingSlashes(baseUrl)}/Audio/$itemId/stream',
    ).replace(
      queryParameters: <String, String>{
        'static': 'true',
        'api_key': token,
      },
    );
  }

  static Uri coverUriFor(String baseUrl, String itemId, String token) {
    return Uri.parse(
      '${stripTrailingSlashes(baseUrl)}/Items/$itemId/Images/Primary',
    ).replace(
      queryParameters: <String, String>{
        'maxWidth': '500',
        'quality': '90',
        'api_key': token,
      },
    );
  }

  /// Pesan error dari balasan HTTP server: status + isi body asli
  /// (dipotong wajar). [secrets] (password/token) dibuang dari
  /// body bila kebetulan muncul, supaya tidak pernah tampil.
  static String httpErrorMessage(
    String action,
    int statusCode,
    String body, {
    List<String> secrets = const <String>[],
  }) {
    var excerpt = body.trim();
    for (final secret in secrets) {
      if (secret.isNotEmpty) excerpt = excerpt.replaceAll(secret, '•••');
    }
    excerpt = excerpt.replaceAll(RegExp(r'\s+'), ' ').trim();
    const maxLength = 300;
    if (excerpt.length > maxLength) {
      excerpt = '${excerpt.substring(0, maxLength)}…';
    }
    if (excerpt.isEmpty) {
      return '$action gagal: server membalas HTTP $statusCode.';
    }
    return '$action gagal (HTTP $statusCode): $excerpt';
  }

  /// Parse balasan login: ambil AccessToken + User.Id.
  /// Melempar [ServerException] bila bentuknya tidak dikenali.
  static ({String accessToken, String userId}) parseLoginResponse(
    String body,
  ) {
    final Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      throw const ServerException('Balasan login Jellyfin tidak dikenali.');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const ServerException('Balasan login Jellyfin tidak dikenali.');
    }
    final token = decoded['AccessToken'] as String?;
    final user = decoded['User'];
    final userId = user is Map<String, dynamic> ? user['Id'] as String? : null;
    if (token == null || token.isEmpty || userId == null || userId.isEmpty) {
      throw const ServerException(
        'Login berhasil tapi AccessToken/User.Id tidak diterima. '
        'Coba lagi.',
      );
    }
    return (accessToken: token, userId: userId);
  }

  /// Login percobaan / login untuk disimpan. Tidak menyimpan
  /// apa pun sendiri — pemanggil (ServerController) yang
  /// memutuskan menyimpan kredensial ke secure storage.
  static Future<JellyfinService> login({
    required String baseUrl,
    required String username,
    required String password,
    http.Client? client,
  }) async {
    final normalized = normalizeServerUrl(baseUrl);
    final httpClient = client ?? http.Client();
    final http.Response response;
    try {
      response = await httpClient
          .post(
            loginUri(normalized),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': authHeaderValue(),
              'X-Emby-Authorization': authHeaderValue(),
            },
            body: jsonEncode(<String, String>{
              // Username di-trim; password TIDAK di-trim.
              'Username': username.trim(),
              'Pw': password,
            }),
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const ServerException(
        'Login Jellyfin timeout: server tidak membalas dalam 15 '
        'detik. Periksa URL, port (biasanya 8096), dan apakah '
        'server menyala.',
      );
    } on SocketException catch (e) {
      throw ServerException(
        'Tidak bisa menghubungi server Jellyfin (jaringan): '
        '${e.message}. Periksa URL dan jaringan kamu. Catatan: '
        'http ke IP LAN (192.168.x.x/10.x.x.x) dibatasi Android; '
        'pakai 127.0.0.1 (server di HP yang sama), HTTPS, atau VPN.',
      );
    } on http.ClientException catch (e) {
      throw ServerException(
        'Tidak bisa menghubungi server Jellyfin (jaringan): '
        '${e.message}. Periksa URL dan jaringan kamu.',
      );
    }

    if (response.statusCode != 200) {
      throw ServerException(
        httpErrorMessage(
          'Login Jellyfin',
          response.statusCode,
          response.body,
          secrets: <String>[password],
        ),
      );
    }

    final parsed = parseLoginResponse(response.body);
    return JellyfinService(
      baseUrl: normalized,
      accessToken: parsed.accessToken,
      userId: parsed.userId,
      client: client,
    );
  }

  Map<String, String> get _authHeaders => <String, String>{
        'Accept': 'application/json',
        'Authorization': tokenHeaderValue(accessToken),
        'X-Emby-Token': accessToken,
      };

  @override
  Future<void> ping() async {
    // Token masih valid? Minta info user saat ini.
    final http.Response response;
    try {
      response = await _client
          .get(
            Uri.parse('$baseUrl/Users/$userId'),
            headers: _authHeaders,
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const ServerException(
        'Tes koneksi Jellyfin timeout: server tidak membalas '
        'dalam 15 detik.',
      );
    } on SocketException catch (e) {
      throw ServerException(
        'Tidak bisa menghubungi server Jellyfin (jaringan): '
        '${e.message}.',
      );
    } on http.ClientException catch (e) {
      throw ServerException(
        'Tidak bisa menghubungi server Jellyfin (jaringan): '
        '${e.message}.',
      );
    }
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw ServerException(
        'Sesi Jellyfin kedaluwarsa (HTTP ${response.statusCode}). '
        'Silakan login ulang di Pengaturan > Jellyfin.',
      );
    }
    if (response.statusCode != 200) {
      throw ServerException(
        httpErrorMessage(
          'Tes koneksi Jellyfin',
          response.statusCode,
          response.body,
          secrets: <String>[accessToken],
        ),
      );
    }
  }

  @override
  Future<List<ServerSong>> searchSongs(String query) async {
    // Kata kunci kosong = daftar Semua Lagu: ambil seluruh katalog
    // dengan pagination (v22), bukan satu request Limit=50.
    if (query.trim().isEmpty) return _fetchAllSongs();
    final decoded = await _getItems(
      searchUri(baseUrl, userId, query),
      action: 'Pencarian Jellyfin',
    );
    return _parseItems(decoded);
  }

  /// Daftar Semua Lagu Jellyfin dengan pagination StartIndex +
  /// Limit=100 (v22). Berhenti bila terkumpul TotalRecordCount,
  /// halaman kosong/kurang dari Limit, atau batas halaman tercapai.
  /// Dedupe per Id bila halaman tumpang tindih; urutan server
  /// (SortName Ascending) dipertahankan.
  Future<List<ServerSong>> _fetchAllSongs() async {
    final collected = <ServerSong>[];
    final seenIds = <String>{};
    var startIndex = 0;
    for (var page = 0; page < allSongsMaxPages; page++) {
      final decoded = await _getItems(
        allSongsUri(baseUrl, userId, startIndex),
        action: 'Daftar lagu Jellyfin',
      );
      final items = _parseItems(decoded);
      if (items.isEmpty) break;
      for (final song in items) {
        if (song.id.isEmpty || seenIds.add(song.id)) {
          collected.add(song);
        }
      }
      final total = decoded['TotalRecordCount'];
      final totalCount = total is num ? total.toInt() : null;
      if (totalCount != null &&
          (collected.length >= totalCount ||
              startIndex + items.length >= totalCount)) {
        break;
      }
      if (items.length < allSongsPageSize) break;
      startIndex += items.length;
    }
    return collected;
  }

  /// Statistik Jellyfin: top 10 lagu (SortBy=PlayCount
  /// Descending), top 5 artis (agregasi PlayCount dari sampel
  /// [artistSampleLimit] lagu teratas), dan total lagu/album/
  /// artis dari TotalRecordCount. Error server diteruskan apa
  /// adanya lewat [_getItems].
  Future<JellyfinStatistics> fetchStatistics() async {
    final topDecoded = await _getItems(
      mostPlayedUri(baseUrl, userId, topSongsLimit),
      action: 'Statistik Jellyfin',
    );
    final sampleDecoded = await _getItems(
      mostPlayedUri(baseUrl, userId, artistSampleLimit),
      action: 'Statistik Jellyfin',
    );
    final sampleItems = _rawItems(sampleDecoded);
    final totals = await Future.wait<int>(<Future<int>>[
      _fetchLibraryCount('Audio'),
      _fetchLibraryCount('MusicAlbum'),
      _fetchLibraryCount('MusicArtist'),
    ]);
    return JellyfinStatistics(
      topSongs: _parseItems(topDecoded),
      topArtists: aggregateArtistPlayCounts(sampleItems),
      totalSongs: totals[0],
      totalAlbums: totals[1],
      totalArtists: totals[2],
      artistSampleSize: sampleItems.length,
    );
  }

  Future<int> _fetchLibraryCount(String itemType) async {
    final decoded = await _getItems(
      libraryCountUri(baseUrl, userId, itemType),
      action: 'Statistik Jellyfin',
    );
    return parseTotalRecordCount(decoded);
  }

  /// TotalRecordCount dari response /Items; fallback jumlah
  /// Items yang benar-benar diterima bila field itu absen.
  static int parseTotalRecordCount(Map<String, dynamic> decoded) {
    final total = decoded['TotalRecordCount'];
    if (total is num) return total.toInt();
    final parsed = int.tryParse('$total');
    if (parsed != null) return parsed;
    return _rawItems(decoded).length;
  }

  /// PlayCount satu item dari UserData.PlayCount; 0 bila server
  /// tidak melaporkannya.
  static int parsePlayCount(Map<String, dynamic> json) {
    final userData = json['UserData'];
    if (userData is Map<String, dynamic>) {
      final count = userData['PlayCount'];
      if (count is num) return count.toInt();
      return int.tryParse('$count') ?? 0;
    }
    return 0;
  }

  /// Agregasikan PlayCount per artis dari item mentah. Setiap
  /// artis pada Artists menerima PlayCount lagu itu penuh;
  /// tanpa Artists dipakai AlbumArtist. Hasil terurut total
  /// play menurun, nama menaik untuk seri, maks [limit].
  static List<JellyfinArtistStat> aggregateArtistPlayCounts(
    List<Map<String, dynamic>> items, {
    int limit = topArtistsLimit,
  }) {
    final totals = <String, int>{};
    for (final item in items) {
      final playCount = parsePlayCount(item);
      final names = <String>{};
      final artists = item['Artists'];
      if (artists is List) {
        for (final artist in artists) {
          final name = '$artist'.trim();
          if (name.isNotEmpty) names.add(name);
        }
      }
      if (names.isEmpty) {
        final albumArtist = (item['AlbumArtist'] as String?)?.trim();
        if (albumArtist != null && albumArtist.isNotEmpty) {
          names.add(albumArtist);
        }
      }
      for (final name in names) {
        totals[name] = (totals[name] ?? 0) + playCount;
      }
    }
    final stats = totals.entries
        .map(
          (entry) =>
              JellyfinArtistStat(name: entry.key, playCount: entry.value),
        )
        .toList()
      ..sort((a, b) {
        final byPlays = b.playCount.compareTo(a.playCount);
        return byPlays != 0
            ? byPlays
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return stats.take(limit).toList();
  }

  static List<Map<String, dynamic>> _rawItems(
    Map<String, dynamic> decoded,
  ) {
    final items = decoded['Items'];
    if (items is! List) return const <Map<String, dynamic>>[];
    return items.whereType<Map<String, dynamic>>().toList();
  }

  static List<ServerSong> _parseItems(Map<String, dynamic> decoded) {
    final items = decoded['Items'];
    if (items is! List) return const <ServerSong>[];
    return items.whereType<Map<String, dynamic>>().map(parseItemJson).toList();
  }

  /// GET /Items dengan header token v21; error menampilkan
  /// status + body asli server (token disensor).
  Future<Map<String, dynamic>> _getItems(
    Uri uri, {
    required String action,
  }) async {
    final http.Response response;
    try {
      response = await _client
          .get(uri, headers: _authHeaders)
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw ServerException(
        '$action timeout: server tidak membalas dalam 15 detik.',
      );
    } on SocketException catch (e) {
      throw ServerException(
        '$action gagal: server Jellyfin tidak terjangkau '
        '(jaringan): ${e.message}.',
      );
    } on http.ClientException catch (e) {
      throw ServerException(
        '$action gagal: server Jellyfin tidak terjangkau '
        '(jaringan): ${e.message}.',
      );
    }
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw ServerException(
        'Sesi Jellyfin kedaluwarsa (HTTP ${response.statusCode}). '
        'Silakan login ulang di Pengaturan > Jellyfin.',
      );
    }
    if (response.statusCode != 200) {
      throw ServerException(
        httpErrorMessage(
          action,
          response.statusCode,
          response.body,
          secrets: <String>[accessToken],
        ),
      );
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw ServerException('Balasan $action tidak dikenali.');
    }
    if (decoded is! Map<String, dynamic>) {
      return const <String, dynamic>{};
    }
    return decoded;
  }

  /// Parse satu item Audio Jellyfin. Badge kualitas dari
  /// MediaStreams top-level (sesuai Fields pencarian): Codec,
  /// SampleRate, BitDepth, Channels, BitRate. Fallback format
  /// lama MediaSources[].MediaStreams tetap didukung.
  static ServerSong parseItemJson(Map<String, dynamic> json) {
    int? asInt(Object? v) => v is num ? v.toInt() : int.tryParse('$v');

    final artists = json['Artists'];
    final artist = artists is List && artists.isNotEmpty
        ? artists.join(', ')
        : ((json['AlbumArtist'] as String?) ?? 'Artis Tidak Diketahui');

    // RunTimeTicks: satuan 100-nanosecond -> mikrodetik = ticks / 10.
    final ticks = asInt(json['RunTimeTicks']);
    final duration = ticks == null ? null : Duration(microseconds: ticks ~/ 10);

    String? codec;
    int? bitRateKbps;
    int? bitDepth;
    int? sampleRateHz;
    int? channels;

    void readStream(Map<String, dynamic> stream) {
      codec ??= stream['Codec'] as String?;
      bitDepth = asInt(stream['BitDepth']) ?? bitDepth;
      sampleRateHz = asInt(stream['SampleRate']) ?? sampleRateHz;
      channels = asInt(stream['Channels']) ?? channels;
      // MediaStreams memakai "BitRate", MediaSources "Bitrate".
      final bitrate = asInt(stream['BitRate']) ?? asInt(stream['Bitrate']);
      if (bitRateKbps == null && bitrate != null && bitrate > 0) {
        bitRateKbps = (bitrate / 1000).round();
      }
    }

    // Utama: MediaStreams top-level. Ambil stream Audio pertama;
    // bila tidak ada penanda Type, pakai MediaStreams[0].
    final topStreams = json['MediaStreams'];
    if (topStreams is List && topStreams.isNotEmpty) {
      final maps = topStreams.whereType<Map<String, dynamic>>().toList();
      if (maps.isNotEmpty) {
        final audio = maps.where((s) => s['Type'] == 'Audio').firstOrNull;
        readStream(audio ?? maps.first);
      }
    }

    // Fallback lama: MediaSources[0] (+ MediaStreams di dalamnya),
    // hanya mengisi field yang belum terisi dari top-level.
    final sources = json['MediaSources'];
    if (sources is List && sources.isNotEmpty) {
      final source = sources.first;
      if (source is Map<String, dynamic>) {
        codec ??= source['Container'] as String?;
        if (bitRateKbps == null) {
          final bitrate = asInt(source['Bitrate']);
          if (bitrate != null && bitrate > 0) {
            bitRateKbps = (bitrate / 1000).round();
          }
        }
        if (bitDepth == null || sampleRateHz == null || channels == null) {
          final streams = source['MediaStreams'];
          if (streams is List) {
            for (final stream in streams.whereType<Map<String, dynamic>>()) {
              if (stream['Type'] == 'Audio') {
                readStream(stream);
                break;
              }
            }
          }
        }
      }
    }

    final id = '${json['Id'] ?? ''}';
    return ServerSong(
      id: id,
      title: (json['Name'] as String?) ?? 'Tanpa Judul',
      artist: artist,
      album: (json['Album'] as String?) ?? 'Album Tidak Diketahui',
      duration: duration,
      codec: codec,
      bitRateKbps: bitRateKbps,
      bitDepth: bitDepth,
      sampleRateHz: sampleRateHz,
      channels: channels,
      sourceName: 'Jellyfin',
      // Hanya terisi bila response memang memuat UserData
      // (request statistik); pencarian biasa tetap null.
      playCount: json['UserData'] is Map<String, dynamic>
          ? parsePlayCount(json)
          : null,
      // Cover dari item lagu itu sendiri:
      // {server}/Items/{Id}/Images/Primary.
      coverId: id.isEmpty ? null : id,
    );
  }

  @override
  Uri streamUri(ServerSong song) => streamUriFor(baseUrl, song.id, accessToken);

  @override
  Uri? coverUri(ServerSong song) {
    final coverId = song.coverId;
    if (coverId == null || coverId.isEmpty) return null;
    return coverUriFor(baseUrl, coverId, accessToken);
  }
}
