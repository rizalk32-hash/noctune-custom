import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Satu baris lirik tersinkron.
class LyricLine {
  const LyricLine({required this.time, required this.text});
  final Duration time;
  final String text;
}

/// Hasil lirik dari file lokal / cache / LRCLIB.
class LyricsResult {
  const LyricsResult({
    required this.source,
    this.synced = const <LyricLine>[],
    this.plain,
    this.instrumental = false,
  });

  /// 'File .lrc lokal' | 'Cache LRCLIB' | 'LRCLIB'
  final String source;
  final List<LyricLine> synced;
  final String? plain;
  final bool instrumental;

  bool get hasLyrics =>
      synced.isNotEmpty || (plain != null && plain!.trim().isNotEmpty);
}

/// Lirik online LRCLIB (API publik gratis, tanpa API key) + cache lokal.
/// Prioritas: file .lrc lokal > cache > LRCLIB.
class LyricsService {
  const LyricsService();

  static const String _userAgent =
      'Noctune Music Player v1.6.4 (https://github.com/rizalk32-hash/music-player)';

  /// Parse LRC "[mm:ss.xx] teks" menjadi baris tersinkron.
  static List<LyricLine> parseLrc(String raw) {
    final lines = <LyricLine>[];
    final pattern = RegExp(r'\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]');
    for (final line in raw.split('\n')) {
      final matches = pattern.allMatches(line).toList();
      if (matches.isEmpty) continue;
      final text = line.replaceAll(pattern, '').trim();
      for (final match in matches) {
        final minutes = int.parse(match.group(1)!);
        final seconds = int.parse(match.group(2)!);
        final fraction = match.group(3) ?? '0';
        final millis = int.parse(fraction.padRight(3, '0'));
        lines.add(
          LyricLine(
            time: Duration(
              minutes: minutes,
              seconds: seconds,
              milliseconds: millis,
            ),
            text: text,
          ),
        );
      }
    }
    lines.sort((a, b) => a.time.compareTo(b.time));
    return lines;
  }

  static String stripLrc(String raw) {
    return raw
        .split('\n')
        .map(
          (line) => line
              .replaceAll(RegExp(r'\[\d{1,2}:\d{2}(?:[.:]\d{1,3})?\]'), '')
              .replaceAll(RegExp(r'^\[[a-zA-Z#]+:.*\]\s*$'), '')
              .trim(),
        )
        .join('\n')
        .trim();
  }

  Future<File> _cacheFile(String artist, String title) async {
    final dir = await getApplicationDocumentsDirectory();
    final cacheDir = Directory('${dir.path}/lyrics_cache');
    if (!await cacheDir.exists()) await cacheDir.create(recursive: true);
    final key = '${artist.toLowerCase()}|${title.toLowerCase()}'
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    return File('${cacheDir.path}/$key.json');
  }

  /// Lirik file .lrc lokal di samping file lagu.
  Future<LyricsResult?> localLrc(String songPath) async {
    final dot = songPath.lastIndexOf('.');
    if (dot <= 0) return null;
    try {
      final file = File('${songPath.substring(0, dot)}.lrc');
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      final synced = parseLrc(raw);
      return LyricsResult(
        source: 'File .lrc lokal',
        synced: synced,
        plain: synced.isEmpty ? stripLrc(raw) : null,
      );
    } catch (_) {
      return null;
    }
  }

  Future<LyricsResult?> _fromCache(String artist, String title) async {
    try {
      final file = await _cacheFile(artist, title);
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, dynamic>) return null;
      return _fromLrclibJson(decoded, source: 'Cache LRCLIB');
    } catch (_) {
      return null;
    }
  }

  LyricsResult? _fromLrclibJson(
    Map<String, dynamic> json, {
    required String source,
  }) {
    final syncedRaw = json['syncedLyrics'] as String?;
    final plain = json['plainLyrics'] as String?;
    final instrumental = json['instrumental'] as bool? ?? false;
    final synced =
        syncedRaw == null ? const <LyricLine>[] : parseLrc(syncedRaw);
    if (synced.isEmpty && (plain == null || plain.trim().isEmpty)) {
      return instrumental
          ? LyricsResult(source: source, instrumental: true)
          : null;
    }
    return LyricsResult(
      source: source,
      synced: synced,
      plain: plain,
      instrumental: instrumental,
    );
  }

  /// Ambil lirik: cache dulu, lalu LRCLIB /api/get, fallback /api/search.
  /// Mengembalikan null bila tidak ketemu; melempar [LyricsException]
  /// untuk error jaringan agar UI bisa menampilkan tombol coba lagi.
  Future<LyricsResult?> fetchOnline({
    required String title,
    required String artist,
    String? album,
    Duration? duration,
    bool useCache = true,
  }) async {
    if (useCache) {
      final cached = await _fromCache(artist, title);
      if (cached != null) return cached;
    }
    final headers = <String, String>{'User-Agent': _userAgent};
    try {
      final getUri = Uri.parse('https://lrclib.net/api/get').replace(
        queryParameters: <String, String>{
          'track_name': title,
          'artist_name': artist,
          if (album != null && album.isNotEmpty) 'album_name': album,
          if (duration != null) 'duration': '${duration.inSeconds}',
        },
      );
      var response = await http
          .get(getUri, headers: headers)
          .timeout(const Duration(seconds: 15));
      Map<String, dynamic>? json;
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) json = decoded;
      } else if (response.statusCode == 404) {
        // Fallback pencarian bebas.
        final searchUri = Uri.parse('https://lrclib.net/api/search').replace(
          queryParameters: <String, String>{
            'track_name': title,
            'artist_name': artist,
          },
        );
        response = await http
            .get(searchUri, headers: headers)
            .timeout(const Duration(seconds: 15));
        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body);
          if (decoded is List && decoded.isNotEmpty) {
            final first = decoded.first;
            if (first is Map<String, dynamic>) json = first;
          }
        }
      }
      if (json == null) return null;
      final result = _fromLrclibJson(json, source: 'LRCLIB');
      if (result != null) {
        try {
          final file = await _cacheFile(artist, title);
          await file.writeAsString(jsonEncode(json));
        } catch (_) {}
      }
      return result;
    } on SocketException {
      throw const LyricsException(
        'Tidak ada koneksi internet untuk mengambil lirik online.',
      );
    } catch (e) {
      if (e is LyricsException) rethrow;
      throw LyricsException('Gagal mengambil lirik online: $e');
    }
  }
}

class LyricsException implements Exception {
  const LyricsException(this.message);
  final String message;
  @override
  String toString() => message;
}
