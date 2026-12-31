import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/downloaded_track.dart';
import '../models/queue_entry.dart';
import '../models/server_song.dart';
import '../models/song_item.dart';
import '../services/download_service.dart';

/// State download: daftar lagu terunduh (offline) + progres aktif.
///
/// Sumber download hanya file milik user sendiri: server pribadi
/// (Navidrome/Jellyfin) atau URL file langsung yang user masukkan.
class DownloadController extends ChangeNotifier {
  DownloadController({DownloadService? service})
      : _service = service ?? DownloadService();

  final DownloadService _service;
  static const String _kDownloads = 'downloaded_tracks_json';

  List<DownloadedTrack> _tracks = const <DownloadedTrack>[];
  final Map<String, DownloadProgress> _active = <String, DownloadProgress>{};
  String? _error;

  List<DownloadedTrack> get tracks => _tracks;
  List<DownloadProgress> get activeDownloads => _active.values.toList();
  String? get error => _error;
  bool get hasActive => _active.isNotEmpty;

  bool isDownloaded(String id) => _tracks.any((t) => t.id == id);
  bool isDownloading(String id) => _active.containsKey(id);

  /// Kandidat lokal tambahan untuk pencocokan import Spotify.
  List<SongItem> get asSongItems => _tracks.map((t) => t.toSongItem()).toList();

  List<QueueEntry> queueEntries() =>
      _tracks.map((t) => t.toQueueEntry()).toList();

  Future<void> load() async {
    try {
      await _load();
    } catch (e) {
      _error = 'Gagal memuat daftar unduhan: $e';
      notifyListeners();
    }
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kDownloads);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        _tracks = decoded
            .whereType<Map<String, dynamic>>()
            .map(DownloadedTrack.fromJson)
            .where((t) => t.id.isNotEmpty && t.path.isNotEmpty)
            .toList();
      }
    } on FormatException {
      _tracks = const <DownloadedTrack>[];
    }
    notifyListeners();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kDownloads,
      jsonEncode(_tracks.map((t) => t.toJson()).toList()),
    );
  }

  void _setProgress(String id, String title, int received, int? total) {
    _active[id] = DownloadProgress(
      id: id,
      title: title,
      receivedBytes: received,
      totalBytes: total,
    );
    notifyListeners();
  }

  Future<bool> _download({
    required String id,
    required Uri uri,
    required String fileName,
    required DownloadedTrack Function(File file, int sizeBytes) buildTrack,
  }) async {
    if (isDownloaded(id)) {
      _error = 'Lagu ini sudah ada di Downloads.';
      notifyListeners();
      return false;
    }
    if (isDownloading(id)) return false;
    _error = null;
    _setProgress(id, fileName, 0, null);
    try {
      final file = await _service.download(
        id: id,
        uri: uri,
        fileName: fileName,
        onProgress: (received, total) =>
            _setProgress(id, fileName, received, total),
      );
      final size = await file.length();
      _tracks = <DownloadedTrack>[buildTrack(file, size), ..._tracks];
      await _save();
      return true;
    } on DownloadException catch (e) {
      _error = e.message;
      return false;
    } catch (e) {
      _error = 'Download gagal: $e';
      return false;
    } finally {
      _active.remove(id);
      notifyListeners();
    }
  }

  /// Download file asli lagu dari server pribadi user.
  /// [streamUri] dibangun service server (berisi token, tidak di-log).
  Future<bool> downloadServerSong({
    required ServerSong song,
    required Uri streamUri,
    required String serverLabel,
  }) async {
    final ext = (song.codec ?? 'flac').toLowerCase();
    final fileName = '${song.artist} - ${song.title}.$ext';
    return _download(
      id: 'server:${song.id}',
      uri: streamUri,
      fileName: fileName,
      buildTrack: (file, size) => DownloadedTrack(
        id: 'server:${song.id}',
        title: song.title,
        artist: song.artist,
        album: song.album,
        path: file.path,
        extension: ext,
        sizeBytes: size,
        downloadedAtMs: DateTime.now().millisecondsSinceEpoch,
        source: serverLabel,
        qualityLabel: song.qualityLabel,
        durationMs: song.duration?.inMilliseconds,
        bitDepth: song.bitDepth,
        sampleRateHz: song.sampleRateHz,
      ),
    );
  }

  /// ID unduhan untuk entri antrean server/URL.
  static String downloadIdForEntry(QueueEntry entry) =>
      entry.id.startsWith('server:')
          ? entry.id
          : 'url:${entry.uri.toString().hashCode}';

  /// Unduh lagu server pribadi/URL yang sedang diputar (menu titik
  /// tiga Sedang Diputar). Hanya sumber server; lokal/radio ditolak.
  Future<bool> downloadQueueEntry(QueueEntry entry) async {
    if (entry.sourceType != SourceType.server) return false;
    final id = downloadIdForEntry(entry);
    if (isDownloaded(id)) return true;
    var ext = (entry.codec ?? '').toLowerCase();
    if (!DownloadService.supportedExtensions.contains(ext)) {
      ext = DownloadService.extensionOf(entry.uri.toString());
    }
    if (!DownloadService.supportedExtensions.contains(ext)) ext = 'flac';
    return _download(
      id: id,
      uri: entry.uri,
      fileName: '${entry.artist} - ${entry.title}.$ext',
      buildTrack: (file, size) => DownloadedTrack(
        id: id,
        title: entry.title,
        artist: entry.artist,
        album: entry.album,
        path: file.path,
        extension: ext,
        sizeBytes: size,
        downloadedAtMs: DateTime.now().millisecondsSinceEpoch,
        source: 'Server pribadi',
        qualityLabel: entry.qualityLabel,
        durationMs: entry.duration?.inMilliseconds,
        bitDepth: entry.bitDepth,
        sampleRateHz: entry.sampleRateHz,
      ),
    );
  }

  /// Download dari URL file langsung yang dimasukkan user
  /// (file miliknya / ia berhak mengunduhnya).
  Future<bool> downloadFromUrl(String urlInput) async {
    final uri = Uri.tryParse(urlInput.trim());
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      _error = 'URL tidak valid. Tempel link file audio langsung '
          '(http/https), mis. link unduhan Bandcamp/Qobuz/HDtracks '
          'atau file di cloud kamu.';
      notifyListeners();
      return false;
    }
    final ext = DownloadService.extensionOf(uri.toString());
    if (!DownloadService.supportedExtensions.contains(ext)) {
      _error = 'Link ini tidak terlihat seperti file audio langsung '
          '(FLAC/WAV/MP3/...). Halaman web/streaming tidak bisa '
          'didownload di sini.';
      notifyListeners();
      return false;
    }
    final rawName = Uri.decodeComponent(uri.pathSegments.last);
    final stem = rawName.substring(0, rawName.length - ext.length - 1);
    final title = stem.replaceAll(RegExp(r'[_-]+'), ' ').trim();
    final quality = switch (ext) {
      'flac' => 'FLAC • Lossless',
      'wav' => 'WAV • Lossless',
      'alac' || 'aiff' => '${ext.toUpperCase()} • Lossless',
      _ => ext.toUpperCase(),
    };
    return _download(
      id: 'url:${uri.toString().hashCode}',
      uri: uri,
      fileName: rawName,
      buildTrack: (file, size) => DownloadedTrack(
        id: 'url:${uri.toString().hashCode}',
        title: title.isEmpty ? rawName : title,
        artist: 'Download URL',
        album: '',
        path: file.path,
        extension: ext,
        sizeBytes: size,
        downloadedAtMs: DateTime.now().millisecondsSinceEpoch,
        source: 'URL',
        qualityLabel: quality,
      ),
    );
  }

  Future<void> cancel(String id) => _service.cancel(id);

  Future<void> delete(DownloadedTrack track) async {
    final file = File(track.path);
    if (await file.exists()) {
      await file.delete();
    }
    _tracks = _tracks.where((t) => t.id != track.id).toList();
    await _save();
    notifyListeners();
  }

  int get totalSizeBytes => _tracks.fold<int>(0, (sum, t) => sum + t.sizeBytes);

  String get totalSizeLabel {
    final mb = totalSizeBytes / (1024 * 1024);
    return mb >= 1024
        ? '${(mb / 1024).toStringAsFixed(2)} GB'
        : '${mb.toStringAsFixed(1)} MB';
  }

  Future<String> downloadDirPath() async => (await _service.downloadDir()).path;

  /// Hapus semua unduhan (file + catatan).
  Future<void> deleteAll() async {
    for (final track in List<DownloadedTrack>.of(_tracks)) {
      final file = File(track.path);
      if (await file.exists()) await file.delete();
    }
    _tracks = const <DownloadedTrack>[];
    await _save();
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
