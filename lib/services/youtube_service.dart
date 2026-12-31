import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/imported_playlist.dart';

/// Hasil pencarian YouTube Data API v3 (metadata saja).
class YouTubeResult {
  const YouTubeResult({
    required this.id,
    required this.kind,
    required this.title,
    required this.channelTitle,
    required this.thumbnailUrl,
  });

  /// videoId / channelId / playlistId.
  final String id;

  /// video | channel | playlist
  final String kind;
  final String title;
  final String channelTitle;
  final String? thumbnailUrl;

  /// URL resmi untuk dibuka di aplikasi YouTube Music/YouTube.
  String get officialUrl => switch (kind) {
        'channel' => 'https://music.youtube.com/channel/$id',
        'playlist' => 'https://music.youtube.com/playlist?list=$id',
        _ => 'https://music.youtube.com/watch?v=$id',
      };
}

class YouTubeException implements Exception {
  const YouTubeException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Status embed satu video menurut Data API (videos.list status).
class YouTubeEmbedStatus {
  const YouTubeEmbedStatus({
    required this.found,
    required this.embeddable,
    required this.madeForKids,
  });

  final bool found;
  final bool embeddable;
  final bool madeForKids;

  /// Hanya video yang ada, boleh di-embed, dan bukan made-for-kids
  /// yang boleh masuk player embed resmi di dalam Noctune.
  bool get canEmbed => found && embeddable && !madeForKids;
}

/// Integrasi YouTube Music yang legal:
/// - Pencarian & metadata playlist memakai YouTube Data API v3 dengan
///   API key MILIK USER sendiri (tanpa key bawaan aplikasi).
/// - Pemutaran hanya lewat player embed resmi YouTube (IFrame Player
///   API, terlihat di layar) atau aplikasi YouTube Music/YouTube
///   resmi. Tidak ada ekstraksi stream, download audio, background
///   playback, atau bypass iklan/Premium.
class YouTubeService {
  const YouTubeService();

  static const String _base = 'https://www.googleapis.com/youtube/v3';

  Future<dynamic> _get(
    String path,
    Map<String, String> params,
    String apiKey,
  ) async {
    if (apiKey.trim().isEmpty) {
      throw const YouTubeException(
        'API key YouTube belum diisi. Isi API key milikmu di '
        'Pengaturan > Layanan > YouTube Music.',
      );
    }
    final uri = Uri.parse('$_base/$path').replace(
      queryParameters: <String, String>{...params, 'key': apiKey.trim()},
    );
    final response = await http.get(uri).timeout(
          const Duration(seconds: 20),
        );
    final decoded = jsonDecode(response.body);
    if (response.statusCode != 200) {
      var message = 'YouTube API error ${response.statusCode}';
      String? reason;
      if (decoded is Map<String, dynamic>) {
        final error = decoded['error'];
        if (error is Map<String, dynamic>) {
          if (error['message'] is String) {
            message = 'YouTube API: ${error['message']}';
          }
          final errors = error['errors'];
          if (errors is List && errors.isNotEmpty) {
            final first = errors.first;
            if (first is Map<String, dynamic> && first['reason'] is String) {
              reason = first['reason'] as String;
            }
          }
        }
      }
      // Pesan ramah untuk penyebab yang paling sering terjadi, supaya
      // user tahu langkah berikutnya tanpa menebak-nebak.
      message = switch (reason) {
        'keyInvalid' ||
        'badRequest' =>
          'API key YouTube tidak valid. Periksa lagi API key di '
              'Pengaturan > Layanan > YouTube Music (pastikan tidak '
              'ada spasi/karakter yang terpotong saat menyalin).',
        'accessNotConfigured' =>
          'YouTube Data API v3 belum diaktifkan di proyek Google '
              'Cloud kamu. Aktifkan dulu di Google Cloud Console > '
              'APIs & Services > Library.',
        'quotaExceeded' ||
        'dailyLimitExceeded' =>
          'Kuota YouTube Data API hari ini habis. Coba lagi besok, '
              'atau pakai API key dari proyek lain milikmu.',
        'playlistNotFound' =>
          'Playlist tidak ditemukan. Pastikan playlist-nya publik '
              'dan URL-nya mengandung list=... yang benar. Playlist '
              'pribadi/Mix (RD...) tidak bisa diimpor lewat API.',
        'forbidden' => 'Akses ditolak YouTube API. Biasanya karena playlist '
            'pribadi, atau API key dibatasi (restriction) di '
            'Google Cloud Console. Longgarkan restriction API key '
            'kamu, lalu coba lagi.',
        _ => reason == null ? message : '$message ($reason)',
      };
      throw YouTubeException(message);
    }
    return decoded;
  }

  /// Cari lagu/album/artis via Data API v3.
  Future<List<YouTubeResult>> search(
    String query,
    String apiKey, {
    int maxResults = 25,
  }) async {
    // PENTING: jangan tambahkan videoCategoryId di sini. Parameter itu
    // hanya boleh dipakai bila type=video saja; digabung dengan
    // channel/playlist, YouTube API menolak dengan
    // "Request contains an invalid argument." (bug v6).
    final decoded = await _get(
      'search',
      <String, String>{
        'part': 'snippet',
        'q': query,
        'type': 'video,channel,playlist',
        'regionCode': 'ID',
        'relevanceLanguage': 'id',
        'maxResults': '$maxResults',
      },
      apiKey,
    );
    return _parseResults(decoded);
  }

  static List<YouTubeResult> _parseResults(dynamic decoded) {
    final items = (decoded as Map<String, dynamic>)['items'];
    if (items is! List) return const <YouTubeResult>[];
    final results = <YouTubeResult>[];
    for (final item in items.whereType<Map<String, dynamic>>()) {
      final idMap = item['id'] as Map<String, dynamic>?;
      final snippet = item['snippet'] as Map<String, dynamic>?;
      if (idMap == null || snippet == null) continue;
      final kind = idMap['kind'] as String? ?? '';
      final String? id;
      final String resultKind;
      if (kind.endsWith('#video')) {
        id = idMap['videoId'] as String?;
        resultKind = 'video';
      } else if (kind.endsWith('#channel')) {
        id = idMap['channelId'] as String?;
        resultKind = 'channel';
      } else if (kind.endsWith('#playlist')) {
        id = idMap['playlistId'] as String?;
        resultKind = 'playlist';
      } else {
        continue;
      }
      if (id == null || id.isEmpty) continue;
      final thumbs = snippet['thumbnails'] as Map<String, dynamic>?;
      final medium = thumbs?['medium'] as Map<String, dynamic>?;
      final fallback = thumbs?['default'] as Map<String, dynamic>?;
      results.add(
        YouTubeResult(
          id: id,
          kind: resultKind,
          title: snippet['title'] as String? ?? 'Tanpa judul',
          channelTitle: snippet['channelTitle'] as String? ?? '',
          thumbnailUrl: (medium?['url'] ?? fallback?['url']) as String?,
        ),
      );
    }
    return results;
  }

  /// Cari video untuk satu lagu impor yang belum punya videoId
  /// (impor Spotify / playlist lama). Hanya dipanggil malas (lazy)
  /// untuk lagu yang sedang diputar di antrean embed, supaya kuota
  /// API tidak habis untuk seluruh playlist di muka. Mengembalikan
  /// null bila tidak ada hasil yang masuk akal.
  Future<YouTubeResult?> searchVideoForTrack({
    required String artist,
    required String title,
    required String apiKey,
  }) async {
    final decoded = await _get(
      'search',
      <String, String>{
        'part': 'snippet',
        'q': '$artist $title'.trim(),
        'type': 'video',
        'regionCode': 'ID',
        'relevanceLanguage': 'id',
        'maxResults': '5',
      },
      apiKey,
    );
    return pickVideoForTrack(_parseResults(decoded),
        artist: artist, title: title);
  }

  /// Pilih hasil video paling masuk akal untuk lagu [artist]-[title]:
  /// judul hasil harus berbagi kata dengan judul lagu; kecocokan artis
  /// di judul/channel menambah skor; versi cover/karaoke/live dan
  /// sejenisnya dikurangi skornya kecuali kata itu memang ada di
  /// judul lagu aslinya. Null bila tidak ada yang berbagi kata judul.
  static YouTubeResult? pickVideoForTrack(
    List<YouTubeResult> results, {
    required String artist,
    required String title,
  }) {
    final titleWords = _words(title);
    final artistWords = _words(artist);
    YouTubeResult? best;
    var bestScore = 0;
    for (final result in results.where((r) => r.kind == 'video')) {
      final resultTitleWords = _words(result.title);
      final shared = titleWords.intersection(resultTitleWords).length;
      if (shared == 0) continue;
      var score = shared * 10;
      final channelWords = _words(result.channelTitle);
      score += artistWords.intersection(resultTitleWords).length * 4;
      score += artistWords.intersection(channelWords).length * 4;
      for (final penalty in const <String>[
        'cover',
        'karaoke',
        'instrumental',
        'live',
        'remix',
        'sped',
        'slowed',
        'nightcore',
        'reaction',
      ]) {
        if (resultTitleWords.contains(penalty) &&
            !titleWords.contains(penalty)) {
          score -= 6;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        best = result;
      }
    }
    return best;
  }

  static Set<String> _words(String text) => text
      .toLowerCase()
      .split(RegExp(r'[^a-z0-9]+'))
      .where((w) => w.length > 1)
      .toSet();

  /// Ambil ID playlist dari URL YouTube/YouTube Music atau ID mentah.
  static String? parsePlaylistId(String input) {
    final text = input.trim();
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text);
    var candidate = uri?.queryParameters['list'];
    if (candidate == null || candidate.isEmpty) {
      // URL browse YouTube Music: .../browse/VLPLxxxx atau VLOLAK5uy_…
      final segments = uri?.pathSegments ?? const <String>[];
      if (segments.isNotEmpty) candidate = segments.last;
    }
    if (candidate == null || candidate.isEmpty) candidate = text;
    // Awalan VL adalah penanda browse YouTube Music, bukan bagian ID
    // playlist yang dikenal Data API; buang supaya PL…/OLAK5uy_… valid.
    if (candidate.startsWith('VL') && candidate.length > 2) {
      candidate = candidate.substring(2);
    }
    // ID playlist biasanya diawali PL/OLAK5uy_/RD/UU/FL.
    if (RegExp(r'^(PL|OLAK5uy_|RD|UU|FL)[\w-]+$').hasMatch(candidate)) {
      return candidate;
    }
    return null;
  }

  /// Metadata playlist (judul video + channel) untuk dicocokkan ke
  /// perpustakaan lokal. Maksimal 200 item (4 halaman API).
  Future<List<ImportedTrack>> fetchPlaylistTracks(
    String playlistId,
    String apiKey,
  ) async {
    if (playlistId.startsWith('RD')) {
      throw const YouTubeException(
        'Itu playlist Mix/Radio (RD...), yang tidak bisa diimpor '
        'lewat YouTube Data API. Pakai URL playlist publik biasa '
        'atau album (list=PL... / list=OLAK5uy_...) ya.',
      );
    }
    final tracks = <ImportedTrack>[];
    String? pageToken;
    for (var page = 0; page < 4; page++) {
      final decoded = await _get(
        'playlistItems',
        <String, String>{
          'part': 'snippet',
          'playlistId': playlistId,
          'maxResults': '50',
          if (pageToken != null) 'pageToken': pageToken,
        },
        apiKey,
      );
      final map = decoded as Map<String, dynamic>;
      final items = map['items'];
      if (items is List) {
        for (final item in items.whereType<Map<String, dynamic>>()) {
          final snippet = item['snippet'] as Map<String, dynamic>?;
          if (snippet == null) continue;
          final title = (snippet['title'] as String? ?? '').trim();
          if (title.isEmpty ||
              title == 'Private video' ||
              title == 'Deleted video') {
            continue;
          }
          final channel = (snippet['videoOwnerChannelTitle'] as String? ??
                  snippet['channelTitle'] as String? ??
                  '')
              .replaceAll(RegExp(r'\s*-\s*Topic$'), '')
              .trim();
          // Judul video musik sering "Artis - Judul"; pisahkan bila ada.
          var artist = channel;
          var trackTitle = title;
          final dash = title.indexOf(' - ');
          if (dash > 0) {
            artist = title.substring(0, dash).trim();
            trackTitle = title.substring(dash + 3).trim();
          }
          final resourceId = snippet['resourceId'] as Map<String, dynamic>?;
          final videoId = resourceId?['videoId'] as String?;
          tracks.add(
            ImportedTrack(
              title: trackTitle,
              artist: artist,
              youtubeVideoId:
                  (videoId == null || videoId.isEmpty) ? null : videoId,
            ),
          );
        }
      }
      pageToken = map['nextPageToken'] as String?;
      if (pageToken == null || pageToken.isEmpty) break;
    }
    return tracks;
  }

  /// Cek apakah video boleh masuk player embed resmi.
  /// Wajib sebelum embed: status.embeddable + status.madeForKids
  /// dari videos.list dengan API key user.
  Future<YouTubeEmbedStatus> checkEmbed(
    String videoId,
    String apiKey,
  ) async {
    final decoded = await _get(
      'videos',
      <String, String>{'part': 'status', 'id': videoId},
      apiKey,
    );
    final items = (decoded as Map<String, dynamic>)['items'];
    if (items is! List || items.isEmpty) {
      return const YouTubeEmbedStatus(
        found: false,
        embeddable: false,
        madeForKids: false,
      );
    }
    final first = items.first;
    final status = first is Map<String, dynamic>
        ? first['status'] as Map<String, dynamic>?
        : null;
    return YouTubeEmbedStatus(
      found: true,
      embeddable: status?['embeddable'] == true,
      madeForKids: status?['madeForKids'] == true,
    );
  }

  /// Nama playlist dari API (untuk label hasil import).
  Future<String> fetchPlaylistTitle(
    String playlistId,
    String apiKey,
  ) async {
    try {
      final decoded = await _get(
        'playlists',
        <String, String>{'part': 'snippet', 'id': playlistId},
        apiKey,
      );
      final items = (decoded as Map<String, dynamic>)['items'];
      if (items is List && items.isNotEmpty) {
        final snippet = (items.first as Map<String, dynamic>)['snippet']
            as Map<String, dynamic>?;
        final title = snippet?['title'] as String?;
        if (title != null && title.isNotEmpty) return title;
      }
    } catch (_) {}
    return 'Playlist YouTube Music';
  }
}
