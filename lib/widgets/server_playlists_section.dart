import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/server_playlist.dart';
import '../models/server_song.dart';
import '../screens/now_playing_page.dart';
import '../state/download_controller.dart';
import '../state/player_controller.dart';
import '../state/server_controller.dart';
import '../theme/app_theme.dart';
import 'artwork_image.dart';
import 'quality_badge.dart';
import 'song_tile.dart';

/// Bagian "Playlist Server" (Navidrome/Subsonic, v26).
///
/// Dipakai bersama di Koleksi > Playlist dan Mix (di bawah
/// Playlist Impor) dan Streaming > Server, tanpa duplikasi
/// logika. Bila server aktif bukan Subsonic (belum terhubung
/// atau Jellyfin), bagian ini disembunyikan total supaya tidak
/// mengganggu playlist lokal/impor.
class ServerPlaylistsSection extends StatefulWidget {
  const ServerPlaylistsSection({super.key});

  @override
  State<ServerPlaylistsSection> createState() => _ServerPlaylistsSectionState();
}

class _ServerPlaylistsSectionState extends State<ServerPlaylistsSection> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ServerController>().loadServerPlaylists();
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final server = context.watch<ServerController>();
    if (!server.subsonicConnected) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          title: 'Playlist Server',
          trailing: IconButton(
            tooltip: 'Muat ulang playlist server',
            icon: Icon(Icons.refresh, color: palette.accent),
            onPressed: server.playlistsLoading
                ? null
                : () => server.loadServerPlaylists(force: true),
          ),
        ),
        if (server.playlistsLoading && server.serverPlaylists.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: palette.accent,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Memuat playlist dari server…',
                  style: TextStyle(color: palette.textSecondary),
                ),
              ],
            ),
          )
        else if (server.playlistsError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  server.playlistsError!,
                  style: const TextStyle(
                    color: Color(0xFFFF8A80),
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => server.loadServerPlaylists(force: true),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba lagi'),
                ),
              ],
            ),
          )
        else if (server.serverPlaylists.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'Tidak ada playlist di server Navidrome/Subsonic kamu.',
              style: TextStyle(color: palette.textSecondary, height: 1.45),
            ),
          )
        else
          ...server.serverPlaylists.map(
            (playlist) => ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              leading: ArtworkImage(
                artUri: server.playlistCoverUriFor(playlist),
                size: 52,
              ),
              title: Text(
                playlist.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(playlist.subtitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ServerPlaylistPage(playlist: playlist),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Isi satu Playlist Server: daftar lagu dengan desain yang sama
/// seperti hasil pencarian server. Ketuk lagu = putar antrean
/// playlist ini mulai dari lagu tersebut (antrean terpadu).
class ServerPlaylistPage extends StatefulWidget {
  const ServerPlaylistPage({super.key, required this.playlist});

  final ServerPlaylist playlist;

  @override
  State<ServerPlaylistPage> createState() => _ServerPlaylistPageState();
}

class _ServerPlaylistPageState extends State<ServerPlaylistPage> {
  List<ServerSong>? _songs;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final songs = await context
          .read<ServerController>()
          .fetchPlaylistSongs(widget.playlist);
      if (!mounted) return;
      setState(() {
        _songs = songs;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final server = context.watch<ServerController>();
    final player = context.watch<PlayerController>();
    final songs = _songs ?? const <ServerSong>[];

    return Scaffold(
      appBar: AppBar(title: Text(widget.playlist.name)),
      body: _loading
          ? Center(
              child: CircularProgressIndicator(color: palette.accent),
            )
          : _error != null
              ? EmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: 'Gagal memuat playlist',
                  message: _error!,
                  actionLabel: 'Coba lagi',
                  onAction: _load,
                )
              : songs.isEmpty
                  ? const EmptyState(
                      icon: Icons.queue_music_outlined,
                      title: 'Playlist kosong',
                      message: 'Playlist ini belum berisi lagu di server.',
                    )
                  : ListView(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                          child: Text(
                            '${widget.playlist.name} • ${songs.length} lagu • '
                            'Navidrome',
                            style: TextStyle(color: palette.textSecondary),
                          ),
                        ),
                        ...List<Widget>.generate(songs.length, (index) {
                          final song = songs[index];
                          final isCurrent =
                              player.currentEntry?.id == 'server:${song.id}';
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 4,
                            ),
                            leading: ArtworkImage(
                              artUri: server.coverUriFor(song),
                              size: 54,
                            ),
                            title: Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isCurrent
                                    ? palette.accent
                                    : palette.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${song.artist} • ${song.album}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: palette.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    QualityBadge(
                                      label: song.sourceName ?? 'Navidrome',
                                    ),
                                    QualityBadge(label: song.qualityLabel),
                                    if (song.channels != null)
                                      QualityBadge(
                                        label: '${song.channels} channel',
                                      ),
                                  ],
                                ),
                              ],
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isCurrent)
                                  Icon(
                                    Icons.graphic_eq,
                                    color: palette.accent,
                                  ),
                                IconButton(
                                  tooltip: 'Download untuk offline',
                                  icon: Icon(
                                    Icons.download,
                                    color: palette.accent,
                                  ),
                                  onPressed: () async {
                                    final uri = server.streamUriFor(song);
                                    if (uri == null) return;
                                    final downloads =
                                        context.read<DownloadController>();
                                    final ok =
                                        await downloads.downloadServerSong(
                                      song: song,
                                      streamUri: uri,
                                      serverLabel: 'Navidrome',
                                    );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            ok
                                                ? 'Terunduh. Lihat di '
                                                    'Playlist > Downloads.'
                                                : (downloads.error ??
                                                    'Download gagal.'),
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                ),
                              ],
                            ),
                            onTap: () async {
                              await player.playEntries(
                                server.queueFromSongs(songs),
                                index,
                              );
                              if (!context.mounted) return;
                              await Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const NowPlayingPage(),
                                ),
                              );
                            },
                          );
                        }),
                        const SizedBox(height: 16),
                      ],
                    ),
    );
  }
}
