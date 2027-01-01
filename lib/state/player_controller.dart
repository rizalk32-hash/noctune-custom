import 'youtube_embed_controller.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import 'dart:async';
import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/imported_playlist.dart';
import '../models/queue_entry.dart';
import '../models/scan_settings.dart';
import '../models/song_item.dart';
import '../models/stream_station.dart';
import '../services/audio_handler.dart';
import '../services/backup_restore.dart';
import '../services/favorites_service.dart';
import '../services/folder_scan_service.dart';
import '../services/imported_playlist_service.dart';
import '../services/library_cache_service.dart';
import '../services/song_repository.dart';
import 'youtube_embed_controller.dart';

/// State utama pemutar: lagu lokal, favorit, settings, antrean saat ini.
class PlayerController extends ChangeNotifier {
  PlayerController({
    required this.handler,
    SongRepository? repository,
    FavoritesService? favoritesService,
    ImportedPlaylistService? importedPlaylistService,
    FolderScanService? folderScanService,
    LibraryCacheService? libraryCacheService,
  })  : _repository = repository ?? SongRepository(),
        _folderScanService = folderScanService ?? FolderScanService(),
        _libraryCache = libraryCacheService ?? LibraryCacheService(),
        _favoritesService = favoritesService ?? FavoritesService(),
        _importedPlaylistService =
            importedPlaylistService ?? ImportedPlaylistService() {
    _subscriptions.add(handler.mediaItem.listen((item) {
      notifyListeners();
      final id = currentEntry?.localSongId;
      if (item != null && id != null) {
        _recordHistory(id);
      }
    }));
    _subscriptions.add(handler.player.currentIndexStream.listen((index) {
      // just_audio maju sendiri di dalam segmen non-YouTube yang
      // sedang dimuat: sinkronkan indeks antrean terpadu.
      if (_activating || index == null || _queue.isEmpty) return;
      final unified = _segmentStart + index;
      if (unified >= 0 &&
          unified < _queue.length &&
          unified != _queueIndex &&
          !_queue[unified].isYouTube &&
          !(currentEntry?.isYouTube ?? false)) {
        _queueIndex = unified;
        notifyListeners();
      }
    }));
    _subscriptions.add(handler.playbackState.listen((state) {
      if (state.processingState == AudioProcessingState.completed &&
          !handler.externalMode) {
        _onSegmentCompleted();
      }
    }));
    _subscriptions.add(handler.playbackState.listen((_) => notifyListeners()));
  }

  final MusicAudioHandler handler;
  final SongRepository _repository;
  final FolderScanService _folderScanService;
  final LibraryCacheService _libraryCache;
  final FavoritesService _favoritesService;
  final ImportedPlaylistService _importedPlaylistService;
  final List<StreamSubscription<dynamic>> _subscriptions =
      <StreamSubscription<dynamic>>[];

  /// Diisi dari main: preferensi putar otomatis & konten diblokir.
  bool Function() autoplaySimilarEnabled = () => false;

  bool Function(SongItem song) isBlockedSong = (_) => false;

  /// Diisi dari main: pengaturan scan terkini (mode/folder/filter)
  /// dari SettingsController. Default mode semua audio.
  ScanSettings Function() scanSettingsProvider = () => const ScanSettings();

  // --- Antrean terpadu (v23) -----------------------------------------
  // Satu antrean untuk lokal/Jellyfin/radio/YouTube. Segmen
  // non-YouTube berurutan dimuat ke just_audio sekaligus (gapless
  // di dalam segmen); item YouTube diputar embed resmi. Transisi
  // antar segmen/sumber dikoordinasikan di sini.
  List<QueueEntry> _queue = const <QueueEntry>[];
  int _queueIndex = 0;
  int _segmentStart = 0;
  int _segmentLength = 0;
  bool _activating = false;
  bool _shuffleEnabled = false;
  LoopMode _repeatMode = LoopMode.off;
  final Random _random = Random();
  YoutubeEmbedController? _embed;

  List<QueueEntry> get queueEntries =>
      List<QueueEntry>.unmodifiable(_queue);
  int get queueIndex => _queueIndex;
  bool get shuffleEnabled => _shuffleEnabled;
  LoopMode get repeatMode => _repeatMode;
  YoutubeEmbedController? get embed => _embed;

  /// Pasang controller embed (di-wire main). Embed hanya memutar
  /// item YouTube saat ini; habis/terblokir dilaporkan ke sini.
  void attachEmbed(YoutubeEmbedController embed) {
    _embed = embed;
    embed.onEnded = _onEmbedEnded;
    embed.onBlocked = (_) => notifyListeners();
    embed.addListener(_onEmbedChanged);
    handler.onSkipNextRequested = next;
    handler.onSkipPreviousRequested = previous;
    handler.onExternalPlay = () async {
      embed.play();
      notifyListeners();
    };
    handler.onExternalPause = () async {
      embed.pause();
      notifyListeners();
    };
    handler.onExternalSeek = (position) async => embed.seekTo(position);
  }

  void _onEmbedChanged() {
    final entry = currentEntry;
    if (entry != null && entry.isYouTube) {
      handler.updateExternalState(
        playing: _embed?.isPlaying ?? false,
        position: _embed?.position ?? Duration.zero,
      );
    }
    notifyListeners();
  }

  List<int> _historyIds = const <int>[];
  Map<int, int> _playCounts = <int, int>{};
  bool _autoplayBusy = false;

  List<SongItem> _songs = const <SongItem>[];
  List<StreamStation> _customStations = const <StreamStation>[];
  List<SavedImportedPlaylist> _importedPlaylists =
      const <SavedImportedPlaylist>[];
  Set<int> _favoriteIds = <int>{};
  bool _loading = false;
  Future<void>? _scanInFlight;
  bool _fromCache = false;
  bool _permissionDenied = false;
  Map<String, int> _folderSongCounts = const <String, int>{};
  Set<String> _failedFolderUris = const <String>{};
  String? _error;
  String _searchQuery = '';
  bool _showQualityBadge = true;
  SongSortOrder _sortOrder = SongSortOrder.title;
  double _volume = 1.0;

  List<SongItem> get songs => _songs;

  /// Lagu yang tidak diblokir user.
  List<SongItem> get unblockedSongs =>
      _songs.where((s) => !isBlockedSong(s)).toList();

  /// Riwayat putar terbaru (untuk "Lanjutkan lagi").
  List<SongItem> get historySongs {
    final byId = <int, SongItem>{for (final s in _songs) s.id: s};
    return _historyIds
        .map((id) => byId[id])
        .whereType<SongItem>()
        .where((s) => !isBlockedSong(s))
        .toList();
  }

  int playCountOf(SongItem song) => _playCounts[song.id] ?? 0;

  /// Rekomendasi jujur dari koleksi lokal: artis yang paling sering
  /// diputar + favorit + lagu lossless, tanpa lagu diblokir.
  List<SongItem> get recommendations {
    final pool = unblockedSongs;
    if (pool.isEmpty) return const <SongItem>[];
    final artistPlays = <String, int>{};
    for (final song in pool) {
      artistPlays[song.artist] =
          (artistPlays[song.artist] ?? 0) + playCountOf(song);
    }
    final scored = List<SongItem>.of(pool)
      ..sort((a, b) {
        int score(SongItem s) =>
            (artistPlays[s.artist] ?? 0) * 3 +
            playCountOf(s) * 2 +
            (isFavorite(s) ? 5 : 0) +
            (s.isLossless ? 2 : 0);
        return score(b).compareTo(score(a));
      });
    return scored.take(12).toList();
  }

  /// Album dikelompokkan dari metadata lokal.
  Map<String, List<SongItem>> get albums {
    final map = <String, List<SongItem>>{};
    for (final song in unblockedSongs) {
      map.putIfAbsent(song.album, () => <SongItem>[]).add(song);
    }
    return map;
  }

  /// Artis dikelompokkan dari metadata lokal.
  Map<String, List<SongItem>> get artists {
    final map = <String, List<SongItem>>{};
    for (final song in unblockedSongs) {
      map.putIfAbsent(song.artist, () => <SongItem>[]).add(song);
    }
    return map;
  }

  List<StreamStation> get customStations => _customStations;

  /// Semua ID favorit tersimpan (termasuk yang lagunya belum ter-scan),
  /// untuk ekspor cadangan. Urut naik agar file cadangan stabil.
  List<int> get favoriteIds => _favoriteIds.toList()..sort();

  List<SavedImportedPlaylist> get importedPlaylists => _importedPlaylists;
  /// Memuat awal: hanya benar bila scan berjalan DAN belum ada
  /// lagu untuk ditampilkan (cache kosong). Bila cache sudah
  /// tampil, scan segar adalah refresh latar belakang ([scanning])
  /// dan Beranda tidak boleh diganti spinner.
  bool get loading => _loading && _songs.isEmpty;
  bool get scanning => _loading;
  bool get showingCachedLibrary => _fromCache && _loading;
  bool get permissionDenied => _permissionDenied;

  /// Jumlah lagu per folder pilihan (uri tree -> jumlah setelah
  /// filter, sebelum dedupe antar folder) dari pindai folder
  /// terakhir. Folder yang belum pernah dipindai tidak ada di map.
  Map<String, int> get folderSongCounts =>
      Map<String, int>.unmodifiable(_folderSongCounts);

  /// Folder pilihan yang izinnya tidak aktif saat pindai terakhir
  /// (perlu ditambah lagi lewat pemilih folder).
  Set<String> get failedFolderUris =>
      Set<String>.unmodifiable(_failedFolderUris);
  String? get error => _error;
  bool get showQualityBadge => _showQualityBadge;
  SongSortOrder get sortOrder => _sortOrder;
  double get volume => _volume;

  /// Lagu lokal setelah filter pencarian.
  List<SongItem> get visibleSongs {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return _songs;
    return _songs
        .where(
          (s) =>
              s.title.toLowerCase().contains(q) ||
              s.artist.toLowerCase().contains(q) ||
              s.album.toLowerCase().contains(q),
        )
        .toList();
  }

  List<SongItem> get favoriteSongs =>
      _songs.where((s) => _favoriteIds.contains(s.id)).toList();

  bool isFavorite(SongItem song) => _favoriteIds.contains(song.id);

  QueueEntry? get currentEntry {
    if (_queue.isNotEmpty) {
      return _queue[_queueIndex.clamp(0, _queue.length - 1)];
    }
    return handler.currentEntry;
  }

  MediaItem? get currentMediaItem => handler.mediaItem.value;
  bool get isPlaying {
    if (currentEntry?.isYouTube ?? false) return _embed?.isPlaying ?? false;
    return handler.playbackState.value.playing;
  }

  /// Posisi/durasi sumber aktif untuk seekbar Now Playing.
  Duration get position => (currentEntry?.isYouTube ?? false)
      ? (_embed?.position ?? Duration.zero)
      : handler.player.position;
  Duration get duration {
    final entry = currentEntry;
    if ((entry?.isYouTube ?? false) && (_embed?.showVideo ?? true)) {
      final d = _embed?.duration ?? Duration.zero;
      return d > Duration.zero ? d : (entry?.duration ?? Duration.zero);
    }
    return handler.player.duration ?? entry?.duration ?? Duration.zero;
  }
  bool get hasCurrent => currentEntry != null;

  /// [settingsReady] (muat SettingsController) berjalan PARALEL
  /// dengan preload data lokal; scan baru mulai setelah keduanya
  /// selesai supaya mode folder/filter tersimpan langsung berlaku
  /// tanpa menunggu berurutan seperti sebelumnya.
  Future<void> init({Future<void>? settingsReady}) async {
    try {
      await Future.wait<void>(<Future<void>>[
        _preload(),
        if (settingsReady != null) settingsReady,
      ]);
      // Cache perpustakaan tampil dulu (bila pengaturan scan sama),
      // scan segar menyusul di latar belakang.
      final cached = await _libraryCache.load(scanSettingsProvider());
      if (cached != null && cached.isNotEmpty) {
        _songs = cached;
        _sortSongs();
        _fromCache = true;
        notifyListeners();
      }
      await scan();
    } catch (e) {
      _error = 'Gagal memuat data awal: $e';
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> _preload() async {
    // Semua muatan prefs lokal paralel, bukan berurutan.
    final results = await Future.wait<dynamic>(<Future<dynamic>>[
      _favoritesService.loadFavorites(),
      _favoritesService.loadShowQualityBadge(),
      _favoritesService.loadSortOrder(),
      _favoritesService.loadVolume(),
      _favoritesService.loadCustomStations(),
      _importedPlaylistService.loadAll(),
      _loadHistory(),
    ]);
    _favoriteIds = results[0] as Set<int>;
    _showQualityBadge = results[1] as bool;
    _sortOrder = results[2] as SongSortOrder;
    _volume = results[3] as double;
    _customStations = results[4] as List<StreamStation>;
    _importedPlaylists = results[5] as List<SavedImportedPlaylist>;
    await handler.setVolumeValue(_volume);
    notifyListeners();
  }

  /// Pindai perpustakaan sesuai pengaturan scan terkini:
  /// - Mode folder pilihan: hanya folder SAF yang dipilih user
  ///   (tanpa izin MediaStore), rekursif, dedupe antar folder.
  ///   Belum ada folder = perpustakaan kosong (empty state UI
  ///   menawarkan tambah folder), bukan error/izin.
  /// - Mode semua audio: MediaStore seperti sebelumnya.
  /// Filter format + durasi minimal berlaku di kedua mode dan
  /// diterapkan saat pindai, jadi statistik mengikuti hasilnya.
  /// Favorit/playlist lama di luar folder tidak crash: lagunya
  /// hanya tidak muncul sampai foldernya ikut dipindai lagi.
  Future<void> scan() {
    // Satu scan pada satu waktu: ketukan berulang / refresh saat
    // scan awal berjalan tidak menumpuk query MediaStore/SAF.
    return _scanInFlight ??= _scan().whenComplete(() {
      _scanInFlight = null;
    });
  }

  Future<void> _scan() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final scanSettings = scanSettingsProvider();
      if (scanSettings.usesFolders) {
        _permissionDenied = false;
        if (scanSettings.folders.isEmpty) {
          _songs = const <SongItem>[];
          _fromCache = false;
          _folderSongCounts = const <String, int>{};
          _failedFolderUris = const <String>{};
          return;
        }
        final result = await _folderScanService
            .scanFolders(
              scanSettings.folders,
              scanSettings.filter.acceptedExtensions,
            )
            .timeout(
              const Duration(seconds: 45),
              onTimeout: () => throw TimeoutException(
                'Pemindaian folder terlalu lama (45 detik). '
                'Coba pindai ulang, atau periksa folder pilihanmu.',
              ),
            );
        final filtered = result.songs
            .where(
              (song) =>
                  scanSettings.filter.accepts(song.extension, song.durationMs),
            )
            .toList();
        final counts = <String, int>{
          for (final folder in scanSettings.folders) folder.uri: 0,
        };
        for (final song in filtered) {
          final folderUri = song.folderUri;
          if (folderUri != null && counts.containsKey(folderUri)) {
            counts[folderUri] = counts[folderUri]! + 1;
          }
        }
        _folderSongCounts = counts;
        _failedFolderUris = result.failedFolderUris.toSet();
        _songs = FolderScanService.dedupeSongs(filtered);
        _sortSongs();
        _fromCache = false;
        unawaited(_libraryCache.save(_songs, scanSettings));
        return;
      }
      final granted = await _repository.requestPermissions();
      if (!granted) {
        _permissionDenied = true;
        // Cache yang sudah tampil tidak dibuang: Beranda tetap
        // berisi sambil menampilkan catatan izin.
        if (!_fromCache) _songs = const <SongItem>[];
        return;
      }
      _permissionDenied = false;
      _songs = await _repository.scanSongs(scanSettings.filter);
      _sortSongs();
      _fromCache = false;
      unawaited(_libraryCache.save(_songs, scanSettings));
    } catch (e) {
      if (e.toString().contains('MissingPermissions')) {
        // Izin library belum lengkap (audio/images): tampilkan layar
        // izin dengan tombol "Minta Izin & Pindai", bukan error mentah.
        _permissionDenied = true;
        _error = null;
        if (!_fromCache) _songs = const <SongItem>[];
      } else {
        _error = 'Gagal memindai lagu: $e';
      }
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void _sortSongs() {
    final sorted = List<SongItem>.of(_songs);
    switch (_sortOrder) {
      case SongSortOrder.title:
        sorted.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
      case SongSortOrder.artist:
        sorted.sort((a, b) {
          final byArtist =
              a.artist.toLowerCase().compareTo(b.artist.toLowerCase());
          if (byArtist != 0) return byArtist;
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        });
      case SongSortOrder.newest:
        sorted.sort((a, b) => (b.dateAdded ?? 0).compareTo(a.dateAdded ?? 0));
    }
    _songs = sorted;
  }

  // --- Pemutaran -------------------------------------------------------

  /// Putar [song] dengan antrean = [sourceList] (daftar yang sedang
  /// ditampilkan user), mulai dari lagu itu.
  Future<void> playSong(SongItem song, List<SongItem> sourceList) async {
    final index = sourceList.indexWhere((s) => s.id == song.id);
    await playEntries(
      sourceList.map((s) => s.toQueueEntry()).toList(),
      index < 0 ? 0 : index,
    );
  }

  /// Putar antrean terpadu (lokal/Jellyfin/radio/YouTube campuran),
  /// mulai dari [index]. Transisi antar sumber otomatis dua arah.
  Future<void> playEntries(List<QueueEntry> entries, int index) async {
    if (entries.isEmpty) return;
    _queue = List<QueueEntry>.of(entries);
    await _activate(index.clamp(0, entries.length - 1));
  }

  /// Aktifkan item antrean [index] apa pun sumbernya.
  Future<void> _activate(int index) async {
    if (_queue.isEmpty) return;
    _queueIndex = index.clamp(0, _queue.length - 1);
    final entry = _queue[_queueIndex];
    _activating = true;
    try {
      if (entry.isYouTube) {
        _embed?.close();
        _segmentStart = _queueIndex;
        _segmentLength = 1;
        final yt = YoutubeExplode();
        try {
          var vidId = entry.youtubeVideoId?.trim();
        if (vidId == null || vidId.isEmpty || vidId.toLowerCase() == 'null') {
          final q = '${entry.title} ${entry.artist}'.trim();
          final res = await yt.search.search(q);
          if (res.isEmpty) throw Exception('Lagu tidak ditemukan: $q');
          vidId = res.first.id.value;
          _queue[_queueIndex] = QueueEntry(
            id: entry.id,
            title: entry.title,
            artist: entry.artist,
            album: entry.album,
            uri: entry.uri,
            sourceType: entry.sourceType,
            qualityLabel: entry.qualityLabel,
            duration: entry.duration,
            artUri: entry.artUri ?? Uri.parse('https://ytimg.com' + vidId + '/hqdefault.jpg'),
            youtubeVideoId: vidId,
          );
        }
        final manifest = await yt.videos.streams.getManifest(
          vidId,
            ytClients: [YoutubeApiClient.ios, YoutubeApiClient.androidVr],
          );
          final audioInfo = manifest.audioOnly.withHighestBitrate();
          final resolved = QueueEntry(
            id: entry.id,
            title: entry.title,
            artist: entry.artist,
            album: entry.album,
            uri: audioInfo.url,
            sourceType: SourceType.server,
            qualityLabel: 'YT Audio',
            duration: entry.duration,
            artUri: entry.artUri ?? Uri.parse('https://https://ytimg.com'),
            youtubeVideoId: vidId,
          );
          await handler.setQueueAndPlay([resolved], 0);
              } catch (e) {
        if (_embed != null && _embed!.showVideo) {
          _embed!.toggleVideo();
        }
        ensureEmbedLoaded(forceAudioFallback: true);
      } finally {
        yt.close();
      }
      } else {
        _embed?.close();
        // Muat segmen non-YouTube berurutan mulai dari sini agar
        // gapless/next di dalam segmen tetap jalan just_audio.
        final end = MixedQueueLogic.segmentEnd(_queue, _queueIndex);
        _segmentStart = _queueIndex;
        _segmentLength = end - _queueIndex;
        await handler.setQueueAndPlay(
          _queue.sublist(_segmentStart, end),
          0,
        );
      }
    } finally {
      _activating = false;
      notifyListeners();
    }
  }

  /// Pastikan item YouTube saat ini termuat di embed (mis. setelah
  /// mini ditutup X / terblokir lalu Now Playing dibuka lagi).
  Future<void> switchVideoMode(bool showVideo) async {
    final entry = currentEntry;
    final embed = _embed;
    if (entry == null || !entry.isYouTube) return;
    if (embed != null && embed.showVideo == showVideo) return;

    if (showVideo) {
      final pos = handler.player.position;
      if (embed != null && !embed.showVideo) {
        embed.toggleVideo();
      }
      await handler.pause();
      ensureEmbedLoaded();
      if (pos > Duration.zero) {
        Future.delayed(const Duration(milliseconds: 900), () {
          embed?.seekTo(pos);
          embed?.play();
        });
      } else {
        Future.delayed(const Duration(milliseconds: 700), () {
          embed?.play();
        });
      }
    } else {
      final rawPos = embed?.position ?? Duration.zero;
      final pos = rawPos > Duration.zero ? rawPos : position;
      if (embed != null && embed.showVideo) {
        embed.toggleVideo();
      }
      if (embed != null && embed.hasSession) {
        embed.play();
        unawaited(() async {
          await handler.setExternalEntry(entry);
          handler.updateExternalState(playing: true, position: pos);
        }());
      } else {
        await _activate(_queueIndex);
        if (pos > Duration.zero) {
          await Future.delayed(const Duration(milliseconds: 300));
          await seek(pos);
        }
        if (!(_embed?.hasSession ?? false)) {
          await handler.play();
        }
      }
    }
    notifyListeners();
  }

  void ensureEmbedLoaded({bool forceAudioFallback = false}) {
    final entry = currentEntry;
    if (entry == null || !entry.isYouTube) return;
    final embed = _embed;
    if (embed == null) return;
    if (!embed.showVideo && !forceAudioFallback) {
      embed.close();
      if (!isPlaying && !handler.player.playing) {
        unawaited(_activate(_queueIndex));
      }
      return;
    }
    if (!embed.hasSession || embed.blockedMessage != null) {
      final rv = entry.youtubeVideoId?.trim();
      if (rv == null || rv.isEmpty || rv.toLowerCase() == 'null') {
        unawaited(_activate(_queueIndex));
        return;
      }
      unawaited(() async {
        await handler.setExternalEntry(entry);
        handler.updateExternalState(playing: true, position: Duration.zero);
      }());
      embed.loadUnifiedItem(
        YouTubeEmbedItem(
          videoId: rv,
          title: entry.title,
          artist: entry.artist,
        ),
      );
      notifyListeners();
    } else {
      embed.expand();
    }
  }

  /// Segmen just_audio habis: lanjut item berikutnya di antrean
  /// terpadu (bisa YouTube), ulangi, atau autoplay serupa di akhir.
  void _onSegmentCompleted() {
    if (_queue.isEmpty || (currentEntry?.isYouTube ?? false)) return;
    if (_repeatMode == LoopMode.one) {
      unawaited(_activate(_queueIndex));
      return;
    }
    final nextIndex = _nextIndex(auto: true);
    if (nextIndex != null) {
      unawaited(_activate(nextIndex));
    } else {
      _maybeAutoplaySimilar();
    }
  }

  /// Video YouTube habis: lanjut antrean terpadu apa pun sumbernya.
  void _onEmbedEnded() {
    if (!(currentEntry?.isYouTube ?? false)) return;
    if (_repeatMode == LoopMode.one) {
      _embed?.seekTo(Duration.zero);
      _embed?.play();
      return;
    }
    final nextIndex = _nextIndex(auto: true);
    if (nextIndex != null) {
      unawaited(_activate(nextIndex));
    } else {
      notifyListeners();
    }
  }

  /// Indeks berikutnya menurut shuffle/repeat. Null = antrean habis
  /// (untuk [auto]); tombol next manual di akhir juga null.
  int? _nextIndex({required bool auto}) {
    return MixedQueueLogic.nextIndex(
      length: _queue.length,
      current: _queueIndex,
      shuffle: _shuffleEnabled,
      repeatAll: _repeatMode == LoopMode.all,
      randomBelow: _random.nextInt,
    );
  }

  Future<void> togglePlayPause() async {
    final entry = currentEntry;
    if ((entry?.isYouTube ?? false) && (_embed?.hasSession ?? false)) {
      final embed = _embed!;
      if (embed.isPlaying) {
        embed.pause();
        handler.updateExternalState(playing: false, position: embed.position);
      } else {
        embed.play();
        handler.updateExternalState(playing: true, position: embed.position);
      }
      notifyListeners();
      return;
    }
    if (isPlaying) {
      await handler.pause();
    } else {
      await handler.play();
    }
    notifyListeners();
  }

  Future<void> next() async {
    final target = _nextIndex(auto: false);
    if (target == null) return;
    // Di dalam segmen just_audio yang sama: seek internal agar
    // gapless; selain itu aktivasi penuh (transisi sumber).
    if (!(currentEntry?.isYouTube ?? false) &&
        target >= _segmentStart &&
        target < _segmentStart + _segmentLength &&
        target == _queueIndex + 1) {
      _queueIndex = target;
      await handler.player.seekToNext();
      notifyListeners();
      return;
    }
    await _activate(target);
  }

  Future<void> previous() async {
    if (position > const Duration(seconds: 3)) {
      await seek(Duration.zero);
      return;
    }
    if (_queue.isEmpty) return;
    var target = _queueIndex - 1;
    if (target < 0) {
      if (_repeatMode == LoopMode.all) {
        target = _queue.length - 1;
      } else {
        await seek(Duration.zero);
        return;
      }
    }
    if (!(currentEntry?.isYouTube ?? false) &&
        target >= _segmentStart &&
        target < _segmentStart + _segmentLength &&
        target == _queueIndex - 1) {
      _queueIndex = target;
      await handler.player.seekToPrevious();
      notifyListeners();
      return;
    }
    await _activate(target);
  }

  Future<void> seek(Duration position) async {
    await handler.seek(position);
  }

  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= _queue.length) return;
    if (index == _queueIndex) {
      await seek(Duration.zero);
      if (!isPlaying) await togglePlayPause();
      return;
    }
    await _activate(index);
  }

  Future<void> toggleShuffle(bool currentlyEnabled) async {
    _shuffleEnabled = !currentlyEnabled;
    notifyListeners();
  }

  /// Siklus repeat: off -> all -> one -> off. Berlaku antrean
  /// terpadu, termasuk item YouTube.
  Future<void> cycleRepeat(LoopMode current) async {
    _repeatMode = switch (current) {
      LoopMode.off => LoopMode.all,
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
    };
    notifyListeners();
  }

  Future<void> setVolume(double volume) async {
    _volume = volume.clamp(0.0, 1.0);
    await handler.setVolumeValue(_volume);
    _embed?.setVolume(_volume);
    await _favoritesService.saveVolume(_volume);
    notifyListeners();
  }

  // --- Favorit & settings ----------------------------------------------

  /// "Putar berikutnya": lagu yang sedang diputar disisipkan lagi
  /// tepat setelah posisi sekarang.
  Future<bool> playCurrentNext() async {
    final entry = currentEntry;
    if (entry == null || _queue.isEmpty) return false;
    _queue = List<QueueEntry>.of(_queue)..insert(_queueIndex + 1, entry);
    await _reloadSegmentIfAffected(_queueIndex + 1);
    notifyListeners();
    return true;
  }

  /// "Tambah ke antrean": lagu yang sedang diputar ditambah di akhir
  /// antrean terpadu.
  Future<bool> addCurrentToQueueEnd() async {
    final entry = currentEntry;
    if (entry == null || _queue.isEmpty) return false;
    _queue = List<QueueEntry>.of(_queue)..add(entry);
    notifyListeners();
    return true;
  }

  /// Sisipan di dalam segmen just_audio yang sedang jalan: muat
  /// ulang segmen dari posisi sekarang agar antrean handler cocok
  /// dengan antrean terpadu (termasuk bila sisipan YouTube membelah
  /// segmen). Sisipan di luar segmen tidak mengganggu putaran.
  Future<void> _reloadSegmentIfAffected(int insertedIndex) async {
    if (currentEntry?.isYouTube ?? false) return;
    if (insertedIndex < _segmentStart ||
        insertedIndex >= _segmentStart + _segmentLength + 1) {
      return;
    }
    final end = MixedQueueLogic.segmentEnd(_queue, _queueIndex);
    final position = handler.player.position;
    final wasPlaying = isPlaying;
    _segmentStart = _queueIndex;
    _segmentLength = end - _queueIndex;
    _activating = true;
    try {
      await handler.setQueueAndPlay(
        _queue.sublist(_segmentStart, end),
        0,
        initialPosition: position,
      );
      if (!wasPlaying) await handler.pause();
    } finally {
      _activating = false;
    }
  }

  /// Tambahkan lagu yang sedang diputar ke playlist tersimpan.
  /// Lagu lokal masuk sebagai entri lokal; sumber lain masuk sebagai
  /// metadata (diputar lagi lewat pencocokan/embed resmi).
  Future<void> addCurrentToPlaylist(SavedImportedPlaylist playlist) async {
    final entry = currentEntry;
    if (entry == null) return;
    final local = currentLocalSong;
    final track = ImportedTrack(
      title: entry.title,
      artist: entry.artist,
      album: entry.album,
      durationMs: entry.duration?.inMilliseconds,
    );
    final updated = SavedImportedPlaylist(
      id: playlist.id,
      name: playlist.name,
      createdAtMs: playlist.createdAtMs,
      entries: local == null
          ? playlist.entries
          : <SavedPlaylistEntry>[
              ...playlist.entries,
              SavedPlaylistEntry.fromLocal(local),
            ],
      missing: local == null
          ? <ImportedTrack>[...playlist.missing, track]
          : playlist.missing,
      tracks: <ImportedTrack>[...playlist.allTracks, track],
    );
    await saveImportedPlaylist(updated);
  }

  /// Buat playlist baru berisi lagu yang sedang diputar.
  Future<SavedImportedPlaylist?> createPlaylistWithCurrent(
    String name,
  ) async {
    final entry = currentEntry;
    if (entry == null || name.trim().isEmpty) return null;
    final now = DateTime.now().millisecondsSinceEpoch;
    final playlist = SavedImportedPlaylist(
      id: 'manual-$now',
      name: name.trim(),
      createdAtMs: now,
      entries: const <SavedPlaylistEntry>[],
      missing: const <ImportedTrack>[],
    );
    await addCurrentToPlaylist(playlist);
    return importedPlaylists.firstWhere((p) => p.id == playlist.id);
  }

  Future<void> toggleFavorite(SongItem song) async {
    if (_favoriteIds.contains(song.id)) {
      _favoriteIds.remove(song.id);
    } else {
      _favoriteIds.add(song.id);
    }
    await _favoritesService.saveFavorites(_favoriteIds);
    notifyListeners();
  }

  /// Favorit untuk lagu lokal yang sedang diputar (null bila bukan lokal).
  SongItem? get currentLocalSong {
    final id = currentEntry?.localSongId;
    if (id == null) return null;
    for (final song in _songs) {
      if (song.id == id) return song;
    }
    return null;
  }

  Future<void> setShowQualityBadge(bool value) async {
    _showQualityBadge = value;
    await _favoritesService.saveShowQualityBadge(value);
    notifyListeners();
  }

  Future<void> setSortOrder(SongSortOrder order) async {
    _sortOrder = order;
    _sortSongs();
    await _favoritesService.saveSortOrder(order);
    notifyListeners();
  }

  // --- URL stream buatan user ------------------------------------------

  Future<void> addCustomStation(StreamStation station) async {
    _customStations = <StreamStation>[..._customStations, station];
    await _favoritesService.saveCustomStations(_customStations);
    notifyListeners();
  }

  Future<void> removeCustomStation(StreamStation station) async {
    _customStations = _customStations.where((s) => s != station).toList();
    await _favoritesService.saveCustomStations(_customStations);
    notifyListeners();
  }

  // --- Playlist hasil import Spotify -----------------------------------

  Future<void> saveImportedPlaylist(SavedImportedPlaylist playlist) async {
    _importedPlaylists = <SavedImportedPlaylist>[
      playlist,
      ..._importedPlaylists.where((p) => p.id != playlist.id),
    ];
    await _importedPlaylistService.saveAll(_importedPlaylists);
    notifyListeners();
  }

  /// Pulihkan favorit, playlist impor, dan stasiun custom dari
  /// cadangan JSON (merge dengan data yang ada, lalu simpan persisten).
  /// Parsing defensif ada di [BackupRestore]; cadangan lama tanpa
  /// field `customStations` tetap bisa diimpor.
  Future<BackupMergeResult> restoreFromBackup(
    Map<String, dynamic> backup,
  ) async {
    final result = BackupRestore.merge(
      existingFavoriteIds: _favoriteIds,
      existingPlaylists: _importedPlaylists,
      existingStations: _customStations,
      backup: backup,
    );
    _favoriteIds = result.favoriteIds;
    _importedPlaylists = result.importedPlaylists;
    _customStations = result.customStations;
    await _favoritesService.saveFavorites(_favoriteIds);
    await _importedPlaylistService.saveAll(_importedPlaylists);
    await _favoritesService.saveCustomStations(_customStations);
    notifyListeners();
    return result;
  }

  Future<void> deleteImportedPlaylist(SavedImportedPlaylist playlist) async {
    _importedPlaylists =
        _importedPlaylists.where((p) => p.id != playlist.id).toList();
    await _importedPlaylistService.saveAll(_importedPlaylists);
    notifyListeners();
  }

  Future<void> _loadHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _historyIds = (prefs.getStringList('v5_history') ?? const <String>[])
          .map(int.tryParse)
          .whereType<int>()
          .toList();
      final rawCounts = prefs.getString('v5_play_counts') ?? '';
      _playCounts = <int, int>{};
      for (final pair in rawCounts.split(',')) {
        final parts = pair.split(':');
        if (parts.length == 2) {
          final id = int.tryParse(parts[0]);
          final count = int.tryParse(parts[1]);
          if (id != null && count != null) _playCounts[id] = count;
        }
      }
    } catch (_) {}
  }

  Future<void> _recordHistory(int songId) async {
    if (_historyIds.isNotEmpty && _historyIds.first == songId) return;
    _historyIds = <int>[
      songId,
      ..._historyIds.where((id) => id != songId),
    ].take(50).toList();
    _playCounts[songId] = (_playCounts[songId] ?? 0) + 1;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        'v5_history',
        _historyIds.map((e) => e.toString()).toList(),
      );
      await prefs.setString(
        'v5_play_counts',
        _playCounts.entries.map((e) => '${e.key}:${e.value}').join(','),
      );
    } catch (_) {}
  }

  Future<void> clearHistory() async {
    _historyIds = const <int>[];
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('v5_history');
  }

  /// Putar otomatis: antrean habis -> lanjut lagu serupa dari lokal
  /// (artis sama lebih dulu, lalu rekomendasi), tanpa lagu diblokir.
  Future<void> _maybeAutoplaySimilar() async {
    if (_autoplayBusy || !autoplaySimilarEnabled()) return;
    final current = currentLocalSong;
    if (current == null) return;
    _autoplayBusy = true;
    try {
      final similar = unblockedSongs.where((s) => s.id != current.id).toList()
        ..sort((a, b) {
          int score(SongItem s) =>
              (s.artist == current.artist ? 10 : 0) +
              (s.album == current.album ? 5 : 0) +
              (isFavorite(s) ? 3 : 0) +
              playCountOf(s);
          return score(b).compareTo(score(a));
        });
      if (similar.isNotEmpty) {
        await playSong(similar.first, similar.take(20).toList());
      }
    } catch (_) {
    } finally {
      _autoplayBusy = false;
    }
  }

  /// Kecepatan pemutaran 0.5x-2x (just_audio).
  Future<void> setSpeed(double speed) async {
    _embed?.setPlaybackRate(speed);
    await handler.player.setSpeed(speed.clamp(0.5, 2.0));
  }

  /// Simpan album ke favorit. Bila [likeAllSongs] aktif, semua lagu
  /// album ikut masuk Lagu Disukai.
  Future<void> saveAlbumToFavorites(
    List<SongItem> albumSongs, {
    required bool likeAllSongs,
  }) async {
    if (albumSongs.isEmpty) return;
    final targets = likeAllSongs ? albumSongs : albumSongs.take(1);
    _favoriteIds = <int>{
      ..._favoriteIds,
      ...targets.map((s) => s.id),
    };
    await _favoritesService.saveFavorites(_favoriteIds);
    notifyListeners();
  }

  @override
  void dispose() {
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _embed?.removeListener(_onEmbedChanged);
    super.dispose();
  }
}
