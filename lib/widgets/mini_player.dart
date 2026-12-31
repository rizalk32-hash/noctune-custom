import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings_context.dart';
import '../screens/now_playing_page.dart';
import '../state/player_controller.dart';
import '../state/youtube_embed_controller.dart';
import '../theme/app_theme.dart';
import 'artwork_image.dart';

/// Mini player di atas navigasi bawah. Tap membuka Now Playing.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final spec = context.styleSpec;
    final controller = context.watch<PlayerController>();
    final strings = context.strings;
    final entry = controller.currentEntry;
    final mediaItem = controller.currentMediaItem;
    if (entry == null) return const SizedBox.shrink();
    // Lagu YouTube yang mini embed-nya melayang: kotak video
    // 200x200 itu mini player-nya; bar ini tidak dobel. Bila mini
    // ditutup/terblokir, bar ini tampil lagi agar bisa resume/next.
    if (entry.isYouTube &&
        context.watch<YoutubeEmbedController>().isMiniVisible) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: spec.decoration(palette),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(spec.cardRadius),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const NowPlayingPage(),
                ),
              ),
              child: Row(
                children: [
                  ArtworkImage(
                    localSongId: entry.localSongId,
                    contentUri: entry.artworkContentUri,
                    artUri: entry.artUri,
                    size: 44,
                    borderRadius: spec.cardRadius * 0.6,
                    fallbackIcon: entry.isLive
                            ? Icons.radio
                            : entry.isYouTube
                                ? Icons.play_circle_outline
                                : Icons.music_note,
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          mediaItem?.title ?? entry.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                        Text(
                          entry.isLive
                              ? '● LIVE • ${mediaItem?.artist ?? entry.artist}'
                              : (mediaItem?.artist ?? entry.artist),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.skip_previous, color: palette.textPrimary),
            tooltip: strings.t('previous'),
            onPressed: controller.previous,
          ),
          Container(
            decoration: BoxDecoration(
              color: palette.accent,
              borderRadius: BorderRadius.circular(spec.buttonRadius),
              border: spec.outlineWidth <= 0
                  ? null
                  : Border.all(
                      color: spec.outlineFor(palette),
                      width: spec.outlineWidth,
                    ),
              boxShadow: spec.hardShadow ? spec.shadowsFor(palette) : null,
            ),
            child: IconButton(
              icon: Icon(
                controller.isPlaying ? Icons.pause : Icons.play_arrow,
                color: palette.onAccent,
              ),
              tooltip:
                  controller.isPlaying ? strings.t('pause') : strings.t('play'),
              onPressed: controller.togglePlayPause,
            ),
          ),
          IconButton(
            icon: Icon(Icons.skip_next, color: palette.textPrimary),
            tooltip: strings.t('next'),
            onPressed: controller.next,
          ),
        ],
      ),
    );
  }
}
