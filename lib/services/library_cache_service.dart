import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/scan_settings.dart';
import '../models/song_item.dart';

/// Cache snapshot perpustakaan lokal (v24) agar Beranda tampil
/// segera saat aplikasi dibuka, sementara scan segar berjalan di
/// latar belakang dan menggantikan isinya. Cache hanya dipakai
/// bila pengaturan scan (mode/folder/filter) sama persis dengan
/// saat cache disimpan, supaya lagu folder lama tidak tampil
/// setelah user mengganti folder/filter.
class LibraryCacheService {
  static const String _key = 'v24_library_cache';

  /// Tanda tangan pengaturan scan untuk validasi cache.
  static String signatureFor(ScanSettings settings) =>
      jsonEncode(settings.toJson());

  static String encode(List<SongItem> songs, ScanSettings settings) {
    return jsonEncode(<String, dynamic>{
      'signature': signatureFor(settings),
      'savedAt': DateTime.now().millisecondsSinceEpoch,
      'songs': songs.map((s) => s.toJson()).toList(),
    });
  }

  /// Daftar lagu dari cache [raw] bila tanda tangannya cocok
  /// dengan [settings]; null bila tidak ada/rusak/tidak cocok.
  static List<SongItem>? decode(String? raw, ScanSettings settings) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      if (decoded['signature'] != signatureFor(settings)) return null;
      final rawSongs = decoded['songs'];
      if (rawSongs is! List) return null;
      return rawSongs.map(SongItem.fromJson).whereType<SongItem>().toList();
    } catch (_) {
      return null;
    }
  }

  Future<List<SongItem>?> load(ScanSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return decode(prefs.getString(_key), settings);
    } catch (_) {
      return null;
    }
  }

  Future<void> save(List<SongItem> songs, ScanSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, encode(songs, settings));
    } catch (_) {
      // Cache gagal disimpan tidak boleh mengganggu pemutaran.
    }
  }
}
