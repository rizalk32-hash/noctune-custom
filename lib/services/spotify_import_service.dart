import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/imported_playlist.dart';

/// Error import Spotify dengan pesan siap tampil.
class SpotifyImportException implements Exception {
  const SpotifyImportException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Hasil membaca satu playlist Spotify (metadata saja).
class SpotifyPlaylistData {
  const SpotifyPlaylistData({required this.name, required this.tracks});
  final String name;
  final List<ImportedTrack> tracks;
}

/// Membaca DAFTAR LAGU playlist Spotify dari:
/// 1. File/teks CSV hasil ekspor (mis. Exportify) atau JSON.
/// 2. URL playlist publik lewat halaman embed publik Spotify
///    (tanpa Client ID/Secret), atau Web API dengan kredensial
///    milik user sendiri bila ia mengisinya (lanjutan/opsional).
///
/// Yang diambil hanya metadata (judul, artis, album, durasi, ISRC).
/// Audio Spotify ber-DRM dan tidak pernah diunduh/di-stream di sini;
/// lagu dicocokkan ke perpustakaan user sendiri oleh PlaylistMatcher.
class SpotifyImportService {
  SpotifyImportService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  // --- CSV -------------------------------------------------------------

  /// Parse CSV ekspor playlist. Toleran terhadap variasi nama kolom
  /// Exportify dan sejenisnya, mis.:
  /// "Track Name", "Artist Name(s)", "Album Name", "Duration (ms)",
  /// "Track URI", "ISRC", "Spotify ID", ...
  List<ImportedTrack> parseCsv(String text) {
    final rows = _parseCsvRows(text)
        .where((r) => r.any((c) => c.trim().isNotEmpty))
        .toList();
    if (rows.length < 2) {
      throw const SpotifyImportException(
        'CSV kosong atau hanya berisi header. Pastikan file hasil ekspor '
        'playlist Spotify (mis. dari Exportify).',
      );
    }
    final header = rows.first.map(_normalizeHeader).toList();
    int col(List<String> names) {
      for (final name in names) {
        final i = header.indexOf(name);
        if (i >= 0) return i;
      }
      return -1;
    }

    final titleCol = col(['track name', 'title', 'name', 'track', 'song']);
    final artistCol = col([
      'artist name(s)',
      'artist names',
      'artist name',
      'artists',
      'artist',
    ]);
    final albumCol = col(['album name', 'album']);
    final durationMsCol = col(['duration (ms)', 'duration ms', 'duration_ms']);
    final durationCol = col(['duration']);
    final isrcCol = col(['isrc']);
    final uriCol = col(['track uri', 'spotify uri', 'uri']);
    final idCol = col(['track id', 'spotify id', 'id']);

    if (titleCol < 0) {
      throw const SpotifyImportException(
        'Kolom judul lagu tidak ditemukan di CSV. Kolom yang dikenali '
        'mis. "Track Name" (format Exportify).',
      );
    }

    String cell(List<String> row, int index) =>
        index >= 0 && index < row.length ? row[index].trim() : '';

    final tracks = <ImportedTrack>[];
    for (final row in rows.skip(1)) {
      final title = cell(row, titleCol);
      if (title.isEmpty) continue;
      int? durationMs = int.tryParse(cell(row, durationMsCol));
      durationMs ??= _parseDurationText(cell(row, durationCol));
      final uri = cell(row, uriCol);
      final idFromUri = uri.contains(':') ? uri.split(':').last : null;
      tracks.add(
        ImportedTrack(
          title: title,
          artist: cell(row, artistCol),
          album: cell(row, albumCol),
          durationMs: durationMs,
          isrc: cell(row, isrcCol).isEmpty ? null : cell(row, isrcCol),
          spotifyId: cell(row, idCol).isNotEmpty
              ? cell(row, idCol)
              : (idFromUri == null || idFromUri.isEmpty ? null : idFromUri),
        ),
      );
    }
    if (tracks.isEmpty) {
      throw const SpotifyImportException('Tidak ada lagu terbaca dari CSV.');
    }
    return tracks;
  }

  String _normalizeHeader(String value) =>
      value.replaceAll('﻿', '').trim().toLowerCase();

  int? _parseDurationText(String value) {
    if (value.isEmpty) return null;
    final asInt = int.tryParse(value);
    if (asInt != null) return asInt > 10000 ? asInt : asInt * 1000;
    final parts = value.split(':').map(int.tryParse).toList();
    if (parts.any((p) => p == null)) return null;
    var seconds = 0;
    for (final p in parts) {
      seconds = seconds * 60 + p!;
    }
    return seconds * 1000;
  }

  /// Parser CSV RFC 4180 sederhana: koma, kutip ganda, newline dalam kutip.
  List<List<String>> _parseCsvRows(String text) {
    final rows = <List<String>>[];
    var row = <String>[];
    final field = StringBuffer();
    var inQuotes = false;
    var i = 0;
    final input = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    while (i < input.length) {
      final ch = input[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < input.length && input[i + 1] == '"') {
            field.write('"');
            i += 2;
            continue;
          }
          inQuotes = false;
          i++;
          continue;
        }
        field.write(ch);
        i++;
        continue;
      }
      if (ch == '"') {
        inQuotes = true;
        i++;
      } else if (ch == ',') {
        row.add(field.toString());
        field.clear();
        i++;
      } else if (ch == '\n') {
        row.add(field.toString());
        field.clear();
        rows.add(row);
        row = <String>[];
        i++;
      } else {
        field.write(ch);
        i++;
      }
    }
    if (field.isNotEmpty || row.isNotEmpty) {
      row.add(field.toString());
      rows.add(row);
    }
    return rows;
  }

  // --- JSON ------------------------------------------------------------

  /// Parse JSON ekspor playlist. Bentuk yang didukung:
  /// - Array objek: [{"title"/"Track Name": ..., "artist": ...}, ...]
  /// - {"tracks": [...]} / {"items": [{"track": {...}}]} (gaya Spotify API)
  List<ImportedTrack> parseJson(String text) {
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw const SpotifyImportException('File JSON tidak valid.');
    }
    final List<dynamic> items;
    if (decoded is List) {
      items = decoded;
    } else if (decoded is Map<String, dynamic>) {
      final raw = decoded['tracks'] ?? decoded['items'] ?? decoded['songs'];
      if (raw is List) {
        items = raw;
      } else if (raw is Map<String, dynamic> && raw['items'] is List) {
        items = raw['items'] as List<dynamic>;
      } else {
        throw const SpotifyImportException(
          'Struktur JSON tidak dikenali. Harus array lagu atau objek '
          'dengan kunci "tracks"/"items".',
        );
      }
    } else {
      throw const SpotifyImportException('Struktur JSON tidak dikenali.');
    }

    final tracks = <ImportedTrack>[];
    for (final item in items) {
      if (item is! Map<String, dynamic>) continue;
      final track = item['track'] is Map<String, dynamic>
          ? item['track'] as Map<String, dynamic>
          : item;
      final parsed = _trackFromJsonMap(track);
      if (parsed != null) tracks.add(parsed);
    }
    if (tracks.isEmpty) {
      throw const SpotifyImportException('Tidak ada lagu terbaca dari JSON.');
    }
    return tracks;
  }

  ImportedTrack? _trackFromJsonMap(Map<String, dynamic> map) {
    String pick(List<String> keys) {
      for (final key in keys) {
        final value = map[key];
        if (value is String && value.trim().isNotEmpty) return value.trim();
      }
      return '';
    }

    final title = pick(['title', 'Track Name', 'track_name', 'name', 'song']);
    if (title.isEmpty) return null;

    var artist = pick([
      'artist',
      'Artist Name(s)',
      'artist_name',
      'artists',
    ]);
    if (artist.isEmpty && map['artists'] is List) {
      artist = (map['artists'] as List<dynamic>)
          .map((a) => a is Map ? (a['name'] as String? ?? '') : '$a')
          .where((a) => a.isNotEmpty)
          .join(', ');
    }

    var album = pick(['album', 'Album Name', 'album_name']);
    if (album.isEmpty && map['album'] is Map) {
      album = (map['album'] as Map)['name'] as String? ?? '';
    }

    int? durationMs;
    final rawDuration =
        map['duration_ms'] ?? map['Duration (ms)'] ?? map['durationMs'];
    if (rawDuration is num) durationMs = rawDuration.toInt();

    String? isrc = pick(['isrc', 'ISRC']);
    if (isrc.isEmpty && map['external_ids'] is Map) {
      isrc = (map['external_ids'] as Map)['isrc'] as String? ?? '';
    }

    return ImportedTrack(
      title: title,
      artist: artist,
      album: album,
      durationMs: durationMs,
      isrc: isrc.isEmpty ? null : isrc,
      spotifyId: pick(['id', 'spotify_id', 'Track ID']).isEmpty
          ? null
          : pick(['id', 'spotify_id', 'Track ID']),
    );
  }

  /// Deteksi otomatis CSV vs JSON dari isi teks.
  List<ImportedTrack> parseAuto(String text) {
    final trimmed = text.trim();
    if (trimmed.startsWith('[') || trimmed.startsWith('{')) {
      return parseJson(trimmed);
    }
    return parseCsv(text);
  }

  // --- Halaman embed publik (tanpa Client ID/Secret) -------------------

  static const String _browserUserAgent =
      'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/126.0 Mobile Safari/537.36';

  /// Ambil daftar lagu playlist PUBLIK dari halaman embed Spotify.
  /// Hanya metadata playlist yang URL-nya ditempel pengguna; tidak
  /// mengambil audio/DRM/token dan tidak menyamar sebagai client
  /// resmi. Halaman embed bisa berubah/dibatasi Spotify dan daftar
  /// lagu bisa tidak selengkap CSV Exportify (cara paling lengkap).
  Future<SpotifyPlaylistData> fetchPublicPlaylist(String urlOrId) async {
    final playlistId = extractPlaylistId(urlOrId);
    if (playlistId == null) {
      throw const SpotifyImportException(
        'URL playlist tidak dikenali. Contoh: '
        'https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M',
      );
    }
    final headers = <String, String>{
      'User-Agent': _browserUserAgent,
      'Accept-Language': 'id-ID,id;q=0.9,en;q=0.8',
    };
    Object? lastError;
    for (final url in <String>[
      'https://open.spotify.com/embed/playlist/$playlistId',
      'https://open.spotify.com/playlist/$playlistId',
    ]) {
      try {
        final response = await _client
            .get(Uri.parse(url), headers: headers)
            .timeout(const Duration(seconds: 20));
        if (response.statusCode == 404) {
          throw const SpotifyImportException(
            'Playlist tidak ditemukan (404). Pastikan URL benar dan '
            'playlist-nya publik.',
          );
        }
        if (response.statusCode != 200) {
          lastError = 'HTTP ${response.statusCode}';
          continue;
        }
        final parsed = parseEmbedHtml(response.body);
        if (parsed != null && parsed.tracks.isNotEmpty) return parsed;
        lastError = 'daftar lagu tidak terbaca';
      } on SpotifyImportException {
        rethrow;
      } catch (e) {
        lastError = e;
      }
    }
    throw SpotifyImportException(
      'Gagal membaca playlist publik dari halaman Spotify ($lastError). '
      'Halaman embed bisa berubah atau dibatasi Spotify; cara paling '
      'lengkap adalah ekspor ke CSV lewat Exportify lalu import '
      'file-nya (Cara 1).',
    );
  }

  /// Parse HTML halaman embed/playlist publik Spotify.
  /// Utama: JSON __NEXT_DATA__ di
  /// props.pageProps.state.data.entity (name + trackList).
  /// Fallback: metadata OpenGraph + pola track di HTML.
  /// Mengembalikan null bila tidak ada lagu terbaca.
  static SpotifyPlaylistData? parseEmbedHtml(String html) {
    final nextData = RegExp(
      r'<script[^>]*id="__NEXT_DATA__"[^>]*>(.*?)</script>',
      dotAll: true,
    ).firstMatch(html);
    if (nextData != null) {
      try {
        Object? decoded;
        try {
          decoded = jsonDecode(nextData.group(1)!);
        } on FormatException {
          decoded = jsonDecode(_unescapeHtml(nextData.group(1)!));
        }
        // Jalur utama sesuai struktur embed saat ini; bila Spotify
        // mengubah susunannya, cari entity+trackList secara rekursif.
        final entity = _dig(decoded, <String>[
              'props',
              'pageProps',
              'state',
              'data',
              'entity',
            ]) ??
            _findEntityWithTrackList(decoded);
        if (entity is Map) {
          final name = (entity['name'] as String?)?.trim();
          final trackList = entity['trackList'];
          if (trackList is List) {
            final tracks = <ImportedTrack>[];
            for (final item in trackList) {
              if (item is! Map) continue;
              final title = (item['title'] as String?)?.trim() ?? '';
              if (title.isEmpty) continue;
              final uri = item['uri'] as String?;
              tracks.add(ImportedTrack(
                title: title,
                artist: ((item['subtitle'] as String?) ?? '')
                    .replaceAll('\u00a0', ' ')
                    .trim(),
                durationMs: (item['duration'] as num?)?.toInt(),
                spotifyId: uri != null && uri.contains(':')
                    ? uri.split(':').last
                    : null,
              ));
            }
            if (tracks.isNotEmpty) {
              return SpotifyPlaylistData(
                name:
                    (name == null || name.isEmpty) ? 'Playlist Spotify' : name,
                tracks: tracks,
              );
            }
          }
        }
      } on FormatException {
        // Lanjut ke fallback metadata.
      }
    }
    return _parseFallbackHtml(html);
  }

  static Object? _dig(Object? node, List<String> keys) {
    var current = node;
    for (final key in keys) {
      if (current is Map) {
        current = current[key];
      } else {
        return null;
      }
    }
    return current;
  }

  /// Cari rekursif map yang punya trackList (entity playlist),
  /// tahan perubahan susunan __NEXT_DATA__.
  static Map<dynamic, dynamic>? _findEntityWithTrackList(Object? node) {
    if (node is Map) {
      if (node['trackList'] is List) return node;
      for (final value in node.values) {
        final found = _findEntityWithTrackList(value);
        if (found != null) return found;
      }
    } else if (node is List) {
      for (final value in node) {
        final found = _findEntityWithTrackList(value);
        if (found != null) return found;
      }
    }
    return null;
  }

  /// Fallback: og:title untuk nama playlist dan pola tautan
  /// /track/{id} dengan teks "Judul" di halaman publik. Artis
  /// diambil dari pola "Judul · Artis" bila ada; sebisanya saja.
  static SpotifyPlaylistData? _parseFallbackHtml(String html) {
    String? meta(String property) {
      final m = RegExp(
        '<meta[^>]*(?:property|name)="$property"[^>]*content="([^"]*)"',
      ).firstMatch(html);
      return m == null ? null : _unescapeHtml(m.group(1)!).trim();
    }

    final ogTitle = meta('og:title');
    final tracks = <ImportedTrack>[];
    final seen = <String>{};
    final trackPattern = RegExp(
      r'href="(?:https://open\.spotify\.com)?(?:/intl-[a-z-]+)?/track/([A-Za-z0-9]+)"[^>]*>([^<]+)</a>',
    );
    for (final m in trackPattern.allMatches(html)) {
      final id = m.group(1)!;
      if (!seen.add(id)) continue;
      final text = _unescapeHtml(m.group(2)!).trim();
      if (text.isEmpty) continue;
      final parts = text.split(RegExp(r'\s*[·•]\s*'));
      tracks.add(ImportedTrack(
        title: parts.first.trim(),
        artist: parts.length > 1 ? parts.sublist(1).join(', ').trim() : '',
        spotifyId: id,
      ));
    }
    if (tracks.isEmpty) return null;
    return SpotifyPlaylistData(
      name: (ogTitle == null || ogTitle.isEmpty) ? 'Playlist Spotify' : ogTitle,
      tracks: tracks,
    );
  }

  static String _unescapeHtml(String value) => value
      .replaceAll('&quot;', '"')
      .replaceAll('&#x27;', "'")
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&amp;', '&');

  // --- Spotify Web API (kredensial milik user, opsional) ---------------

  /// Ambil ID playlist dari URL/URI/ID mentah.
  /// Contoh: https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M?si=...
  static String? extractPlaylistId(String input) {
    final value = input.trim();
    if (value.isEmpty) return null;
    final uriMatch =
        RegExp(r'spotify:playlist:([A-Za-z0-9]+)').firstMatch(value);
    if (uriMatch != null) return uriMatch.group(1);
    final urlMatch = RegExp(r'playlist/([A-Za-z0-9]+)').firstMatch(value);
    if (urlMatch != null) return urlMatch.group(1);
    if (RegExp(r'^[A-Za-z0-9]{10,}$').hasMatch(value)) return value;
    return null;
  }

  /// Ambil daftar lagu playlist publik memakai Client Credentials
  /// milik user. Hanya metadata; tidak ada audio yang diambil.
  Future<SpotifyPlaylistData> fetchPlaylist({
    required String urlOrId,
    required String clientId,
    required String clientSecret,
  }) async {
    final playlistId = extractPlaylistId(urlOrId);
    if (playlistId == null) {
      throw const SpotifyImportException(
        'URL/ID playlist tidak dikenali. Contoh: '
        'https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M',
      );
    }
    if (clientId.trim().isEmpty || clientSecret.trim().isEmpty) {
      throw const SpotifyImportException(
        'Isi Client ID & Client Secret dari app Spotify kamu sendiri '
        '(developer.spotify.com/dashboard), atau pakai cara file CSV.',
      );
    }

    final token = await _fetchToken(clientId.trim(), clientSecret.trim());
    final headers = <String, String>{'Authorization': 'Bearer $token'};

    // Nama playlist (gagal pun tidak fatal).
    var name = 'Playlist Spotify';
    final metaResponse = await _client.get(
      Uri.parse(
        'https://api.spotify.com/v1/playlists/$playlistId?fields=name',
      ),
      headers: headers,
    );
    if (metaResponse.statusCode == 200) {
      final decoded = jsonDecode(metaResponse.body);
      if (decoded is Map && decoded['name'] is String) {
        name = decoded['name'] as String;
      }
    } else {
      _throwForStatus(metaResponse.statusCode);
    }

    final tracks = <ImportedTrack>[];
    const limit = 100;
    var offset = 0;
    while (true) {
      final uri = Uri.parse(
        'https://api.spotify.com/v1/playlists/$playlistId/tracks'
        '?limit=$limit&offset=$offset'
        '&fields=items(track(name,artists(name),album(name),duration_ms,'
        'external_ids(isrc),id)),total',
      );
      final response = await _client.get(uri, headers: headers);
      if (response.statusCode != 200) {
        _throwForStatus(response.statusCode);
      }
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final items = decoded['items'] as List<dynamic>? ?? const [];
      for (final item in items) {
        if (item is! Map<String, dynamic>) continue;
        final track = item['track'];
        if (track is! Map<String, dynamic>) continue;
        final parsed = _trackFromJsonMap(track);
        if (parsed != null) tracks.add(parsed);
      }
      final total = (decoded['total'] as num?)?.toInt() ?? tracks.length;
      offset += items.length;
      if (items.isEmpty || offset >= total) break;
    }

    if (tracks.isEmpty) {
      throw const SpotifyImportException(
        'Playlist kosong atau tidak ada lagu yang bisa dibaca. '
        'Pastikan playlist-nya publik.',
      );
    }
    return SpotifyPlaylistData(name: name, tracks: tracks);
  }

  Future<String> _fetchToken(String clientId, String clientSecret) async {
    final basic = base64Encode(utf8.encode('$clientId:$clientSecret'));
    final response = await _client.post(
      Uri.parse('https://accounts.spotify.com/api/token'),
      headers: <String, String>{
        'Authorization': 'Basic $basic',
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      body: 'grant_type=client_credentials',
    );
    if (response.statusCode != 200) {
      if (response.statusCode == 400 || response.statusCode == 401) {
        throw const SpotifyImportException(
          'Client ID/Secret ditolak Spotify. Periksa lagi dari '
          'developer.spotify.com/dashboard, atau pakai cara file CSV.',
        );
      }
      _throwForStatus(response.statusCode);
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final token = decoded['access_token'] as String?;
    if (token == null || token.isEmpty) {
      throw const SpotifyImportException(
        'Spotify tidak memberikan access token. Coba lagi atau pakai CSV.',
      );
    }
    return token;
  }

  Never _throwForStatus(int statusCode) {
    throw SpotifyImportException(switch (statusCode) {
      401 => 'Akses Spotify ditolak (401). Periksa Client ID/Secret kamu, '
          'atau pakai cara file CSV.',
      403 => 'Spotify menolak akses playlist ini (403). Spotify membatasi '
          'sebagian akses API untuk app baru; cara paling andal adalah '
          'ekspor playlist ke CSV lalu import file-nya di sini.',
      404 => 'Playlist tidak ditemukan (404). Pastikan URL benar dan '
          'playlist-nya publik.',
      429 => 'Terlalu banyak permintaan ke Spotify (429). Tunggu sebentar '
          'lalu coba lagi.',
      _ => 'Spotify membalas error $statusCode. Coba lagi atau pakai CSV.',
    });
  }
}
