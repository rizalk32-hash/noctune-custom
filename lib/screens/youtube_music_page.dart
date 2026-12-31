import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/imported_playlist.dart';
import '../services/playlist_matcher.dart';
import '../services/youtube_service.dart';
import '../state/download_controller.dart';
import '../state/player_controller.dart';
import '../state/server_controller.dart';
import '../state/settings_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/mini_player.dart';
import '../widgets/song_tile.dart';
import '../models/queue_entry.dart';
import 'now_playing_page.dart';

/// YouTube Music (legal): pencarian metadata via Data API v3 dengan
/// API key milik user, hasil video diputar di player embed resmi
/// YouTube di dalam Noctune (channel/playlist dibuka di aplikasi
/// resmi), dan import playlist sebagai metadata yang dicocokkan ke
/// perpustakaan lokal.
class YouTubeMusicPage extends StatefulWidget {
  const YouTubeMusicPage({super.key, this.initialQuery});

  final String? initialQuery;

  @override
  State<YouTubeMusicPage> createState() => _YouTubeMusicPageState();
}

class _YouTubeMusicPageState extends State<YouTubeMusicPage> {
  static const MethodChannel _channel =
      MethodChannel('com.kunam.noctune/audio_fx');
  final YouTubeService _service = const YouTubeService();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _playlistController = TextEditingController();
  final TextEditingController _keyController = TextEditingController();

  bool _hasKey = false;
  bool _busy = false;
  String? _error;
  String? _status;
  List<YouTubeResult> _results = const <YouTubeResult>[];

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery != null) {
      _searchController.text = widget.initialQuery!;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final settings = context.read<SettingsController>();
      final has = await settings.hasYoutubeApiKey();
      if (!mounted) return;
      setState(() => _hasKey = has);
      if (has && _searchController.text.trim().isNotEmpty) {
        await _search();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _playlistController.dispose();
    _keyController.dispose();
    super.dispose();
  }

  Future<String?> _apiKey() =>
      context.read<SettingsController>().youtubeApiKey();

  Future<void> _search() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final key = await _apiKey();
      final results = await _service.search(query, key ?? '');
      if (!mounted) return;
      setState(() => _results = results);
    } on YouTubeException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Pencarian gagal: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openResult(YouTubeResult result) async {
    if (result.kind == 'video') {
      // Antrean terpadu: semua hasil video masuk antrean yang sama
      // dengan lokal/Jellyfin, diputar di Now Playing yang sama
      // (player embed resmi di posisi cover).
      final videos = _results.where((r) => r.kind == 'video').toList();
      final start = videos.indexWhere((r) => r.id == result.id);
      await context.read<PlayerController>().playEntries(
            videos
                .map(
                  (r) => QueueEntry.youtube(
                    videoId: r.id,
                    title: r.title,
                    artist: r.channelTitle,
                    thumbnailUri: r.thumbnailUrl == null
                        ? null
                        : Uri.tryParse(r.thumbnailUrl!),
                  ),
                )
                .toList(),
            start < 0 ? 0 : start,
          );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const NowPlayingPage()),
      );
      return;
    }
    try {
      await _channel.invokeMethod<void>(
        'openUrl',
        <String, dynamic>{'url': result.officialUrl},
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Tidak bisa membuka pemutar resmi: $e\n'
              '${result.officialUrl}',
            ),
          ),
        );
      }
    }
  }

  Future<void> _importPlaylist() async {
    final playlistId = YouTubeService.parsePlaylistId(_playlistController.text);
    if (playlistId == null) {
      setState(() {
        _error = 'URL playlist tidak dikenali. Tempel URL playlist '
            'YouTube/YouTube Music yang mengandung list=...';
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _status = 'Mengambil metadata playlist…';
    });
    try {
      final key = await _apiKey();
      final title = await _service.fetchPlaylistTitle(playlistId, key ?? '');
      final tracks = await _service.fetchPlaylistTracks(playlistId, key ?? '');
      if (!mounted) return;
      if (tracks.isEmpty) {
        setState(() {
          _status = null;
          _error = 'Playlist kosong atau tidak bisa dibaca '
              '(playlist privat tidak bisa diimpor).';
        });
        return;
      }
      final player = context.read<PlayerController>();
      final downloads = context.read<DownloadController>();
      final server = context.read<ServerController>();
      setState(() => _status = 'Mencocokkan ${tracks.length} lagu ke '
          'perpustakaan lokalmu…');
      final result = await const PlaylistMatcher().matchAll(
        tracks: tracks,
        localSongs: [...player.songs, ...downloads.asSongItems],
        searchServer: server.connected ? server.searchSongsRaw : null,
        serverType: server.connectedType?.name ?? 'subsonic',
        serverEntry: (song) => server.entryFor(song)!,
      );
      await player.saveImportedPlaylist(
        SavedImportedPlaylist(
          id: 'youtube:$playlistId',
          name: title,
          createdAtMs: DateTime.now().millisecondsSinceEpoch,
          entries: result.matched.map((m) => m.saved).toList(),
          missing: result.missing,
          tracks: tracks,
        ),
      );
      if (!mounted) return;
      setState(() {
        _status = 'Import selesai: ${result.matched.length} lagu di '
            'Noctune, ${result.missing.length} via YouTube Music. '
            'Playlist utuh tersimpan di Koleksi > Playlist dan Mix.';
      });
    } on YouTubeException catch (e) {
      if (mounted) {
        setState(() {
          _status = null;
          _error = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _status = null;
          _error = 'Import gagal: $e';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      appBar: AppBar(title: const Text('YouTube Music')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Card(
                  color: palette.cardAlt,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      'Pencarian memakai YouTube Data API v3 dengan '
                      'API key milikmu sendiri. Lagu/video diputar '
                      'di player embed resmi YouTube di dalam '
                      'Noctune selama layarnya terbuka (berhenti '
                      'saat keluar layar/kunci HP, tanpa background '
                      'playback); channel/playlist dibuka di '
                      'aplikasi resmi. Kualitas dan iklan mengikuti '
                      'akun/layanan YouTube kamu — bukan FLAC dari '
                      'Noctune. Noctune tidak mengunduh atau '
                      'mengekstrak audio YouTube.',
                      style: TextStyle(
                        color: palette.textSecondary,
                        height: 1.5,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (!_hasKey) ...[
                  Text(
                    'API key belum diisi',
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Cara membuat API key gratis:\n'
                    '1. Buka console.cloud.google.com dan buat proyek.\n'
                    '2. Aktifkan "YouTube Data API v3".\n'
                    '3. Buat kredensial "API key".\n'
                    '4. Tempel key-nya di kolom bawah ini.\n\n'
                    'Key tersimpan di penyimpanan aman HP ini dan '
                    'hanya dipakai untuk pencarian/metadata.',
                    style: TextStyle(
                      color: palette.textSecondary,
                      height: 1.55,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _keyController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'API key YouTube Data API v3',
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.accent,
                      foregroundColor: palette.onAccent,
                    ),
                    onPressed: () async {
                      await context
                          .read<SettingsController>()
                          .saveYoutubeApiKey(_keyController.text);
                      if (!mounted) return;
                      setState(() => _hasKey = true);
                    },
                    child: const Text('Simpan API Key'),
                  ),
                ] else ...[
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => _search(),
                          decoration: const InputDecoration(
                            hintText: 'Cari di YouTube Music',
                            prefixIcon: Icon(Icons.search),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.accent,
                          foregroundColor: palette.onAccent,
                        ),
                        onPressed: _busy ? null : _search,
                        child: const Text('Cari'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Import playlist YouTube Music',
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Metadata playlist dicocokkan ke lagu lokal/'
                    'server pribadi milikmu, seperti import Spotify.',
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _playlistController,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'URL playlist',
                      hintText: 'https://music.youtube.com/playlist?list=…',
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _importPlaylist,
                    icon: const Icon(Icons.playlist_add),
                    label: const Text('Import Playlist'),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () async {
                        await context
                            .read<SettingsController>()
                            .saveYoutubeApiKey('');
                        if (!mounted) return;
                        setState(() {
                          _hasKey = false;
                          _results = const <YouTubeResult>[];
                        });
                      },
                      child: const Text('Hapus API key'),
                    ),
                  ),
                ],
                if (_busy) ...[
                  const SizedBox(height: 18),
                  const Center(child: CircularProgressIndicator()),
                ],
                if (_status != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    _status!,
                    style: TextStyle(color: palette.accent, height: 1.5),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: Color(0xFFFF8A80),
                      height: 1.5,
                    ),
                  ),
                ],
                if (_results.isNotEmpty) ...[
                  const SectionTitle(title: 'Hasil YouTube Music'),
                  for (final result in _results)
                    ListTile(
                      leading: result.thumbnailUrl == null
                          ? Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: palette.card,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.play_circle_outline,
                                color: palette.accent,
                              ),
                            )
                          : ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(
                                result.thumbnailUrl!,
                                width: 56,
                                height: 56,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stack) =>
                                    Container(
                                  width: 56,
                                  height: 56,
                                  color: palette.card,
                                  child: Icon(
                                    Icons.play_circle_outline,
                                    color: palette.accent,
                                  ),
                                ),
                              ),
                            ),
                      title: Text(
                        result.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${switch (result.kind) {
                          'channel' => 'Artis/Channel',
                          'playlist' => 'Playlist',
                          _ => 'Lagu/Video',
                        }} • ${result.channelTitle}\n'
                        '${result.kind == 'video' ? 'Sumber: YouTube Music — ketuk untuk putar di player embed resmi Noctune' : 'Sumber: YouTube Music — ketuk untuk membuka aplikasi resmi'}',
                        maxLines: 3,
                      ),
                      isThreeLine: true,
                      trailing: Icon(
                        result.kind == 'video'
                            ? Icons.play_circle_outline
                            : Icons.open_in_new,
                      ),
                      onTap: () => _openResult(result),
                    ),
                ],
              ],
            ),
          ),
          const MiniPlayer(),
        ],
      ),
    );
  }
}
