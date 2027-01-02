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
    if (!embed.hasSession || embed.mode == YoutubeEmbedMode.expanded) {
      return const SizedBox.shrink();
    }
    final item = embed.currentItem;
    final webViewController = embed.webViewController;
    final entry = controller.currentEntry;

    return Material(
      color: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: spec.decoration(palette),
          child: Row(
            children: [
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
                        artworkUri: entry?.artUri,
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
                iconSize: 20,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
                onPressed: () {
                  if (embed.expand()) onExpand();
                },
                icon: Icon(Icons.open_in_full, color: palette.textPrimary),
              ),
              IconButton(
                iconSize: 20,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
                onPressed: embed.close,
                icon: Icon(Icons.close, color: palette.textPrimary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
