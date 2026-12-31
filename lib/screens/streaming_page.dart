import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/stream_stations.dart';
import '../models/stream_quality.dart';
import '../models/stream_station.dart';
import '../services/download_service.dart';
import '../services/jellyfin_service.dart';
import '../services/music_server_service.dart';
import '../state/download_controller.dart';
import '../state/player_controller.dart';
import '../state/server_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/artwork_image.dart';
import '../widgets/circle_button.dart';
import '../widgets/mini_player.dart';
import '../widgets/quality_badge.dart';
import '../widgets/server_playlists_section.dart';
import 'now_playing_page.dart';

/// Halaman Streaming dengan tiga tab:
/// 1. Radio Indonesia per kota + radio FLAC lossless gratis & legal.
/// 2. Server Saya: Navidrome/Subsonic atau Jellyfin milik user sendiri.
/// 3. URL Sendiri: stream http/https buatan user.
class StreamingPage extends StatelessWidget {
  const StreamingPage({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      initialIndex: initialTab.clamp(0, 2),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Streaming'),
          bottom: const TabBar(
            tabs: <Tab>[
              Tab(icon: Icon(Icons.radio), text: 'Radio'),
              Tab(icon: Icon(Icons.dns_outlined), text: 'Server (Opsional)'),
              Tab(icon: Icon(Icons.link), text: 'URL Sendiri'),
            ],
          ),
        ),
        body: const Column(
          children: [
            Expanded(
              child: TabBarView(
                children: <Widget>[
                  _RadioTab(),
                  _ServerTab(),
                  _CustomUrlTab(),
                ],
              ),
            ),
            MiniPlayer(),
          ],
        ),
      ),
    );
  }
}

Future<void> _playStations(
  BuildContext context,
  List<StreamStation> stations,
  int index,
) async {
  final controller = context.read<PlayerController>();
  await controller.playEntries(
    stations.map((s) => s.toQueueEntry()).toList(),
    index,
  );
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const NowPlayingPage()),
  );
}

class _StationTile extends StatelessWidget {
  const _StationTile({
    required this.station,
    required this.onTap,
    this.isCurrent = false,
    this.onDelete,
  });

  final StreamStation station;
  final VoidCallback onTap;
  final bool isCurrent;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: const ArtworkImage(
        size: 54,
        fallbackIcon: Icons.radio,
      ),
      title: Text(
        station.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color:
              isCurrent ? context.palette.accent : context.palette.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (station.genre.isNotEmpty)
            Text(
              station.genre,
              style: TextStyle(color: context.palette.textSecondary),
            ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              QualityBadge(label: station.qualityLabel, live: true),
            ],
          ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isCurrent) Icon(Icons.graphic_eq, color: context.palette.accent),
          if (station.isCustom &&
              DownloadService.supportedExtensions
                  .contains(DownloadService.extensionOf(station.url)))
            IconButton(
              tooltip: 'Download file ini',
              icon: Icon(Icons.download, color: context.palette.accent),
              onPressed: () async {
                final downloads = context.read<DownloadController>();
                final ok = await downloads.downloadFromUrl(station.url);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok
                            ? 'Terunduh. Lihat di Playlist > Downloads.'
                            : (downloads.error ?? 'Download gagal.'),
                      ),
                    ),
                  );
                }
              },
            ),
          if (onDelete != null)
            IconButton(
              tooltip: 'Hapus stream ini',
              icon: Icon(
                Icons.delete_outline,
                color: context.palette.textSecondary,
              ),
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}

class _RadioTab extends StatefulWidget {
  const _RadioTab();

  @override
  State<_RadioTab> createState() => _RadioTabState();
}

class _RadioTabState extends State<_RadioTab> {
  static const String _prefsKey = 'radio_city_filter';

  String _city = 'Semua';

  @override
  void initState() {
    super.initState();
    _loadCity();
  }

  Future<void> _loadCity() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefsKey);
    if (!mounted || saved == null) return;
    final valid = <String>['Semua', ...builtInStationCities, 'Internasional'];
    if (valid.contains(saved)) {
      setState(() => _city = saved);
    }
  }

  Future<void> _selectCity(String city) async {
    setState(() => _city = city);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, city);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PlayerController>();
    final currentId = controller.currentEntry?.id;
    final stations = filterStationsByCity(_city);
    final filters = <String>[
      'Semua',
      ...builtInStationCities,
      'Internasional',
    ];

    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            'Radio internet gratis: pilih kota untuk radio Indonesia '
            '(AAC/MP3, hemat data), atau Internasional untuk radio '
            'FLAC lossless. Kualitas tergantung stasiun: radio '
            'Indonesia itu kualitas biasa (bukan hi-res), FLAC '
            '16bit/44.1kHz itu lossless kualitas CD (bukan hi-res), '
            'sedangkan stasiun hi-res menyiarkan 24bit. Streaming '
            'FLAC memakai data cukup besar (sekitar 0,5–2 GB per '
            'jam), utamakan Wi-Fi.',
            style: TextStyle(color: context.palette.textSecondary, height: 1.5),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: filters.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final city = filters[index];
              return ChoiceChip(
                label: Text(city),
                selected: _city == city,
                onSelected: (_) => _selectCity(city),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        ...List<Widget>.generate(stations.length, (index) {
          final station = stations[index];
          return _StationTile(
            station: station,
            isCurrent: station.url == currentId,
            onTap: () => _playStations(context, stations, index),
          );
        }),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _CustomUrlTab extends StatelessWidget {
  const _CustomUrlTab();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PlayerController>();
    final stations = controller.customStations;
    final currentId = controller.currentEntry?.id;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: context.palette.accent,
        foregroundColor: const Color(0xFF04263B),
        icon: const Icon(Icons.add),
        label: const Text('Tambah URL'),
        onPressed: () => _showAddDialog(context),
      ),
      body: stations.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Text(
                  'Belum ada URL stream sendiri.\n\n'
                  'Tambahkan URL stream FLAC dari server atau radio '
                  'favorit kamu, mis. stream dari Navidrome/Jellyfin '
                  'atau radio internet lain. Ini jalur utama hi-res '
                  'bila stasiun bawaan terbatas.\n\n'
                  'Catatan: URL https selalu bisa; http hanya '
                  'diizinkan Android ke 127.0.0.1/localhost/'
                  '10.0.2.2 di aplikasi ini (http ke IP LAN '
                  '192.168.x.x dibatasi Android).',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    height: 1.6,
                  ),
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 88),
              itemCount: stations.length,
              itemBuilder: (context, index) {
                final station = stations[index];
                return _StationTile(
                  station: station,
                  isCurrent: station.url == currentId,
                  onTap: () => _playStations(context, stations, index),
                  onDelete: () async {
                    await controller.removeCustomStation(station);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('${station.name} dihapus.'),
                        ),
                      );
                    }
                  },
                );
              },
            ),
    );
  }

  Future<void> _showAddDialog(BuildContext context) async {
    final nameController = TextEditingController();
    final urlController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final added = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: context.palette.surface,
          title: Text(
            'Tambah URL Stream',
            style: TextStyle(color: context.palette.textPrimary),
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  style: TextStyle(color: context.palette.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'Nama',
                    hintText: 'Radio Favorit Saya',
                  ),
                  validator: (value) => (value == null || value.trim().isEmpty)
                      ? 'Nama tidak boleh kosong'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: urlController,
                  keyboardType: TextInputType.url,
                  style: TextStyle(color: context.palette.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'URL stream (http/https)',
                    hintText: 'https://contoh.com/stream.flac',
                  ),
                  validator: (value) {
                    final uri = Uri.tryParse((value ?? '').trim());
                    if (uri == null ||
                        (uri.scheme != 'http' && uri.scheme != 'https') ||
                        uri.host.isEmpty) {
                      return 'URL harus diawali http:// atau https:// '
                          'dan valid';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.of(dialogContext).pop(true);
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );

    if (added == true && context.mounted) {
      await context.read<PlayerController>().addCustomStation(
            StreamStation(
              name: nameController.text.trim(),
              url: urlController.text.trim(),
              qualityLabel: _customUrlQualityLabel(urlController.text.trim()),
              genre: 'URL buatan kamu',
              isCustom: true,
            ),
          );
    }
    nameController.dispose();
    urlController.dispose();
  }
}

class _ServerTab extends StatefulWidget {
  const _ServerTab();

  @override
  State<_ServerTab> createState() => _ServerTabState();
}

class _ServerTabState extends State<_ServerTab> {
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  ServerType _type = ServerType.subsonic;
  bool _prefilled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_prefilled) {
      final server = context.read<ServerController>();
      _type = server.savedType;
      _urlController.text = server.savedUrl;
      _usernameController.text = server.savedUsername;
      _prefilled = true;
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final server = context.watch<ServerController>();
    final player = context.watch<PlayerController>();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Opsional — untuk yang punya server di rumah. Navidrome/'
          'Jellyfin bukan akun/layanan publik, melainkan software '
          'server gratis yang dipasang sendiri. Form ini dan '
          'Pengaturan > Jellyfin memakai koneksi yang sama. '
          'Kalau kamu cuma punya HP, abaikan tab ini: '
          'lagu lokal, radio FLAC, dan import Spotify tetap jalan '
          'tanpa server.\n\n'
          'Catatan http (cleartext): Android hanya mengizinkan '
          'http ke 127.0.0.1, localhost, dan 10.0.2.2 di aplikasi '
          'ini; konfigurasi jaringan Android tidak mendukung '
          'rentang IP (CIDR), jadi http ke IP LAN '
          '192.168.x.x / 10.x.x.x tidak bisa diizinkan secara '
          'umum. Sarankan server di HP yang sama '
          '(http://127.0.0.1:8096), HTTPS reverse proxy, atau VPN.',
          style: TextStyle(color: context.palette.textSecondary, height: 1.5),
        ),
        const SizedBox(height: 16),
        SegmentedButton<ServerType>(
          segments: const <ButtonSegment<ServerType>>[
            ButtonSegment(
              value: ServerType.subsonic,
              label: Text('Navidrome'),
              icon: Icon(Icons.dns_outlined),
            ),
            ButtonSegment(
              value: ServerType.jellyfin,
              label: Text('Jellyfin'),
              icon: Icon(Icons.movie_outlined),
            ),
          ],
          selected: <ServerType>{_type},
          onSelectionChanged: (selection) {
            if (selection.isNotEmpty) {
              setState(() => _type = selection.first);
            }
          },
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _urlController,
          keyboardType: TextInputType.url,
          style: TextStyle(color: context.palette.textPrimary),
          decoration: InputDecoration(
            labelText: 'URL server',
            hintText: _type == ServerType.jellyfin
                ? JellyfinService.defaultServerUrl
                : 'http://127.0.0.1:4533',
            prefixIcon: Icon(Icons.link, color: context.palette.accent),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _usernameController,
          style: TextStyle(color: context.palette.textPrimary),
          decoration: InputDecoration(
            labelText: 'Username',
            prefixIcon:
                Icon(Icons.person_outline, color: context.palette.accent),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _passwordController,
          obscureText: true,
          style: TextStyle(color: context.palette.textPrimary),
          decoration: InputDecoration(
            labelText: 'Password',
            prefixIcon: Icon(Icons.lock_outline, color: context.palette.accent),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: server.busy
                    ? null
                    : () async {
                        final ok = await server.connect(
                          type: _type,
                          url: _urlController.text,
                          username: _usernameController.text,
                          password: _passwordController.text,
                        );
                        if (ok) _passwordController.clear();
                      },
                icon: server.busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.link),
                label: const Text('Tes & Hubungkan'),
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton(
              onPressed: server.busy
                  ? null
                  : () {
                      // Jellyfin + password terisi: login percobaan
                      // tanpa menyimpan. Selain itu tes koneksi
                      // tersimpan.
                      if (_type == ServerType.jellyfin &&
                          _passwordController.text.isNotEmpty) {
                        server.testJellyfinLogin(
                          url: _urlController.text,
                          username: _usernameController.text,
                          password: _passwordController.text,
                        );
                      } else {
                        server.testConnection();
                      }
                    },
              child: const Text('Tes Koneksi'),
            ),
            if (server.connected) ...[
              const SizedBox(width: 10),
              CircleButton(
                icon: Icons.link_off,
                tooltip: 'Putuskan',
                size: 46,
                iconSize: 20,
                onPressed: server.disconnect,
              ),
            ],
          ],
        ),
        if (server.error != null) ...[
          const SizedBox(height: 12),
          Text(
            server.error!,
            style: const TextStyle(color: Color(0xFFFF8A80), height: 1.45),
          ),
        ],
        if (server.status != null) ...[
          const SizedBox(height: 12),
          Text(
            server.status!,
            style: TextStyle(color: context.palette.accent, height: 1.45),
          ),
        ],
        const SizedBox(height: 22),
        Divider(color: context.palette.surfaceLight),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                style: TextStyle(color: context.palette.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Cari lagu di server kamu…',
                  prefixIcon: Icon(Icons.search, color: context.palette.accent),
                ),
                onSubmitted: (q) => server.search(q),
              ),
            ),
            const SizedBox(width: 10),
            CircleButton(
              icon: Icons.search,
              tooltip: 'Cari',
              size: 52,
              onPressed: server.searching
                  ? null
                  : () => server.search(_searchController.text),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (server.searching)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: CircularProgressIndicator(color: context.palette.accent),
            ),
          )
        else if (server.results.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text(
              'Hasil pencarian katalog server kamu akan muncul di sini. '
              'Kosongkan kata kunci lalu tekan cari untuk melihat lagu '
              'dari server.',
              style:
                  TextStyle(color: context.palette.textSecondary, height: 1.5),
            ),
          )
        else
          ...List<Widget>.generate(server.results.length, (index) {
            final song = server.results[index];
            final isCurrent = player.currentEntry?.id == 'server:${song.id}';
            return ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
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
                      ? context.palette.accent
                      : context.palette.textPrimary,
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
                    style: TextStyle(color: context.palette.textSecondary),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      QualityBadge(
                        label: song.sourceName ??
                            (server.connectedType == ServerType.jellyfin
                                ? 'Jellyfin'
                                : 'Navidrome'),
                      ),
                      QualityBadge(label: song.qualityLabel),
                      if (song.channels != null)
                        QualityBadge(label: '${song.channels} channel'),
                    ],
                  ),
                ],
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isCurrent)
                    Icon(Icons.graphic_eq, color: context.palette.accent),
                  IconButton(
                    tooltip: 'Download untuk offline',
                    icon: Icon(
                      Icons.download,
                      color: context.palette.accent,
                    ),
                    onPressed: () async {
                      final uri = server.streamUriFor(song);
                      if (uri == null) return;
                      final downloads = context.read<DownloadController>();
                      final ok = await downloads.downloadServerSong(
                        song: song,
                        streamUri: uri,
                        serverLabel: server.connectedType == ServerType.jellyfin
                            ? 'Jellyfin'
                            : 'Navidrome',
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? 'Terunduh. Lihat di Playlist > Downloads.'
                                  : (downloads.error ?? 'Download gagal.'),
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
        const ServerPlaylistsSection(),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// Label kualitas URL sendiri dari ekstensi file-nya, apa adanya.
String _customUrlQualityLabel(String url) {
  final quality = classifyStreamQuality(url: url);
  return switch (quality) {
    StreamQualityClass.hiResLossless ||
    StreamQualityClass.losslessCd ||
    StreamQualityClass.lossless =>
      'Lossless (dari URL)',
    StreamQualityClass.lossy => 'Bukan lossless (dari URL)',
    StreamQualityClass.unknown =>
      'Stream Sendiri • kualitas tidak terverifikasi',
  };
}
