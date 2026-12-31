import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:on_audio_query_pluse/on_audio_query.dart';

import '../services/folder_scan_service.dart';
import '../theme/app_theme.dart';

/// Cover art: lokal (MediaStore), server (artUri), atau fallback ikon.
class ArtworkImage extends StatelessWidget {
  const ArtworkImage({
    super.key,
    this.localSongId,
    this.contentUri,
    this.artUri,
    this.size = 56,
    this.borderRadius = 10,
    this.outlined = false,
    this.fallbackIcon = Icons.music_note,
    this.circle = false,
  });

  final int? localSongId;

  /// URI dokumen SAF lagu folder pilihan. Bila terisi, sampul
  /// diambil native dari file-nya (localSongId lagu folder adalah
  /// hash, bukan ID MediaStore, jadi QueryArtworkWidget tidak
  /// boleh dipakai untuknya).
  final String? contentUri;
  final Uri? artUri;
  final double size;
  final double borderRadius;
  final bool outlined;
  final IconData fallbackIcon;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final radius = circle ? size / 2 : borderRadius;
    Widget fallback() => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [palette.card, palette.background],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Icon(
            fallbackIcon,
            size: size * 0.42,
            color: palette.accent.withValues(alpha: 0.9),
          ),
        );

    Widget child;
    if (contentUri != null) {
      child = FutureBuilder<Uint8List?>(
        future: FolderScanService().artwork(contentUri!),
        builder: (context, snapshot) {
          final bytes = snapshot.data;
          if (bytes == null) return fallback();
          return Image.memory(
            bytes,
            width: size,
            height: size,
            cacheWidth: (size * 2).round(),
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => fallback(),
          );
        },
      );
    } else if (localSongId != null) {
      child = QueryArtworkWidget(
        id: localSongId!,
        type: ArtworkType.AUDIO,
        artworkWidth: size,
        artworkHeight: size,
        artworkFit: BoxFit.cover,
        artworkQuality: FilterQuality.medium,
        artworkBorder: BorderRadius.circular(radius),
        keepOldArtwork: true,
        nullArtworkWidget: fallback(),
      );
    } else if (artUri != null) {
      child = Image.network(
        artUri.toString(),
        width: size,
        height: size,
        cacheWidth: (size * 2).round(),
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback(),
        loadingBuilder: (context, widget, progress) =>
            progress == null ? widget : fallback(),
      );
    } else {
      child = fallback();
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: outlined
            ? Border.all(
                color: palette.accent.withValues(alpha: 0.55),
                width: 1.4,
              )
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: child,
      ),
    );
  }
}
