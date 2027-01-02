import '../widgets/youtube_embed_mini_player.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings_context.dart';
import '../models/downloaded_track.dart';
import '../models/imported_playlist.dart';
import '../models/queue_entry.dart';
import '../models/song_item.dart';
import '../widgets/quality_badge.dart';
import '../state/download_controller.dart';
import '../state/player_controller.dart';
import '../state/server_controller.dart';
import '../state/settings_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/artwork_image.dart';
import '../widgets/mini_player.dart';
import '../widgets/scan_folder_actions.dart';
import '../widgets/server_playlists_section.dart';
import '../widgets/song_tile.dart';
import 'audio_fx_page.dart';
import 'now_playing_page.dart';
import 'settings_page.dart' show ScanFoldersPage, SettingsPage;
import 'spotify_import_page.dart';
import 'statistics_page.dart';
import 'streaming_page.dart';
import 'youtube_music_page.dart';

/// Shell utama v5: Beranda / Cari / Koleksi + mini player,
/// mengikuti referensi user.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      context.read<PlayerController>().switchVideoMode(false);
    }
  }

  int _tab = 0;

  /// Tab dibangun malas (v24): sebelumnya IndexedStack membangun
  /// Beranda+Cari+Koleksi sekaligus saat aplikasi dibuka, termasuk
  /// grid album/artis dan artwork-nya. Tab yang sudah pernah
  /// dibuka tetap hidup (state tidak hilang).
  final Set<int> _builtTabs = <int>{0};

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        MethodChannel('com.kunam.noctune/bg_keepalive').invokeMethod("minimize").catchError((_) {});
      },
      child: Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: IndexedStack(
                index: _tab,
                children: [
                  for (var i = 0; i < 3; i++)
                    if (_builtTabs.contains(i))
                      switch (i) {
                        0 => const _HomeTab(),
                        1 => const _SearchTab(),
                        _ => const _CollectionTab(),
                      }
                    else
                      const SizedBox.shrink(),
                ],
              ),
            ),
            YoutubeEmbedMiniPlayer(
              onExpand: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const NowPlayingPage(),
                  ),
                );
              },
            ),
            const MiniPlayer(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() {
          _tab = i;
          _builtTabs.add(i);
        }),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: strings.t('nav_home'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.search),
            label: strings.t('nav_search'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.library_music_outlined),
            selectedIcon: const Icon(Icons.library_music),
            label: strings.t('nav_collection'),
          ),
        ],
      ),
    ),
    );
  }
}

String _greeting(BuildContext context) {
  final hour = DateTime.now().hour;
  final key = hour < 11
      ? 'greeting_morning'
      : hour < 15
          ? 'greeting_afternoon'
          : hour < 19
              ? 'greeting_evening'
              : 'greeting_night';
  return context.strings.t(key);
}

/// Empty state mode Folder pilihan saja tanpa folder: jelas +
/// tombol tambah folder (dipakai Beranda/Cari/Koleksi).
Widget _noScanFolderEmpty(BuildContext context) {
  final strings = context.strings;
  return EmptyState(
    icon: Icons.folder_off_outlined,
    title: strings.t('no_scan_folder'),
    message: strings.t('no_scan_folder_msg'),
    actionLabel: strings.t('add_folder'),
    onAction: () => addScanFolderFlow(context),
  );
}

bool _folderModeWithoutFolder(BuildContext context) {
  final scan = context.watch<SettingsController>().scanSettings;
  return scan.usesFolders && scan.folders.isEmpty;
}

class _TopIcons extends StatelessWidget {
  const _TopIcons();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = context.strings;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: strings.t('play_history'),
          icon: Icon(Icons.history, color: palette.textSecondary),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const _HistoryPage()),
          ),
        ),
        IconButton(
          tooltip: strings.t('settings'),
          icon: Icon(Icons.settings, color: palette.textSecondary),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
          ),
        ),
      ],
    );
  }
}

/// Pilihan Mode Lokal / Server (v22) di halaman utama.
/// Pilihan terakhir diingat persisten; beralih mode tidak
/// menghentikan lagu yang sedang diputar.
class _ModeSwitcher extends StatelessWidget {
  const _ModeSwitcher();

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final strings = context.strings;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
      child: SegmentedButton<AppMode>(
        segments: [
          ButtonSegment<AppMode>(
            value: AppMode.local,
            icon: const Icon(Icons.phone_android_outlined),
            label: Text(strings.t('mode_local')),
          ),
          ButtonSegment<AppMode>(
            value: AppMode.server,
            icon: const Icon(Icons.dns_outlined),
            label: Text(strings.t('mode_server')),
          ),
        ],
        selected: <AppMode>{settings.appMode},
        showSelectedIcon: false,
        onSelectionChanged: (selection) async {
          final mode = selection.first;
          await settings.setAppMode(mode);
          if (!context.mounted || mode != AppMode.local) return;
          final player = context.read<PlayerController>();
          // Mode Lokal: pastikan daftar lokal segar. Bila izin
          // belum diberikan, empty state menjelaskan dan memberi
          // tombol minta izin — dialog tidak dimunculkan tiba-tiba.
          if (!player.loading &&
              !player.permissionDenied &&
              player.unblockedSongs.isEmpty) {
            await player.scan();
          }
        },
      ),
    );
  }
}

Future<void> _playAndOpen(
  BuildContext context,
  SongItem song,
  List<SongItem> source,
) async {
  await context.read<PlayerController>().playSong(song, source);
  if (context.mounted) {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const NowPlayingPage()),
    );
  }
}

class _HomeTab extends StatefulWidget {
  const _HomeTab();

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  int _chip = 0;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final player = context.watch<PlayerController>();
    final server = context.watch<ServerController>();
    final settings = context.watch<SettingsController>();
    final strings = context.strings;

    return RefreshIndicator(
      onRefresh: player.scan,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _greeting(context),
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 27,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const _TopIcons(),
              ],
            ),
          ),
          const _ModeSwitcher(),
          if (!settings.isLocalMode)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Row(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    ChoiceChip(
                      label: Text(
                        [
                          strings.t('nav_home'),
                          strings.t('chip_explore'),
                          strings.t('chip_editor')
                        ][i],
                      ),
                      selected: _chip == i,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _chip = i),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          if (player.scanning && player.songs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LinearProgressIndicator(
                    color: palette.accent,
                    backgroundColor: palette.card,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    strings.t('refreshing_library'),
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          if (player.loading)
            const _HomeSkeleton()
          else if (player.permissionDenied && player.songs.isEmpty)
            EmptyState(
              icon: Icons.library_music_outlined,
              title: strings.t('permission_title'),
              message: strings.t('permission_msg'),
              actionLabel: strings.t('request_permission_scan'),
              onAction: player.scan,
            )
          else if (player.error != null && player.songs.isEmpty)
            EmptyState(
              icon: Icons.error_outline,
              title: strings.t('error_title'),
              message: player.error!,
              actionLabel: strings.t('retry'),
              onAction: player.scan,
            )
          else if (!settings.isLocalMode && _chip == 1)
            const _ExploreSection()
          else if (!settings.isLocalMode && _chip == 2)
            const _EditorSection()
          else if (player.unblockedSongs.isEmpty)
            if (settings.scanSettings.usesFolders &&
                settings.scanSettings.folders.isEmpty)
              _noScanFolderEmpty(context)
            else if (settings.scanSettings.usesFolders)
              EmptyState(
                icon: Icons.folder_off_outlined,
                title: strings.t('folder_no_songs'),
                message: strings.t('folder_no_songs_msg'),
                actionLabel: strings.t('scan_settings'),
                onAction: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ScanFoldersPage(),
                  ),
                ),
              )
            else
              EmptyState(
                icon: Icons.music_off_outlined,
                title: strings.t('no_local_songs'),
                message: strings.t('no_local_songs_msg'),
                actionLabel: strings.t('rescan'),
                onAction: player.scan,
              )
          else ...[
            if (settings.isLocalMode)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Text(
                  strings.t('mode_local_status', <String, Object?>{
                    'n': player.unblockedSongs.length,
                  }),
                  style: TextStyle(color: palette.textSecondary),
                ),
              ),
            if (settings.isLocalMode) ...[
              if (settings.showGrid) const _AlbumGrid(),
              if (settings.showContinue) const _ContinueSection(),
              if (settings.showRecommendations) ...[
                SectionTitle(title: strings.t('recommendations')),
                ...player.recommendations.map(
                  (song) => SongTile(
                    song: song,
                    isCurrent: player.currentLocalSong?.id == song.id,
                    onTap: () =>
                        _playAndOpen(context, song, player.recommendations),
                  ),
                ),
              ],
            ] else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['Indo Hits', 'Feel good', 'Relax', 'Energize', 'Rock', 'Jazz'].map((mood) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          label: Text(mood),
                          onPressed: () => server.search(mood),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SectionTitle(title: 'Monochrome Hi-Res'),
              if (server.searching)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (server.results.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        server.error ?? 'Ketuk kategori mood di atas atau buka tab Cari untuk menemukan ribuan lagu Hi-Res FLAC dari Monochrome.',
                        style: TextStyle(color: palette.textSecondary, height: 1.5),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => server.search('Indo Hits'),
                        icon: const Icon(Icons.explore),
                        label: const Text('Muat Lagu Populer'),
                      ),
                    ],
                  ),
                )
              else
                ...List<Widget>.generate(server.results.length, (index) {
                  final song = server.results[index];
                  final isCurrent = player.currentEntry?.id == 'server:${song.id}';
                  return ListTile(
                    leading: ArtworkImage(artUri: server.coverUriFor(song), size: 52),
                    title: Text(
                      song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isCurrent ? palette.accent : palette.textPrimary,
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
                          style: TextStyle(color: palette.textSecondary),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          children: [
                            QualityBadge(label: song.sourceName ?? 'Monochrome'),
                            QualityBadge(label: song.qualityLabel),
                          ],
                        ),
                      ],
                    ),
                    trailing: isCurrent ? Icon(Icons.graphic_eq, color: palette.accent) : null,
                    onTap: () async {
                      await player.playEntries(server.queueFromResults(), index);
                      if (!context.mounted) return;
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const NowPlayingPage()),
                      );
                    },
                  );
                }),
            ],
            // Mode Lokal: daftar semua lagu di HP (folder Music
            // lewat MediaStore / folder pilihan SAF), metadata
            // judul/artis/album/cover dari file, putar langsung
            // tanpa koneksi server.
            if (settings.isLocalMode) ...[
              SectionTitle(title: strings.t('all_songs')),
              ...player.unblockedSongs.map(
                (song) => SongTile(
                  song: song,
                  isCurrent: player.currentLocalSong?.id == song.id,
                  onTap: () =>
                      _playAndOpen(context, song, player.unblockedSongs),
                ),
              ),
            ],
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// Skeleton Beranda saat perpustakaan pertama kali dimuat dan
/// cache belum ada: indikator jelas + kartu bayangan sesuai tema,
/// menggantikan spinner kecil nyaris tak terlihat sebelumnya.
class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = context.strings;
    Widget bar(double width, double height) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: BorderRadius.circular(8),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: palette.accent,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                strings.t('loading_library'),
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: bar(double.infinity, 58)),
              const SizedBox(width: 9),
              Expanded(child: bar(double.infinity, 58)),
            ],
          ),
          const SizedBox(height: 22),
          bar(160, 20),
          const SizedBox(height: 14),
          for (var i = 0; i < 4; i++) ...[
            Row(
              children: [
                bar(52, 52),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      bar(180, 14),
                      const SizedBox(height: 8),
                      bar(120, 12),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }
}

/// Grid 2 kolom album lokal gaya referensi.
class _AlbumGrid extends StatelessWidget {
  const _AlbumGrid();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final player = context.watch<PlayerController>();
    final albums = player.albums.entries.take(6).toList();
    if (albums.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 9,
          crossAxisSpacing: 9,
          mainAxisExtent: 58,
        ),
        itemCount: albums.length,
        itemBuilder: (context, i) {
          final album = albums[i];
          final first = album.value.first;
          return Material(
            color: palette.cardAlt,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AlbumDetailPage(
                    title: album.key,
                    songs: album.value,
                  ),
                ),
              ),
              child: Row(
                children: [
                  ArtworkImage(
                    localSongId: first.id,
                    contentUri: first.contentUri,
                    size: 58,
                    borderRadius: 10,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      album.key,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        height: 1.35,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// "Lanjutkan lagi": riwayat putar, artis lingkaran, playlist impor.
class _ContinueSection extends StatelessWidget {
  const _ContinueSection();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final player = context.watch<PlayerController>();
    final strings = context.strings;
    final history = player.historySongs;
    final newest = List<SongItem>.of(player.unblockedSongs)
      ..sort((a, b) => (b.dateAdded ?? 0).compareTo(a.dateAdded ?? 0));
    final continueSongs = (history.isNotEmpty ? history : newest).take(4);
    final artists = player.artists.entries.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          title: strings.t('continue_listening'),
          trailing: history.isEmpty
              ? null
              : IconButton(
                  tooltip: strings.t('clear_history'),
                  icon: Icon(
                    Icons.delete_outline,
                    color: palette.textSecondary,
                    size: 20,
                  ),
                  onPressed: player.clearHistory,
                ),
        ),
        SizedBox(
          height: 196,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final song in continueSongs)
                _BigCard(
                  song: song,
                  title: song.album,
                  subtitle: song.artist,
                  onTap: () => _playAndOpen(
                    context,
                    song,
                    continueSongs.toList(),
                  ),
                ),
              for (final artist in artists)
                Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => AlbumDetailPage(
                          title: artist.key,
                          songs: artist.value,
                          isArtist: true,
                        ),
                      ),
                    ),
                    child: SizedBox(
                      width: 128,
                      child: Column(
                        children: [
                          ArtworkImage(
                            localSongId: artist.value.first.id,
                            contentUri: artist.value.first.contentUri,
                            size: 128,
                            circle: true,
                            fallbackIcon: Icons.person,
                          ),
                          const SizedBox(height: 9),
                          Text(
                            artist.key,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            strings.t('artist'),
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              for (final playlist in player.importedPlaylists.take(2))
                Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            ImportedPlaylistPage(playlist: playlist),
                      ),
                    ),
                    child: SizedBox(
                      width: 128,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 128,
                            height: 128,
                            decoration: BoxDecoration(
                              color: palette.card,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.queue_music,
                              size: 52,
                              color: palette.accent,
                            ),
                          ),
                          const SizedBox(height: 9),
                          Text(
                            playlist.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            strings.t('playlist'),
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BigCard extends StatelessWidget {
  const _BigCard({
    required this.song,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final SongItem song;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(right: 14),
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 128,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ArtworkImage(
                localSongId: song.id,
                contentUri: song.contentUri,
                size: 128,
                borderRadius: 12,
              ),
              const SizedBox(height: 9),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: palette.textSecondary, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Jelajahi: radio lossless, server pribadi, import Spotify, efek audio.
class _ExploreSection extends StatelessWidget {
  const _ExploreSection();

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final strings = context.strings;
    Widget card(
      IconData icon,
      String title,
      String subtitle,
      VoidCallback onTap,
    ) {
      final palette = context.palette;
      return Card(
        color: palette.cardAlt,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: ListTile(
          leading: Icon(icon, color: palette.accent, size: 28),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      );
    }

    void open(Widget page) => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => page),
        );

    return Column(
      children: [
        const SizedBox(height: 12),
        if (settings.offlineMode)
          EmptyState(
            icon: Icons.cloud_off_outlined,
            title: strings.t('offline_mode_on'),
            message: strings.t('offline_msg'),
          )
        else ...[
          card(
            Icons.radio,
            strings.t('explore_radio'),
            strings.t('explore_radio_sub'),
            () => open(const StreamingPage()),
          ),
          card(
            Icons.dns_outlined,
            strings.t('explore_server'),
            strings.t('explore_server_sub'),
            () => open(const StreamingPage(initialTab: 1)),
          ),
          card(
            Icons.link,
            strings.t('explore_own_url'),
            strings.t('explore_own_url_sub'),
            () => open(const StreamingPage(initialTab: 2)),
          ),
        ],
        card(
          Icons.playlist_add,
          strings.t('explore_spotify'),
          strings.t('explore_spotify_sub'),
          () => open(const SpotifyImportPage()),
        ),
        card(
          Icons.play_circle_outline,
          'YouTube Music',
          strings.t('explore_youtube_sub'),
          () => open(const YouTubeMusicPage()),
        ),
        card(
          Icons.graphic_eq,
          strings.t('explore_fx'),
          strings.t('explore_fx_sub'),
          () => open(const AudioFxPage()),
        ),
      ],
    );
  }
}

/// Pilihan Editor: kurasi jujur dari koleksi lokal user.
class _EditorSection extends StatelessWidget {
  const _EditorSection();

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerController>();
    final strings = context.strings;
    final lossless =
        player.unblockedSongs.where((s) => s.isLossless).take(8).toList();
    final favorites = player.favoriteSongs.take(8).toList();
    final newest = List<SongItem>.of(player.unblockedSongs)
      ..sort((a, b) => (b.dateAdded ?? 0).compareTo(a.dateAdded ?? 0));

    Widget section(String title, List<SongItem> songs) {
      if (songs.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(title: title),
          ...songs.map(
            (song) => SongTile(
              song: song,
              isCurrent: player.currentLocalSong?.id == song.id,
              onTap: () => _playAndOpen(context, song, songs),
            ),
          ),
        ],
      );
    }

    if (player.unblockedSongs.isEmpty) {
      return EmptyState(
        icon: Icons.auto_awesome_outlined,
        title: strings.t('no_editor_picks'),
        message: strings.t('no_editor_msg'),
      );
    }
    return Column(
      children: [
        section(strings.t('lossless_picks'), lossless),
        section(strings.t('your_favorites'), favorites),
        section(strings.t('newest_in_collection'), newest.take(8).toList()),
      ],
    );
  }
}

/// Antrean terpadu playlist impor: SEMUA lagu urut playlist —
/// lokal/server yang cocok diputar just_audio, sisanya badge
/// YouTube Music diputar player embed resmi di Now Playing yang
/// sama. Transisi antar sumber otomatis dua arah.
List<QueueEntry> importedPlaylistEntries(
  BuildContext context,
  SavedImportedPlaylist playlist,
) {
  final server = context.read<ServerController>();
  String key(String artist, String title) =>
      '${artist.toLowerCase()}|${title.toLowerCase()}';
  final byKey = <String, SavedPlaylistEntry>{
    for (final e in playlist.entries) key(e.artist, e.title): e,
  };
  final entries = <QueueEntry>[];
  for (final track in playlist.allTracks) {
    final saved = byKey[key(track.artist, track.title)];
    final local = saved?.toLocalQueueEntry();
    if (local != null) {
      entries.add(local);
      continue;
    }
    final song = saved?.toServerSong();
    final serverEntry = song == null ? null : server.entryFor(song);
    if (serverEntry != null) {
      entries.add(serverEntry);
      continue;
    }
    entries.add(
      QueueEntry.youtube(
        videoId: track.youtubeVideoId,
        title: track.title,
        artist: track.artist,
        album: track.album,
        duration: track.durationMs == null
            ? null
            : Duration(milliseconds: track.durationMs!),
      ),
    );
  }
  return entries;
}

Future<void> playImportedPlaylist(
  BuildContext context,
  SavedImportedPlaylist playlist, {
  int startIndex = 0,
}) async {
  final player = context.read<PlayerController>();
  final entries = importedPlaylistEntries(context, playlist);
  if (entries.isEmpty) return;
  await player.playEntries(entries, startIndex);
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const NowPlayingPage()),
  );
}

class _HistoryPage extends StatelessWidget {
  const _HistoryPage();

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerController>();
    final strings = context.strings;
    final history = player.historySongs;
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.t('play_history')),
        actions: [
          if (history.isNotEmpty)
            IconButton(
              tooltip: strings.t('clear_history'),
              icon: const Icon(Icons.delete_outline),
              onPressed: player.clearHistory,
            ),
        ],
      ),
      body: history.isEmpty
          ? EmptyState(
              icon: Icons.history,
              title: strings.t('no_history'),
              message: strings.t('no_history_msg'),
            )
          : ListView(
              children: [
                ...history.map(
                  (song) => SongTile(
                    song: song,
                    isCurrent: player.currentLocalSong?.id == song.id,
                    onTap: () => _playAndOpen(context, song, history),
                  ),
                ),
                const MiniPlayer(),
              ],
            ),
    );
  }
}

/// Detail album/artis: daftar lagu, putar semua, simpan album.
class AlbumDetailPage extends StatelessWidget {
  const AlbumDetailPage({
    super.key,
    required this.title,
    required this.songs,
    this.isArtist = false,
  });

  final String title;
  final List<SongItem> songs;
  final bool isArtist;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final player = context.watch<PlayerController>();
    final settings = context.watch<SettingsController>();
    final strings = context.strings;
    final first = songs.isEmpty ? null : songs.first;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              children: [
                if (first != null)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        ArtworkImage(
                          localSongId: first.id,
                          contentUri: first.contentUri,
                          size: 180,
                          borderRadius: 16,
                          circle: isArtist,
                          fallbackIcon: isArtist ? Icons.person : Icons.album,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          isArtist
                              ? strings.t('songs_count', <String, Object?>{
                                  'n': songs.length,
                                })
                              : '${first.artist} • ${strings.t('songs_count', <String, Object?>{
                                      'n': songs.length
                                    })}',
                          style: TextStyle(color: palette.textSecondary),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: palette.accent,
                                foregroundColor: palette.onAccent,
                              ),
                              onPressed: songs.isEmpty
                                  ? null
                                  : () => _playAndOpen(
                                        context,
                                        songs.first,
                                        songs,
                                      ),
                              icon: const Icon(Icons.play_arrow),
                              label: Text(strings.t('play_all')),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton.icon(
                              onPressed: songs.isEmpty
                                  ? null
                                  : () async {
                                      await player.saveAlbumToFavorites(
                                        songs,
                                        likeAllSongs: settings.likeAlbumSongs,
                                      );
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              settings.likeAlbumSongs
                                                  ? strings.t('album_saved_all')
                                                  : strings.t('album_saved'),
                                            ),
                                          ),
                                        );
                                      }
                                    },
                              icon: const Icon(Icons.favorite_border),
                              label: Text(strings.t('save_album')),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ...songs.map(
                  (song) => SongTile(
                    song: song,
                    isCurrent: player.currentLocalSong?.id == song.id,
                    onTap: () => _playAndOpen(context, song, songs),
                  ),
                ),
              ],
            ),
          ),
          const MiniPlayer(),
        ],
      ),
    );
  }
}

/// Tab Cari gaya referensi.
class _SearchTab extends StatefulWidget {
  const _SearchTab();

  @override
  State<_SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<_SearchTab> {
  String _query = '';

  /// Kata kunci terakhir yang dicari ke Jellyfin dari tab ini;
  /// hasil Jellyfin hanya ditampilkan untuk kata kunci itu.
  String? _jellyfinQuery;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final player = context.watch<PlayerController>();
    final server = context.watch<ServerController>();
    final settings = context.watch<SettingsController>();
    final strings = context.strings;
    final q = _query.trim().toLowerCase();
    final songs = q.isEmpty
        ? const <SongItem>[]
        : player.unblockedSongs
            .where(
              (s) =>
                  s.title.toLowerCase().contains(q) ||
                  s.artist.toLowerCase().contains(q) ||
                  s.album.toLowerCase().contains(q),
            )
            .toList();
    final albums = q.isEmpty
        ? const <MapEntry<String, List<SongItem>>>[]
        : player.albums.entries
            .where((e) => e.key.toLowerCase().contains(q))
            .toList();
    final artists = q.isEmpty
        ? const <MapEntry<String, List<SongItem>>>[]
        : player.artists.entries
            .where((e) => e.key.toLowerCase().contains(q))
            .toList();

    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Text(
            strings.t('nav_search'),
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 27,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            style: TextStyle(color: palette.textPrimary),
            decoration: InputDecoration(
              hintText: strings.t('search_hint'),
              prefixIcon: Icon(Icons.search, color: palette.textSecondary),
              filled: true,
              fillColor: palette.card,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        if (q.isEmpty)
          if (settings.isLocalMode && player.permissionDenied)
            EmptyState(
              icon: Icons.library_music_outlined,
              title: strings.t('permission_title'),
              message: strings.t('permission_msg'),
              actionLabel: strings.t('request_permission_scan'),
              onAction: player.scan,
            )
          else if (_folderModeWithoutFolder(context))
            _noScanFolderEmpty(context)
          else
            EmptyState(
              icon: Icons.search,
              title: strings.t('find_music'),
              message: strings.t('find_music_msg'),
            )
        else if (songs.isEmpty &&
            albums.isEmpty &&
            artists.isEmpty &&
            (settings.isLocalMode || !server.jellyfinConnected))
          EmptyState(
            icon: Icons.search_off,
            title: strings.t('not_found'),
            message: strings.t('not_found_msg', <String, Object?>{
              'q': _query,
            }),
          )
        else ...[
          if (songs.isNotEmpty) ...[
            SectionTitle(title: strings.t('songs')),
            ...songs.map(
              (song) => SongTile(
                song: song,
                isCurrent: player.currentLocalSong?.id == song.id,
                onTap: () => _playAndOpen(context, song, songs),
              ),
            ),
          ],
          if (albums.isNotEmpty) ...[
            SectionTitle(title: strings.t('albums')),
            ...albums.map(
              (album) => ListTile(
                leading: ArtworkImage(
                  localSongId: album.value.first.id,
                  contentUri: album.value.first.contentUri,
                  size: 52,
                ),
                title: Text(album.key),
                subtitle: Text(
                  '${album.value.first.artist} • ${strings.t('songs_count', <String, Object?>{
                        'n': album.value.length
                      })}',
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AlbumDetailPage(
                      title: album.key,
                      songs: album.value,
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (artists.isNotEmpty) ...[
            SectionTitle(title: strings.t('artists')),
            ...artists.map(
              (artist) => ListTile(
                leading: ArtworkImage(
                  localSongId: artist.value.first.id,
                  contentUri: artist.value.first.contentUri,
                  size: 52,
                  circle: true,
                  fallbackIcon: Icons.person,
                ),
                title: Text(artist.key),
                subtitle: Text(
                    '${strings.t('artist')} • ${strings.t('songs_count', <String, Object?>{
                      'n': artist.value.length
                    })}'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AlbumDetailPage(
                      title: artist.key,
                      songs: artist.value,
                      isArtist: true,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
        if (q.isNotEmpty &&
            !settings.isLocalMode &&
            server.jellyfinConnected) ...[
          const SectionTitle(title: 'Jellyfin'),
          ListTile(
            leading: Icon(Icons.dns_outlined, color: palette.accent),
            title: Text('Cari di Jellyfin: "$_query"'),
            subtitle: const Text(
              'Hasil dari server Jellyfin milikmu, terpisah dari '
              'hasil lokal di atas.',
            ),
            trailing: server.searching
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.search),
            onTap: server.searching
                ? null
                : () async {
                    setState(() => _jellyfinQuery = _query.trim());
                    await server.search(_query.trim());
                  },
          ),
          if (_jellyfinQuery == _query.trim()) ...[
            if (server.error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  server.error!,
                  style: const TextStyle(
                    color: Color(0xFFFF8A80),
                    height: 1.45,
                  ),
                ),
              )
            else if (!server.searching && server.results.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  'Tidak ada lagu yang cocok di Monochrome.',
                  style: TextStyle(color: palette.textSecondary),
                ),
              ),
            ...List<Widget>.generate(server.results.length, (index) {
              final song = server.results[index];
              final isCurrent = player.currentEntry?.id == 'server:${song.id}';
              return ListTile(
                leading: ArtworkImage(
                  artUri: server.coverUriFor(song),
                  size: 52,
                ),
                title: Text(
                  song.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isCurrent ? palette.accent : palette.textPrimary,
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
                      style: TextStyle(color: palette.textSecondary),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        QualityBadge(label: song.sourceName ?? 'Monochrome'),
                        QualityBadge(label: song.qualityLabel),
                      ],
                    ),
                  ],
                ),
                trailing: isCurrent
                    ? Icon(Icons.graphic_eq, color: palette.accent)
                    : null,
                onTap: () async {
                  await player.playEntries(
                    server.queueFromResults(),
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
          ],
        ],
        if (q.isNotEmpty && !settings.isLocalMode) ...[
          const SectionTitle(title: 'YouTube Music'),
          ListTile(
            leading: Icon(Icons.play_circle_outline, color: palette.accent),
            title: Text(
                strings.t('search_youtube', <String, Object?>{'q': _query})),
            subtitle: const Text(
              'Sumber terpisah dari hasil lokal di atas. Pemutaran '
              'dibuka di pemutar resmi YouTube Music.',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => YouTubeMusicPage(initialQuery: _query),
              ),
            ),
          ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}

/// Tab Koleksi gaya referensi dengan 5 tab.
class _CollectionTab extends StatelessWidget {
  const _CollectionTab();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = context.strings;
    return DefaultTabController(
      length: 5,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    strings.t('nav_collection'),
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 27,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: strings.t('statistics'),
                  icon: Icon(Icons.bar_chart, color: palette.textSecondary),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const StatisticsPage(),
                    ),
                  ),
                ),
                const _TopIcons(),
              ],
            ),
          ),
          TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: strings.t('liked_songs')),
              Tab(text: strings.t('album')),
              Tab(text: strings.t('artist')),
              Tab(text: strings.t('playlists_mix')),
              Tab(text: strings.t('downloads')),
            ],
          ),
          const Expanded(
            child: TabBarView(
              children: [
                _LikedTab(),
                _AlbumsTab(),
                _ArtistsTab(),
                _PlaylistsTab(),
                _DownloadsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LikedTab extends StatelessWidget {
  const _LikedTab();

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerController>();
    final strings = context.strings;
    final favorites =
        player.favoriteSongs.where((s) => !player.isBlockedSong(s)).toList();
    if (favorites.isEmpty) {
      if (_folderModeWithoutFolder(context)) {
        return _noScanFolderEmpty(context);
      }
      return EmptyState(
        icon: Icons.favorite_border,
        title: strings.t('no_liked'),
        message: strings.t('no_liked_msg'),
      );
    }
    return ListView(
      children: [
        ...favorites.map(
          (song) => SongTile(
            song: song,
            isCurrent: player.currentLocalSong?.id == song.id,
            onTap: () => _playAndOpen(context, song, favorites),
          ),
        ),
      ],
    );
  }
}

class _AlbumsTab extends StatelessWidget {
  const _AlbumsTab();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final player = context.watch<PlayerController>();
    final albums = player.albums.entries.toList()
      ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));
    if (albums.isEmpty) {
      if (_folderModeWithoutFolder(context)) {
        return _noScanFolderEmpty(context);
      }
      final strings = context.strings;
      return EmptyState(
        icon: Icons.album_outlined,
        title: strings.t('no_albums'),
        message: strings.t('no_albums_msg'),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: 0.78,
      ),
      itemCount: albums.length,
      itemBuilder: (context, i) {
        final album = albums[i];
        return InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => AlbumDetailPage(
                title: album.key,
                songs: album.value,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LayoutBuilder(
                builder: (context, constraints) => ArtworkImage(
                  localSongId: album.value.first.id,
                  contentUri: album.value.first.contentUri,
                  size: constraints.maxWidth,
                  borderRadius: 12,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                album.key,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
              Text(
                '${album.value.first.artist} • ${album.value.length} lagu',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: palette.textSecondary, fontSize: 12),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ArtistsTab extends StatelessWidget {
  const _ArtistsTab();

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerController>();
    final artists = player.artists.entries.toList()
      ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));
    if (artists.isEmpty) {
      if (_folderModeWithoutFolder(context)) {
        return _noScanFolderEmpty(context);
      }
      final strings = context.strings;
      return EmptyState(
        icon: Icons.person_outline,
        title: strings.t('no_artists'),
        message: strings.t('no_artists_msg'),
      );
    }
    return ListView(
      children: [
        ...artists.map(
          (artist) => ListTile(
            leading: ArtworkImage(
              localSongId: artist.value.first.id,
              contentUri: artist.value.first.contentUri,
              size: 52,
              circle: true,
              fallbackIcon: Icons.person,
            ),
            title: Text(artist.key),
            subtitle: Text('Artis • ${artist.value.length} lagu'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => AlbumDetailPage(
                  title: artist.key,
                  songs: artist.value,
                  isArtist: true,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PlaylistsTab extends StatelessWidget {
  const _PlaylistsTab();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final player = context.watch<PlayerController>();
    final mixes = <(String, String, List<SongItem>)>[
      (
        'Mix Rekomendasi',
        'Dari riwayat dan favoritmu',
        player.recommendations,
      ),
      (
        'Mix Lossless',
        'Semua lagu FLAC/WAV di koleksimu',
        player.unblockedSongs.where((s) => s.isLossless).toList(),
      ),
      (
        'Mix Favorit',
        'Lagu yang kamu sukai',
        player.favoriteSongs,
      ),
    ];
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: palette.accent,
              foregroundColor: palette.onAccent,
            ),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const SpotifyImportPage(),
              ),
            ),
            icon: const Icon(Icons.playlist_add),
            label: const Text('Import Playlist Spotify'),
          ),
        ),
        const SectionTitle(title: 'Mix untukmu'),
        for (final mix in mixes)
          ListTile(
            leading: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: palette.card,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.auto_awesome, color: palette.accent),
            ),
            title: Text(mix.$1),
            subtitle: Text('${mix.$2} • ${mix.$3.length} lagu'),
            trailing: const Icon(Icons.play_circle_fill),
            onTap: mix.$3.isEmpty
                ? null
                : () => _playAndOpen(context, mix.$3.first, mix.$3),
          ),
        const SectionTitle(title: 'Playlist Impor'),
        if (player.importedPlaylists.isEmpty)
          const EmptyState(
            icon: Icons.queue_music_outlined,
            title: 'Belum ada playlist impor',
            message: 'Import playlist Spotify lewat CSV/JSON atau URL, '
                'lagunya dicocokkan ke file milikmu.',
          )
        else
          ...player.importedPlaylists.map(
            (playlist) => ListTile(
              leading: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: palette.card,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.queue_music, color: palette.accent),
              ),
              title: Text(
                playlist.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                '${playlist.allTracks.length} lagu • ${playlist.entries.length} di Noctune'
                '${playlist.missing.isEmpty ? '' : ' • ${playlist.missing.length} via YouTube Music'}',
              ),
              trailing: IconButton(
                tooltip: 'Hapus playlist',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => player.deleteImportedPlaylist(playlist),
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ImportedPlaylistPage(playlist: playlist),
                ),
              ),
            ),
          ),
        const ServerPlaylistsSection(),
      ],
    );
  }
}

class _DownloadsTab extends StatelessWidget {
  const _DownloadsTab();

  Future<void> _downloadUrlDialog(BuildContext context) async {
    final controller = TextEditingController();
    final downloads = context.read<DownloadController>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Download dari URL'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tempel link file audio langsung (FLAC/WAV/MP3) yang '
              'memang milikmu atau kamu berhak mengunduhnya, mis. '
              'link unduhan pembelian Bandcamp/Qobuz/HDtracks, file '
              'di cloud sendiri, atau Internet Archive.\n\n'
              'File hi-res itu besar (FLAC 24bit bisa 50–100 MB per '
              'lagu) — pakai WiFi ya.',
              style: TextStyle(height: 1.4),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'URL file audio',
                hintText: 'https://.../lagu.flac',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Download'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await downloads.downloadFromUrl(controller.text);
    }
    controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final downloads = context.watch<DownloadController>();
    final player = context.watch<PlayerController>();
    final tracks = downloads.tracks;
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: palette.accent,
              foregroundColor: palette.onAccent,
            ),
            onPressed: () => _downloadUrlDialog(context),
            icon: const Icon(Icons.download),
            label: const Text('Download dari URL Milikku'),
          ),
        ),
        if (downloads.error != null)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              downloads.error!,
              style: const TextStyle(color: Color(0xFFFF8A80)),
            ),
          ),
        for (final progress in downloads.activeDownloads)
          ListTile(
            leading: const CircularProgressIndicator(),
            title: Text(progress.title),
            subtitle: Text(progress.label),
            trailing: IconButton(
              tooltip: 'Batalkan',
              icon: const Icon(Icons.close),
              onPressed: () => downloads.cancel(progress.id),
            ),
          ),
        if (tracks.isEmpty && downloads.activeDownloads.isEmpty)
          const EmptyState(
            icon: Icons.download_outlined,
            title: 'Belum ada unduhan',
            message: 'Lagu yang kamu unduh dari server pribadi atau '
                'URL milikmu akan tersedia offline di sini.',
          )
        else
          ...List<Widget>.generate(tracks.length, (index) {
            final DownloadedTrack track = tracks[index];
            return ListTile(
              leading: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: palette.card,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.download_done, color: palette.accent),
              ),
              title: Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                '${track.artist} • ${track.qualityLabel} • '
                '${track.sizeLabel}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: IconButton(
                tooltip: 'Hapus unduhan',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => downloads.delete(track),
              ),
              onTap: () async {
                await player.playEntries(downloads.queueEntries(), index);
                if (context.mounted) {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const NowPlayingPage(),
                    ),
                  );
                }
              },
            );
          }),
      ],
    );
  }
}

/// Detail playlist impor: utuh sesuai urutan asli, badge sumber per
/// lagu. Lagu lokal/server diputar di player Noctune; lagu yang
/// hanya via YouTube diputar di player embed resmi di dalam
/// Noctune saat diketuk (videonya dicarikan bila belum ada).
class ImportedPlaylistPage extends StatelessWidget {
  const ImportedPlaylistPage({super.key, required this.playlist});

  final SavedImportedPlaylist playlist;

  String _key(String artist, String title) =>
      '${artist.toLowerCase()}|${title.toLowerCase()}';

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final byKey = <String, SavedPlaylistEntry>{
      for (final e in playlist.entries) _key(e.artist, e.title): e,
    };
    final tracks = playlist.allTracks;
    final playableCount = playlist.entries.length;
    final youtubeCount = tracks.length - playableCount;

    String badgeFor(SavedPlaylistEntry? entry) {
      if (entry == null) return 'YouTube Music';
      if (entry.source == 'server') return 'Server';
      final codec = (entry.codec ?? '').toLowerCase();
      return switch (codec) {
        'flac' => 'Lokal FLAC',
        'mp3' => 'Lokal MP3',
        'wav' => 'Lokal WAV',
        _ => 'Lokal',
      };
    }

    return Scaffold(
      appBar: AppBar(title: Text(playlist.name)),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${tracks.length} lagu • $playableCount '
                        'di Noctune • $youtubeCount via '
                        'YouTube Music',
                        style: TextStyle(color: palette.textSecondary),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Satu antrean campuran: lagu lokal/server '
                        'dan lagu berlabel YouTube Music diputar '
                        'berurutan di Now Playing yang sama. Lagu '
                        'YouTube tampil sebagai player embed resmi '
                        'di posisi cover selama layarnya terbuka — '
                        'tidak ada background playback, dan '
                        'kualitasnya mengikuti layanan YouTube. '
                        'Lagu impor yang belum punya video '
                        'dicarikan otomatis dari artis + judul '
                        'saat diputar (kuota API terpakai per '
                        'lagu, versinya bisa sedikit berbeda).',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 12.5,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.accent,
                          foregroundColor: palette.onAccent,
                        ),
                        onPressed: tracks.isEmpty
                            ? null
                            : () => playImportedPlaylist(context, playlist),
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Putar di Noctune'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < tracks.length; i++)
                  Builder(
                    builder: (context) {
                      final track = tracks[i];
                      final entry = byKey[_key(track.artist, track.title)];
                      return ListTile(
                        leading: entry?.localSongId != null
                            ? ArtworkImage(
                                localSongId: entry!.localSongId,
                                contentUri: entry.artworkContentUri,
                                size: 48,
                                borderRadius: 8,
                              )
                            : Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: palette.card,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  entry == null
                                      ? Icons.play_circle_outline
                                      : Icons.music_note,
                                  color: palette.accent,
                                ),
                              ),
                        title: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: QualityBadge(label: badgeFor(entry)),
                        onTap: () => playImportedPlaylist(
                          context,
                          playlist,
                          startIndex: i,
                        ),
                      );
                    },
                  ),
                const SizedBox(height: 20),
              ],
            ),
          ),
          const MiniPlayer(),
        ],
      ),
    );
  }
}
