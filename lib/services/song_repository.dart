import 'dart:async';

import 'package:on_audio_query_pluse/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/scan_settings.dart';
import '../models/song_item.dart';

/// Scan lagu lokal dari MediaStore Android.
class SongRepository {
  SongRepository([OnAudioQuery? query]) : _query = query ?? OnAudioQuery();

  final OnAudioQuery _query;

  /// Semua ekstensi yang dikenal filter scan (FLAC, WAV, MP3,
  /// AAC/M4A, OGG/Opus). Filter user menyaring lebih lanjut.
  static final Set<String> supportedExtensions =
      const ScanFilter().acceptedExtensions;

  /// Minta izin yang sesuai versi Android.
  ///
  /// Jalur utama memakai permissionsRequest() dari on_audio_query_pluse,
  /// karena plugin itu mewajibkan SEMUA izin berikut granted sebelum
  /// querySongs boleh jalan (kalau tidak, MissingPermissions):
  /// - Android 13+ : READ_MEDIA_AUDIO + READ_MEDIA_IMAGES
  ///   (images untuk akses library & cover art).
  /// - Android <=12: READ_EXTERNAL_STORAGE + WRITE_EXTERNAL_STORAGE.
  ///
  /// POST_NOTIFICATIONS diminta terpisah dan tidak memblokir.
  /// Bila jalur plugin melempar exception, fallback ke permission_handler
  /// (Permission.audio + Permission.photos, lalu Permission.storage
  /// untuk Android lama).
  Future<bool> requestPermissions() async {
    try {
      // Izin media sudah lengkap = langsung lanjut. Sebelumnya
      // izin notifikasi diminta (dan ditunggu) di SETIAP scan
      // sebelum cek ini, ikut memperlambat buka aplikasi.
      if (await _query.permissionsStatus()) {
        unawaited(_requestNotificationIfNeeded());
        return true;
      }
      if (await _query.permissionsRequest()) return true;
      // Plugin menjawab false = user menolak salah satu izin.
      // Jangan langsung meminta lagi (dialog ganda); cukup verifikasi
      // status lewat permission_handler, siapa tahu izin sebenarnya
      // sudah granted lewat jalur lain.
      return _grantedViaHandler();
    } catch (_) {
      // Jalur plugin gagal (mis. activity tidak tersedia): fallback.
      final statuses = await <Permission>[
        Permission.audio,
        Permission.photos,
      ].request();
      final audio = statuses[Permission.audio];
      final photos = statuses[Permission.photos];
      if ((audio?.isGranted ?? false) && (photos?.isGranted ?? false)) {
        return true;
      }
      // Android lama: Permission.storage mencakup read+write storage.
      final storage = await Permission.storage.request();
      if (storage.isGranted) return true;
      try {
        return await _query.permissionsStatus();
      } catch (_) {
        return false;
      }
    }
  }

  /// Minta izin notifikasi hanya bila belum diberikan/ditolak
  /// permanen, dan jangan pernah ditunggu jalur scan.
  Future<void> _requestNotificationIfNeeded() async {
    try {
      final status = await Permission.notification.status;
      if (status.isDenied) {
        await Permission.notification.request();
      }
    } catch (_) {
      // Notifikasi bukan syarat memindai lagu.
    }
  }

  Future<bool> _grantedViaHandler() async {
    final audio = await Permission.audio.status;
    final photos = await Permission.photos.status;
    if (audio.isGranted && photos.isGranted) return true;
    final storage = await Permission.storage.status;
    return storage.isGranted && audio.isGranted;
  }

  /// Ambil lagu dari penyimpanan eksternal HP (mode semua audio),
  /// disaring [filter] format + durasi minimal saat pindai.
  Future<List<SongItem>> scanSongs([
    ScanFilter filter = const ScanFilter(),
  ]) async {
    final songs = await _query
        .querySongs(
          sortType: SongSortType.TITLE,
          orderType: OrderType.ASC_OR_SMALLER,
          uriType: UriType.EXTERNAL,
          ignoreCase: true,
        )
        .timeout(
          const Duration(seconds: 20),
          onTimeout: () => throw TimeoutException(
            'Pemindaian lagu terlalu lama (20 detik). '
            'Coba pindai ulang.',
          ),
        );

    return songs
        .where(
          (s) => filter.accepts(s.fileExtension, s.duration),
        )
        // MediaStore melaporkan durasi 0 untuk entri rusak/bukan
        // lagu; perilaku lama mempertahankannya tersaring di mode
        // semua audio (lagu folder pilihan tetap tampil walau
        // metadata durasinya gagal dibaca).
        .where((s) => (s.duration ?? 0) > 0)
        .map(SongItem.fromSongModel)
        .toList();
  }
}
