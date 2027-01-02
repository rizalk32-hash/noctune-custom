import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';
import 'package:rxdart/rxdart.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../l10n/app_strings.dart';
import '../l10n/strings_context.dart';
import '../models/queue_entry.dart';
import '../models/song_item.dart' show formatSampleRate;
import '../state/audio_fx_controller.dart';
import '../state/download_controller.dart';
import '../state/player_controller.dart';
import '../state/settings_controller.dart';
import '../state/youtube_embed_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/artwork_image.dart';
import '../widgets/circle_button.dart';
import '../widgets/quality_badge.dart';
import '../widgets/song_tile.dart';
import 'audio_fx_page.dart';
import 'lyrics_page.dart';
import 'settings_page.dart';

class _PositionData {
  const _PositionData(this.position, this.duration);
  final Duration position;
  final Duration duration;
}

/// Now Playing v5: cover besar, chip output DAC/headphone, badge
/// kualitas file + EQ, seekbar, kontrol, volume, aksi.
class NowPlayingPage extends StatefulWidget {
  const NowPlayingPage({super.key});

  @override
  State<NowPlayingPage> createState() => _NowPlayingPageState();
}

class _NowPlayingPageState extends State<NowPlayingPage> {
  double? _dragValue;
  static const MethodChannel _channel =
      MethodChannel('com.kunam.noctune/audio_fx');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Lagu YouTube: player embed tampil besar di posisi cover.
      context.read<PlayerController>().ensureEmbedLoaded();
    });
  }

  /// Kembali dari Now Playing saat lagu YouTube: player mengecil
  /// jadi mini melayang 200x200 dan lagu lanjut (bukan berhenti).
  void _closePage() {
    final player = context.read<PlayerController>();
    if (player.currentEntry?.isYouTube ?? false) {
      context.read<YoutubeEmbedController>().minimize();
    }
    Navigator.of(context).pop();
  }

  Future<void> _openOfficialYouTube() async {
    final entry = context.read<PlayerController>().currentEntry;
    if (entry == null) return;
    try {
      await _channel.invokeMethod<void>(
        'openUrl',
        <String, dynamic>{'url': entry.uri.toString()},
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Tidak bisa membuka aplikasi resmi: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final player = context.watch<PlayerController>();
    final fx = context.watch<AudioFxController>();
    final settings = context.watch<SettingsController>();
    final strings = context.strings;
    final entry = player.currentEntry;
    final mediaItem = player.currentMediaItem;

    if (entry == null) {
      return Scaffold(
        appBar: AppBar(title: Text(strings.t('now_playing'))),
        body: EmptyState(
          icon: Icons.music_note_outlined,
          title: strings.t('nothing_playing'),
          message: 'Pilih lagu dari Beranda atau Koleksi.',
        ),
      );
    }

    final localSong = player.currentLocalSong;
    final activeDevice = fx.activeDevice;
    final embed = context.watch<YoutubeEmbedController>();
    final isYouTube = entry.isYouTube;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _closePage();
      },
      child: Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
          child: Column(
            children: [
              Row(
                children: [
                  CircleButton(
                    icon: Icons.keyboard_arrow_down,
                    size: 40,
                    iconSize: 22,
                    tooltip: strings.t('close'),
                    onPressed: _closePage,
                  ),
                  Expanded(
                    child: Text(
                      strings.t('now_playing').toUpperCase(),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12,
                        letterSpacing: 2.4,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  CircleButton(
                    icon: Icons.more_horiz,
                    size: 40,
                    iconSize: 22,
                    tooltip: strings.t('song_menu'),
                    onPressed: () => _songMenuSheet(context),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              LayoutBuilder(
                builder: (context, constraints) {
                  // Ukuran yang sama untuk cover dan player embed:
                  // persegi maks 340, minimum 200 (aturan embed).
                  final size = constraints.maxWidth.clamp(200.0, 340.0);
                  if (!isYouTube) {
                    return ArtworkImage(
                      localSongId: entry.localSongId,
                      contentUri: entry.artworkContentUri,
                      artUri: entry.artUri,
                      size: size,
                      borderRadius: 18,
                      outlined: true,
                      fallbackIcon:
                          entry.isLive ? Icons.radio : Icons.music_note,
                    );
                  }
                  // Player embed resmi YouTube di posisi+ukuran cover,
                  // terlihat penuh TANPA overlay apa pun di atasnya.
                  final blocked = embed.blockedMessage;
                  final webViewController = embed.webViewController;
                  return SizedBox(
                    width: size,
                    height: size,
                    child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Opacity(
                      opacity: embed.showVideo ? 1.0 : 0.01,
                      child: Container(
                      color: Colors.black,
                      child: embed.checking
                          ? const Center(child: CircularProgressIndicator())
                          : blocked != null
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(18),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.play_circle_outline,
                                          color: palette.accent,
                                          size: 44,
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          blocked,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 12.5,
                                            height: 1.45,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        Wrap(
                                          spacing: 8,
                                          alignment: WrapAlignment.center,
                                          children: [
                                            OutlinedButton.icon(
                                              onPressed: _openOfficialYouTube,
                                              icon: const Icon(
                                                  Icons.open_in_new),
                                              label: const Text(
                                                  'Buka di aplikasi resmi'),
                                            ),
                                            FilledButton.icon(
                                              onPressed: player.next,
                                              icon: const Icon(
                                                  Icons.skip_next),
                                              label: const Text('Lewati'),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : (webViewController == null || embed.mode != YoutubeEmbedMode.expanded)
                                  ? Center(
                                      child: Icon(
                                        Icons.play_circle_outline,
                                        color: palette.accent,
                                        size: 56,
                                      ),
                                    )
                                  : WebViewWidget(
                                      key: embed.webViewKey,
                                      controller: webViewController,
                                    ),
                      ),
                      ),
                      Positioned.fill(
                        child: IgnorePointer(
                          ignoring: embed.showVideo,
                          child: Opacity(
                            opacity: embed.showVideo ? 0.0 : 1.0,
                            child: Positioned.fill(
                          child: Container(
                            color: palette.background,
                            child: ArtworkImage(
                          localSongId: entry.localSongId,
                          contentUri: entry.artworkContentUri,
                          artUri: entry.artUri,
                          size: size,
                          borderRadius: 18,
                          outlined: true,
                          fallbackIcon: Icons.music_note,
                        ),
                          ),
                        ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            if (isYouTube) ...[
              const SizedBox(height: 12),
              Material(
                color: palette.card,
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  onTap: () => context.read<PlayerController>().switchVideoMode(!embed.showVideo),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: palette.textSecondary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          embed.showVideo ? Icons.videocam : Icons.videocam_off,
                          size: 16,
                          color: palette.accent,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          embed.showVideo ? "Video: ON" : "Video: OFF (Audio)",
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
              Text(
                mediaItem?.title ?? entry.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                mediaItem?.artist ?? entry.artist,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: palette.textSecondary, fontSize: 14),
              ),
              if (settings.showOutputInfo && activeDevice != null) ...[
                const SizedBox(height: 14),
                Material(
                  color: palette.card,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    onTap: () => _outputSheet(context),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: palette.textSecondary.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            activeDevice.kind == 'usb_dac'
                                ? Icons.usb
                                : activeDevice.kind == 'bluetooth'
                                    ? Icons.bluetooth_audio
                                    : activeDevice.kind == 'wired'
                                        ? Icons.headphones
                                        : Icons.smartphone,
                            size: 16,
                            color: palette.textPrimary,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              activeDevice.displayLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          if (activeDevice.isExternal) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: const Color(0xFF3D8BFF),
                                ),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'HI-RES',
                                style: TextStyle(
                                  color: Color(0xFF8FD8FF),
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right,
                            size: 16,
                            color: palette.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  if (player.showQualityBadge)
                    QualityBadge(
                      label: entry.qualityLabel,
                      live: entry.isLive,
                      tooltip: strings.t('song_info'),
                      onTap: () => _qualitySheet(context),
                    ),
                  if (entry.sourceLabel != null)
                    QualityBadge(label: entry.sourceLabel!),
                  QualityBadge(
                    label: isYouTube ? 'EQ: tidak berlaku' : fx.eqBadgeLabel,
                    tooltip: strings.t('open_equalizer'),
                    onTap: isYouTube
                        ? () => ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Equalizer Noctune tidak berlaku untuk '
                                  'player embed YouTube.',
                                ),
                              ),
                            )
                        : () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const AudioFxPage(),
                              ),
                            ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (entry.isLive)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.circle,
                        color: Color(0xFFFF5252),
                        size: 10,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Siaran langsung',
                        style: TextStyle(color: palette.textSecondary),
                      ),
                    ],
                  ),
                )
              else
                StreamBuilder<_PositionData>(
                  initialData: _PositionData(player.position, player.duration),
        stream: (isYouTube && (player.embed?.hasSession ?? false)) ? Stream<_PositionData>.value(
                          _PositionData(player.position, player.duration),
                        )
                      : Rx.combineLatest2<Duration, Duration?,
                          _PositionData>(
                          player.handler.positionStream,
                          player.handler.durationStream,
                          (position, duration) => _PositionData(
                            position,
                            duration ?? entry.duration ?? Duration.zero,
                          ),
                        ),
                  builder: (context, snapshot) {
                    final data = snapshot.data ??
                        _PositionData(
                          Duration.zero,
                          entry.duration ?? Duration.zero,
                        );
                    final totalMs = data.duration.inMilliseconds;
                    final positionMs = data.position.inMilliseconds
                        .clamp(0, totalMs == 0 ? 0 : totalMs);
                    final value = _dragValue ??
                        (totalMs == 0 ? 0.0 : positionMs / totalMs);
                    final shownPosition = _dragValue == null
                        ? data.position
                        : Duration(
                            milliseconds: (_dragValue! * totalMs).round(),
                          );
                    return Column(
                      children: [
                        Slider(
                          value: value.clamp(0.0, 1.0),
                          onChanged: totalMs == 0
                              ? null
                              : (v) => setState(() => _dragValue = v),
                          onChangeEnd: totalMs == 0
                              ? null
                              : (v) async {
                                  await player.seek(
                                    Duration(
                                      milliseconds: (v * totalMs).round(),
                                    ),
                                  );
                                  if (mounted) {
                                    setState(() => _dragValue = null);
                                  }
                                },
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              formatDuration(shownPosition),
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              formatRemaining(
                                data.duration - shownPosition,
                              ),
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              const SizedBox(height: 14),
              Builder(
                builder: (context) {
                  final shuffleOn = player.shuffleEnabled;
                  return Builder(
                    builder: (context) {
                      final loop = player.repeatMode;
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircleButton(
                            icon: Icons.shuffle,
                            size: 46,
                            iconSize: 19,
                            active: shuffleOn,
                            tooltip: strings.t('shuffle'),
                            onPressed: () => player.toggleShuffle(shuffleOn),
                          ),
                          const SizedBox(width: 14),
                          CircleButton(
                            icon: Icons.skip_previous,
                            size: 56,
                            iconSize: 26,
                            tooltip: strings.t('previous'),
                            onPressed: player.previous,
                          ),
                          const SizedBox(width: 14),
                          CircleButton(
                            icon: player.isPlaying
                                ? Icons.pause
                                : Icons.play_arrow,
                            size: 72,
                            iconSize: 34,
                            filled: true,
                            tooltip: player.isPlaying
                                ? strings.t('pause')
                                : strings.t('play'),
                            onPressed: player.togglePlayPause,
                          ),
                          const SizedBox(width: 14),
                          CircleButton(
                            icon: Icons.skip_next,
                            size: 56,
                            iconSize: 26,
                            tooltip: strings.t('next'),
                            onPressed: player.next,
                          ),
                          const SizedBox(width: 14),
                          CircleButton(
                            icon: loop == LoopMode.one
                                ? Icons.repeat_one
                                : Icons.repeat,
                            size: 46,
                            iconSize: 19,
                            active: loop != LoopMode.off,
                            tooltip: strings.t('repeat'),
                            onPressed: () => player.cycleRepeat(loop),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Icon(
                    Icons.volume_down,
                    color: palette.textSecondary,
                    size: 19,
                  ),
                  Expanded(
                    child: Slider(
                      value: player.volume,
                      onChanged: (v) async {
                        await player.setVolume(v);
                        await fx.applyPreamp(v);
                      },
                    ),
                  ),
                  Icon(
                    Icons.volume_up,
                    color: palette.textSecondary,
                    size: 19,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  LabeledCircleButton(
                    icon: localSong != null && player.isFavorite(localSong)
                        ? Icons.favorite
                        : Icons.favorite_border,
                    label: strings.t('favorite'),
                    active: localSong != null && player.isFavorite(localSong),
                    onPressed: localSong == null
                        ? null
                        : () => player.toggleFavorite(localSong),
                  ),
                  LabeledCircleButton(
                    icon: Icons.queue_music,
                    label: strings.t('queue'),
                    onPressed: () => _queueSheet(context),
                  ),
                  LabeledCircleButton(
                    icon: Icons.graphic_eq,
                    label: strings.t('equalizer'),
                    active: fx.enabled && fx.preset != 'Flat',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AudioFxPage(),
                      ),
                    ),
                  ),
                  LabeledCircleButton(
                    icon: Icons.lyrics_outlined,
                    label: strings.t('lyrics'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => LyricsPage(
                          song: localSong,
                          title: mediaItem?.title ?? entry.title,
                          artist: mediaItem?.artist ?? entry.artist,
                          album: entry.album,
                          duration: entry.duration,
                          localPath: localSong?.path,
                        ),
                      ),
                    ),
                  ),
                  LabeledCircleButton(
                    icon: Icons.download_outlined,
                    label: strings.t('download'),
                    onPressed: () => _downloadCurrent(context),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _infoRow(BuildContext context, String label, String value) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: TextStyle(color: palette.textSecondary, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _qualitySheet(BuildContext context) {
    final player = context.read<PlayerController>();
    final entry = player.currentEntry;
    if (entry == null) return;
    final local = player.currentLocalSong;
    final source = entry.sourceLabel ??
        switch (entry.sourceType) {
          SourceType.local => 'File lokal di HP',
          SourceType.liveRadio => 'Radio internet (live)',
          SourceType.server => 'Server pribadi / URL stream',
          SourceType.youtube =>
            'YouTube Music — player embed resmi, bukan hi-res, '
                'EQ tidak berlaku, tanpa background playback',
        };
    final format = (entry.codec ?? local?.extension ?? '').toUpperCase();
    final specKnown = entry.bitDepth != null || entry.sampleRateHz != null;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final palette = sheetContext.palette;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.high_quality_outlined, color: palette.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Info lagu',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: 'Tutup',
                      onPressed: () => Navigator.of(sheetContext).pop(),
                    ),
                  ],
                ),
                Text(
                  '${entry.title} — ${entry.artist}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: palette.textSecondary),
                ),
                const SizedBox(height: 10),
                if (entry.album.isNotEmpty)
                  _infoRow(sheetContext, 'Album', entry.album),
                _infoRow(sheetContext, 'Kualitas', entry.qualityLabel),
                if (format.isNotEmpty) _infoRow(sheetContext, 'Format', format),
                _infoRow(sheetContext, 'Sumber', source),
                if (entry.duration != null)
                  _infoRow(
                    sheetContext,
                    'Durasi',
                    formatDuration(entry.duration!),
                  ),
                if (local != null && local.sizeBytes > 0)
                  _infoRow(
                    sheetContext,
                    'Ukuran file',
                    '${(local.sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB',
                  ),
                if (entry.bitDepth != null)
                  _infoRow(sheetContext, 'Bit depth', '${entry.bitDepth}bit'),
                if (entry.sampleRateHz != null)
                  _infoRow(
                    sheetContext,
                    'Sample rate',
                    formatSampleRate(entry.sampleRateHz!),
                  ),
                if (entry.channels != null)
                  _infoRow(
                    sheetContext,
                    'Channel',
                    '${entry.channels} channel',
                  ),
                if (entry.bitRateKbps != null)
                  _infoRow(
                    sheetContext,
                    'Bitrate',
                    '${entry.bitRateKbps} kbps',
                  ),
                if (local?.estimatedBitrateKbps != null)
                  _infoRow(
                    sheetContext,
                    'Bitrate (estimasi)',
                    '~${local!.estimatedBitrateKbps} kbps dari ukuran file',
                  ),
                if (!specKnown)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Bit depth dan sample rate file tidak dilaporkan '
                      'metadata Android, jadi tidak ditampilkan daripada '
                      'mengarang angka.',
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _outputSheet(BuildContext context) {
    final strings = AppStrings(context.read<SettingsController>().language);
    final fx = context.read<AudioFxController>();
    // Segarkan daftar output agar info yang tampil paling baru.
    fx.refreshDevices();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final palette = sheetContext.palette;
        return SafeArea(
          child: AnimatedBuilder(
            animation: fx,
            builder: (context, _) {
              final active = fx.activeDevice;
              final others =
                  fx.devices.where((d) => d.id != active?.id).toList();
              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.headphones_outlined, color: palette.accent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Info output audio',
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          tooltip: 'Tutup',
                          onPressed: () => Navigator.of(sheetContext).pop(),
                        ),
                      ],
                    ),
                    if (active == null)
                      Text(
                        'Belum ada output terdeteksi.',
                        style: TextStyle(color: palette.textSecondary),
                      )
                    else ...[
                      _infoRow(sheetContext, 'Perangkat aktif', active.name),
                      _infoRow(sheetContext, 'Jenis', active.typeLabel),
                      if (active.sampleRates.isNotEmpty)
                        _infoRow(
                          sheetContext,
                          'Sample rate',
                          (active.sampleRates.toList()..sort())
                              .map(formatSampleRate)
                              .join(', '),
                        ),
                      if (active.bitDepths.isNotEmpty)
                        _infoRow(
                          sheetContext,
                          'Bit depth',
                          active.bitDepths.join(', '),
                        ),
                      if (active.channelCounts.isNotEmpty)
                        _infoRow(
                          sheetContext,
                          'Channel',
                          active.channelCounts
                              .map((c) => c == 2
                                  ? '2 (stereo)'
                                  : c == 1
                                      ? '1 (mono)'
                                      : '$c')
                              .join(', '),
                        ),
                    ],
                    if (others.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Output lain yang terhubung',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      for (final d in others)
                        _infoRow(
                          sheetContext,
                          d.typeLabel,
                          d.displayLabel,
                        ),
                    ],
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        'Angka di atas kemampuan yang dilaporkan Android. '
                        'Audio umumnya tetap lewat mixer sistem yang bisa '
                        'me-resample, jadi ini bukan jaminan bit-perfect '
                        'atau USB exclusive.',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 12,
                          height: 1.45,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AudioFxPage(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.graphic_eq),
                      label: Text(strings.t('open_fx_dac')),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  void _songMenuSheet(BuildContext context) {
    final strings = AppStrings(context.read<SettingsController>().language);
    final player = context.read<PlayerController>();
    final downloads = context.read<DownloadController>();
    final entry = player.currentEntry;
    if (entry == null) return;
    final local = player.currentLocalSong;
    final isFav = local != null && player.isFavorite(local);
    final downloadId = DownloadController.downloadIdForEntry(entry);
    final alreadyOnDevice = entry.sourceType == SourceType.local ||
        downloads.isDownloaded(downloadId);
    final downloading = downloads.isDownloading(downloadId);

    void closeThen(VoidCallback action) {
      Navigator.of(context).pop();
      action();
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final palette = sheetContext.palette;
        Widget item({
          required IconData icon,
          required String title,
          String? subtitle,
          bool enabled = true,
          required VoidCallback? onTap,
        }) {
          return ListTile(
            leading: Icon(
              icon,
              color: enabled ? palette.accent : palette.textSecondary,
            ),
            title: Text(title),
            subtitle: subtitle == null ? null : Text(subtitle),
            enabled: enabled,
            onTap: onTap == null ? null : () => closeThen(onTap),
          );
        }

        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${entry.artist} • ${entry.qualityLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: palette.textSecondary),
                      ),
                    ],
                  ),
                ),
                item(
                  icon: Icons.info_outline,
                  title: strings.t('song_info'),
                  onTap: () => _qualitySheet(context),
                ),
                if (alreadyOnDevice)
                  item(
                    icon: Icons.check_circle_outline,
                    title: strings.t('already_on_device'),
                    subtitle: strings.t('already_on_device_sub'),
                    enabled: false,
                    onTap: null,
                  )
                else if (entry.isLive || entry.isYouTube)
                  item(
                    icon: Icons.download_outlined,
                    title: 'Unduh',
                    subtitle: entry.isYouTube
                        ? 'YouTube tidak bisa diunduh dari embed resmi'
                        : 'Radio live tidak bisa diunduh',
                    enabled: false,
                    onTap: null,
                  )
                else
                  item(
                    icon: Icons.download_outlined,
                    title: downloading
                        ? strings.t('downloading')
                        : strings.t('download_offline'),
                    subtitle: 'Dari server pribadi/URL milikmu',
                    enabled: !downloading,
                    onTap: downloading ? null : () => _downloadCurrent(context),
                  ),
                item(
                  icon: Icons.playlist_add,
                  title: strings.t('add_to_playlist'),
                  onTap: () => _addToPlaylistSheet(context),
                ),
                item(
                  icon: isFav ? Icons.favorite : Icons.favorite_border,
                  title: isFav ? strings.t('unlike') : strings.t('like'),
                  subtitle: local == null ? 'Hanya untuk lagu lokal' : null,
                  enabled: local != null,
                  onTap:
                      local == null ? null : () => player.toggleFavorite(local),
                ),
                item(
                  icon: Icons.skip_next_outlined,
                  title: strings.t('play_next'),
                  onTap: () async {
                    final ok = await player.playCurrentNext();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'Lagu ini diputar berikutnya.'
                                : 'Tidak bisa menyisipkan ke antrean.',
                          ),
                        ),
                      );
                    }
                  },
                ),
                item(
                  icon: Icons.queue_music_outlined,
                  title: strings.t('add_to_queue'),
                  onTap: () async {
                    final ok = await player.addCurrentToQueueEnd();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'Ditambahkan ke akhir antrean.'
                                : 'Tidak bisa menambah ke antrean.',
                          ),
                        ),
                      );
                    }
                  },
                ),
                item(
                  icon: Icons.lyrics_outlined,
                  title: strings.t('view_lyrics'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => LyricsPage(
                        song: local,
                        title: entry.title,
                        artist: entry.artist,
                        album: entry.album,
                        duration: entry.duration,
                        localPath: local?.path,
                      ),
                    ),
                  ),
                ),
                item(
                  icon: Icons.graphic_eq,
                  title: strings.t('equalizer'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AudioFxPage(),
                    ),
                  ),
                ),
                item(
                  icon: Icons.share_outlined,
                  title: strings.t('share'),
                  onTap: () => _shareCurrent(context),
                ),
                const Divider(),
                item(
                  icon: Icons.settings_outlined,
                  title: strings.t('app_settings'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SettingsPage(),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  void _addToPlaylistSheet(BuildContext context) {
    final strings = AppStrings(context.read<SettingsController>().language);
    final player = context.read<PlayerController>();
    final messenger = ScaffoldMessenger.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final playlists = player.importedPlaylists;
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 4),
                  child: Text(
                    'Tambah ke playlist',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                for (final playlist in playlists)
                  ListTile(
                    leading: const Icon(Icons.queue_music),
                    title: Text(
                      playlist.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text('${playlist.allTracks.length} lagu'),
                    onTap: () async {
                      await player.addCurrentToPlaylist(playlist);
                      if (sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                      }
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            'Ditambahkan ke playlist "${playlist.name}".',
                          ),
                        ),
                      );
                    },
                  ),
                ListTile(
                  leading: const Icon(Icons.add),
                  title: Text(strings.t('create_playlist')),
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    await _createPlaylistDialog(context);
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _createPlaylistDialog(BuildContext context) async {
    final strings = AppStrings(context.read<SettingsController>().language);
    final player = context.read<PlayerController>();
    final messenger = ScaffoldMessenger.of(context);
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.t('new_playlist')),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nama playlist'),
          onSubmitted: (v) => Navigator.of(dialogContext).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(strings.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: Text(strings.t('create')),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    final created = await player.createPlaylistWithCurrent(name);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          created == null
              ? 'Playlist gagal dibuat.'
              : 'Playlist "${created.name}" dibuat, lagu ini masuk.',
        ),
      ),
    );
  }

  Future<void> _shareCurrent(BuildContext context) async {
    final player = context.read<PlayerController>();
    final messenger = ScaffoldMessenger.of(context);
    final entry = player.currentEntry;
    if (entry == null) return;
    final text = 'Lagi dengar "${entry.title}" — ${entry.artist} '
        'di Noctune Music Player';
    try {
      await const MethodChannel('com.kunam.noctune/audio_fx')
          .invokeMethod<void>('shareText', <String, dynamic>{'text': text});
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      messenger.showSnackBar(
        const SnackBar(content: Text('Teks lagu disalin, siap ditempel.')),
      );
    }
  }

  void _queueSheet(BuildContext context) {
    final strings = AppStrings(context.read<SettingsController>().language);
    final player = context.read<PlayerController>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final palette = sheetContext.palette;
        final entries = player.queueEntries;
        final current = player.currentEntry;
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * 0.65,
            child: Column(
              children: [
                ListTile(
                  title: Text(
                    'Antrean (${entries.length})',
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(
                  child: entries.isEmpty
                      ? EmptyState(
                          icon: Icons.queue_music_outlined,
                          title: strings.t('queue_empty'),
                          message: 'Belum ada lagu dalam antrean.',
                        )
                      : ListView.builder(
                          itemCount: entries.length,
                          itemBuilder: (context, index) {
                            final e = entries[index];
                            final isCurrent = player.queueIndex == index &&
                                current?.id == e.id;
                            return ListTile(
                              leading: ArtworkImage(
                                localSongId: e.localSongId,
                                contentUri: e.artworkContentUri,
                                artUri: e.artUri,
                                size: 46,
                                borderRadius: 8,
                              ),
                              title: Text(
                                e.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isCurrent
                                      ? palette.accent
                                      : palette.textPrimary,
                                ),
                              ),
                              subtitle: Text(
                                e.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: isCurrent
                                  ? Icon(
                                      Icons.graphic_eq,
                                      color: palette.accent,
                                    )
                                  : null,
                              onTap: () async {
                                await player.skipToQueueItem(index);
                                if (sheetContext.mounted) {
                                  Navigator.of(sheetContext).pop();
                                }
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _downloadCurrent(BuildContext context) async {
    final player = context.read<PlayerController>();
    final downloads = context.read<DownloadController>();
    final messenger = ScaffoldMessenger.of(context);
    final entry = player.currentEntry;
    if (entry == null) return;
    if (entry.sourceType == SourceType.local) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Lagu ini sudah ada di HP kamu (lokal).'),
        ),
      );
      return;
    }
    if (entry.isLive) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Siaran radio live tidak bisa diunduh.'),
        ),
      );
      return;
    }
    if (entry.isYouTube) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Lagu YouTube tidak bisa diunduh dari player embed resmi.',
          ),
        ),
      );
      return;
    }
    messenger.showSnackBar(
      const SnackBar(content: Text('Mengunduh untuk offline…')),
    );
    final ok = await downloads.downloadQueueEntry(entry);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Terunduh. Lihat di Koleksi > Unduhan.'
              : (downloads.error ?? 'Download gagal.'),
        ),
      ),
    );
  }
}
