import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_strings.dart';
import '../models/scan_settings.dart';
import '../theme/app_theme.dart';

enum StreamQuality { lossless, high, saver }

enum DownloadQuality { sameAsStream, lossless, high, saver }

enum TextSizeChoice { small, medium, large }

/// Mode aplikasi (v22): sumber yang ditampilkan di Beranda/Cari/
/// Koleksi. [local] = file audio di HP saja (folder Music lewat
/// MediaStore / folder pilihan SAF), tanpa koneksi server.
/// [server] = perilaku yang sudah ada (Jellyfin/Navidrome/radio/
/// YouTube). Pilihan terakhir diingat persisten + ikut cadangan.
/// Default [server] agar perilaku pengguna lama tidak berubah.
enum AppMode { local, server }

extension AppModeInfo on AppMode {
  String get id => name;

  static AppMode fromId(Object? raw) => AppMode.values
      .firstWhere((e) => e.name == raw, orElse: () => AppMode.server);
}

/// Semua pengaturan v5 (struktur mengikuti foto referensi user).
/// Tersimpan di shared_preferences; token scrobbling di secure storage.
class SettingsController extends ChangeNotifier {
  SettingsController({FlutterSecureStorage? secureStorage})
      : _secure = secureStorage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _secure;

  static const String _prefix = 'v5_';

  String _themeId = 'indigo';
  NoctuneThemeStyle _themeStyle = NoctuneThemeStyle.pastelAnime;
  TextSizeChoice _textSize = TextSizeChoice.medium;
  StreamQuality _streamQuality = StreamQuality.lossless;
  DownloadQuality _downloadQuality = DownloadQuality.lossless;
  bool _autoplaySimilar = true;
  bool _likeAlbumSongs = true;
  double _playbackSpeed = 1.0;
  double _crossfadeSeconds = 0;
  bool _showContinue = true;
  bool _showRecommendations = true;
  bool _showGrid = true;
  bool _offlineMode = false;
  bool _downloadLiked = false;
  bool _dacNotify = true;
  bool _showOutputInfo = true;
  bool _scrobbleEnabled = false;
  bool _onlineLyrics = true;
  bool _embedVideoSmall = false;
  bool _albumColorTheme = true;
  String _lyricsMode = 'both'; // original | romanized | both
  String _listenBrainzUser = '';
  String _lastfmUser = '';
  Set<String> _blockedKeys = <String>{};
  ScanSettings _scanSettings = const ScanSettings();
  AppLanguage _language = AppLanguage.id;
  AppMode _appMode = AppMode.server;
  bool _loaded = false;

  bool get loaded => _loaded;
  NoctunePalette get palette => paletteById(_themeId);
  String get themeId => _themeId;

  /// Jenis tema (bentuk/tampilan), terpisah dari tema warna.
  NoctuneThemeStyle get themeStyle => _themeStyle;
  TextSizeChoice get textSize => _textSize;
  double get textScale => switch (_textSize) {
        TextSizeChoice.small => 0.9,
        TextSizeChoice.medium => 1.0,
        TextSizeChoice.large => 1.15,
      };
  StreamQuality get streamQuality => _streamQuality;
  DownloadQuality get downloadQuality => _downloadQuality;
  bool get autoplaySimilar => _autoplaySimilar;
  bool get likeAlbumSongs => _likeAlbumSongs;
  double get playbackSpeed => _playbackSpeed;
  double get crossfadeSeconds => _crossfadeSeconds;
  bool get showContinue => _showContinue;
  bool get showRecommendations => _showRecommendations;
  bool get showGrid => _showGrid;
  bool get offlineMode => _offlineMode;

  bool get downloadLiked => _downloadLiked;
  bool get dacNotify => _dacNotify;
  bool get showOutputInfo => _showOutputInfo;
  bool get scrobbleEnabled => _scrobbleEnabled;
  bool get onlineLyrics => _onlineLyrics;

  /// Ukuran player embed YouTube: false = Besar (16:9 selebar layar),
  /// true = Kecil (200x200, minimum yang diizinkan aturan embed;
  /// video tidak bisa dimatikan/disembunyikan).
  bool get embedVideoSmall => _embedVideoSmall;

  /// Warna aksen/latar mengikuti sampul album yang sedang diputar.
  bool get albumColorTheme => _albumColorTheme;
  String get lyricsMode => _lyricsMode;
  String get listenBrainzUser => _listenBrainzUser;
  String get lastfmUser => _lastfmUser;
  Set<String> get blockedKeys => Set<String>.unmodifiable(_blockedKeys);

  /// Mode scan + folder pilihan + filter format/durasi (v19).
  ScanSettings get scanSettings => _scanSettings;

  /// Bahasa UI (default Bahasa Indonesia; selain itu cakupan
  /// UI utama — dilabeli jujur di pemilih bahasa).
  AppLanguage get language => _language;

  /// Mode Lokal / Server terakhir dipilih user.
  AppMode get appMode => _appMode;
  bool get isLocalMode => _appMode == AppMode.local;

  bool isBlocked(String artist, String title) =>
      _blockedKeys.contains(blockKey(artist, title)) ||
      _blockedKeys.contains('artist:${artist.toLowerCase()}');

  static String blockKey(String artist, String title) =>
      'song:${artist.toLowerCase()}|${title.toLowerCase()}';

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? s(String k) => prefs.getString('$_prefix$k');
      bool b(String k, bool d) => prefs.getBool('$_prefix$k') ?? d;
      double d(String k, double v) => prefs.getDouble('$_prefix$k') ?? v;

      _themeId = s('theme') ?? 'indigo';
      _themeStyle = NoctuneThemeStyleInfo.fromId(s('theme_style'));
      _textSize = TextSizeChoice.values.firstWhere(
        (e) => e.name == s('text_size'),
        orElse: () => TextSizeChoice.medium,
      );
      _streamQuality = StreamQuality.values.firstWhere(
        (e) => e.name == s('stream_quality'),
        orElse: () => StreamQuality.lossless,
      );
      _downloadQuality = DownloadQuality.values.firstWhere(
        (e) => e.name == s('download_quality'),
        orElse: () => DownloadQuality.lossless,
      );
      _autoplaySimilar = b('autoplay', true);
      _likeAlbumSongs = b('like_album', true);
      _playbackSpeed = d('speed', 1.0).clamp(0.5, 2.0);
      _crossfadeSeconds = d('crossfade', 0).clamp(0, 12);
      _showContinue = b('home_continue', true);
      _showRecommendations = b('home_reco', true);
      _showGrid = b('home_grid', true);
      _offlineMode = b('offline', false);
      _downloadLiked = b('download_liked', false);
      _dacNotify = b('dac_notify', true);
      _showOutputInfo = b('output_info', true);
      _scrobbleEnabled = b('scrobble', false);
      _onlineLyrics = b('online_lyrics', true);
      _embedVideoSmall = b('embed_video_small', false);
      _albumColorTheme = b('album_color_theme', true);
      _lyricsMode = s('lyrics_mode') ?? 'both';
      _listenBrainzUser = s('lb_user') ?? '';
      _lastfmUser = s('lastfm_user') ?? '';
      _blockedKeys =
          (prefs.getStringList('${_prefix}blocked') ?? const <String>[])
              .toSet();
      _scanSettings = _loadScanSettings(prefs);
      _language = AppLanguage.fromCode(s('language'));
      _appMode = AppModeInfo.fromId(s('app_mode'));
    } catch (_) {
      // Pengaturan gagal dimuat: pakai default, jangan jatuhkan aplikasi.
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save(String key, Object value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value is bool) await prefs.setBool('$_prefix$key', value);
    if (value is String) await prefs.setString('$_prefix$key', value);
    if (value is double) await prefs.setDouble('$_prefix$key', value);
    if (value is List<String>) {
      await prefs.setStringList('$_prefix$key', value);
    }
    if (value is int) await prefs.setInt('$_prefix$key', value);
  }

  Future<void> setTheme(String id) async {
    _themeId = id;
    notifyListeners();
    await _save('theme', id);
  }

  Future<void> setThemeStyle(NoctuneThemeStyle style) async {
    _themeStyle = style;
    notifyListeners();
    await _save('theme_style', style.id);
  }

  Future<void> setTextSize(TextSizeChoice v) async {
    _textSize = v;
    notifyListeners();
    await _save('text_size', v.name);
  }

  Future<void> setStreamQuality(StreamQuality v) async {
    _streamQuality = v;
    notifyListeners();
    await _save('stream_quality', v.name);
  }

  Future<void> setDownloadQuality(DownloadQuality v) async {
    _downloadQuality = v;
    notifyListeners();
    await _save('download_quality', v.name);
  }

  Future<void> setAutoplaySimilar(bool v) async {
    _autoplaySimilar = v;
    notifyListeners();
    await _save('autoplay', v);
  }

  Future<void> setLikeAlbumSongs(bool v) async {
    _likeAlbumSongs = v;
    notifyListeners();
    await _save('like_album', v);
  }

  Future<void> setPlaybackSpeed(double v) async {
    _playbackSpeed = v.clamp(0.5, 2.0);
    notifyListeners();
    await _save('speed', _playbackSpeed);
  }

  Future<void> setCrossfadeSeconds(double v) async {
    _crossfadeSeconds = v.clamp(0, 12);
    notifyListeners();
    await _save('crossfade', _crossfadeSeconds);
  }

  Future<void> setHomeSection({
    bool? continueSection,
    bool? recommendations,
    bool? grid,
  }) async {
    if (continueSection != null) {
      _showContinue = continueSection;
      await _save('home_continue', continueSection);
    }
    if (recommendations != null) {
      _showRecommendations = recommendations;
      await _save('home_reco', recommendations);
    }
    if (grid != null) {
      _showGrid = grid;
      await _save('home_grid', grid);
    }
    notifyListeners();
  }

  Future<void> setEmbedVideoSmall(bool v) async {
    _embedVideoSmall = v;
    notifyListeners();
    await _save('embed_video_small', v);
  }

  Future<void> setAlbumColorTheme(bool v) async {
    _albumColorTheme = v;
    notifyListeners();
    await _save('album_color_theme', v);
  }

  Future<void> setOfflineMode(bool v) async {
    _offlineMode = v;
    notifyListeners();
    await _save('offline', v);
  }

  Future<void> setDownloadLiked(bool v) async {
    _downloadLiked = v;
    notifyListeners();
    await _save('download_liked', v);
  }

  Future<void> setDacNotify(bool v) async {
    _dacNotify = v;
    notifyListeners();
    await _save('dac_notify', v);
  }

  Future<void> setShowOutputInfo(bool v) async {
    _showOutputInfo = v;
    notifyListeners();
    await _save('output_info', v);
  }

  Future<void> setOnlineLyrics(bool v) async {
    _onlineLyrics = v;
    notifyListeners();
    await _save('online_lyrics', v);
  }

  Future<void> setLyricsMode(String v) async {
    _lyricsMode = v;
    notifyListeners();
    await _save('lyrics_mode', v);
  }

  Future<void> setScrobbleEnabled(bool v) async {
    _scrobbleEnabled = v;
    notifyListeners();
    await _save('scrobble', v);
  }

  Future<void> saveScrobbleAccounts({
    required String listenBrainzUser,
    required String listenBrainzToken,
    required String lastfmUser,
  }) async {
    _listenBrainzUser = listenBrainzUser.trim();
    _lastfmUser = lastfmUser.trim();
    await _save('lb_user', _listenBrainzUser);
    await _save('lastfm_user', _lastfmUser);
    if (listenBrainzToken.trim().isNotEmpty) {
      await _secure.write(
        key: 'listenbrainz_token',
        value: listenBrainzToken.trim(),
      );
    }
    notifyListeners();
  }

  Future<String?> listenBrainzToken() =>
      _secure.read(key: 'listenbrainz_token');

  /// API key YouTube Data API v3 milik user (secure storage).
  Future<String?> youtubeApiKey() => _secure.read(key: 'youtube_api_key');

  Future<bool> hasYoutubeApiKey() async {
    final key = await youtubeApiKey();
    return key != null && key.isNotEmpty;
  }

  Future<void> saveYoutubeApiKey(String key) async {
    if (key.trim().isEmpty) {
      await _secure.delete(key: 'youtube_api_key');
    } else {
      await _secure.write(key: 'youtube_api_key', value: key.trim());
    }
    notifyListeners();
  }

  ScanSettings _loadScanSettings(SharedPreferences prefs) {
    List<ScanFolder> folders = const <ScanFolder>[];
    final rawFolders = prefs.getString('${_prefix}scan_folders');
    if (rawFolders != null && rawFolders.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawFolders);
        if (decoded is List) {
          final seen = <String>{};
          folders = <ScanFolder>[
            for (final item in decoded)
              if (ScanFolder.fromJson(item) case final folder?)
                if (seen.add(folder.uri)) folder,
          ];
        }
      } catch (_) {
        folders = const <ScanFolder>[];
      }
    }
    final rawFormats = prefs.getStringList('${_prefix}scan_formats');
    return ScanSettings(
      mode: ScanModeInfo.fromId(prefs.getString('${_prefix}scan_mode')),
      folders: folders,
      filter: ScanFilter(
        formats: rawFormats == null
            ? const ScanFilter().formats
            : rawFormats
                .map(ScanFormatInfo.fromId)
                .whereType<ScanFormat>()
                .toSet(),
        minDurationSeconds: ScanFilter.fromJson(<String, dynamic>{
          'minDurationSeconds':
              prefs.getInt('${_prefix}scan_min_duration') ?? 0,
        }).minDurationSeconds,
      ),
    );
  }

  Future<void> _saveScanSettings() async {
    await _save('scan_mode', _scanSettings.mode.id);
    await _save(
      'scan_folders',
      jsonEncode(_scanSettings.folders.map((f) => f.toJson()).toList()),
    );
    await _save(
      'scan_formats',
      ScanFormat.values
          .where(_scanSettings.filter.formats.contains)
          .map((f) => f.id)
          .toList(),
    );
    await _save(
      'scan_min_duration',
      _scanSettings.filter.minDurationSeconds,
    );
  }

  /// Ganti seluruh pengaturan scan (impor cadangan). Pemanggil
  /// memicu pindai ulang setelahnya.
  Future<void> applyScanSettings(ScanSettings value) async {
    _scanSettings = value;
    notifyListeners();
    await _saveScanSettings();
  }

  Future<void> setScanMode(ScanMode mode) =>
      applyScanSettings(_scanSettings.copyWith(mode: mode));

  /// Tambah folder pilihan; otomatis mengaktifkan mode folder
  /// pilihan. Folder yang sama tidak diduplikat. Pemanggil
  /// memicu pindai ulang.
  Future<void> addScanFolder(ScanFolder folder) async {
    final folders = <ScanFolder>[
      ..._scanSettings.folders.where((f) => f.uri != folder.uri),
      folder,
    ];
    await applyScanSettings(
      _scanSettings.copyWith(mode: ScanMode.folders, folders: folders),
    );
  }

  Future<void> removeScanFolder(ScanFolder folder) async {
    await applyScanSettings(
      _scanSettings.copyWith(
        folders:
            _scanSettings.folders.where((f) => f.uri != folder.uri).toList(),
      ),
    );
  }

  Future<void> setScanFormatEnabled(ScanFormat format, bool enabled) async {
    final formats = <ScanFormat>{..._scanSettings.filter.formats};
    if (enabled) {
      formats.add(format);
    } else {
      formats.remove(format);
    }
    await applyScanSettings(
      _scanSettings.copyWith(
        filter: _scanSettings.filter.copyWith(formats: formats),
      ),
    );
  }

  Future<void> setScanMinDuration(int seconds) async {
    await applyScanSettings(
      _scanSettings.copyWith(
        filter: _scanSettings.filter.copyWith(minDurationSeconds: seconds),
      ),
    );
  }

  /// Ganti bahasa UI; langsung berlaku (notifyListeners) tanpa
  /// restart, tersimpan persisten, ikut cadangan.
  Future<void> setLanguage(AppLanguage language) async {
    _language = language;
    notifyListeners();
    await _save('language', language.code);
  }

  /// Ganti Mode Lokal / Server; langsung berlaku, diingat
  /// persisten, ikut cadangan. Beralih mode tidak menghentikan
  /// lagu yang sedang diputar — hanya daftar yang menyesuaikan.
  Future<void> setAppMode(AppMode mode) async {
    _appMode = mode;
    notifyListeners();
    await _save('app_mode', mode.id);
  }

  Future<void> blockSong(String artist, String title) async {
    _blockedKeys = <String>{..._blockedKeys, blockKey(artist, title)};
    notifyListeners();
    await _save('blocked', _blockedKeys.toList());
  }

  Future<void> blockArtist(String artist) async {
    _blockedKeys = <String>{..._blockedKeys, 'artist:${artist.toLowerCase()}'};
    notifyListeners();
    await _save('blocked', _blockedKeys.toList());
  }

  Future<void> unblock(String key) async {
    _blockedKeys = _blockedKeys.where((k) => k != key).toSet();
    notifyListeners();
    await _save('blocked', _blockedKeys.toList());
  }

  /// Ekspor pengaturan (tanpa token rahasia) untuk cadangan JSON.
  Map<String, dynamic> exportJson() => <String, dynamic>{
        'theme': _themeId,
        'themeStyle': _themeStyle.id,
        'albumColorTheme': _albumColorTheme,
        'textSize': _textSize.name,
        'streamQuality': _streamQuality.name,
        'downloadQuality': _downloadQuality.name,
        'autoplaySimilar': _autoplaySimilar,
        'likeAlbumSongs': _likeAlbumSongs,
        'playbackSpeed': _playbackSpeed,
        'offlineMode': _offlineMode,
        'blocked': _blockedKeys.toList(),
        // Mode scan, folder pilihan, filter format+durasi. Catatan:
        // izin persisten folder SAF tidak ikut cadangan; setelah
        // install ulang folder mungkin perlu ditambah lagi.
        'scan': _scanSettings.toJson(),
        'language': _language.code,
        'appMode': _appMode.id,
      };

  Future<void> importJson(Map<String, dynamic> json) async {
    if (json['theme'] is String) await setTheme(json['theme'] as String);
    if (json['themeStyle'] is String) {
      await setThemeStyle(
        NoctuneThemeStyleInfo.fromId(json['themeStyle'] as String),
      );
    }
    if (json['albumColorTheme'] is bool) {
      await setAlbumColorTheme(json['albumColorTheme'] as bool);
    }
    if (json['autoplaySimilar'] is bool) {
      await setAutoplaySimilar(json['autoplaySimilar'] as bool);
    }
    if (json['likeAlbumSongs'] is bool) {
      await setLikeAlbumSongs(json['likeAlbumSongs'] as bool);
    }
    if (json['offlineMode'] is bool) {
      await setOfflineMode(json['offlineMode'] as bool);
    }
    // Cadangan lama tanpa field scan: pengaturan scan saat ini
    // dipertahankan apa adanya.
    if (json['scan'] is Map) {
      await applyScanSettings(ScanSettings.fromJson(json['scan']));
    }
    // Cadangan lama tanpa bahasa: bahasa saat ini dipertahankan.
    if (json['language'] is String) {
      await setLanguage(AppLanguage.fromCode(json['language']));
    }
    // Cadangan lama tanpa mode: mode saat ini dipertahankan.
    if (json['appMode'] is String) {
      await setAppMode(AppModeInfo.fromId(json['appMode']));
    }
    // Field mode kualitas dari cadangan lama diabaikan saja.
    if (json['blocked'] is List) {
      _blockedKeys = (json['blocked'] as List).whereType<String>().toSet();
      await _save('blocked', _blockedKeys.toList());
    }
    notifyListeners();
  }

  String exportJsonString() =>
      const JsonEncoder.withIndent('  ').convert(exportJson());
}
