import '../models/imported_playlist.dart';
import '../models/queue_entry.dart';
import '../models/server_song.dart';
import '../models/song_item.dart';

/// Satu hasil cocok untuk lagu impor: lagu milik user sendiri
/// (lokal atau server pribadi) beserta skor & kualitas aslinya.
class MatchedTrack {
  const MatchedTrack({
    required this.imported,
    required this.entry,
    required this.saved,
    required this.score,
  });

  final ImportedTrack imported;
  final QueueEntry entry;
  final SavedPlaylistEntry saved;
  final double score;

  String get sourceLabel => saved.sourceLabel;
  String get qualityLabel => saved.qualityLabel;
}

/// Hasil pencocokan satu playlist: yang ketemu (urutan asli) dan
/// yang belum ketemu di perpustakaan user.
class MatchResult {
  const MatchResult({required this.matched, required this.missing});
  final List<MatchedTrack> matched;
  final List<ImportedTrack> missing;
}

/// Mencocokkan metadata playlist Spotify ke perpustakaan MILIK USER:
/// lagu lokal di HP dan/atau server pribadi (Navidrome/Jellyfin).
/// Tidak ada sumber katalog lain yang dipakai.
class PlaylistMatcher {
  const PlaylistMatcher();

  /// Ambang skor minimum (0-100) agar dianggap cocok.
  static const double minScore = 55;

  /// Normalisasi judul/artis untuk perbandingan:
  /// lowercase, buang isi kurung "(Remastered)", "[Live]", "feat. ...",
  /// tanda baca, dan kata-kata edisi umum.
  static String normalize(String input) {
    var value = input.toLowerCase();
    // Buang bagian dalam kurung biasa/siku.
    value = value.replaceAll(RegExp(r'\([^)]*\)'), ' ');
    value = value.replaceAll(RegExp(r'\[[^\]]*\]'), ' ');
    // Potong "feat./ft./featuring ..." sampai akhir.
    value = value.replaceAll(
      RegExp(r'\b(feat|ft|featuring)\b.*$'),
      ' ',
    );
    // Pisah artis gabungan: ambil nama pertama saja untuk judul/artis.
    value = value.replaceAll('&', ' ');
    value = value.replaceAll(RegExp(r"[^a-z0-9\s]"), ' ');
    const stopWords = <String>{
      'remaster',
      'remastered',
      'deluxe',
      'edition',
      'version',
      'single',
      'album',
      'explicit',
      'clean',
      'mono',
      'stereo',
      'live',
      'acoustic',
      'radio',
      'edit',
      'mix',
      'original',
      'bonus',
      'track',
    };
    final words = value
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && !stopWords.contains(w))
        .toList();
    return words.join(' ');
  }

  /// Artis utama saja (sebelum koma / & / feat).
  static String primaryArtist(String artist) {
    final first = artist.split(RegExp(r'[,/&]')).first;
    return normalize(first);
  }

  /// Skor kecocokan 0-100 antara lagu impor dan kandidat.
  static double score({
    required ImportedTrack imported,
    required String candidateTitle,
    required String candidateArtist,
    Duration? candidateDuration,
  }) {
    final titleA = normalize(imported.title);
    final titleB = normalize(candidateTitle);
    if (titleA.isEmpty || titleB.isEmpty) return 0;

    double titleScore;
    if (titleA == titleB) {
      titleScore = 60;
    } else if (titleB.contains(titleA) || titleA.contains(titleB)) {
      titleScore = 45;
    } else {
      titleScore = 60 * _wordOverlap(titleA, titleB);
    }

    final artistA = primaryArtist(imported.artist);
    final artistB = primaryArtist(candidateArtist);
    double artistScore = 0;
    if (artistA.isNotEmpty && artistB.isNotEmpty) {
      if (artistA == artistB) {
        artistScore = 30;
      } else if (artistB.contains(artistA) || artistA.contains(artistB)) {
        artistScore = 22;
      } else {
        artistScore = 30 * _wordOverlap(artistA, artistB);
      }
    } else if (artistA.isEmpty) {
      // Impor tanpa data artis: jangan hukum kandidat.
      artistScore = 15;
    }

    var durationScore = 0.0;
    final importedMs = imported.durationMs;
    if (importedMs != null && candidateDuration != null) {
      final diffSeconds =
          (importedMs - candidateDuration.inMilliseconds).abs() / 1000;
      if (diffSeconds <= 3) {
        durationScore = 10;
      } else if (diffSeconds <= 8) {
        durationScore = 5;
      } else if (diffSeconds > 30) {
        durationScore = -15;
      }
    }

    return (titleScore + artistScore + durationScore).clamp(0, 100);
  }

  static double _wordOverlap(String a, String b) {
    final wordsA = a.split(' ').where((w) => w.isNotEmpty).toSet();
    final wordsB = b.split(' ').where((w) => w.isNotEmpty).toSet();
    if (wordsA.isEmpty || wordsB.isEmpty) return 0;
    final common = wordsA.intersection(wordsB).length;
    return common / wordsA.union(wordsB).length;
  }

  /// Peringkat kualitas untuk memilih di antara kandidat setara:
  /// hi-res (bitDepth/sampleRate) > lossless > bitrate tinggi.
  static int qualityRank({
    required bool isLossless,
    int? bitDepth,
    int? sampleRateHz,
    int? bitRateKbps,
  }) {
    var rank = 0;
    if (isLossless) rank += 100000;
    rank += (bitDepth ?? 0) * 1000;
    rank += (sampleRateHz ?? 0) ~/ 100;
    rank += bitRateKbps ?? 0;
    return rank;
  }

  /// Cocokkan semua lagu impor.
  ///
  /// [localSongs]: lagu lokal yang sudah terpindai.
  /// [searchServer]: pencarian di server pribadi yang terhubung
  /// (null bila tidak terhubung). Dipanggil per lagu dengan kata kunci
  /// judul; konkurensi dibatasi per batch kecil.
  /// [serverType]: 'subsonic'/'jellyfin' untuk label & penyimpanan.
  /// [serverEntry]: membangun QueueEntry dari ServerSong (URL stream).
  /// [onProgress]: progres "mencocokkan x/y".
  Future<MatchResult> matchAll({
    required List<ImportedTrack> tracks,
    required List<SongItem> localSongs,
    Future<List<ServerSong>> Function(String query)? searchServer,
    String serverType = 'subsonic',
    QueueEntry Function(ServerSong song)? serverEntry,
    void Function(int done, int total)? onProgress,
  }) async {
    final results = List<MatchedTrack?>.filled(tracks.length, null);

    Future<void> matchOne(int index) async {
      final imported = tracks[index];
      MatchedTrack? best;
      var bestRank = -1;

      void consider(MatchedTrack candidate, int rank) {
        if (candidate.score < minScore) return;
        final current = best;
        if (current == null ||
            candidate.score > current.score + 5 ||
            (candidate.score >= current.score - 5 && rank > bestRank)) {
          best = candidate;
          bestRank = rank;
        }
      }

      for (final song in localSongs) {
        final s = score(
          imported: imported,
          candidateTitle: song.title,
          candidateArtist: song.artist,
          candidateDuration: song.duration,
        );
        if (s < minScore) continue;
        consider(
          MatchedTrack(
            imported: imported,
            entry: song.toQueueEntry(),
            saved: SavedPlaylistEntry.fromLocal(song),
            score: s,
          ),
          qualityRank(
            isLossless: song.isLossless,
            bitDepth: song.bitDepth,
            sampleRateHz: song.sampleRateHz,
            bitRateKbps: song.estimatedBitrateKbps,
          ),
        );
      }

      if (searchServer != null && serverEntry != null) {
        try {
          final candidates = await searchServer(imported.title);
          for (final song in candidates) {
            final s = score(
              imported: imported,
              candidateTitle: song.title,
              candidateArtist: song.artist,
              candidateDuration: song.duration,
            );
            if (s < minScore) continue;
            consider(
              MatchedTrack(
                imported: imported,
                entry: serverEntry(song),
                saved: SavedPlaylistEntry.fromServer(song, serverType),
                score: s,
              ),
              qualityRank(
                isLossless: song.isLossless,
                bitDepth: song.bitDepth,
                sampleRateHz: song.sampleRateHz,
                bitRateKbps: song.bitRateKbps,
              ),
            );
          }
        } catch (_) {
          // Server gagal dicari untuk lagu ini: anggap belum ketemu
          // dari server, hasil lokal (bila ada) tetap dipakai.
        }
      }

      results[index] = best;
    }

    const batchSize = 4;
    var done = 0;
    for (var start = 0; start < tracks.length; start += batchSize) {
      final end = (start + batchSize) > tracks.length
          ? tracks.length
          : start + batchSize;
      await Future.wait(<Future<void>>[
        for (var i = start; i < end; i++) matchOne(i),
      ]);
      done = end;
      onProgress?.call(done, tracks.length);
    }

    final matched = <MatchedTrack>[];
    final missing = <ImportedTrack>[];
    for (var i = 0; i < tracks.length; i++) {
      final result = results[i];
      if (result != null) {
        matched.add(result);
      } else {
        missing.add(tracks[i]);
      }
    }
    return MatchResult(matched: matched, missing: missing);
  }
}
