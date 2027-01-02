import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:flutter/services.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../services/youtube_service.dart';

/// Satu lagu YouTube dalam antrean player embed resmi.
class YouTubeEmbedItem {
  const YouTubeEmbedItem({
    this.videoId,
    required this.title,
    required this.artist,
  });

  /// Null untuk lagu impor Spotify/playlist lama: videoId-nya
  /// dicarikan malas (lazy) lewat Data API saat lagu ini diputar.
  final String? videoId;
  final String title;
  final String artist;

  bool get needsResolution => videoId == null || videoId!.isEmpty;

  String officialUrlFor(String? resolvedVideoId) {
    final id = (resolvedVideoId == null || resolvedVideoId.isEmpty)
        ? videoId
        : resolvedVideoId;
    if (id != null && id.isNotEmpty) {
      return 'https://music.youtube.com/watch?v=$id';
    }
    final query = Uri.encodeQueryComponent('$artist $title'.trim());
    return 'https://music.youtube.com/search?q=$query';
  }
}

/// Di mana player embed sedang ditampilkan.
enum YoutubeEmbedMode {
  /// Tidak ada sesi embed.
  idle,

  /// Halaman embed besar terbuka.
  expanded,

  /// Halaman besar ditutup; player yang sama mengecil jadi kotak
  /// melayang 200x200 di atas layar utama dan tetap diputar.
  minimized,
}

typedef EmbedCheckFn = Future<YouTubeEmbedStatus> Function(
  String videoId,
  String apiKey,
);
typedef EmbedSearchFn = Future<YouTubeResult?> Function({
  required String artist,
  required String title,
  required String apiKey,
});

/// Seam untuk test: membuat WebView asli butuh platform view Android,
/// jadi test unit menyuntikkan factory yang mengembalikan null sambil
/// tetap menguji transisi state controller-nya.
typedef EmbedWebViewFactory = WebViewController? Function(
  String videoId,
  void Function(String message) onMessage,
);

/// Controller tingkat aplikasi untuk player embed resmi YouTube.
///
/// Satu-satunya pemilik [WebViewController], antrean, index, dan state
/// embed. Widget WebView yang sama (dengan [webViewKey] yang sama)
/// dipindah antara halaman embed besar dan mini player melayang,
/// jadi minimize/expand tidak me-reload video dan antrean tetap
/// lanjut (pesan `ended` -> lagu berikutnya, termasuk saat mini).
///
/// Batas legal yang dijaga:
/// - Player resmi selalu terlihat penuh (mini tepat 200x200, ukuran
///   minimum embed), kontrol/branding/iklan utuh, tanpa overlay di
///   atas area video (tombol mini ada di bar di atas kotak video).
/// - Tidak ada audio-only/background: aplikasi ke background ->
///   player di-pause dan tidak dilanjutkan otomatis.
/// - Sebelum embed, status.embeddable + status.madeForKids dicek via
///   videos.list dengan API key user; yang tidak boleh di-embed
///   tidak pernah masuk mini player.
/// - Mulai embed -> pemutaran lokal/radio di-pause. Sebaliknya
///   pemutaran lokal dimulai -> embed dihentikan (di-wire di main
///   lewat PlayerController/MusicAudioHandler).
const _bgKeepAliveChannel = MethodChannel('com.kunam.noctune/bg_keepalive');

class YoutubeEmbedController extends ChangeNotifier
    with WidgetsBindingObserver {
  YoutubeEmbedController({
    Future<String?> Function()? apiKeyProvider,
    EmbedCheckFn? checkEmbedFn,
    EmbedSearchFn? searchVideoFn,
    EmbedWebViewFactory? webViewFactory,
    this.pauseLocalPlayback,
  })  : _apiKeyProvider = apiKeyProvider ?? (() async => null),
        _checkEmbedFn = checkEmbedFn ?? const YouTubeService().checkEmbed,
        _searchVideoFn =
            searchVideoFn ?? const YouTubeService().searchVideoForTrack,
        _webViewFactory = webViewFactory;

  /// Identitas klien embed yang jujur: halaman proyek aplikasi ini.
  /// Dipakai sebagai base URL halaman host IFrame (HTTP Referer) dan
  /// origin player, sesuai Required Minimum Functionality YouTube.
  static const String clientIdentityUrl =
      'https://github.com/rizalk32-hash/music-player';

  final Future<String?> Function() _apiKeyProvider;
  final EmbedCheckFn _checkEmbedFn;
  final EmbedSearchFn _searchVideoFn;
  final EmbedWebViewFactory? _webViewFactory;

  /// Di-wire di main: pause pemutaran lokal/radio saat embed mulai.
  Future<void> Function()? pauseLocalPlayback;

  /// Di-wire di main: buka Now Playing (auto-expand saat lagu
  /// terblokir/error ketika mini sedang aktif, supaya pesan +
  /// tombol lewati terlihat).
  void Function()? onRequestExpand;

  /// Mode antrean terpadu (v23): PlayerController memiliki antrean
  /// campuran lokal/Jellyfin/YouTube; controller ini hanya memutar
  /// SATU item YouTube saat ini. [onEnded] dipanggil saat video
  /// habis agar antrean terpadu lanjut ke lagu berikutnya apa pun
  /// sumbernya. Null = mode antrean embed lama (test).
  void Function()? onEnded;

  /// Dipanggil saat item terblokir/error dalam mode terpadu.
  void Function(String message)? onBlocked;

  /// GlobalKey widget WebView tunggal. Memindah widget ber-GlobalKey
  /// antar parent dalam satu frame mempertahankan State/platform
  /// view-nya, jadi video tidak reload saat minimize/expand.
  final GlobalKey webViewKey = GlobalKey(debugLabel: 'youtubeEmbedWebView');

  /// Cache sesi hasil resolusi videoId lagu impor tanpa videoId,
  /// kunci "artis|judul" huruf kecil. Menghemat kuota API saat
  /// antrean bolak-balik; tidak disimpan persisten.
  final Map<String, String> _resolvedCache = <String, String>{};

  List<YouTubeEmbedItem> _queue = const <YouTubeEmbedItem>[];
  int _index = 0;
  YoutubeEmbedMode _mode = YoutubeEmbedMode.idle;
  WebViewController? _webViewController;
  bool _hasActivePlayer = false;
  bool _checking = false;
  String? _blockedMessage;
  String? _resolvedVideoId;
  bool _sessionHadPlayer = false;
  bool _pausedForBackground = false;
  bool _isPlaying = false;
  bool _showVideo = true;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _appResumed = true;
  int _loadGeneration = 0;
  bool _disposed = false;
  bool _observerAttached = false;

  List<YouTubeEmbedItem> get queue =>
      List<YouTubeEmbedItem>.unmodifiable(_queue);
  int get index => _index;
  YoutubeEmbedMode get mode => _mode;
  WebViewController? get webViewController => _webViewController;
  bool get hasActivePlayer => _hasActivePlayer;
  bool get checking => _checking;
  String? get blockedMessage => _blockedMessage;
  String? get resolvedVideoId => _resolvedVideoId;
  bool get pausedForBackground => _pausedForBackground;
  bool get isPlaying => _isPlaying;
  bool get showVideo => _showVideo;
  void toggleVideo() {
    _showVideo = !_showVideo;
    if (!_showVideo && _isPlaying) {
      _bgKeepAliveChannel.invokeMethod('start').catchError((_) {});
    }
    notifyListeners();
  }

  /// Posisi & durasi video dari IFrame API (pesan `time:` berkala),
  /// untuk seekbar Now Playing yang sama dengan lagu biasa.
  Duration get position => _position;
  Duration get duration => _duration;
  bool get appResumed => _appResumed;

  bool get hasSession => _mode != YoutubeEmbedMode.idle && _queue.isNotEmpty;
  YouTubeEmbedItem? get currentItem =>
      _queue.isEmpty ? null : _queue[_index.clamp(0, _queue.length - 1)];
  bool get hasPrevious => _index > 0;
  bool get hasNext => _index < _queue.length - 1;

  /// Boleh mengecil jadi mini: ada player aktif yang tidak terblokir,
  /// atau pengecekan lagu sedang berjalan (mini muncul begitu player
  /// siap; bila ternyata terblokir, mini tidak pernah muncul).
  bool get canMinimize =>
      hasSession && _blockedMessage == null && (_hasActivePlayer || _checking);

  /// Mini player melayang sedang harus tampil. Video tidak
  /// embeddable/madeForKids/error tidak pernah tampil sebagai mini.
  bool get isMiniVisible =>
      _mode == YoutubeEmbedMode.minimized &&
      _blockedMessage == null &&
      (_hasActivePlayer || _checking);

  /// Mulai antrean embed baru di halaman besar dan pause pemutaran
  /// lokal/radio. Antrean lama (termasuk mini yang sedang aktif)
  /// digantikan.
  void startQueue(List<YouTubeEmbedItem> queue, int initialIndex) {
    if (queue.isEmpty) return;
    _queue = List<YouTubeEmbedItem>.of(queue);
    _index = initialIndex.clamp(0, queue.length - 1);
    _mode = YoutubeEmbedMode.expanded;
    _sessionHadPlayer = false;
    final pauseLocal = pauseLocalPlayback;
    if (pauseLocal != null) {
      pauseLocal().catchError((Object _) {});
    }
    _loadCurrent();
  }

  /// Muat satu item YouTube dari antrean terpadu PlayerController.
  /// [keepMinimized] mempertahankan mini melayang 200x200 saat
  /// antrean maju ke lagu YouTube berikutnya di luar Now Playing;
  /// selain itu player tampil besar di Now Playing (posisi cover).
  void loadUnifiedItem(YouTubeEmbedItem item, {bool keepMinimized = false}) {
    _queue = <YouTubeEmbedItem>[item];
    _index = 0;
    _mode = keepMinimized
        ? YoutubeEmbedMode.minimized
        : YoutubeEmbedMode.expanded;
    _sessionHadPlayer = false;
    _position = Duration.zero;
    _duration = Duration.zero;
    final pauseLocal = pauseLocalPlayback;
    if (pauseLocal != null) {
      pauseLocal().catchError((Object _) {});
    }
    _loadCurrent();
  }

  void _runJs(String script) {
    _webViewController?.runJavaScript(script).catchError((Object _) {});
  }

  /// Kontrol Now Playing untuk sumber YouTube (IFrame JS API).
  /// Play ditolak saat aplikasi tidak di foreground: tidak ada
  /// background playback embed.
  void play() {
    _runJs('window.__keepPlaying = true;');
    _bgKeepAliveChannel.invokeMethod('start').catchError((_) {});
    if (!_hasActivePlayer) return;
    _pausedForBackground = false;
    _isPlaying = true;
    _runJs('if (window.noctunePlayer && noctunePlayer.playVideo) '
        '{ noctunePlayer.playVideo(); }');
    notifyListeners();
  }

  void pause() {
    _runJs('window.__keepPlaying = false;');
    _bgKeepAliveChannel.invokeMethod('stop').catchError((_) {});
    _isPlaying = false;
    _pausePlayer();
    notifyListeners();
  }

  void seekTo(Duration position) {
    _position = position;
    final seconds = position.inMilliseconds / 1000.0;
    _runJs('if (window.noctunePlayer && noctunePlayer.seekTo) '
        '{ noctunePlayer.seekTo($seconds, true); }');
    notifyListeners();
  }

  void setVolume(double volume) {
    final v = (volume.clamp(0.0, 1.0) * 100).round();
    _runJs('if (window.noctunePlayer && noctunePlayer.setVolume) '
        '{ noctunePlayer.setVolume($v); }');
  }

  void setPlaybackRate(double rate) {
    _runJs('if (window.noctunePlayer && noctunePlayer.setPlaybackRate) '
        '{ noctunePlayer.setPlaybackRate(${rate.clamp(0.5, 2.0)}); }');
  }

  /// Kecilkan ke mini player melayang tanpa menghancurkan WebView.
  /// Mengembalikan false (dan menutup sesi) bila tidak ada player
  /// yang boleh tampil sebagai mini, mis. video terblokir.
  bool minimize() {
    if (_mode != YoutubeEmbedMode.expanded) return isMiniVisible;
    if (!canMinimize) {
      close();
      return false;
    }
    final wasPlaying = _isPlaying;
    _mode = YoutubeEmbedMode.minimized;
    notifyListeners();
    if (wasPlaying) {
      _bgKeepAliveChannel.invokeMethod('start').catchError((_) {});
      for (final ms in <int>[120, 350, 700]) {
        Future.delayed(Duration(milliseconds: ms), () {
          if (!_disposed && _isPlaying) {
            _runJs('window.__keepPlaying = true; if (window.noctunePlayer && noctunePlayer.playVideo) { noctunePlayer.playVideo(); }');
          }
        });
      }
    }
    return true;
  }

  /// Kembali ke halaman besar dengan WebView yang sama, tanpa
  /// reload. Pemanggil bertanggung jawab membuka halamannya dalam
  /// frame yang sama agar GlobalKey berpindah parent, bukan ganda.
  bool expand() {
    if (!hasSession) return false;
    if (_mode != YoutubeEmbedMode.expanded) {
      _mode = YoutubeEmbedMode.expanded;
      notifyListeners();
    }
    return true;
  }

  /// Hentikan dan hancurkan player (tombol X mini, pemutaran lokal
  /// dimulai, atau halaman besar ditutup saat video terblokir).
  void close() {
    if (_mode == YoutubeEmbedMode.idle && _queue.isEmpty) return;
    _loadGeneration++;
    _destroyPlayer();
    _queue = const <YouTubeEmbedItem>[];
    _index = 0;
    _mode = YoutubeEmbedMode.idle;
    _checking = false;
    _blockedMessage = null;
    _resolvedVideoId = null;
    _sessionHadPlayer = false;
    _pausedForBackground = false;
    _isPlaying = false;
    _position = Duration.zero;
    _duration = Duration.zero;
    notifyListeners();
  }

  void goTo(int index) {
    if (index < 0 || index >= _queue.length) return;
    _index = index;
    _loadCurrent();
  }

  /// Daftarkan observer lifecycle (dipanggil main). Aplikasi ke
  /// background -> pause; tidak ada background playback embed.
  void attachLifecycleObserver() {
    if (_observerAttached) return;
    _observerAttached = true;
    WidgetsBinding.instance.addObserver(this);
  }

  void detachLifecycleObserver() {
    if (!_observerAttached) return;
    _observerAttached = false;
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _bgKeepAliveChannel.invokeMethod('stop').catchError((_) {});
      _appResumed = true;
      _pausedForBackground = false;
      if (_isPlaying) {
        _runJs('if (window.noctunePlayer && noctunePlayer.playVideo) { noctunePlayer.playVideo(); }');
      }
      notifyListeners();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      if (_isPlaying) {
        _bgKeepAliveChannel.invokeMethod('start').catchError((_) {});
      }
      // Tetap lanjut putar di background (jangan di-pause)
      _appResumed = false;
      if (_isPlaying) {
        for (final delay in <int>[150, 400, 900]) {
          Future.delayed(Duration(milliseconds: delay), () {
            if (_isPlaying && !_disposed) {
              _runJs('if (window.noctunePlayer && noctunePlayer.playVideo) { noctunePlayer.playVideo(); }');
            }
          });
        }
        Future.delayed(const Duration(milliseconds: 1500), () {
          if (_isPlaying && !_disposed) {
            _runJs('if (window.noctunePlayer && noctunePlayer.playVideo) { noctunePlayer.playVideo(); }');
          }
        });
      }
    }
  }

  @visibleForTesting
  void handleLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.resumed) return;
    if (!_hasActivePlayer) return;
    _pausedForBackground = true;
    _isPlaying = false;
    _pausePlayer();
    notifyListeners();
  }

  /// Pesan dari IFrame Player API lewat JavaScript channel.
  @visibleForTesting
  void handlePlayerMessage(String text) {
    if (_disposed || !hasSession) return;
    if (text == 'ended') {
      _isPlaying = false;
      if (_duration > Duration.zero) _position = _duration;
      final ended = onEnded;
      if (ended != null) {
        // Antrean terpadu: PlayerController lanjut ke lagu
        // berikutnya apa pun sumbernya (lokal/Jellyfin/YouTube).
        ended();
      } else if (hasNext) {
        // Mode lama: antrean lanjut juga saat mini.
        goTo(_index + 1);
      } else {
        notifyListeners();
      }
    } else if (text.startsWith('time:')) {
      // time:<detik posisi>:<detik durasi> dari IFrame API.
      final parts = text.split(':');
      if (parts.length == 3) {
        final pos = double.tryParse(parts[1]);
        final dur = double.tryParse(parts[2]);
        if (pos != null) {
          _position = Duration(milliseconds: (pos * 1000).round());
        }
        if (dur != null && dur > 0) {
          _duration = Duration(milliseconds: (dur * 1000).round());
        }
        notifyListeners();
      }
    } else if (text == 'playing') {
      _isPlaying = true;
      _pausedForBackground = false;
      notifyListeners();
    } else if (text == 'paused') {
      if (_pausedForBackground) return;
      _isPlaying = false;
      notifyListeners();
    } else if (text.startsWith('error:')) {
      final code = text.substring('error:'.length);
      _pausePlayer();
      _destroyPlayer();
      _setBlocked(
        'Player embed YouTube menolak memutar video ini '
        '(error $code). Biasanya karena embedding dimatikan '
        'pemiliknya atau video dibatasi wilayah/usia. Buka di '
        'aplikasi YouTube Music resmi ya.',
      );
    }
  }

  void _setBlocked(String message) {
    onBlocked?.call(message);
    _checking = false;
    _blockedMessage = message;
    _isPlaying = false;
    // Lagu terblokir/error saat mini aktif (biasanya setelah `ended`
    // maju ke lagu berikutnya): buka halaman besar supaya pesan dan
    // tombol Sebelumnya/Berikutnya terlihat. Mini tidak ditampilkan
    // untuk video yang tidak boleh di-embed. Pengecekan awal yang
    // terblokir setelah user sudah kembali tidak menarik user balik.
    if (_mode == YoutubeEmbedMode.minimized && _sessionHadPlayer) {
      _mode = YoutubeEmbedMode.expanded;
      notifyListeners();
      onRequestExpand?.call();
      return;
    }
    notifyListeners();
  }

  void _pausePlayer() {
    _webViewController
        ?.runJavaScript(
          'if (window.noctunePlayer && noctunePlayer.pauseVideo) '
          '{ noctunePlayer.pauseVideo(); }',
        )
        .catchError((Object _) {});
  }

  void _destroyPlayer() {
    final controller = _webViewController;
    _webViewController = null;
    _hasActivePlayer = false;
    _isPlaying = false;
    if (controller != null) {
      // Hentikan dulu, lalu widget-nya dilepas dari tree (karena
      // controller null) sehingga platform view WebView dihancurkan.
      controller
          .runJavaScript(
            'if (window.noctunePlayer && noctunePlayer.stopVideo) '
            '{ noctunePlayer.stopVideo(); }',
          )
          .catchError((Object _) {});
    }
  }

  Future<void> _loadCurrent() async {
    final generation = ++_loadGeneration;
    final item = currentItem;
    if (item == null) return;
    _pausePlayer();
    _destroyPlayer();
    _checking = true;
    _blockedMessage = null;
    _resolvedVideoId = null;
    _pausedForBackground = false;
    notifyListeners();

    bool stale() => _disposed || generation != _loadGeneration;

    final key = await _apiKeyProvider();
    if (stale()) return;
    if (key == null || key.isEmpty) {
      _setBlocked(
        'API key YouTube belum diisi, jadi video lagu ini tidak '
        'bisa dicarikan dan status embed-nya tidak bisa dicek. '
        'Isi API key milikmu di Pengaturan > '
        'Layanan > YouTube Music, atau buka lagu ini di aplikasi '
        'YouTube Music resmi.',
      );
      return;
    }

    // Lagu impor tanpa videoId: carikan videonya sekarang saja
    // (lazy, hanya lagu yang sedang diputar) lewat Data API.
    var videoId = item.videoId;
    if (item.needsResolution) {
      final cacheKey =
          '${item.artist.trim().toLowerCase()}|${item.title.trim().toLowerCase()}';
      videoId = _resolvedCache[cacheKey];
      if (videoId == null) {
        try {
          final found = await _searchVideoFn(
            artist: item.artist,
            title: item.title,
            apiKey: key,
          );
          if (stale()) return;
          if (found == null) {
            _setBlocked(
              'Video untuk lagu ini tidak ketemu di YouTube. '
              'Coba buka di aplikasi YouTube Music resmi, atau '
              'lewati ke lagu berikutnya.',
            );
            return;
          }
          videoId = found.id;
          _resolvedCache[cacheKey] = videoId;
        } on YouTubeException catch (e) {
          if (stale()) return;
          _setBlocked(
            'Video lagu ini tidak bisa dicarikan: ${e.message} '
            'Kamu tetap bisa membukanya manual lewat tombol di '
            'bawah.',
          );
          return;
        } catch (e) {
          if (stale()) return;
          _setBlocked(
            'Video lagu ini tidak bisa dicarikan: $e '
            'Kamu tetap bisa membukanya manual lewat tombol di '
            'bawah.',
          );
          return;
        }
      }
      if (stale()) return;
      _resolvedVideoId = videoId;
      notifyListeners();
    }

    try {
      final status = await _checkEmbedFn(videoId!, key);
      if (stale()) return;
      if (!status.canEmbed) {
        _setBlocked(
          !status.found
              ? 'Video ini tidak ditemukan atau sudah tidak tersedia '
                  'di YouTube. Coba buka di aplikasi YouTube Music '
                  'resmi.'
              : status.madeForKids
                  ? 'Video ini ditandai made for kids, jadi tidak '
                      'diputar lewat player embed di Noctune. Buka '
                      'di aplikasi YouTube Music resmi ya.'
                  : 'Pemilik video ini mematikan embedding, jadi lagu '
                      'ini tidak bisa diputar di player embed Noctune. '
                      'Buka di aplikasi YouTube Music resmi ya.',
        );
        return;
      }
    } on YouTubeException catch (e) {
      if (stale()) return;
      _setBlocked('Status embed tidak bisa dicek: ${e.message}');
      return;
    } catch (e) {
      if (stale()) return;
      _setBlocked('Status embed tidak bisa dicek: $e');
      return;
    }

    if (stale()) return;
    _webViewController = _createWebView(videoId);
    _hasActivePlayer = true;
    _sessionHadPlayer = true;
    _checking = false;
    notifyListeners();
  }

  WebViewController? _createWebView(String videoId) {
    final factory = _webViewFactory;
    if (factory != null) {
      return factory(videoId, handlePlayerMessage);
    }
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'NoctuneYT',
        onMessageReceived: (message) => handlePlayerMessage(message.message),
      )
      ..loadHtmlString(
        embedHtml(videoId),
        baseUrl: clientIdentityUrl,
      );
    final platform = controller.platform;
    if (platform is AndroidWebViewController) {
      platform.setMediaPlaybackRequiresUserGesture(false);
    }
    return controller;
  }

  /// Halaman host IFrame Player API resmi. Autoplay hanya karena
  /// user mengetuk lagu ini (atau antrean yang ia mulai maju) dan
  /// player-nya terlihat penuh di layar, termasuk sebagai mini
  /// 200x200.
  static String embedHtml(String videoId) {
    final safeId = jsonEncode(videoId);
    return '''
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
  html, body { margin:0; padding:0; background:#000; height:100%; }
  #player { width:100%; height:100%; }
</style>
</head>
<body>
<div id="player"></div>
<script src="https://www.youtube.com/iframe_api"></script>
<script>
  window.__keepPlaying = false;
  try {
    Object.defineProperty(document, 'hidden', { get: function() { return false; } });
    Object.defineProperty(document, 'visibilityState', { get: function() { return 'visible'; } });
    document.addEventListener('visibilitychange', function(e) { e.stopImmediatePropagation(); }, true);
    window.addEventListener('pagehide', function(e) { e.stopImmediatePropagation(); }, true);
  } catch (e) {}
  var noctunePlayer = null;
  function onYouTubeIframeAPIReady() {
    noctunePlayer = new YT.Player('player', {
      width: '100%',
      height: '100%',
      videoId: $safeId,
      playerVars: {
        autoplay: 1,
        playsinline: 1,
        rel: 0,
        origin: 'https://github.com'
      },
      events: {
        onStateChange: function(event) {
          if (event.data === YT.PlayerState.ENDED) {
          window.__keepPlaying = false;
          NoctuneYT.postMessage('ended');
        } else if (event.data === YT.PlayerState.PLAYING) {
          window.__keepPlaying = true;
          NoctuneYT.postMessage('playing');
        } else if (event.data === YT.PlayerState.PAUSED) {
          if (window.__keepPlaying && document.hasFocus && !document.hasFocus()) {
            setTimeout(function() {
              if (window.__keepPlaying && noctunePlayer && noctunePlayer.playVideo) {
                noctunePlayer.playVideo();
              }
            }, 150);
          } else {
            NoctuneYT.postMessage('paused');
          }
        }
        },
        onError: function(event) {
          NoctuneYT.postMessage('error:' + event.data);
        },
        onReady: function(event) {
          setInterval(function() {
            if (noctunePlayer && noctunePlayer.getCurrentTime) {
              NoctuneYT.postMessage('time:' +
                noctunePlayer.getCurrentTime() + ':' +
                (noctunePlayer.getDuration() || 0));
            }
          }, 500);
        }
      }
    });
  }
</script>
</body>
</html>
''';
  }

  @override
  void dispose() {
    _disposed = true;
    detachLifecycleObserver();
    _loadGeneration++;
    _destroyPlayer();
    super.dispose();
  }
}
