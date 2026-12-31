import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../state/youtube_embed_controller.dart';
import '../theme/app_theme.dart';

/// Mini player embed YouTube melayang: kotak video tepat 200x200
/// (minimum aturan embed) di atas layar utama, dengan bar kecil
/// DI ATAS kotak video untuk judul + tombol perbesar + tombol X.
///
/// Area video sendiri bersih tanpa overlay apa pun: kontrol,
/// branding, dan iklan player resmi utuh dan bisa diketuk.
/// Widget WebView di sini adalah widget yang sama (GlobalKey sama)
/// dengan yang di halaman embed besar, jadi lagu tidak reload saat
/// mengecil/membesar dan antrean tetap lanjut saat lagu selesai.
class YoutubeEmbedMiniPlayer extends StatelessWidget {
  const YoutubeEmbedMiniPlayer({super.key, required this.onExpand});

  /// Buka halaman embed besar. Dipanggil sinkron setelah
  /// controller.expand() agar WebView berpindah parent dalam satu
  /// frame yang sama.
  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final spec = context.styleSpec;
    final embed = context.watch<YoutubeEmbedController>();
    if (!embed.isMiniVisible) return const SizedBox.shrink();
    final item = embed.currentItem;
    final webViewController = embed.webViewController;

    return Positioned(
      right: 12,
      // Di atas navigasi bawah (dan mini player lokal bila tampil).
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
              // Bar di luar/di atas area video, bukan overlay.
              SizedBox(
                height: 40,
                child: Row(
                  children: [
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item == null
                            ? 'YouTube'
                            : '${item.title} — ${item.artist}',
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
              // Area video tepat 200x200, bersih tanpa overlay.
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
