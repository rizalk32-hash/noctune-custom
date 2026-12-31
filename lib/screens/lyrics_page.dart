import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/song_item.dart';
import '../services/lyrics_service.dart';
import '../services/romanizer.dart';
import '../state/player_controller.dart';
import '../state/settings_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/mini_player.dart';
import '../widgets/song_tile.dart';

/// Lirik: file .lrc lokal > cache > LRCLIB online (bisa dimatikan).
/// Mendukung lirik tersinkron (highlight + ketuk untuk seek) dan
/// romanisasi Original / Romanisasi / Keduanya.
class LyricsPage extends StatefulWidget {
  const LyricsPage({
    super.key,
    this.song,
    this.title,
    this.artist,
    this.album,
    this.duration,
    this.localPath,
  });

  final SongItem? song;
  final String? title;
  final String? artist;
  final String? album;
  final Duration? duration;
  final String? localPath;

  @override
  State<LyricsPage> createState() => _LyricsPageState();
}

class _LyricsPageState extends State<LyricsPage> {
  final LyricsService _service = const LyricsService();
  final Romanizer _romanizer = const Romanizer();
  final ScrollController _scrollController = ScrollController();

  LyricsResult? _result;
  bool _loading = true;
  String? _error;
  int _activeLine = -1;
  StreamSubscription<Duration>? _positionSub;

  String get _title => widget.title ?? widget.song?.title ?? '';
  String get _artist => widget.artist ?? widget.song?.artist ?? '';
  String? get _album => widget.album ?? widget.song?.album;
  Duration? get _duration => widget.duration ?? widget.song?.duration;
  String? get _path => widget.localPath ?? widget.song?.path;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    _positionSub =
        context.read<PlayerController>().handler.positionStream.listen(
      (position) {
        final synced = _result?.synced ?? const <LyricLine>[];
        if (synced.isEmpty) return;
        var index = -1;
        for (var i = 0; i < synced.length; i++) {
          if (position >= synced[i].time) index = i;
        }
        if (index != _activeLine && mounted) {
          setState(() => _activeLine = index);
          if (index >= 0 && _scrollController.hasClients) {
            final target = (index * 56.0 - 180).clamp(
              0.0,
              _scrollController.position.maxScrollExtent,
            );
            _scrollController.animateTo(
              target,
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOut,
            );
          }
        }
      },
    );
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load({String? title, String? artist}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final settings = context.read<SettingsController>();
    try {
      LyricsResult? result;
      final path = _path;
      if (title == null && path != null) {
        result = await _service.localLrc(path);
      }
      if (result == null && settings.onlineLyrics) {
        result = await _service.fetchOnline(
          title: title ?? _title,
          artist: artist ?? _artist,
          album: _album,
          duration: _duration,
        );
      }
      if (!mounted) return;
      setState(() {
        _result = result;
        _loading = false;
        if (result == null) {
          _error = settings.onlineLyrics
              ? 'Lirik tidak ditemukan di LRCLIB untuk lagu ini.'
              : 'Lirik online dimatikan di Pengaturan, dan file '
                  '.lrc lokal tidak ada.';
        }
      });
    } on LyricsException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Gagal memuat lirik: $e';
      });
    }
  }

  Future<void> _manualSearch() async {
    final titleController = TextEditingController(text: _title);
    final artistController = TextEditingController(text: _artist);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cari lirik manual'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              decoration: const InputDecoration(labelText: 'Judul lagu'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: artistController,
              decoration: const InputDecoration(labelText: 'Artis'),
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
            child: const Text('Cari'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _load(
        title: titleController.text.trim(),
        artist: artistController.text.trim(),
      );
    }
    titleController.dispose();
    artistController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final settings = context.watch<SettingsController>();
    final player = context.watch<PlayerController>();
    final mode = settings.lyricsMode;
    final result = _result;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lirik'),
        actions: [
          IconButton(
            tooltip: 'Cari manual',
            icon: const Icon(Icons.search),
            onPressed: _manualSearch,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Column(
              children: [
                Text(
                  _title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  _artist,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.textSecondary),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'original', label: Text('Original')),
                    ButtonSegment(
                      value: 'romanized',
                      label: Text('Romanisasi'),
                    ),
                    ButtonSegment(value: 'both', label: Text('Keduanya')),
                  ],
                  selected: <String>{mode},
                  showSelectedIcon: false,
                  onSelectionChanged: (selection) =>
                      settings.setLyricsMode(selection.first),
                ),
                if (result != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Sumber lirik: ${result.source}',
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(child: _body(context, mode, player)),
          const MiniPlayer(),
        ],
      ),
    );
  }

  Widget _body(
    BuildContext context,
    String mode,
    PlayerController player,
  ) {
    final palette = context.palette;
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final result = _result;
    if (result == null || !result.hasLyrics) {
      return EmptyState(
        icon: Icons.lyrics_outlined,
        title: result?.instrumental == true
            ? 'Lagu instrumental'
            : 'Lirik tidak ditemukan',
        message:
            _error ?? 'Coba cari manual dengan judul/artis yang lebih tepat.',
        actionLabel: 'Coba Lagi',
        onAction: () => _load(),
      );
    }

    Widget lineText(String text, {required bool active}) {
      final romanized = _romanizer.romanize(text);
      final showOriginal = mode != 'romanized';
      final showRomanized = mode != 'original' && romanized != text;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (showOriginal)
            Text(
              text.isEmpty ? '♪' : text,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: active ? palette.accent : palette.textPrimary,
                fontSize: active ? 18 : 16,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                height: 1.45,
              ),
            ),
          if (showRomanized)
            Text(
              romanized,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: active
                    ? palette.accent.withValues(alpha: 0.85)
                    : palette.textSecondary,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
        ],
      );
    }

    final hasKanji = result.synced.any(
          (l) => Romanizer.containsKanjiOrHanzi(l.text),
        ) ||
        (result.plain != null && Romanizer.containsKanjiOrHanzi(result.plain!));

    Widget kanjiNote() => hasKanji && mode != 'original'
        ? Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
            child: Text(
              'Catatan: Kanji/Hanzi dibiarkan apa adanya karena '
              'bacaannya butuh kamus; kana, Hangul, dan Kiril '
              'diromanisasi otomatis.',
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.textSecondary, fontSize: 11.5),
            ),
          )
        : const SizedBox.shrink();

    if (result.synced.isNotEmpty) {
      return Column(
        children: [
          kanjiNote(),
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 40),
              itemCount: result.synced.length,
              itemBuilder: (context, index) {
                final line = result.synced[index];
                return InkWell(
                  onTap: () => player.seek(line.time),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: lineText(line.text, active: index == _activeLine),
                  ),
                );
              },
            ),
          ),
        ],
      );
    }

    final plainLines = (result.plain ?? '').split('\n');
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 40),
      children: [
        kanjiNote(),
        for (final line in plainLines)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: lineText(line.trim(), active: false),
          ),
      ],
    );
  }
}
