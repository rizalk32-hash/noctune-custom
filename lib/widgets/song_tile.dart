import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings_context.dart';
import '../models/song_item.dart';
import '../state/player_controller.dart';
import '../state/settings_controller.dart';
import '../theme/app_theme.dart';
import 'artwork_image.dart';
import 'quality_badge.dart';

/// Baris lagu lokal gaya referensi: cover, judul, artis, badge, menu.
class SongTile extends StatelessWidget {
  const SongTile({
    super.key,
    required this.song,
    required this.onTap,
    this.isCurrent = false,
    this.showBadge = true,
    this.showMenu = true,
  });

  final SongItem song;
  final VoidCallback onTap;
  final bool isCurrent;
  final bool showBadge;
  final bool showMenu;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final spec = context.styleSpec;
    final player = context.watch<PlayerController>();
    final strings = context.strings;
    final isFavorite = player.isFavorite(song);
    return ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.symmetric(
        horizontal: 16,
        vertical: spec.kind == NoctuneThemeStyle.cartoonSoft ? 6 : 3,
      ),
      leading: ArtworkImage(
        localSongId: song.id,
        contentUri: song.contentUri,
        size: 52,
        borderRadius: spec.cardRadius * 0.6,
      ),
      title: Text(
        song.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: isCurrent ? palette.accent : palette.textPrimary,
          fontWeight: spec.titleWeight,
          fontSize: 14.5,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${song.artist} • ${song.album}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
          ),
          if (showBadge && player.showQualityBadge) ...[
            const SizedBox(height: 4),
            QualityBadge(label: song.qualityLabel),
          ],
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isCurrent) Icon(Icons.graphic_eq, color: palette.accent),
          if (showMenu)
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert, color: palette.textSecondary),
              onSelected: (value) async {
                final settings = context.read<SettingsController>();
                final messenger = ScaffoldMessenger.of(context);
                switch (value) {
                  case 'favorite':
                    await player.toggleFavorite(song);
                  case 'block_song':
                    await settings.blockSong(song.artist, song.title);
                    messenger.showSnackBar(SnackBar(
                      content:
                          Text('"${song.title}" diblokir dan disembunyikan.'),
                    ));
                  case 'block_artist':
                    await settings.blockArtist(song.artist);
                    messenger.showSnackBar(SnackBar(
                      content: Text('Artis "${song.artist}" diblokir.'),
                    ));
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem<String>(
                  value: 'favorite',
                  child: ListTile(
                    leading: Icon(
                        isFavorite ? Icons.favorite : Icons.favorite_border),
                    title: Text(isFavorite
                        ? strings.t('menu_unlike')
                        : strings.t('menu_like')),
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'block_song',
                  child: ListTile(
                    leading: Icon(Icons.block),
                    title: Text('Blokir lagu ini'),
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'block_artist',
                  child: ListTile(
                    leading: Icon(Icons.person_off_outlined),
                    title: Text('Blokir artis ini'),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Judul seksi gaya referensi ("Lanjutkan lagi", dst).
class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final spec = context.styleSpec;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 19,
                fontWeight: spec.titleWeight,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Empty state gaya referensi: ikon besar, judul, penjelasan, tombol.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 52, color: palette.textSecondary),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 18),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accent,
                  foregroundColor: palette.onAccent,
                ),
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
