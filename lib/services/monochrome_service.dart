import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import '../models/server_song.dart';
import 'music_server_service.dart';

class MonochromeService implements MusicServerService {
  MonochromeService({
    required String baseUrl,
    http.Client? client,
  })  : baseUrl = normalizeServerUrl(baseUrl),
        _client = client ?? IOClient(HttpClient()..badCertificateCallback = (_, __, ___) => true);

  static const String defaultServerUrl = 'https://monochrome-api.samidy.com';

  static const List<String> _fallbackInstances = <String>[
    'https://monochrome-api.samidy.com',
    'https://api.monochrome.tf',
    'https://hifi.geeked.wtf',
    'https://tidal.kinoplus.online',
  ];

  static const List<String> _uptimeTrackers = <String>[
    'https://tidal-uptime.jiffy-puffs-1j.workers.dev',
    'https://tidal-uptime.props-76styles.workers.dev',
    'https://tidal-uptime.props-76styles.workers.dev',
  ];

  @override
  ServerType get type => ServerType.monochrome;

  @override
  final String baseUrl;

  final http.Client _client;
  final Map<String, Uri> _resolvedStreamCache = <String, Uri>{};
  List<String>? _dynamicInstances;

  Future<List<String>> _candidateBases() async {
    final ordered = <String>[];
    void addUnique(String raw) {
      final norm = normalizeServerUrl(raw);
      if (norm.startsWith('http') && !ordered.contains(norm)) {
        ordered.add(norm);
      }
    }

    addUnique(baseUrl);
    if (_dynamicInstances == null) {
      _dynamicInstances = <String>[];
      for (final tracker in _uptimeTrackers) {
        try {
          final res = await _client
              .get(Uri.parse(tracker))
              .timeout(const Duration(seconds: 4));
          if (res.statusCode == 200) {
            final decoded = jsonDecode(res.body);
            final list = decoded is List
                ? decoded
                : (decoded is Map ? (decoded['instances'] ?? decoded['urls'] ?? []) : []);
            if (list is List) {
              for (final item in list) {
                final url = item is String
                    ? item
                    : (item is Map ? (item['url'] ?? item['api'] ?? '').toString() : '');
                if (url.startsWith('http')) {
                  _dynamicInstances!.add(url);
                }
              }
            }
            if (_dynamicInstances!.isNotEmpty) break;
          }
        } catch (_) {}
      }
    }
    for (final u in _dynamicInstances!) {
      addUnique(u);
    }
    for (final u in _fallbackInstances) {
      addUnique(u);
    }
    return ordered;
  }

  Uri _buildUriForBase(String root, String path, [Map<String, String>? query]) {
    final base = Uri.parse(root);
    final basePath = base.path.endsWith('/')
        ? base.path.substring(0, base.path.length - 1)
        : base.path;
    final cleanPath = path.startsWith('/') ? path : '/$path';
    return base.replace(
      path: '$basePath$cleanPath',
      queryParameters: (query == null || query.isEmpty) ? null : query,
    );
  }

  Future<dynamic> _getJson(String path, [Map<String, String>? query]) async {
    final bases = await _candidateBases();
    ServerException? lastError;

    for (final root in bases) {
      final uri = _buildUriForBase(root, path, query);
      try {
        final response = await _client.get(
          uri,
          headers: const <String, String>{
            'Accept': 'application/json',
        'Origin': 'https://monochrome.st',
        'Referer': 'https://monochrome.st',
            'User-Agent': 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/131.0.0.0 Mobile Safari/537.36',
          },
        ).timeout(const Duration(seconds: 8));

        if (response.statusCode == 200) {
          try {
            return jsonDecode(response.body);
          } on FormatException {
            lastError = const ServerException('Balasan server bukan JSON valid.');
            continue;
          }
        }
        lastError = ServerException('Server Monochrome HTTP ${response.statusCode}.');
      } on TimeoutException {
        lastError = const ServerException('Server Monochrome timeout.');
      } on SocketException catch (e) {
        lastError = ServerException('Server tidak terjangkau: ${e.message}');
      } on http.ClientException catch (e) {
        lastError = ServerException('Gagal menghubungi server: ${e.message}');
      }
    }

    throw lastError ?? const ServerException('Semua instance Monochrome sedang sibuk (HTTP 429).');
  }

  @override
  Future<void> ping() async {
    dynamic body;
    try {
      body = await _getJson('/search/', const <String, String>{'s': 'test'});
    } catch (_) {
      body = await _getJson('/search', const <String, String>{'s': 'test'});
    }
    if (body == null || _extractItems(body).isEmpty) {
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
    dynamic body;
    try {
      body = await _getJson('/search/', <String, String>{'s': trimmed});
    } catch (_) {
      body = await _getJson('/search', <String, String>{'s': trimmed});
    }
    final items = _extractItems(body);
    return items.map(_parseSong).whereType<ServerSong>().toList();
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
        dynamic body;
        try {
          body = await _getJson('/track/', <String, String>{
            'id': trackId,
            'quality': quality,
          });
        } catch (_) {
          body = await _getJson('/track', <String, String>{
            'id': trackId,
            'quality': quality,
          });
        }
        final resolved = _extractStreamUriFromPayload(body);
        if (resolved != null) {
          _resolvedStreamCache[trackId] = resolved;
          return resolved;
        }
      } catch (_) {}
    }
    throw ServerException('URL audio Monochrome tidak ditemukan untuk track $trackId.');
  }

  @override
  Uri streamUri(ServerSong song) {
    return _resolvedStreamCache[song.id] ??
        _buildUriForBase(baseUrl, '/track/', <String, String>{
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
