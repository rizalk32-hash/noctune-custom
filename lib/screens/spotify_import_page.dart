import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';

import '../models/imported_playlist.dart';
import '../models/song_item.dart';
import '../services/music_server_service.dart';
import '../services/playlist_matcher.dart';
import '../services/spotify_import_service.dart';
import '../state/download_controller.dart';
import '../state/player_controller.dart';
import '../state/server_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/artwork_image.dart';
import '../widgets/mini_player.dart';
import '../widgets/quality_badge.dart';
import 'now_playing_page.dart';
import '../models/queue_entry.dart';

/// Import daftar lagu playlist Spotify (metadata saja), lalu cocokkan
/// ke perpustakaan user sendiri: lagu lokal di HP dan, bila terhubung,
/// server pribadi Navidrome/Jellyfin. Tanpa server pun tetap berfungsi
/// penuh dengan lagu lokal.
///
/// Audio Spotify tidak pernah diambil: kualitas FLAC hi-res hanya
/// didapat bila file di HP/server user memang hi-res.
class SpotifyImportPage extends StatefulWidget {
  const SpotifyImportPage({super.key});

  @override
  State<SpotifyImportPage> createState() => _SpotifyImportPageState();
}

class _SpotifyImportPageState extends State<SpotifyImportPage> {
  static const String _kClientId = 'spotify_client_id';
  static const String _kClientSecret = 'spotify_client_secret';

  final SpotifyImportService _service = SpotifyImportService();
  final PlaylistMatcher _matcher = const PlaylistMatcher();
  final FlutterSecureStorage _secure = const FlutterSecureStorage();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _pasteController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _clientIdController = TextEditingController();
  final TextEditingController _clientSecretController = TextEditingController();

  bool _busy = false;
  String? _error;
  String? _progress;
  String _playlistName = '';
  MatchResult? _result;
  List<ImportedTrack> _resultTracks = const <ImportedTrack>[];
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _loadCredentials();
  }

  Future<void> _loadCredentials() async {
    final id = await _secure.read(key: _kClientId);
    final secret = await _secure.read(key: _kClientSecret);
    if (!mounted) return;
    if (id != null) _clientIdController.text = id;
    if (secret != null) _clientSecretController.text = secret;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _pasteController.dispose();
    _urlController.dispose();
    _clientIdController.dispose();
    _clientSecretController.dispose();
    super.dispose();
  }

  Future<void> _runImport(
    Future<SpotifyPlaylistData> Function() loader,
  ) async {
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
      _saved = false;
      _progress = 'Membaca daftar lagu playlist...';
    });
    try {
      final data = await loader();
      if (!mounted) return;
      final player = context.read<PlayerController>();
      final downloads = context.read<DownloadController>();
      final server = context.read<ServerController>();
      final name = _nameController.text.trim().isNotEmpty
          ? _nameController.text.trim()
          : data.name;

      setState(() {
        _playlistName = name;
        _resultTracks = data.tracks;
        _progress = 'Mencocokkan 0/${data.tracks.length} lagu ke '
            '${server.connected ? 'lagu lokal + server kamu' : 'lagu lokal di HP'}...';
      });

      final result = await _matcher.matchAll(
        tracks: data.tracks,
        localSongs: <SongItem>[...player.songs, ...downloads.asSongItems],
        searchServer: server.connected ? server.searchSongsRaw : null,
        serverType: server.connectedType?.name ?? 'subsonic',
        serverEntry: server.connected ? (song) => server.entryFor(song)! : null,
        onProgress: (done, total) {
          if (mounted) {
            setState(() => _progress = 'Mencocokkan $done/$total lagu...');
          }
        },
      );
      if (!mounted) return;
      setState(() {
        _result = result;
        _progress = null;
      });
    } on SpotifyImportException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Import gagal: $e');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = null;
        });
      }
    }
  }

  Future<void> _importFromFile() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const <String>['csv', 'json', 'txt'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;
    final file = picked.files.first;
    final bytes = file.bytes;
    if (bytes == null) {
      setState(() => _error = 'File tidak bisa dibaca.');
      return;
    }
    final text = utf8.decode(bytes, allowMalformed: true);
    final fallbackName = file.name.replaceAll(
      RegExp(r'\.(csv|json|txt)$', caseSensitive: false),
      '',
    );
    await _runImport(() async {
      return SpotifyPlaylistData(
        name: fallbackName.isEmpty ? 'Playlist Impor' : fallbackName,
        tracks: _service.parseAuto(text),
      );
    });
  }

  Future<void> _importFromPaste() async {
    final text = _pasteController.text;
    if (text.trim().isEmpty) {
      setState(() => _error = 'Tempel dulu isi CSV/JSON playlist-nya.');
      return;
    }
    await _runImport(() async {
      return SpotifyPlaylistData(
        name: 'Playlist Impor',
        tracks: _service.parseAuto(text),
      );
    });
  }

  Future<void> _importFromUrl() async {
    final clientId = _clientIdController.text.trim();
    final clientSecret = _clientSecretController.text.trim();
    if (clientId.isNotEmpty && clientSecret.isNotEmpty) {
      // Jalur lanjutan opsional: Web API dengan kredensial milik user.
      await _secure.write(key: _kClientId, value: clientId);
      await _secure.write(key: _kClientSecret, value: clientSecret);
      await _runImport(() {
        return _service.fetchPlaylist(
          urlOrId: _urlController.text,
          clientId: clientId,
          clientSecret: clientSecret,
        );
      });
      return;
    }
    // Jalur utama: halaman embed publik, tanpa Client ID/Secret.
    await _runImport(() => _service.fetchPublicPlaylist(_urlController.text));
  }

  Future<void> _playMatched(int index, {bool playAll = false}) async {
    final result = _result;
    if (result == null || result.matched.isEmpty) return;
    final player = context.read<PlayerController>();
    await player.playEntries(
      result.matched.map((m) => m.entry).toList(),
      index,
    );
    if (!mounted) return;
    if (playAll && result.missing.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${result.missing.length} lagu via YouTube Music tidak '
            'ikut antrean ini — ketuk lagunya untuk player embed '
            'resmi.',
          ),
        ),
      );
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const NowPlayingPage()),
    );
  }

  Future<void> _savePlaylist() async {
    final result = _result;
    if (result == null) return;
    final player = context.read<PlayerController>();
    await player.saveImportedPlaylist(
      SavedImportedPlaylist(
        id: 'import-${DateTime.now().millisecondsSinceEpoch}',
        name: _playlistName.isEmpty ? 'Playlist Impor' : _playlistName,
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
        entries: result.matched.map((m) => m.saved).toList(),
        missing: result.missing,
        tracks: _resultTracks,
      ),
    );
    if (mounted) {
      setState(() => _saved = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Playlist tersimpan di Koleksi > Playlist dan Mix.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final server = context.watch<ServerController>();
    final result = _result;

    return Scaffold(
      appBar: AppBar(title: const Text('Import Playlist Spotify')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Text(
                  'Yang diimpor hanya daftar lagunya (judul, artis, album) '
                  'dan playlist-nya tetap utuh sesuai urutan aslinya. '
                  'Lagu yang ketemu di file lokal/unduhan/server pribadi '
                  'kamu diputar di Noctune dalam format aslinya — MP3 '
                  'tidak apa-apa, FLAC diutamakan bila ada pilihan. '
                  'Lagu yang tidak ketemu bisa dibuka lewat YouTube '
                  'Music resmi (kualitas mengikuti layanan YouTube, '
                  'bukan FLAC Noctune).',
                  style: TextStyle(
                      color: context.palette.textSecondary, height: 1.4),
                ),
                const SizedBox(height: 8),
                Text(
                  server.connected
                      ? 'Server terhubung: lagu juga dicari di '
                          '${server.connectedType?.label ?? 'server kamu'}.'
                      : 'Belum ada server terhubung — tidak apa-apa, '
                          'pencocokan tetap jalan ke lagu lokal saja.',
                  style: TextStyle(color: context.palette.accent),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nama playlist (opsional)',
                    hintText: 'Kosongkan untuk memakai nama aslinya',
                  ),
                ),
                const SizedBox(height: 20),
                _sectionTitle('Cara 1 — File CSV / JSON ekspor playlist'),
                Text(
                  'Ekspor playlist Spotify kamu ke CSV, mis. lewat '
                  'Exportify (exportify.net), lalu pilih file-nya di sini.',
                  style: TextStyle(color: context.palette.textSecondary),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: _busy ? null : _importFromFile,
                  icon: const Icon(Icons.upload_file),
                  label: const Text('Pilih File CSV / JSON'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _pasteController,
                  minLines: 3,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: 'Atau tempel isi CSV / JSON di sini',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _busy ? null : _importFromPaste,
                  child: const Text('Import dari Teks'),
                ),
                const SizedBox(height: 24),
                _sectionTitle('Cara 2 — URL playlist publik Spotify'),
                Text(
                  'Cukup tempel URL playlist publiknya — tidak perlu '
                  'Client ID/Secret dan tidak perlu Premium. Daftar '
                  'lagu dibaca dari halaman embed publik Spotify; '
                  'halaman itu bisa berubah/dibatasi Spotify dan '
                  'isinya bisa tidak selengkap CSV. Cara paling '
                  'lengkap tetap Cara 1 (CSV Exportify).',
                  style: TextStyle(color: context.palette.textSecondary),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _urlController,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'URL playlist Spotify',
                    hintText: 'https://open.spotify.com/playlist/...',
                  ),
                ),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text(
                    'Lanjutan (opsional): Client ID & Secret sendiri',
                  ),
                  subtitle: const Text(
                    'Kosongkan saja. Bila keduanya diisi, import '
                    'memakai Spotify Web API milikmu (bisa kena '
                    '403 tanpa Premium).',
                  ),
                  children: [
                    TextField(
                      controller: _clientIdController,
                      decoration: const InputDecoration(labelText: 'Client ID'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _clientSecretController,
                      obscureText: true,
                      decoration:
                          const InputDecoration(labelText: 'Client Secret'),
                    ),
                    const SizedBox(height: 4),
                  ],
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: _busy ? null : _importFromUrl,
                  icon: const Icon(Icons.link),
                  label: const Text('Import dari URL'),
                ),
                if (_busy) ...[
                  const SizedBox(height: 20),
                  LinearProgressIndicator(color: context.palette.accent),
                  if (_progress != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _progress!,
                      style: TextStyle(color: context.palette.textSecondary),
                    ),
                  ],
                ],
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                ],
                if (result != null) ...[
                  const SizedBox(height: 24),
                  _sectionTitle(
                    '$_playlistName — ${result.matched.length} '
                    'lagu di Noctune, ${result.missing.length} '
                    'via YouTube Music (total '
                    '${result.matched.length + result.missing.length})',
                  ),
                  if (result.matched.isNotEmpty) ...[
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => _playMatched(0, playAll: true),
                            icon: const Icon(Icons.play_arrow),
                            label: const Text('Putar di Noctune'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _saved ? null : _savePlaylist,
                            icon: Icon(
                              _saved ? Icons.check : Icons.bookmark_add,
                            ),
                            label: Text(
                              _saved ? 'Tersimpan' : 'Simpan Playlist',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...List<Widget>.generate(result.matched.length, (i) {
                      final match = result.matched[i];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        onTap: () => _playMatched(i),
                        leading: ArtworkImage(
                          localSongId: match.entry.localSongId,
                          contentUri: match.entry.artworkContentUri,
                          artUri: match.entry.artUri,
                          size: 48,
                        ),
                        title: Text(
                          match.entry.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.palette.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '${match.entry.artist} • ${match.sourceLabel}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.palette.textSecondary,
                          ),
                        ),
                        trailing: QualityBadge(label: match.qualityLabel),
                      );
                    }),
                  ] else
                    Text(
                      'Belum ada lagu yang ketemu di '
                      'perpustakaan kamu. Playlist tetap bisa '
                      'disimpan utuh dan lagunya diputar di '
                      'player embed resmi YouTube di dalam '
                      'Noctune di bawah.',
                      style: TextStyle(color: context.palette.textSecondary),
                    ),
                  if (result.missing.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _sectionTitle(
                      'Via YouTube Music '
                      '(${result.missing.length})',
                    ),
                    Text(
                      'Lagu ini belum ada di perpustakaanmu. '
                      'Ketuk untuk memutarnya di player embed '
                      'resmi YouTube di dalam Noctune; videonya '
                      'dicarikan otomatis dari artis + judul '
                      'saat diputar (kuota API terpakai per '
                      'lagu, versinya bisa sedikit berbeda). '
                      'Bila nanti kamu punya file-nya (MP3 pun '
                      'boleh), import ulang agar diputar dari '
                      'file lokal.',
                      style: TextStyle(color: context.palette.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    ...result.missing.asMap().entries.map(
                          (entry) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            onTap: () async {
                              // Antrean terpadu di Now Playing yang sama.
                              await context
                                  .read<PlayerController>()
                                  .playEntries(
                                    result.missing
                                        .map(
                                          (t) => QueueEntry.youtube(
                                            videoId: t.youtubeVideoId,
                                            title: t.title,
                                            artist: t.artist,
                                            duration: t.durationMs == null
                                                ? null
                                                : Duration(
                                                    milliseconds: t.durationMs!,
                                                  ),
                                          ),
                                        )
                                        .toList(),
                                    entry.key,
                                  );
                              if (!context.mounted) return;
                              await Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const NowPlayingPage(),
                                ),
                              );
                            },
                            leading: Icon(
                              Icons.play_circle_outline,
                              color: context.palette.accent,
                            ),
                            title: Text(
                              entry.value.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.palette.textSecondary,
                              ),
                            ),
                            subtitle: Text(
                              entry.value.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.palette.textSecondary,
                              ),
                            ),
                            trailing: const QualityBadge(
                              label: 'YouTube Music',
                            ),
                          ),
                        ),
                    if (result.matched.isEmpty)
                      OutlinedButton.icon(
                        onPressed: _saved ? null : _savePlaylist,
                        icon: const Icon(Icons.bookmark_add),
                        label: const Text('Simpan Daftar Ini'),
                      ),
                  ],
                ],
              ],
            ),
          ),
          const MiniPlayer(),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          color: context.palette.accent,
          fontSize: 15,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
