import '../services/monochrome_service.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_strings.dart';
import '../l10n/strings_context.dart';
import '../models/scan_settings.dart';
import '../services/jellyfin_service.dart';
import '../state/audio_fx_controller.dart';
import '../state/download_controller.dart';
import '../state/player_controller.dart';
import '../state/server_controller.dart';
import '../state/settings_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/mini_player.dart';
import '../widgets/scan_folder_actions.dart';
import 'audio_fx_page.dart';
import 'spotify_import_page.dart';
import 'streaming_page.dart';
import 'youtube_music_page.dart';

/// Pengaturan v5: struktur & item sama seperti foto referensi user,
/// semuanya berfungsi nyata (bukan pajangan). Bagian akun Monochrome
/// diganti Koleksi lokal + Import Spotify (versi legal).
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final settings = context.watch<SettingsController>();
    final player = context.watch<PlayerController>();
    final downloads = context.watch<DownloadController>();
    final server = context.watch<ServerController>();
    final strings = context.strings;
    String tr(String key, [Map<String, Object?> params = const {}]) =>
        strings.t(key, params);

    Widget section(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 26, 16, 4),
          child: Text(
            title,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 10.5,
              letterSpacing: 1.6,
              fontWeight: FontWeight.w700,
            ),
          ),
        );

    Widget navTile(
      String title,
      String subtitle,
      VoidCallback onTap, {
      Widget? trailing,
    }) {
      return ListTile(
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: trailing ?? const Icon(Icons.chevron_right),
        onTap: onTap,
      );
    }

    Widget radioTile<T>(
      String title,
      String subtitle,
      T value,
      T group,
      ValueChanged<T> onChanged,
    ) {
      return RadioListTile<T>(
        title: Text(title),
        subtitle: Text(subtitle),
        value: value,
        // ignore: deprecated_member_use
        groupValue: group,
        // ignore: deprecated_member_use
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
        controlAffinity: ListTileControlAffinity.trailing,
      );
    }

    void open(Widget page) => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => page));

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(tr('settings')),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              children: [
                section(tr('mode_section')),
                radioTile<AppMode>(
                  tr('mode_local'),
                  tr('mode_local_sub'),
                  AppMode.local,
                  settings.appMode,
                  settings.setAppMode,
                ),
                radioTile<AppMode>(
                  tr('mode_server'),
                  tr('mode_server_sub'),
                  AppMode.server,
                  settings.appMode,
                  settings.setAppMode,
                ),
                const Divider(),
                section(tr('section_local_collection')),
                navTile(
                  tr('library_on_phone'),
                  tr('library_summary', <String, Object?>{
                    'songs': player.songs.length,
                    'albums': player.albums.length,
                    'artists': player.artists.length,
                  }),
                  () async {
                    await player.scan();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            tr('scan_done',
                                <String, Object?>{'n': player.songs.length}),
                          ),
                        ),
                      );
                    }
                  },
                ),
                navTile(
                  tr('scan_folders'),
                  tr('scan_folders_sub', <String, Object?>{
                    'mode': settings.scanSettings.usesFolders
                        ? tr('scan_mode_folders')
                        : tr('scan_mode_all'),
                    'n': settings.scanSettings.folders.length,
                    'filter': settings.scanSettings.filter.summary,
                  }),
                  () => open(const ScanFoldersPage()),
                ),
                navTile(
                  tr('import_spotify'),
                  tr('import_spotify_sub'),
                  () => open(const SpotifyImportPage()),
                ),
                const Divider(),
                section(tr('section_appearance')),
                navTile(
                  tr('appearance'),
                  'Jenis ${settings.themeStyle.label}, warna ${settings.palette.name}, ukuran teks',
                  () => open(const _AppearancePage()),
                ),
                navTile(
                  tr('language'),
                  settings.language.pickerLabel,
                  () => open(const LanguagePage()),
                ),
                const Divider(),
                section(tr('section_stream_quality')),
                radioTile<StreamQuality>(
                  'Lossless',
                  'FLAC, hingga 24-bit',
                  StreamQuality.lossless,
                  settings.streamQuality,
                  settings.setStreamQuality,
                ),
                radioTile<StreamQuality>(
                  'Tinggi',
                  'Terkompresi, sekitar 320 kbps',
                  StreamQuality.high,
                  settings.streamQuality,
                  settings.setStreamQuality,
                ),
                radioTile<StreamQuality>(
                  'Hemat data',
                  'Terkompresi, bitrate lebih rendah',
                  StreamQuality.saver,
                  settings.streamQuality,
                  settings.setStreamQuality,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Text(
                    'Berlaku untuk lagu yang kamu putar setelah diubah; '
                    'semua sumber tetap bisa diputar apa pun '
                    'kualitasnya. Label jujur: FLAC 16bit/44.1kHz adalah '
                    'lossless kualitas CD, bukan hi-res; hi-res hanya '
                    'di atas itu.',
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ),
                const Divider(),
                section(tr('section_playback')),
                SwitchListTile(
                  title: Text(tr('autoplay')),
                  subtitle: Text(tr('autoplay_sub')),
                  value: settings.autoplaySimilar,
                  onChanged: settings.setAutoplaySimilar,
                ),
                SwitchListTile(
                  title: Text(tr('like_album_songs')),
                  subtitle: const Text(
                    'Tambahkan setiap lagu ke Lagu Disukai saat kamu '
                    'menyimpan album',
                  ),
                  value: settings.likeAlbumSongs,
                  onChanged: settings.setLikeAlbumSongs,
                ),
                navTile(
                  'Kecepatan, crossfade & volume',
                  'Kecepatan pemutaran, tanpa jeda, crossfade, dan '
                      'ReplayGain',
                  () => open(const _PlaybackPage()),
                ),
                navTile(
                  'Halaman Beranda',
                  'Pilih yang tampil di Beranda',
                  () => open(const _HomeSectionsPage()),
                ),
                navTile(
                  'Efek audio',
                  'Equalizer, AutoEQ, mono, dan audio spasial',
                  () => open(const AudioFxPage()),
                ),
                navTile(
                  'Scrobbling',
                  'Last.fm, ListenBrainz, Libre.fm, dan lainnya',
                  () => open(const _ScrobblingPage()),
                ),
                SwitchListTile(
                  title: Text(tr('offline_mode')),
                  subtitle: Text(tr('offline_mode_sub')),
                  value: settings.offlineMode,
                  onChanged: settings.setOfflineMode,
                ),
                const Divider(),
                section(tr('section_downloads')),
                radioTile<DownloadQuality>(
                  'Sama dengan streaming',
                  'Saat ini ${_streamQualityLabel(settings.streamQuality)}',
                  DownloadQuality.sameAsStream,
                  settings.downloadQuality,
                  settings.setDownloadQuality,
                ),
                radioTile<DownloadQuality>(
                  'Lossless',
                  'FLAC, hingga 24-bit',
                  DownloadQuality.lossless,
                  settings.downloadQuality,
                  settings.setDownloadQuality,
                ),
                radioTile<DownloadQuality>(
                  'Tinggi',
                  'Terkompresi, sekitar 320 kbps',
                  DownloadQuality.high,
                  settings.downloadQuality,
                  settings.setDownloadQuality,
                ),
                radioTile<DownloadQuality>(
                  'Hemat data',
                  'Terkompresi, bitrate lebih rendah',
                  DownloadQuality.saver,
                  settings.downloadQuality,
                  settings.setDownloadQuality,
                ),
                SwitchListTile(
                  title: const Text('Unduh lagu yang disukai'),
                  subtitle: const Text(
                    'Simpan semua lagu yang disukai agar tersedia '
                    'offline (hanya dari sumber legal yang tersedia)',
                  ),
                  value: settings.downloadLiked,
                  onChanged: (v) async {
                    await settings.setDownloadLiked(v);
                    if (v && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Lagu disukai yang berasal dari server '
                            'pribadi/URL milikmu bisa diunduh dari '
                            'daftar lagunya. Lagu lokal sudah offline.',
                          ),
                        ),
                      );
                    }
                  },
                ),
                ListTile(
                  title: const Text('Lokasi unduhan'),
                  subtitle: FutureBuilder<String>(
                    future: downloads.downloadDirPath(),
                    builder: (context, snapshot) =>
                        Text(snapshot.data ?? 'Folder unduhan aplikasi'),
                  ),
                  trailing: TextButton(
                    onPressed: () => _pickDownloadDir(context),
                    child: const Text('Ubah'),
                  ),
                ),
                ListTile(
                  title: const Text('Hapus semua unduhan'),
                  subtitle: Text(
                    '${downloads.tracks.length} lagu • '
                    '${downloads.totalSizeLabel} terpakai',
                  ),
                  trailing: TextButton(
                    onPressed: downloads.tracks.isEmpty
                        ? null
                        : () => _confirmDeleteDownloads(context),
                    child: const Text(
                      'Hapus semua',
                      style: TextStyle(color: Color(0xFFFF8A80)),
                    ),
                  ),
                ),
                const Divider(),
                section(tr('section_storage')),
                const _CacheTile(),
                navTile(
                  tr('data'),
                  tr('data_sub'),
                  () => open(const _DataPage()),
                ),
                const Divider(),
                section(tr('section_advanced')),
                navTile(
                  tr('blocked_content'),
                  'Kelola artis, album, dan lagu yang diblokir',
                  () => open(const _BlockedPage()),
                ),
                navTile(
                  tr('personal_server'),
                  server.connected
                      ? 'Terhubung: ${server.savedUrl}'
                      : 'URL Navidrome/Jellyfin milikmu (opsional)',
                  () => open(const StreamingPage(initialTab: 1)),
                ),
                const Divider(),
                section('JELLYFIN'),
                const _JellyfinSettingsSection(),
          const SizedBox(height: 16),
          const _MonochromeSettingsSection(),
                const Divider(),
                section(tr('section_services')),
                navTile(
                  'YouTube Music',
                  'API key Data API v3 milikmu, pencarian, dan import '
                      'playlist (player embed resmi di Noctune)',
                  () => open(const YouTubeMusicPage()),
                ),
                SwitchListTile(
                  title: const Text('Lirik online (LRCLIB)'),
                  subtitle: const Text(
                    'Ambil lirik dari lrclib.net bila file .lrc lokal '
                    'tidak ada. Matikan untuk privasi/offline.',
                  ),
                  value: settings.onlineLyrics,
                  onChanged: settings.setOnlineLyrics,
                ),
                const Divider(),
                section(tr('section_about')),
                ListTile(
                  title: const Text('Noctune Music Player'),
                  subtitle: Text(tr('version_label')),
                ),
                ListTile(
                  title: Text(tr('quality_badge')),
                  subtitle: Text(tr('quality_badge_sub')),
                  trailing: Switch(
                    value: player.showQualityBadge,
                    onChanged: player.setShowQualityBadge,
                  ),
                ),
                const SizedBox(height: 28),
              ],
            ),
          ),
          const MiniPlayer(),
        ],
      ),
    );
  }

  String _streamQualityLabel(StreamQuality q) => switch (q) {
        StreamQuality.lossless => 'Lossless',
        StreamQuality.high => 'Tinggi',
        StreamQuality.saver => 'Hemat data',
      };

  Future<void> _pickDownloadDir(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final path = await FilePicker.platform.getDirectoryPath(
        dialogTitle: 'Pilih folder unduhan',
      );
      if (path == null) return;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('v5_download_dir', path);
      messenger.showSnackBar(
        SnackBar(content: Text('Lokasi unduhan diubah ke $path')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Folder tidak bisa dipilih di perangkat ini ($e). '
            'Unduhan tetap di folder aplikasi.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmDeleteDownloads(BuildContext context) async {
    final downloads = context.read<DownloadController>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus semua unduhan?'),
        content: Text(
          '${downloads.tracks.length} lagu (${downloads.totalSizeLabel}) '
          'akan dihapus dari HP ini. Tindakan ini tidak bisa dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus semua'),
          ),
        ],
      ),
    );
    if (confirmed == true) await downloads.deleteAll();
  }
}

/// Tampilan: jenis tema (bentuk) + 6 tema warna + ukuran teks.
class _AppearancePage extends StatelessWidget {
  const _AppearancePage();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final settings = context.watch<SettingsController>();
    return Scaffold(
      appBar: AppBar(title: const Text('Tampilan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Jenis tema',
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 10.5,
              letterSpacing: 1.6,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Mengubah bentuk dan tampilan aplikasi, bukan cuma '
            'warna. Tema pastel terang memakai palet bawaannya '
            'sendiri; tema warna di bawah berlaku untuk Kaca dan '
            'AMOLED Flat.',
            style: TextStyle(color: palette.textSecondary, height: 1.45),
          ),
          const SizedBox(height: 14),
          for (final style in NoctuneThemeStyle.values) ...[
            _ThemeStylePreview(
              style: style,
              selected: settings.themeStyle == style,
              onTap: () => settings.setThemeStyle(style),
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 8),
          SwitchListTile(
            title: const Text('Warna mengikuti sampul album'),
            subtitle: const Text(
              'Aksen, tombol play, seekbar, dan latar menyesuaikan '
              'warna sampul lagu yang sedang diputar. Tema pastel '
              'memakai versi soft-nya agar tetap nyaman di mata.',
            ),
            value: settings.albumColorTheme,
            onChanged: settings.setAlbumColorTheme,
            contentPadding: EdgeInsets.zero,
          ),
          const SizedBox(height: 16),
          Text(
            'Tema warna (Kaca & AMOLED)',
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 10.5,
              letterSpacing: 1.6,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 14,
            runSpacing: 14,
            children: [
              for (final theme in noctuneThemes)
                InkWell(
                  onTap: () => settings.setTheme(theme.id),
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    width: 96,
                    child: Column(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [theme.background, theme.accent],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            border: Border.all(
                              color: settings.themeId == theme.id
                                  ? palette.textPrimary
                                  : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                          child: settings.themeId == theme.id
                              ? Icon(Icons.check, color: theme.onAccent)
                              : null,
                        ),
                        const SizedBox(height: 7),
                        Text(
                          theme.name,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 28),
          Text(
            'Ukuran teks',
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 10.5,
              letterSpacing: 1.6,
              fontWeight: FontWeight.w700,
            ),
          ),
          for (final size in TextSizeChoice.values)
            RadioListTile<TextSizeChoice>(
              title: Text(switch (size) {
                TextSizeChoice.small => 'Kecil',
                TextSizeChoice.medium => 'Sedang',
                TextSizeChoice.large => 'Besar',
              }),
              value: size,
              // ignore: deprecated_member_use
              groupValue: settings.textSize,
              // ignore: deprecated_member_use
              onChanged: (v) {
                if (v != null) settings.setTextSize(v);
              },
              controlAffinity: ListTileControlAffinity.trailing,
            ),
          const SizedBox(height: 12),
          Text(
            'Contoh teks dengan ukuran terpilih. Jenis tema, tema warna, dan ukuran teks '
            'langsung berlaku ke seluruh aplikasi dan tersimpan.',
            style: TextStyle(color: palette.textSecondary, height: 1.5),
          ),
        ],
      ),
    );
  }
}

/// Kecepatan, crossfade & volume.
class _PlaybackPage extends StatelessWidget {
  const _PlaybackPage();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final settings = context.watch<SettingsController>();
    final player = context.watch<PlayerController>();
    return Scaffold(
      appBar: AppBar(title: const Text('Kecepatan, crossfade & volume')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            title: const Text('Kecepatan pemutaran'),
            subtitle: Text('${settings.playbackSpeed.toStringAsFixed(2)}x'),
          ),
          Slider(
            value: settings.playbackSpeed,
            min: 0.5,
            max: 2.0,
            divisions: 30,
            label: '${settings.playbackSpeed.toStringAsFixed(2)}x',
            onChanged: (v) async {
              await settings.setPlaybackSpeed(v);
              await player.setSpeed(v);
            },
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final speed in <double>[0.75, 1.0, 1.25, 1.5, 2.0])
                ChoiceChip(
                  label: Text('${speed}x'),
                  selected: settings.playbackSpeed == speed,
                  showCheckmark: false,
                  onSelected: (_) async {
                    await settings.setPlaybackSpeed(speed);
                    await player.setSpeed(speed);
                  },
                ),
            ],
          ),
          const SizedBox(height: 20),
          ListTile(
            title: const Text('Volume'),
            subtitle: Text('${(player.volume * 100).round()}%'),
          ),
          Slider(value: player.volume, onChanged: player.setVolume),
          const SizedBox(height: 20),
          ListTile(
            title: const Text('Crossfade'),
            subtitle: Text(
              settings.crossfadeSeconds == 0
                  ? 'Nonaktif'
                  : '${settings.crossfadeSeconds.toStringAsFixed(0)} detik '
                      '(tersimpan, belum diterapkan)',
            ),
          ),
          Slider(
            value: settings.crossfadeSeconds,
            min: 0,
            max: 12,
            divisions: 12,
            label: '${settings.crossfadeSeconds.toStringAsFixed(0)} dtk',
            onChanged: settings.setCrossfadeSeconds,
          ),
          Text(
            'Jujur soal crossfade: pemutar saat ini memakai satu '
            'player, jadi crossfade antar lagu belum bisa diterapkan '
            'tanpa memutus pemutaran background. Nilai di atas '
            'tersimpan untuk versi berikutnya dan belum mengubah '
            'suara. Pemutaran tanpa jeda (gapless) mengikuti '
            'kemampuan format file dan pemutar.',
            style: TextStyle(color: palette.textSecondary, height: 1.5),
          ),
          const SizedBox(height: 16),
          const ListTile(
            title: Text('ReplayGain'),
            subtitle: Text(
              'Belum aktif: metadata ReplayGain belum dibaca dari '
              'file lokal.',
            ),
            trailing: Switch(value: false, onChanged: null),
          ),
        ],
      ),
    );
  }
}

/// Pilih bagian yang tampil di Beranda.
class _HomeSectionsPage extends StatelessWidget {
  const _HomeSectionsPage();

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    return Scaffold(
      appBar: AppBar(title: const Text('Halaman Beranda')),
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('Grid album'),
            subtitle: const Text('Grid 2 kolom di atas Beranda'),
            value: settings.showGrid,
            onChanged: (v) => settings.setHomeSection(grid: v),
          ),
          SwitchListTile(
            title: const Text('Lanjutkan lagi'),
            subtitle: const Text('Riwayat putar, artis, dan playlist'),
            value: settings.showContinue,
            onChanged: (v) => settings.setHomeSection(continueSection: v),
          ),
          SwitchListTile(
            title: const Text('Lagu rekomendasi'),
            subtitle: const Text('Rekomendasi dari koleksi lokalmu'),
            value: settings.showRecommendations,
            onChanged: (v) => settings.setHomeSection(recommendations: v),
          ),
        ],
      ),
    );
  }
}

/// Scrobbling: ListenBrainz nyata dengan token user sendiri;
/// Last.fm dilabeli belum aktif (butuh API key + sesi).
class _ScrobblingPage extends StatefulWidget {
  const _ScrobblingPage();

  @override
  State<_ScrobblingPage> createState() => _ScrobblingPageState();
}

class _ScrobblingPageState extends State<_ScrobblingPage> {
  final _lbUser = TextEditingController();
  final _lbToken = TextEditingController();
  final _lastfmUser = TextEditingController();
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final settings = context.read<SettingsController>();
      _lbUser.text = settings.listenBrainzUser;
      _lastfmUser.text = settings.lastfmUser;
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _lbUser.dispose();
    _lbToken.dispose();
    _lastfmUser.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final settings = context.watch<SettingsController>();
    return Scaffold(
      appBar: AppBar(title: const Text('Scrobbling')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SwitchListTile(
            title: const Text('Aktifkan scrobbling'),
            subtitle: const Text('Kirim lagu yang diputar ke ListenBrainz'),
            value: settings.scrobbleEnabled,
            onChanged: settings.setScrobbleEnabled,
          ),
          const SizedBox(height: 12),
          Text(
            'ListenBrainz',
            style: TextStyle(
              color: palette.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _lbUser,
            decoration: const InputDecoration(
              labelText: 'Username ListenBrainz',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _lbToken,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Token ListenBrainz',
              hintText: 'Kosongkan bila tidak ingin mengubah token',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Token tersimpan di penyimpanan aman perangkat dan hanya '
            'dipakai untuk mengirim scrobble ke akunmu sendiri.',
            style: TextStyle(color: palette.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 22),
          Text(
            'Last.fm / Libre.fm',
            style: TextStyle(
              color: palette.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _lastfmUser,
            decoration: const InputDecoration(labelText: 'Username Last.fm'),
          ),
          const SizedBox(height: 8),
          Text(
            'Belum aktif: Last.fm membutuhkan API key dan sesi '
            'login resmi, jadi username di sini baru tersimpan dan '
            'belum mengirim scrobble.',
            style: TextStyle(color: palette.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: palette.accent,
              foregroundColor: palette.onAccent,
            ),
            onPressed: () async {
              await settings.saveScrobbleAccounts(
                listenBrainzUser: _lbUser.text,
                listenBrainzToken: _lbToken.text,
                lastfmUser: _lastfmUser.text,
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Akun scrobbling disimpan.')),
                );
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }
}

/// Konten diblokir.
class _BlockedPage extends StatelessWidget {
  const _BlockedPage();

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final blocked = settings.blockedKeys.toList()..sort();
    return Scaffold(
      appBar: AppBar(title: const Text('Konten diblokir')),
      body: blocked.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(36),
                child: Text(
                  'Belum ada konten diblokir.\n\nBlokir lagu/artis '
                  'dari menu ⋮ di daftar lagu. Lagu diblokir '
                  'disembunyikan dari Beranda, Cari, Koleksi, '
                  'rekomendasi, dan putar otomatis.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              children: [
                for (final key in blocked)
                  ListTile(
                    leading: const Icon(Icons.block),
                    title: Text(_blockedLabel(key)),
                    subtitle: Text(
                      key.startsWith('artist:') ? 'Artis' : 'Lagu',
                    ),
                    trailing: IconButton(
                      tooltip: 'Batalkan blokir',
                      icon: const Icon(Icons.close),
                      onPressed: () => settings.unblock(key),
                    ),
                  ),
              ],
            ),
    );
  }

  String _blockedLabel(String key) {
    if (key.startsWith('artist:')) return key.substring(7);
    if (key.startsWith('song:')) {
      final parts = key.substring(5).split('|');
      if (parts.length == 2) return '${parts[1]} — ${parts[0]}';
    }
    return key;
  }
}

/// Cache audio: ukuran nyata folder temp + hapus.
class _CacheTile extends StatefulWidget {
  const _CacheTile();

  @override
  State<_CacheTile> createState() => _CacheTileState();
}

class _CacheTileState extends State<_CacheTile> {
  int? _bytes;

  Future<int> _cacheBytes() async {
    try {
      final dir = await getTemporaryDirectory();
      var total = 0;
      await for (final entity in dir.list(recursive: true)) {
        if (entity is File) total += await entity.length();
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  @override
  void initState() {
    super.initState();
    _cacheBytes().then((v) {
      if (mounted) setState(() => _bytes = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final mb = (_bytes ?? 0) / (1024 * 1024);
    return ListTile(
      title: const Text('Cache audio'),
      subtitle: Text(
        _bytes == null ? 'Menghitung…' : '${mb.toStringAsFixed(1)} MB terpakai',
      ),
      trailing: TextButton(
        onPressed: () async {
          try {
            final dir = await getTemporaryDirectory();
            await for (final entity in dir.list()) {
              await entity.delete(recursive: true);
            }
          } catch (_) {}
          final v = await _cacheBytes();
          if (mounted) setState(() => _bytes = v);
        },
        child: const Text('Hapus'),
      ),
    );
  }
}

/// Data: ekspor/impor cadangan JSON.
class _DataPage extends StatelessWidget {
  const _DataPage();

  Future<void> _export(BuildContext context) async {
    final settings = context.read<SettingsController>();
    final player = context.read<PlayerController>();
    final fx = context.read<AudioFxController>();
    final messenger = ScaffoldMessenger.of(context);
    // Cadangan tidak pernah berisi token/API key/password.
    final data = <String, dynamic>{
      'app': 'Noctune Music Player',
      'version': 7,
      'settings': settings.exportJson(),
      'favoriteSongIds': player.favoriteIds,
      'importedPlaylists':
          player.importedPlaylists.map((p) => p.toJson()).toList(),
      'customStations': player.customStations.map((s) => s.toJson()).toList(),
      'equalizer': fx.exportJson(),
    };
    final bytes = Uint8List.fromList(
      utf8.encode(const JsonEncoder.withIndent('  ').convert(data)),
    );
    try {
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Simpan cadangan Noctune',
        fileName: 'noctune_backup.json',
        bytes: bytes,
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            path == null ? 'Ekspor dibatalkan.' : 'Cadangan tersimpan: $path',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Ekspor gagal: $e')));
    }
  }

  Future<void> _import(BuildContext context) async {
    final settings = context.read<SettingsController>();
    final player = context.read<PlayerController>();
    final fx = context.read<AudioFxController>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
        withData: true,
      );
      final file = result?.files.firstOrNull;
      if (file == null) return;
      final bytes = file.bytes ??
          (file.path == null ? null : await File(file.path!).readAsBytes());
      if (bytes == null) throw const FormatException('File kosong');
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Format cadangan tidak dikenal');
      }
      final settingsJson = decoded['settings'];
      if (settingsJson is Map<String, dynamic>) {
        await settings.importJson(settingsJson);
      }
      // Pengaturan scan/bahasa sudah diterapkan lewat
      // settings.importJson di atas; pindai ulang agar folder/
      // filter dari cadangan langsung berlaku.
      await player.scan();
      // Favorit, playlist impor, dan stasiun custom digabung dengan
      // data yang ada lalu disimpan persisten. Field yang hilang/
      // rusak (termasuk cadangan lama tanpa customStations) dilewati
      // tanpa menggagalkan impor.
      final eqJson = decoded['equalizer'];
      if (eqJson is Map<String, dynamic>) {
        await fx.importJson(eqJson);
      }
      final restored = await player.restoreFromBackup(decoded);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Cadangan dipulihkan: ${restored.restoredFavoriteCount} '
            'favorit, ${restored.restoredPlaylistCount} playlist impor, '
            '${restored.restoredStationCount} stasiun custom. '
            'Pengaturan diterapkan; API key/token tidak ikut cadangan '
            'dan perlu diisi ulang bila belum ada. Folder scan dari '
            'cadangan mungkin perlu ditambah lagi agar izinnya aktif.',
          ),
          duration: const Duration(seconds: 6),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Impor gagal: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Data')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.upload_file_outlined),
            title: const Text('Ekspor cadangan'),
            subtitle: const Text(
              'Pengaturan (termasuk bahasa, mode/folder/filter scan), '
              'equalizer, favorit, playlist impor, dan stasiun custom '
              'ke JSON (tanpa kata sandi/token/API key). Izin folder '
              'tidak ikut: setelah install ulang folder mungkin perlu '
              'ditambah lagi agar izinnya aktif.',
            ),
            onTap: () => _export(context),
          ),
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: const Text('Impor cadangan'),
            subtitle: const Text(
              'Pulihkan pengaturan (termasuk bahasa dan folder/filter '
              'scan), favorit, playlist impor, dan stasiun custom dari '
              'file JSON (digabung dengan data yang ada). Folder dari '
              'cadangan mungkin perlu ditambah lagi agar izinnya aktif.',
            ),
            onTap: () => _import(context),
          ),
        ],
      ),
    );
  }
}

/// Pratinjau satu jenis tema: mini mock latar + kartu + tombol
/// dengan bentuk/outline/bayangan jenis itu, memakai palet
/// efektifnya (pastel = palet bawaan, gelap = warna terpilih).
class _ThemeStylePreview extends StatelessWidget {
  const _ThemeStylePreview({
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final NoctuneThemeStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final palette = context.palette;
    final preview = effectivePalette(settings.palette, style);
    final spec = NoctuneStyleSpec.of(style);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(spec.cardRadius),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: preview.background,
          borderRadius: BorderRadius.circular(spec.cardRadius),
          border: Border.all(
            color: selected
                ? palette.accent
                : preview.textSecondary.withValues(alpha: 0.35),
            width: selected ? 2.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: spec.decoration(preview),
                    child: Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: spec.popColor ?? preview.accent,
                            borderRadius: BorderRadius.circular(
                              spec.buttonRadius > 15 ? 15 : spec.buttonRadius,
                            ),
                            border: spec.outlineWidth <= 0
                                ? null
                                : Border.all(
                                    color: spec.outlineFor(preview),
                                    width: spec.outlineWidth,
                                  ),
                          ),
                          child: Icon(
                            Icons.play_arrow,
                            size: 18,
                            color: spec.onPopColor ?? preview.onAccent,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                height: 9,
                                width: 92,
                                decoration: BoxDecoration(
                                  color: preview.textPrimary.withValues(
                                    alpha: 0.75,
                                  ),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                height: 7,
                                width: 62,
                                decoration: BoxDecoration(
                                  color: preview.textSecondary.withValues(
                                    alpha: 0.6,
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    style.label,
                    style: TextStyle(
                      color: preview.textPrimary,
                      fontSize: 15,
                      fontWeight: spec.titleWeight,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    style.description,
                    style: TextStyle(
                      color: preview.textSecondary,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              color: selected ? palette.accent : preview.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

/// Pengaturan > Koleksi lokal > Folder scan: mode scan, daftar
/// folder pilihan (SAF), dan filter format + durasi minimal.
/// Setiap perubahan langsung memicu pindai ulang.
class ScanFoldersPage extends StatelessWidget {
  const ScanFoldersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final settings = context.watch<SettingsController>();
    final player = context.watch<PlayerController>();
    final strings = context.strings;
    String tr(String key, [Map<String, Object?> params = const {}]) =>
        strings.t(key, params);
    final scan = settings.scanSettings;

    Widget section(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 26, 16, 4),
          child: Text(
            title,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 10.5,
              letterSpacing: 1.6,
              fontWeight: FontWeight.w700,
            ),
          ),
        );

    Widget note(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
          child: Text(
            text,
            style: TextStyle(color: palette.textSecondary, fontSize: 12),
          ),
        );

    Future<void> rescan() => player.scan();

    return Scaffold(
      appBar: AppBar(title: Text(tr('scan_folders'))),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              children: [
                RadioListTile<ScanMode>(
                  title: Text(tr('scan_mode_all')),
                  subtitle: Text(tr('scan_mode_all_sub')),
                  value: ScanMode.all,
                  // ignore: deprecated_member_use
                  groupValue: scan.mode,
                  controlAffinity: ListTileControlAffinity.trailing,
                  // ignore: deprecated_member_use
                  onChanged: (value) async {
                    if (value == null) return;
                    await settings.setScanMode(value);
                    await rescan();
                  },
                ),
                RadioListTile<ScanMode>(
                  title: Text(tr('scan_mode_folders')),
                  subtitle: Text(tr('scan_mode_folders_sub')),
                  value: ScanMode.folders,
                  // ignore: deprecated_member_use
                  groupValue: scan.mode,
                  controlAffinity: ListTileControlAffinity.trailing,
                  // ignore: deprecated_member_use
                  onChanged: (value) async {
                    if (value == null) return;
                    await settings.setScanMode(value);
                    await rescan();
                  },
                ),
                const Divider(),
                section(tr('scan_folders_section')),
                if (scan.folders.isEmpty)
                  note(tr('scan_no_folder_yet'))
                else
                  for (final folder in scan.folders)
                    ListTile(
                      leading: Icon(
                        player.failedFolderUris.contains(folder.uri)
                            ? Icons.folder_off_outlined
                            : Icons.folder_outlined,
                        color: player.failedFolderUris.contains(folder.uri)
                            ? const Color(0xFFFF8A80)
                            : palette.accent,
                      ),
                      title: Text(folder.name),
                      subtitle: Text(
                        player.failedFolderUris.contains(folder.uri)
                            ? tr('scan_folder_permission_lost')
                            : player.folderSongCounts.containsKey(folder.uri)
                                ? tr('scan_folder_count', <String, Object?>{
                                    'n': player.folderSongCounts[folder.uri],
                                  })
                                : tr('scan_folder_not_scanned'),
                      ),
                      trailing: IconButton(
                        tooltip: tr('scan_remove_folder'),
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => removeScanFolderFlow(context, folder),
                      ),
                    ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.accent,
                      foregroundColor: palette.onAccent,
                    ),
                    onPressed: player.loading
                        ? null
                        : () => addScanFolderFlow(context),
                    icon: const Icon(Icons.create_new_folder_outlined),
                    label: Text(tr('add_folder')),
                  ),
                ),
                if (player.loading)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                const Divider(),
                section(tr('scan_filter_section')),
                note(tr('scan_filter_note')),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                    tr('scan_formats'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                for (final format in ScanFormat.values)
                  CheckboxListTile(
                    title: Text(format.label),
                    subtitle: Text(format.extensionsLabel),
                    value: scan.filter.formats.contains(format),
                    controlAffinity: ListTileControlAffinity.trailing,
                    onChanged: (value) async {
                      await settings.setScanFormatEnabled(
                        format,
                        value ?? false,
                      );
                      await rescan();
                    },
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Text(
                    tr('scan_min_duration'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                for (final seconds in ScanFilter.durationOptions)
                  RadioListTile<int>(
                    title: Text(tr('duration_$seconds')),
                    value: seconds,
                    // ignore: deprecated_member_use
                    groupValue: scan.filter.minDurationSeconds,
                    controlAffinity: ListTileControlAffinity.trailing,
                    // ignore: deprecated_member_use
                    onChanged: (value) async {
                      if (value == null) return;
                      await settings.setScanMinDuration(value);
                      await rescan();
                    },
                  ),
                const Divider(),
                note(tr('scan_backup_note')),
                const SizedBox(height: 28),
              ],
            ),
          ),
          const MiniPlayer(),
        ],
      ),
    );
  }
}

/// Pengaturan > Bahasa. Indonesia lengkap; English/日本語/한국어
/// mencakup UI utama dan dilabeli "(sebagian layar)" secara
/// jujur. Pilihan langsung berlaku tanpa restart, persisten,
/// dan ikut cadangan.
class LanguagePage extends StatelessWidget {
  const LanguagePage({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final settings = context.watch<SettingsController>();
    final strings = context.strings;
    return Scaffold(
      appBar: AppBar(title: Text(strings.t('language'))),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              children: [
                for (final language in AppLanguage.values)
                  RadioListTile<AppLanguage>(
                    title: Text(language.pickerLabel),
                    value: language,
                    // ignore: deprecated_member_use
                    groupValue: settings.language,
                    controlAffinity: ListTileControlAffinity.trailing,
                    // ignore: deprecated_member_use
                    onChanged: (value) {
                      if (value != null) settings.setLanguage(value);
                    },
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Text(
                    strings.t('language_page_note'),
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                      height: 1.5,
                    ),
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

/// Pengaturan > Jellyfin (v20): form khusus server Jellyfin
/// milik user. URL default http://127.0.0.1:8096 (server di HP
/// yang sama). Password hanya input user: disimpan ServerController
/// di flutter_secure_storage (bukan SharedPreferences, tidak
/// di-log, tidak ikut ekspor cadangan), dan tidak pernah
/// ditampilkan kembali di form ini.
class _JellyfinSettingsSection extends StatefulWidget {
  const _JellyfinSettingsSection();

  @override
  State<_JellyfinSettingsSection> createState() =>
      _JellyfinSettingsSectionState();
}

class _JellyfinSettingsSectionState extends State<_JellyfinSettingsSection> {
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final server = context.read<ServerController>();
      _urlController.text = server.jellyfinUrl;
      _usernameController.text = server.jellyfinUsername;
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final server = context.watch<ServerController>();
    final connected = server.jellyfinConnected;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            connected
                ? 'Terhubung ke ${server.savedUrl} sebagai '
                    '${server.savedUsername}. Lagu Jellyfin bisa '
                    'dicari di tab Cari dan Streaming > Server.'
                : 'Server Jellyfin milikmu sendiri (opsional). '
                    'Isi URL, username, dan password, lalu Tes '
                    'Koneksi / Simpan.',
            style: TextStyle(color: palette.textSecondary, height: 1.45),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _urlController,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'URL server Jellyfin',
              hintText: JellyfinService.defaultServerUrl,
              prefixIcon: Icon(Icons.link),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _usernameController,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Username',
              prefixIcon: Icon(Icons.person_outline),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _passwordController,
            obscureText: true,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: 'Password',
              hintText:
                  connected ? 'Kosongkan bila tidak ingin mengubah' : null,
              prefixIcon: const Icon(Icons.lock_outline),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: server.busy
                      ? null
                      : () => server.testJellyfinLogin(
                            url: _urlController.text,
                            username: _usernameController.text,
                            password: _passwordController.text,
                          ),
                  child: const Text('Tes Koneksi'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.accent,
                    foregroundColor: palette.onAccent,
                  ),
                  onPressed: server.busy
                      ? null
                      : () async {
                          final ok = await server.saveJellyfin(
                            url: _urlController.text,
                            username: _usernameController.text,
                            password: _passwordController.text,
                          );
                          if (ok) _passwordController.clear();
                        },
                  child: server.busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Simpan'),
                ),
              ),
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
              style: TextStyle(color: palette.accent, height: 1.45),
            ),
          ],
          if ((server.status ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              server.status ?? '',
              style: TextStyle(
                color: connected ? palette.accent : palette.textSecondary,
                fontSize: 12.5,
              ),
            ),
          ],
          if (connected) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: server.busy
                  ? null
                  : () async {
                      await server.disconnectJellyfin();
                      _passwordController.clear();
                    },
              icon: const Icon(Icons.logout),
              label: const Text('Keluar / Hapus kredensial'),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            'Tes Koneksi hanya mencoba login dan menampilkan '
            'hasil/error asli server, tanpa menyimpan. Simpan '
            'login lalu menyimpan URL/username dan '
            'password/token di penyimpanan aman perangkat '
            '(tidak ikut ekspor cadangan). Satu server aktif: '
            'menyimpan Jellyfin menggantikan koneksi '
            'Navidrome/Subsonic yang tersimpan.',
            style: TextStyle(
                color: palette.textSecondary, fontSize: 12, height: 1.45),
          ),
          const SizedBox(height: 8),
          Text(
            'Catatan http (cleartext): Android hanya mengizinkan '
            'http ke 127.0.0.1, localhost, dan 10.0.2.2 di '
            'aplikasi ini. Konfigurasi jaringan Android tidak '
            'mendukung rentang IP (CIDR), jadi http ke IP LAN '
            '192.168.x.x / 10.x.x.x tidak bisa diizinkan secara '
            'umum. Sarankan: server di HP yang sama '
            '(http://127.0.0.1:8096), HTTPS lewat reverse '
            'proxy, atau VPN (mis. Tailscale/WireGuard).',
            style: TextStyle(
                color: palette.textSecondary, fontSize: 12, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _MonochromeSettingsSection extends StatefulWidget {
  const _MonochromeSettingsSection();
  @override
  State<_MonochromeSettingsSection> createState() => _MonochromeSettingsSectionState();
}
class _MonochromeSettingsSectionState extends State<_MonochromeSettingsSection> {
  final TextEditingController _urlController = TextEditingController();
  bool _initialized = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) { _urlController.text = context.read<ServerController>().monochromeUrl; _initialized = true; }
  }
  @override
  void dispose() { _urlController.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final server = context.watch<ServerController>();
    final connected = server.monochromeConnected;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Server Monochrome (Hi-Fi)', style: TextStyle(color: palette.textPrimary, fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 4),
          Text(connected ? 'Terhubung ke ${server.savedUrl} (Monochrome).' : 'Masukkan URL instance Monochrome / Hi-Fi API untuk memutar lagu tanpa WebView.', style: TextStyle(color: palette.textSecondary, height: 1.45)),
          const SizedBox(height: 12),
          TextField(controller: _urlController, keyboardType: TextInputType.url, autocorrect: false, decoration: const InputDecoration(labelText: 'URL Server Monochrome', hintText: MonochromeService.defaultServerUrl, prefixIcon: Icon(Icons.graphic_eq))),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: server.busy ? null : () => server.testMonochrome(_urlController.text), child: const Text('Tes Koneksi'))),
            const SizedBox(width: 10),
            Expanded(child: FilledButton(style: FilledButton.styleFrom(backgroundColor: palette.accent, foregroundColor: palette.onAccent), onPressed: server.busy ? null : () async { await server.saveMonochrome(_urlController.text); }, child: server.busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Simpan'))),
          ]),
          if (connected) ...[const SizedBox(height: 8), TextButton.icon(onPressed: server.busy ? null : server.disconnectMonochrome, icon: const Icon(Icons.link_off, size: 18), label: const Text('Putuskan Monochrome'))],
        ],
      ),
    );
  }
}
