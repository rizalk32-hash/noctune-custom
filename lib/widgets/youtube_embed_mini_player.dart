import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../state/player_controller.dart';
import '../state/youtube_embed_controller.dart';
import '../theme/app_theme.dart';
import 'artwork_image.dart';

class YoutubeEmbedMiniPlayer extends StatelessWidget {
  const YoutubeEmbedMiniPlayer({super.key, required this.onExpand});

  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final spec = context.styleSpec;
    final embed = context.watch<YoutubeEmbedController>();
    final controller = context.watch<PlayerController>();
    if (!embed.hasSession || embed.mode == YoutubeEmbedMode.expanded) return const SizedBox.shrink();
    if (!embed.showVideo) {
      final webViewController = embed.webViewController;
      if (webViewController == null) return const SizedBox.shrink();
      return Positioned(
        left: 0,
        bottom: 0,
        child: IgnorePointer(
          child: Opacity(
            opacity: 0.01,
            child: SizedBox(
              width: 240,
              height: 160,
              child: WebViewWidget(
                key: embed.webViewKey,
                controller: webViewController,
              ),
            ),
          ),
        ),
      );
    }
    final item = embed.currentItem;
    final webViewController = embed.webViewController;
    final entry = controller.currentEntry;

    if (true) {
      return Positioned(
        left: 10,
        right: 10,
        bottom: 6,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: spec.decoration(palette),
          child: Row(
            children: [
              // Pertahankan viewport minimum 200x200 secara transparan agar YouTube tidak auto-pause
              SizedBox(
                width: 1,
                height: 1,
                child: OverflowBox(
                  maxWidth: 200,
                  maxHeight: 200,
                  minWidth: 200,
                  minHeight: 200,
                  alignment: Alignment.bottomLeft,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: 0.01,
                      child: webViewController != null
                          ? WebViewWidget(
                              key: embed.webViewKey,
                              controller: webViewController,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(spec.cardRadius),
                  onTap: () {
                    if (embed.expand()) onExpand();
                  },
                  child: Row(
                    children: [
                      ArtworkImage(
                        localSongId: entry?.localSongId,
                        contentUri: entry?.artworkContentUri,
                        artUri: entry?.artUri,
                        size: 44,
                        borderRadius: spec.cardRadius * 0.6,
                        fallbackIcon: Icons.play_circle_outline,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              item?.title ?? entry?.title ?? 'YouTube',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              item?.artist ?? entry?.artist ?? '',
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
                    embed.isPlaying ? Icons.pause : Icons.play_arrow,
                    color: palette.onAccent,
                  ),
                  onPressed: () {
                    if (embed.isPlaying) {
                      embed.pause();
                    } else {
                      embed.play();
                    }
                  },
                ),
              ),
              IconButton(
                icon: Icon(Icons.skip_next, color: palette.textPrimary),
                onPressed: controller.next,
              ),
            ],
          ),
        ),
      );
    }

    return Positioned(
      right: 12,
      bottom: 96,
      child: Material(
        elevation: spec.hardShadow ? 0 : 12,
        shadowColor: spec.hardShadow ? const Color(0xFF211915) : null,
        color: palette.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(spec.cardRadius),
          ),
          side: spec.sideFor(palette),
        ),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: 200,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 40,
                child: Row(
                  children: [
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item == null
                            ? 'YouTube'
                            : '\${item.title} - \${item.artist}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Perbesar player YouTube',
                      iconSize: 20,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 40,
                      ),
                      onPressed: () {
                        if (embed.expand()) onExpand();
                      },
                      icon: Icon(
                        Icons.open_in_full,
                        color: palette.textPrimary,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Berhenti dan tutup player YouTube',
                      iconSize: 20,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 40,
                      ),
                      onPressed: embed.close,
                      icon: Icon(Icons.close, color: palette.textPrimary),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 200,
                height: 200,
                child: Container(
                  color: Colors.black,
                  child: embed.checking
                      ? const Center(child: CircularProgressIndicator())
                      : webViewController == null
                          ? Center(
                              child: Icon(
                                Icons.play_circle_outline,
                                color: palette.accent,
                                size: 48,
                              ),
                            )
                          : WebViewWidget(
                              key: embed.webViewKey,
                              controller: webViewController,
                            ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
