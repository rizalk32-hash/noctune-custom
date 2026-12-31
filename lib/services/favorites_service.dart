import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/stream_station.dart';

/// Urutan daftar lagu lokal.
enum SongSortOrder { title, artist, newest }

/// Penyimpanan lokal non-rahasia: favorit, settings, volume, dan
/// URL stream buatan user. Kredensial server TIDAK disimpan di sini
/// (lihat ServerController, memakai flutter_secure_storage).
class FavoritesService {
  static const String _kFavorites = 'favorite_song_ids';
  static const String _kShowBadge = 'show_quality_badge';
  static const String _kSortOrder = 'song_sort_order';
  static const String _kVolume = 'player_volume';
  static const String _kCustomStations = 'custom_stations_json';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<Set<int>> loadFavorites() async {
    final prefs = await _prefs;
    final raw = prefs.getStringList(_kFavorites) ?? const <String>[];
    return raw.map(int.tryParse).whereType<int>().toSet();
  }

  Future<void> saveFavorites(Set<int> ids) async {
    final prefs = await _prefs;
    await prefs.setStringList(
      _kFavorites,
      ids.map((e) => e.toString()).toList(),
    );
  }

  Future<bool> loadShowQualityBadge() async {
    final prefs = await _prefs;
    return prefs.getBool(_kShowBadge) ?? true;
  }

  Future<void> saveShowQualityBadge(bool value) async {
    final prefs = await _prefs;
    await prefs.setBool(_kShowBadge, value);
  }

  Future<SongSortOrder> loadSortOrder() async {
    final prefs = await _prefs;
    final name = prefs.getString(_kSortOrder);
    return SongSortOrder.values.firstWhere(
      (e) => e.name == name,
      orElse: () => SongSortOrder.title,
    );
  }

  Future<void> saveSortOrder(SongSortOrder order) async {
    final prefs = await _prefs;
    await prefs.setString(_kSortOrder, order.name);
  }

  Future<double> loadVolume() async {
    final prefs = await _prefs;
    return (prefs.getDouble(_kVolume) ?? 1.0).clamp(0.0, 1.0);
  }

  Future<void> saveVolume(double volume) async {
    final prefs = await _prefs;
    await prefs.setDouble(_kVolume, volume.clamp(0.0, 1.0));
  }

  Future<List<StreamStation>> loadCustomStations() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_kCustomStations);
    if (raw == null || raw.isEmpty) return const <StreamStation>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const <StreamStation>[];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(StreamStation.fromJson)
          .where((s) => s.url.isNotEmpty)
          .toList();
    } on FormatException {
      return const <StreamStation>[];
    }
  }

  Future<void> saveCustomStations(List<StreamStation> stations) async {
    final prefs = await _prefs;
    await prefs.setString(
      _kCustomStations,
      jsonEncode(stations.map((s) => s.toJson()).toList()),
    );
  }
}
