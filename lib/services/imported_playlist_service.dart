import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/imported_playlist.dart';

/// Penyimpanan playlist hasil import Spotify (shared_preferences JSON).
/// Yang disimpan hanya referensi lagu milik user + daftar belum ketemu;
/// tidak ada URL bertoken dan tidak ada data audio Spotify.
class ImportedPlaylistService {
  static const String _kPlaylists = 'imported_playlists_json';

  Future<List<SavedImportedPlaylist>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kPlaylists);
    if (raw == null || raw.isEmpty) return const <SavedImportedPlaylist>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const <SavedImportedPlaylist>[];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(SavedImportedPlaylist.fromJson)
          .where((p) => p.id.isNotEmpty)
          .toList();
    } on FormatException {
      return const <SavedImportedPlaylist>[];
    }
  }

  Future<void> saveAll(List<SavedImportedPlaylist> playlists) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kPlaylists,
      jsonEncode(playlists.map((p) => p.toJson()).toList()),
    );
  }
}
