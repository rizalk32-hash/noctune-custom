import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/server_song.dart';
import 'music_server_service.dart';

class MonochromeService implements MusicServerService {
  MonochromeService({
    required String baseUrl,
    http.Client? client,
  })  : baseUrl = normalizeServerUrl(baseUrl),
        _client = client ?? http.Client();

  static const String defaultServerUrl = 'https://monochrome.tf';

  @override
  ServerType get type => ServerType.monochrome;

  @override
  final String baseUrl;

  final http.Client _client;
  final Map<String, Uri> _resolvedStreamCache = <String, Uri>{};

  Uri _buildUri(String path, [Map<String, String>? query]) {
    final base = Uri.parse(baseUrl);
    final basePath = base.path.endsWith('/')
        ? base.path.substring(0, base.path.length - 1)
        : base.path;
    final cleanPath = path.startsWith('/') ? path : '/$path';
    return base.replace(
      path: '$basePath$cleanPath',
      queryParameters: (query == null || query.isEmpty) ? null : query,
    );
  }

  Future<dynamic> _getJson(Uri uri) async {
    http.Response response;
    try {
      response = await _client.get(
        uri,
        headers: const <String, String>{
          'Accept': 'application/json',
          'User-Agent': 'NoctuneMusicPlayer/1.0',
        },
      ).timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const ServerException('Server Monochrome timeout (lebih dari 15 detik).');
    } on SocketException catch (e) {
      throw ServerException('Server Monochrome tidak terjangkau: ${e.message}');
    } on http.ClientException catch (e) {
      throw ServerException('Gagal menghubungi server Monochrome: ${e.message}');
    }

    if (response.statusCode != 200) {
      throw ServerException('Server Monochrome HTTP ${response.statusCode}.');
    }

    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw const ServerException('Balasan server Monochrome bukan JSON valid.');
    }
  }

  @override
  Future<void> ping() async {
    final uri = _buildUri('/search/', const <String, String>{'s': 'test'});
    final body = await _getJson(uri);
    if (body == null) {
      throw const ServerException('Balasan server Monochrome kosong.');
    }
  }

  List<Map<String, dynamic>> _extractItems(dynamic body) {
    if (body is List) {
      return body.whereType<Map<String, dynamic>>().toList();
    }
    if (body is Map<String, dynamic>) {
      for (final key in const ['items', 'tracks', 'results', 'data']) {
        final v = body[key];
        if (v is List) {
          return v.whereType<Map<String, dynamic>>().toList();
        }
        if (v is Map<String, dynamic>) {
          final nested = _extractItems(v);
          if (nested.isNotEmpty) return nested;
        }
      }
    }
    return const <Map<String, dynamic>>[];
  }

  String? _coverUrlFromMap(Map<String, dynamic> json) {
    final direct = json['coverUrl'] ?? json['artworkUrl'] ?? json['thumbnail'];
    if (direct is String && direct.startsWith('http')) return direct;
    final album = json['album'];
    String? coverUuid;
    if (album is Map<String, dynamic>) {
      coverUuid = album['cover']?.toString();
    }
    coverUuid ??= json['cover']?.toString();
    if (coverUuid == null || coverUuid.isEmpty || coverUuid == 'null') {
      return null;
    }
    if (coverUuid.startsWith('http')) return coverUuid;
    final path = coverUuid.replaceAll('-', '/');
    return 'https://tidal.com';
  }

  ServerSong? _parseSong(Map<String, dynamic> raw) {
    final json = raw['item'] is Map<String, dynamic>
        ? raw['item'] as Map<String, dynamic>
        : raw;
    final id = (json['id'] ?? json['trackId'] ?? '').toString().trim();
    if (id.isEmpty) return null;

    final title = (json['title'] ?? json['name'] ?? 'Tanpa Judul').toString();
    String artist = 'Artis Tidak Diketahui';
    final artists = json['artists'];
    if (artists is List && artists.isNotEmpty) {
      final names = artists
          .map((e) => e is Map ? (e['name']?.toString() ?? '') : e.toString())
          .where((s) => s.isNotEmpty)
          .toList();
      if (names.isNotEmpty) artist = names.join(', ');
    } else if (json['artist'] is Map) {
      artist = (json['artist']['name'] ?? artist).toString();
    } else if (json['artist'] is String && (json['artist'] as String).isNotEmpty) {
      artist = json['artist'] as String;
    }

    String albumTitle = 'Single';
    if (json['album'] is Map) {
      albumTitle = (json['album']['title'] ?? json['album']['name'] ?? albumTitle).toString();
    } else if (json['album'] is String && (json['album'] as String).isNotEmpty) {
      albumTitle = json['album'] as String;
    }

    final durRaw = json['duration'];
    int? durSec;
    if (durRaw is num) {
      durSec = durRaw > 10000 ? (durRaw / 1000).round() : durRaw.round();
    } else if (durRaw is String) {
      durSec = int.tryParse(durRaw);
    }

    final quality = (json['audioQuality'] ?? 'LOSSLESS').toString().toUpperCase();
    final isLossless = quality.contains('LOSSLESS') || quality.contains('HI_RES');

    return ServerSong(
      id: id,
      title: title,
      artist: artist,
      album: albumTitle,
      duration: durSec != null ? Duration(seconds: durSec) : null,
      codec: isLossless ? 'FLAC' : 'AAC',
      bitRateKbps: isLossless ? 1411 : 320,
      bitDepth: quality.contains('HI_RES') ? 24 : (isLossless ? 16 : null),
      sampleRateHz: isLossless ? 44100 : null,
      channels: 2,
      sourceName: 'Monochrome',
      coverId: _coverUrlFromMap(json),
    );
  }

  @override
  Future<List<ServerSong>> searchSongs(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const <ServerSong>[];
    final uri = _buildUri('/search/', <String, String>{'s': trimmed});
    final body = await _getJson(uri);
    final items = _extractItems(body);
    return items
        .map(_parseSong)
        .whereType<ServerSong>()
        .toList();
  }

  Uri? _extractStreamUriFromPayload(dynamic payload) {
    if (payload is String) {
      if (payload.startsWith('http')) return Uri.tryParse(payload);
      try {
        final decoded = utf8.decode(base64Decode(payload));
        final parsed = jsonDecode(decoded);
        return _extractStreamUriFromPayload(parsed);
      } catch (_) {
        return null;
      }
    }
    if (payload is List && payload.isNotEmpty) {
      for (final item in payload) {
        final found = _extractStreamUriFromPayload(item);
        if (found != null) return found;
      }
    }
    if (payload is Map<String, dynamic>) {
      for (final key in const [
        'OriginalTrackUrl',
        'originalTrackUrl',
        'streamUrl',
        'stream_url',
        'url',
      ]) {
        final val = payload[key];
        if (val is String && val.startsWith('http')) {
          return Uri.tryParse(val);
        }
      }
      if (payload['urls'] is List) {
        for (final u in payload['urls'] as List) {
          if (u is String && u.startsWith('http')) {
            return Uri.tryParse(u);
          }
        }
      }
      if (payload['manifest'] is String) {
        final fromManifest = _extractStreamUriFromPayload(payload['manifest']);
        if (fromManifest != null) return fromManifest;
      }
      if (payload['data'] != null) {
        final fromData = _extractStreamUriFromPayload(payload['data']);
        if (fromData != null) return fromData;
      }
    }
    return null;
  }

  Future<Uri> resolvePlayableUri(String trackId) async {
    final cached = _resolvedStreamCache[trackId];
    if (cached != null) return cached;

    for (final quality in const ['LOSSLESS', 'HIGH']) {
      try {
        final uri = _buildUri('/track/', <String, String>{
          'id': trackId,
          'quality': quality,
        });
        final body = await _getJson(uri);
        final resolved = _extractStreamUriFromPayload(body);
        if (resolved != null) {
          _resolvedStreamCache[trackId] = resolved;
          return resolved;
        }
      } catch (_) {
        // Coba quality berikutnya
      }
    }
    throw ServerException('URL audio Monochrome tidak ditemukan untuk track $trackId.');
  }

  @override
  Uri streamUri(ServerSong song) {
    return _resolvedStreamCache[song.id] ??
        _buildUri('/track/', <String, String>{
          'id': song.id,
          'quality': 'LOSSLESS',
        });
  }

  @override
  Uri? coverUri(ServerSong song) {
    final c = song.coverId;
    if (c == null || c.isEmpty) return null;
    if (c.startsWith('http')) return Uri.tryParse(c);
    return null;
  }
}
