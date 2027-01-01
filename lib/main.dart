import 'package:flutter/services.dart';
import 'package:flutter/services.dart';
import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/home_shell.dart';
import 'screens/now_playing_page.dart';
import 'services/album_color_service.dart';
import 'services/scrobble_service.dart';
import 'state/audio_fx_controller.dart';
import 'state/settings_controller.dart';
import 'services/audio_handler.dart';
import 'state/download_controller.dart';
import 'state/player_controller.dart';
import 'state/server_controller.dart';
import 'state/youtube_embed_controller.dart';
import 'widgets/sonar_splash.dart';
import 'widgets/youtube_embed_mini_player.dart';
import 'theme/app_theme.dart';

/// Error startup terakhir yang tertangkap, untuk ditampilkan di layar
/// (diagnostik tanpa PC/logcat: user bisa screenshot).
String? _startupError;
bool _appStarted = false;

final ValueNotifier<String?> _startupErrorNotifier =
    ValueNotifier<String?>(null);

void _reportStartupError(String message) {
  _startupError ??= message;
  _startupErrorNotifier.value ??= message;
}

void main() {
  runZonedGuarded<Future<void>>(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      FlutterError.onError = (details) {
        FlutterError.presentError(details);
        _reportStartupError('FlutterError: ${details.exceptionAsString()}');
      };
      ErrorWidget.builder =
          (details) => _ErrorScreen(message: details.exceptionAsString());
      // Error async di luar zone (plugin/platform) juga ditampilkan,
      // bukan diam di splash.
      WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
        _reportStartupError('PlatformDispatcher: $error');
        return true;
      };

      // UI digambar SEGERA. Inisialisasi sesi audio dan audio_service
      // berjalan async di belakang dan tidak boleh menahan frame
      // pertama: sebelumnya main() menunggu keduanya sebelum runApp,
      // sehingga bila bind service lambat/menggantung aplikasi stuck
      // di splash native (layar hitam ikon sonar) tanpa masuk Beranda.
      final handler = MusicAudioHandler();
      _appStarted = true;
      runApp(MusicPlayerApp(
        handler: handler,
        startupErrorListenable: _startupErrorNotifier,
      ));
      unawaited(_initAudioInBackground(handler));
    },
    (error, stack) {
      _reportStartupError('Error tak tertangani: $error');
      if (!_appStarted) {
        _appStarted = true;
        runApp(_ErrorApp(message: '$error\n\n$stack'));
      }
    },
  );
}

/// Konfigurasi sesi audio + inisialisasi audio_service (background
/// playback + notifikasi) di latar belakang. Kegagalan/timeout hanya
/// menampilkan banner mode terbatas; UI dan pemutaran lokal tetap jalan
/// dengan handler langsung.
Future<void> _initAudioInBackground(MusicAudioHandler handler) async {
  try {
    final session = await AudioSession.instance.timeout(
      const Duration(seconds: 5),
    );
    await session
        .configure(const AudioSessionConfiguration.music())
        .timeout(const Duration(seconds: 5));
  } catch (e) {
    _reportStartupError('AudioSession gagal: $e');
  }
  try {
    await AudioService.init(
      builder: () => handler,
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.kunam.noctune.channel.audio',
        androidNotificationChannelName: 'Pemutaran Musik',
        androidNotificationChannelDescription:
            'Kontrol pemutaran musik dari notifikasi',
        androidNotificationIcon: 'drawable/ic_stat_noctune',
        androidNotificationOngoing: false,
        androidStopForegroundOnPause: false,
      ),
    ).timeout(const Duration(seconds: 10));
  } catch (e) {
    _reportStartupError('AudioService.init gagal: $e');
  }
}

class _ErrorApp extends StatelessWidget {
  const _ErrorApp({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: _ErrorScreen(message: message),
    );
  }
}

/// Layar error dark navy agar user bisa screenshot penyebabnya.
class _ErrorScreen extends StatelessWidget {
  const _ErrorScreen({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050B18),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.error_outline,
                color: Color(0xFF7FC4FF),
                size: 40,
              ),
              const SizedBox(height: 12),
              const Text(
                'Noctune mengalami error',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Screenshot layar ini dan kirim ke Muse:',
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 12),
              SelectableText(
                message,
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MusicPlayerApp extends StatefulWidget {
  const MusicPlayerApp({
    super.key,
    required this.handler,
    this.startupErrorListenable,
  });

  final MusicAudioHandler handler;
  final ValueNotifier<String?>? startupErrorListenable;

  @override
  State<MusicPlayerApp> createState() => _MusicPlayerAppState();
}

class _MusicPlayerAppState extends State<MusicPlayerApp> {
  bool _bannerDismissed = false;
  // Splash sonar hanya sekali saat aplikasi dibuka.
  bool _splashVisible = true;
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();
  late final SettingsController _settings;
  late final PlayerController _player;
  late final AudioFxController _audioFx;
  late final YoutubeEmbedController _youtubeEmbed;
  final ServerController _server = ServerController();
  final DownloadController _downloads = DownloadController();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  String? _lastScrobbledId;
  final AlbumColorService _albumColors = AlbumColorService();
  Color? _albumColor;
  String? _albumColorEntryId;
  int _albumColorToken = 0;

  Timer? _splashFailsafe;

  @override
  void initState() {
    super.initState();
    // Failsafe tingkat aplikasi: overlay splash wajib hilang maksimal
    // 2,5 detik setelah aplikasi dibuka, apa pun yang terjadi pada
    // animasi/inisialisasi di belakangnya.
    _splashFailsafe = Timer(const Duration(milliseconds: 2500), () {
      if (mounted && _splashVisible) {
        setState(() => _splashVisible = false);
      }
    });
    _settings = SettingsController();
    _player = PlayerController(handler: widget.handler);
    _audioFx = AudioFxController(handler: widget.handler);
    // Player embed YouTube tingkat aplikasi: WebView + antreannya
    // hidup di sini agar bisa mengecil jadi mini melayang 200x200
    // saat halaman embed besar ditutup, tanpa reload.
    _youtubeEmbed = YoutubeEmbedController(
      apiKeyProvider: _settings.youtubeApiKey,
      pauseLocalPlayback: widget.handler.pause,
    );
    _youtubeEmbed.onRequestExpand = _openNowPlaying;
    // Antrean terpadu v23: PlayerController mengoordinasikan
    // just_audio vs embed YouTube (saling eksklusi suara di sana).
    _player.attachEmbed(_youtubeEmbed);
    _player.autoplaySimilarEnabled =
        () => _settings.autoplaySimilar && !_settings.offlineMode;
    _player.isBlockedSong =
        (song) => _settings.isBlocked(song.artist, song.title);
    _player.scanSettingsProvider = () => _settings.scanSettings;
    // SEMUA inisialisasi non-esensial ditunda sampai frame pertama
    // benar-benar tergambar. Di v16/v17 aplikasi Kunam tertahan di
    // splash native; jalur startup v18 dibuat se-defensif mungkin:
    // initState hanya membuat controller, sisanya post-frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _youtubeEmbed.attachLifecycleObserver();
      // Settings dimuat dulu (dengan timeout) sebelum scan pertama,
      // supaya mode folder/filter scan yang tersimpan langsung
      // berlaku; kegagalan/timeout tidak menahan aplikasi — scan
      // jalan dengan default mode semua audio. Tetap post-frame:
      // frame pertama tidak menunggu ini.
      // Settings dan preload data lokal berjalan paralel di dalam
      // PlayerController.init; Beranda tampil dengan cache
      // perpustakaan dulu, scan segar menyusul di latar belakang.
      unawaited(
        _player.init(
          settingsReady: () async {
            try {
              await _settings.load().timeout(const Duration(seconds: 5));
              await _player.setSpeed(_settings.playbackSpeed);
            } catch (e) {
              _reportStartupError('Settings load gagal: $e');
            }
          }(),
        ),
      );
      _audioFx.load();
      _audioFx.deviceChanges.listen((device) {
        if (!_settings.dacNotify) return;
        _messengerKey.currentState?.showSnackBar(
          SnackBar(content: Text('Output audio: ${device.displayLabel}')),
        );
      });
      widget.handler.mediaItem.listen((_) => _refreshAlbumColor());
      _settings.addListener(_refreshAlbumColor);
      _youtubeEmbed.addListener(_refreshAlbumColor);
      widget.handler.mediaItem.listen((item) => _scrobbleListener(item));
      _server.loadSaved();
      _downloads.load();
    });
  }

  Future<void> _scrobbleListener(dynamic item) async {
    if (item == null || !_settings.scrobbleEnabled) return;
    if (item.id == _lastScrobbledId) return;
    final entry = widget.handler.currentEntry;
    if (entry == null || entry.isLive) return;
    _lastScrobbledId = item.id;
    final token = await _settings.listenBrainzToken();
    if (token == null || token.isEmpty) return;
    await const ScrobbleService().submitListenBrainz(
      token: token,
      artist: item.artist ?? entry.artist,
      title: item.title,
      album: item.album,
      duration: item.duration,
    );
  }

  /// Warna tema mengikuti sampul album lagu saat ini (bila toggle
  /// aktif); radio/tanpa sampul/embed kembali ke warna tema.
  void _refreshAlbumColor() {
    final entry = _player.currentEntry;
    final id = _settings.albumColorTheme ? entry?.id : null;
    if (id == _albumColorEntryId && _settings.albumColorTheme) return;
    _albumColorEntryId = id;
    final token = ++_albumColorToken;
    if (!_settings.albumColorTheme || entry == null) {
      if (_albumColor != null && mounted) {
        setState(() => _albumColor = null);
      }
      return;
    }
    _albumColors.colorFor(entry).then((color) {
      if (!mounted || token != _albumColorToken) return;
      setState(() => _albumColor = color);
    });
  }

  /// Perbesar mini embed / lagu terblokir saat mini: buka Now
  /// Playing yang sama (player embed tampil di posisi cover).
  void _openNowPlaying() {
    _navigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => const NowPlayingPage(),
      ),
    );
  }

  @override
  void dispose() {
    _splashFailsafe?.cancel();
    _settings.removeListener(_refreshAlbumColor);
    _youtubeEmbed.removeListener(_refreshAlbumColor);
    _youtubeEmbed.dispose();
    _settings.dispose();
    _player.dispose();
    _audioFx.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsController>.value(value: _settings),
        ChangeNotifierProvider<PlayerController>.value(value: _player),
        ChangeNotifierProvider<AudioFxController>.value(value: _audioFx),
        ChangeNotifierProvider<ServerController>.value(value: _server),
        ChangeNotifierProvider<DownloadController>.value(value: _downloads),
        ChangeNotifierProvider<YoutubeEmbedController>.value(
          value: _youtubeEmbed,
        ),
      ],
      child: Consumer<SettingsController>(
        builder: (context, settings, _) {
          // Warna album diterapkan langsung (tanpa TweenAnimationBuilder
          // membungkus MaterialApp; wrapper animasi di root dicurigai
          // ikut menyebabkan frame pertama tidak selesai di v16/v17).
          final albumColor = settings.albumColorTheme ? _albumColor : null;
          return MaterialApp(
            title: 'Noctune Music Player',
            debugShowCheckedModeBanner: false,
            scaffoldMessengerKey: _messengerKey,
            navigatorKey: _navigatorKey,
            theme: buildAppTheme(
              settings.palette,
              settings.themeStyle,
              albumColor,
            ),
            builder: (context, child) {
              final media = MediaQuery.of(context);
              return MediaQuery(
                data: media.copyWith(
                  textScaler: TextScaler.linear(settings.textScale),
                ),
                // Mini player embed melayang di atas layar utama
                // (di atas Navigator): kotak video 200x200 + bar
                // perbesar/X di atasnya, tanpa overlay di video.
                child: NoctuneBackground(
                  palette: settings.palette,
                  kind: settings.themeStyle,
                  albumColor: albumColor,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      child ?? const SizedBox.shrink(),
                      YoutubeEmbedMiniPlayer(onExpand: _openNowPlaying),
                      if (_splashVisible)
                        Positioned.fill(
                          child: SonarSplash(
                            onDone: () {
                              if (mounted) {
                                setState(() => _splashVisible = false);
                              }
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
            home: ValueListenableBuilder<String?>(
              valueListenable:
                  widget.startupErrorListenable ?? ValueNotifier<String?>(null),
              builder: (context, startupError, _) => Column(
                children: [
                  if (startupError != null && !_bannerDismissed)
                    Material(
                      color: const Color(0xFF3A1020),
                      child: SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.warning_amber,
                                color: Color(0xFFFFC46B),
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: SelectableText(
                                  'Mode terbatas — screenshot pesan ini:\n'
                                  '$startupError',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.close,
                                  color: Colors.white,
                                ),
                                onPressed: () =>
                                    setState(() => _bannerDismissed = true),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Expanded(child: HomeShell()),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
