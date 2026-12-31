import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings_context.dart';
import '../services/jellyfin_service.dart';
import '../services/music_server_service.dart';
import '../state/player_controller.dart';
import '../state/server_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/artwork_image.dart';
import '../widgets/quality_badge.dart';
import '../widgets/song_tile.dart';
import 'now_playing_page.dart';
import 'settings_page.dart';

/// Halaman Statistik: data Jellyfin (top lagu/artis menurut
/// PlayCount + total library) dan data lokal Noctune sendiri
/// (total perpustakaan, favorit, playlist impor, riwayat, total
/// putar lokal). Sumber tiap angka dilabeli jelas.
class StatisticsPage extends StatefulWidget {
  const StatisticsPage({super.key});

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> {
  JellyfinStatistics? _stats;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final server = context.read<ServerController>();
    if (!server.jellyfinConnected) {
      if (mounted) {
        setState(() {
          _stats = null;
          _error = null;
          _loading = false;
        });
      }
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final stats = await server.fetchJellyfinStatistics();
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _loading = false;
      });
    } on ServerException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Statistik Jellyfin gagal dimuat: $e';
        _loading = false;
      });
    }
  }

  Future<void> _playTopSong(int index) async {
    final stats = _stats;
    if (stats == null || stats.topSongs.isEmpty) return;
    final server = context.read<ServerController>();
    final player = context.read<PlayerController>();
    await player.playEntries(server.queueFromSongs(stats.topSongs), index);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const NowPlayingPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = context.strings;
    final player = context.watch<PlayerController>();
    final server = context.watch<ServerController>();
    final localPlays = player.unblockedSongs.fold<int>(
      0,
      (sum, song) => sum + player.playCountOf(song),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.t('statistics')),
        actions: [
          IconButton(
            tooltip: strings.t('retry'),
            icon: Icon(Icons.refresh, color: palette.textSecondary),
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            SectionTitle(title: strings.t('stats_jellyfin_library')),
            if (!server.jellyfinConnected)
              _MessageCard(
                icon: Icons.cloud_off_outlined,
                title: strings.t('stats_not_connected'),
                message: strings.t('stats_not_connected_msg'),
                actionLabel: strings.t('stats_open_settings'),
                onAction: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SettingsPage(),
                    ),
                  );
                  if (mounted) await _load();
                },
              )
            else if (_loading && _stats == null)
              _MessageCard(
                icon: Icons.bar_chart,
                title: strings.t('stats_loading'),
                message: '',
                loading: true,
              )
            else if (_error != null && _stats == null)
              _MessageCard(
                icon: Icons.error_outline,
                title: strings.t('error_title'),
                message: _error!,
                actionLabel: strings.t('retry'),
                onAction: _load,
              )
            else if (_stats != null) ...[
              _StatGrid(
                items: [
                  _StatItem(
                    icon: Icons.music_note,
                    value: _stats!.totalSongs,
                    label: strings.t('stats_total_songs'),
                  ),
                  _StatItem(
                    icon: Icons.album_outlined,
                    value: _stats!.totalAlbums,
                    label: strings.t('stats_total_albums'),
                  ),
                  _StatItem(
                    icon: Icons.person_outline,
                    value: _stats!.totalArtists,
                    label: strings.t('stats_total_artists'),
                  ),
                ],
              ),
              if (_error != null)
                _MessageCard(
                  icon: Icons.error_outline,
                  title: strings.t('error_title'),
                  message: _error!,
                  actionLabel: strings.t('retry'),
                  onAction: _load,
                ),
              SectionTitle(title: strings.t('stats_top_songs')),
              _TopSongsCard(
                stats: _stats!,
                server: server,
                onTap: _playTopSong,
              ),
              SectionTitle(title: strings.t('stats_top_artists')),
              _TopArtistsCard(stats: _stats!),
            ],
            SectionTitle(title: strings.t('stats_local_library')),
            _StatGrid(
              items: [
                _StatItem(
                  icon: Icons.music_note,
                  value: player.unblockedSongs.length,
                  label: strings.t('stats_total_songs'),
                ),
                _StatItem(
                  icon: Icons.album_outlined,
                  value: player.albums.length,
                  label: strings.t('stats_total_albums'),
                ),
                _StatItem(
                  icon: Icons.person_outline,
                  value: player.artists.length,
                  label: strings.t('stats_total_artists'),
                ),
                _StatItem(
                  icon: Icons.favorite_border,
                  value: player.favoriteSongs.length,
                  label: strings.t('stats_favorites'),
                ),
                _StatItem(
                  icon: Icons.queue_music_outlined,
                  value: player.importedPlaylists.length,
                  label: strings.t('stats_playlists'),
                ),
                _StatItem(
                  icon: Icons.history,
                  value: player.historySongs.length,
                  label: strings.t('stats_history'),
                ),
                _StatItem(
                  icon: Icons.play_circle_outline,
                  value: localPlays,
                  label: strings.t('stats_local_plays'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatItem {
  const _StatItem({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final int value;
  final String label;
}

String _formatCount(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.items});

  final List<_StatItem> items;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final spec = context.styleSpec;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 620 ? 4 : 3;
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.92,
            ),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return Container(
                decoration: spec.decoration(palette),
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(item.icon, color: palette.accent, size: 24),
                    const SizedBox(height: 8),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _formatCount(item.value),
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 22,
                          fontWeight: spec.titleWeight,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.loading = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final spec = context.styleSpec;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        decoration: spec.decoration(palette),
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            if (loading)
              CircularProgressIndicator(color: palette.accent)
            else
              Icon(icon, size: 40, color: palette.accent),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 16,
                fontWeight: spec.titleWeight,
              ),
            ),
            if (message.isNotEmpty) ...[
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
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 14),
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

class _RankBadge extends StatelessWidget {
  const _RankBadge({required this.rank});

  final int rank;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.cardAlt,
        shape: BoxShape.circle,
      ),
      child: Text(
        '$rank',
        style: TextStyle(
          color: palette.accent,
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
      ),
    );
  }
}

class _TopSongsCard extends StatelessWidget {
  const _TopSongsCard({
    required this.stats,
    required this.server,
    required this.onTap,
  });

  final JellyfinStatistics stats;
  final ServerController server;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final spec = context.styleSpec;
    final strings = context.strings;
    final player = context.watch<PlayerController>();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        decoration: spec.decoration(palette),
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: stats.topSongs.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(18),
                child: Text(
                  strings.t('stats_no_play_data'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.textSecondary),
                ),
              )
            : Column(
                children: [
                  for (var i = 0; i < stats.topSongs.length; i++) ...[
                    if (i > 0) const Divider(height: 1, indent: 96),
                    Builder(
                      builder: (context) {
                        final song = stats.topSongs[i];
                        final isCurrent =
                            player.currentEntry?.id == 'server:${song.id}';
                        return ListTile(
                          onTap: () => onTap(i),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                          leading: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _RankBadge(rank: i + 1),
                              const SizedBox(width: 10),
                              ArtworkImage(
                                artUri: server.coverUriFor(song),
                                size: 52,
                                borderRadius: spec.cardRadius * 0.6,
                              ),
                            ],
                          ),
                          title: Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isCurrent
                                  ? palette.accent
                                  : palette.textPrimary,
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
                                style: TextStyle(
                                  color: palette.textSecondary,
                                  fontSize: 12.5,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  QualityBadge(
                                    label: song.sourceName ?? 'Jellyfin',
                                  ),
                                  QualityBadge(label: song.qualityLabel),
                                ],
                              ),
                            ],
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (isCurrent)
                                Icon(
                                  Icons.graphic_eq,
                                  color: palette.accent,
                                  size: 18,
                                ),
                              Text(
                                strings.t('stats_plays', <String, Object?>{
                                  'n': _formatCount(song.playCount ?? 0),
                                }),
                                style: TextStyle(
                                  color: palette.accent,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

class _TopArtistsCard extends StatelessWidget {
  const _TopArtistsCard({required this.stats});

  final JellyfinStatistics stats;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final spec = context.styleSpec;
    final strings = context.strings;
    final maxPlays = stats.topArtists.fold<int>(
      0,
      (max, artist) => artist.playCount > max ? artist.playCount : max,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        decoration: spec.decoration(palette),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        child: stats.topArtists.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(10),
                child: Text(
                  strings.t('stats_no_play_data'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.textSecondary),
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < stats.topArtists.length; i++) ...[
                    if (i > 0) const Divider(height: 1, indent: 42),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          _RankBadge(rank: i + 1),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  stats.topArtists[i].name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: palette.textPrimary,
                                    fontWeight: spec.titleWeight,
                                    fontSize: 14.5,
                                  ),
                                ),
                                const SizedBox(height: 7),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                    spec.chipRadius,
                                  ),
                                  child: LinearProgressIndicator(
                                    value: maxPlays == 0
                                        ? 0
                                        : stats.topArtists[i].playCount /
                                            maxPlays,
                                    minHeight: 6,
                                    backgroundColor: palette.cardAlt,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      palette.accent,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            strings.t('stats_plays', <String, Object?>{
                              'n': _formatCount(
                                stats.topArtists[i].playCount,
                              ),
                            }),
                            style: TextStyle(
                              color: palette.accent,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (stats.artistSampleIsPartial) ...[
                    const SizedBox(height: 4),
                    Text(
                      strings.t(
                        'stats_artist_sample_note',
                        <String, Object?>{
                          'n': _formatCount(stats.artistSampleSize),
                          'total': _formatCount(stats.totalSongs),
                        },
                      ),
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
