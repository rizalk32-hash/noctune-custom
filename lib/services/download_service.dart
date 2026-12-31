import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Error download dengan pesan siap tampil. Tidak pernah berisi URL
/// lengkap karena URL bisa mengandung token.
class DownloadException implements Exception {
  const DownloadException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Progres satu download yang sedang berjalan.
class DownloadProgress {
  const DownloadProgress({
    required this.id,
    required this.title,
    required this.receivedBytes,
    this.totalBytes,
  });

  final String id;
  final String title;
  final int receivedBytes;
  final int? totalBytes;

  double? get fraction {
    final total = totalBytes;
    if (total == null || total <= 0) return null;
    return (receivedBytes / total).clamp(0.0, 1.0);
  }

  String get label {
    String mb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);
    final total = totalBytes;
    if (total != null && total > 0) {
      final percent = ((receivedBytes / total) * 100).toStringAsFixed(0);
      return '$percent% • ${mb(receivedBytes)} / ${mb(total)} MB';
    }
    return '${mb(receivedBytes)} MB terunduh';
  }
}

/// Mengunduh file audio milik user sendiri ke folder unduhan aplikasi.
///
/// Sumber yang didukung: file asli dari server pribadi user
/// (Navidrome/Jellyfin) dan URL file langsung yang user masukkan.
/// Bukan untuk Spotify/layanan berbayar/katalog bajakan, dan bukan
/// perekaman radio live.
class DownloadService {
  DownloadService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  final Map<String, StreamSubscription<List<int>>> _active =
      <String, StreamSubscription<List<int>>>{};
  final Set<String> _cancelled = <String>{};
  final Map<String, Completer<void>> _completers = <String, Completer<void>>{};

  static const Set<String> supportedExtensions = <String>{
    'flac',
    'wav',
    'mp3',
    'm4a',
    'aac',
    'ogg',
    'opus',
    'alac',
    'aiff',
  };

  bool isDownloading(String id) => _active.containsKey(id);

  /// Folder unduhan aplikasi (tidak butuh izin storage luas).
  Future<Directory> downloadDir() async {
    // Folder pilihan user (Pengaturan > Lokasi unduhan), bila bisa ditulis.
    try {
      final prefs = await SharedPreferences.getInstance();
      final custom = prefs.getString('v5_download_dir');
      if (custom != null && custom.isNotEmpty) {
        final dir = Directory(custom);
        if (!await dir.exists()) await dir.create(recursive: true);
        return dir;
      }
    } catch (_) {}
    Directory base;
    try {
      base = await getExternalStorageDirectory() ??
          await getApplicationDocumentsDirectory();
    } catch (_) {
      base = await getApplicationDocumentsDirectory();
    }
    final dir = Directory('${base.path}/downloads');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static String sanitizeFileName(String name) {
    var value = name.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    value = value.replaceAll(RegExp(r'\s+'), ' ');
    if (value.length > 120) value = value.substring(0, 120).trim();
    return value.isEmpty ? 'lagu' : value;
  }

  /// Ekstensi dari URL/nama file, huruf kecil tanpa titik.
  static String extensionOf(String urlOrName) {
    final uri = Uri.tryParse(urlOrName);
    final path = uri?.path ?? urlOrName;
    final last = path.split('/').last;
    final dot = last.lastIndexOf('.');
    if (dot < 0 || dot == last.length - 1) return '';
    return last.substring(dot + 1).toLowerCase();
  }

  /// Unduh [uri] menjadi file [fileName] (dengan ekstensi) di folder
  /// unduhan. Stream ke file `.part`, rename saat selesai.
  /// Mengembalikan file final. [onProgress] dipanggil berkala.
  Future<File> download({
    required String id,
    required Uri uri,
    required String fileName,
    void Function(int receivedBytes, int? totalBytes)? onProgress,
  }) async {
    if (_active.containsKey(id)) {
      throw const DownloadException('Lagu ini sedang diunduh.');
    }
    _cancelled.remove(id);

    final http.StreamedResponse response;
    try {
      final request = http.Request('GET', uri);
      response = await _client.send(request);
    } catch (_) {
      throw const DownloadException(
        'Tidak bisa terhubung untuk mengunduh. Periksa koneksi/server kamu.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw DownloadException(
        'Download ditolak server (HTTP ${response.statusCode}). '
        'Link mungkin kedaluwarsa atau butuh login.',
      );
    }

    final dir = await downloadDir();
    final safeName = sanitizeFileName(fileName);
    var target = File('${dir.path}/$safeName');
    var suffix = 2;
    while (await target.exists()) {
      final dot = safeName.lastIndexOf('.');
      final stem = dot > 0 ? safeName.substring(0, dot) : safeName;
      final ext = dot > 0 ? safeName.substring(dot) : '';
      target = File('${dir.path}/$stem ($suffix)$ext');
      suffix++;
    }
    final partFile = File('${target.path}.part');

    final sink = partFile.openWrite();
    var received = 0;
    final completer = Completer<void>();
    late final StreamSubscription<List<int>> subscription;
    subscription = response.stream.listen(
      (chunk) {
        received += chunk.length;
        sink.add(chunk);
        onProgress?.call(received, response.contentLength);
      },
      onError: (Object error) {
        if (!completer.isCompleted) {
          completer.completeError(
            const DownloadException(
              'Koneksi terputus saat mengunduh. Coba lagi dengan WiFi.',
            ),
          );
        }
      },
      onDone: () {
        if (!completer.isCompleted) completer.complete();
      },
      cancelOnError: true,
    );
    _active[id] = subscription;
    _completers[id] = completer;

    try {
      await completer.future;
    } catch (_) {
      await sink.close();
      if (await partFile.exists()) await partFile.delete();
      rethrow;
    } finally {
      _active.remove(id);
      _completers.remove(id);
    }

    await sink.flush();
    await sink.close();

    if (_cancelled.contains(id)) {
      _cancelled.remove(id);
      if (await partFile.exists()) await partFile.delete();
      throw const DownloadException('Download dibatalkan.');
    }
    if (received == 0) {
      if (await partFile.exists()) await partFile.delete();
      throw const DownloadException('File yang terunduh kosong.');
    }
    return partFile.rename(target.path);
  }

  /// Batalkan download [id] yang sedang berjalan.
  Future<void> cancel(String id) async {
    _cancelled.add(id);
    final subscription = _active.remove(id);
    await subscription?.cancel();
    final completer = _completers.remove(id);
    if (completer != null && !completer.isCompleted) {
      completer.completeError(
        const DownloadException('Download dibatalkan.'),
      );
    }
  }
}
