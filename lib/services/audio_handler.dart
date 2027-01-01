import 'dart:typed_data';
import 'dart:io';
import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

import '../models/queue_entry.dart';

/// Handler audio tunggal untuk semua sumber: lagu lokal, radio live, dan
/// stream dari server pribadi. Menghubungkan just_audio (pemutar) dengan
/// audio_service (background playback + notifikasi media Android).
///
/// API just_audio yang dipakai adalah versi 0.9.x
/// (ConcatenatingAudioSource + setAudioSource). Lihat catatan di
/// pubspec.yaml sebelum menaikkan versi just_audio.
class MusicAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  MusicAudioHandler() {
    _player.playbackEventStream.listen(
      (_) => _broadcastState(),
      onError: (Object e, StackTrace st) {
        playbackState.add(
          playbackState.value.copyWith(
            processingState: AudioProcessingState.error,
            playing: false,
          ),
        );
      },
    );
    _player.currentIndexStream.listen((index) {
      if (index != null && index >= 0 && index < _entries.length) {
        mediaItem.add(_entries[index].toMediaItem());
      }
      _broadcastState();
    });
    _player.durationStream.listen((duration) {
      // Durasi lagu lokal/server kadang baru diketahui setelah file dibuka.
      final current = mediaItem.value;
      final entry = currentEntry;
      if (current != null &&
          duration != null &&
          entry != null &&
          !entry.isLive &&
          current.duration != duration) {
        mediaItem.add(current.copyWith(duration: duration));
      }
    });
    _player.icyMetadataStream.listen((icy) {
      // Metadata ICY dari radio internet (bila stasiun mengirimnya):
      // biasanya format "Artis - Judul". Bila tidak ada, nama stasiun
      // tetap tampil dan tidak terjadi apa-apa.
      final entry = currentEntry;
      final title = icy?.info?.title?.trim();
      if (entry == null || !entry.isLive) return;
      if (title == null || title.isEmpty) return;
      final parts = title.split(' - ');
      if (parts.length >= 2) {
        mediaItem.add(
          entry.toMediaItem().copyWith(
                title: parts.sublist(1).join(' - ').trim(),
                artist: parts.first.trim(),
                album: entry.title,
              ),
        );
      } else {
        mediaItem.add(
          entry.toMediaItem().copyWith(title: title, album: entry.title),
        );
      }
    });
  }

  /// Diisi dari main: pemutaran lokal/radio diminta (termasuk dari
  /// notifikasi media) -> hentikan player embed YouTube.
  void Function()? onLocalPlayRequested;

  /// Delegasi antrean terpadu (v23) dari PlayerController. Bila
  /// terisi, next/previous notifikasi & UI melewati antrean
  /// campuran (termasuk transisi ke/dari YouTube), bukan hanya
  /// segmen just_audio yang sedang dimuat.
  Future<void> Function()? onSkipNextRequested;
  Future<void> Function()? onSkipPreviousRequested;

  /// Saat lagu YouTube aktif, just_audio diam dan notifikasi
  /// menampilkan item YouTube dalam keadaan pause/playing sesuai
  /// embed; kontrolnya didelegasikan ke embed lewat callback ini.
  /// Play dari notifikasi saat aplikasi di background ditolak
  /// embed controller (tidak ada background playback YouTube).
  bool _externalMode = false;
  bool _externalPlaying = false;
  Duration _externalPosition = Duration.zero;
  Future<void> Function()? onExternalPlay;
  Future<void> Function()? onExternalPause;
  Future<void> Function(Duration position)? onExternalSeek;

  bool get externalMode => _externalMode;

  /// Masuk mode eksternal (YouTube): pause just_audio, tampilkan
  /// [entry] di notifikasi/media session.
  Future<Uri> _ensureSilentWavUri() async {
    final file = File('${Directory.systemTemp.path}/noctune_silence.wav');
    if (!await file.exists()) {
      const sampleRate = 8000;
      const numSamples = 8000;
      const dataSize = numSamples * 2;
      final header = ByteData(44);
      void writeStr(int offset, String v) {
        for (int i = 0; i < v.length; i++) {
          header.setUint8(offset + i, v.codeUnitAt(i));
        }
      }
      writeStr(0, 'RIFF');
      header.setUint32(4, 36 + dataSize, Endian.little);
      writeStr(8, 'WAVE');
      writeStr(12, 'fmt ');
      header.setUint32(16, 16, Endian.little);
      header.setUint16(20, 1, Endian.little);
      header.setUint16(22, 1, Endian.little);
      header.setUint32(24, sampleRate, Endian.little);
      header.setUint32(28, sampleRate * 2, Endian.little);
      header.setUint16(32, 2, Endian.little);
      header.setUint16(34, 16, Endian.little);
      writeStr(36, 'data');
      header.setUint32(40, dataSize, Endian.little);
      final bytes = BytesBuilder()
        ..add(header.buffer.asUint8List())
        ..add(Uint8List(dataSize));
      await file.writeAsBytes(bytes.toBytes(), flush: true);
    }
    return file.uri;
  }

  Future<Uri> _ensureSilentWavUri() async {
    final file = File('${Directory.systemTemp.path}/noctune_silence.wav');
    if (!await file.exists()) {
      const sampleRate = 8000;
      const numSamples = 8000;
      const dataSize = numSamples * 2;
      final header = ByteData(44);
      void writeStr(int offset, String v) {
        for (int i = 0; i < v.length; i++) {
          header.setUint8(offset + i, v.codeUnitAt(i));
        }
      }
      writeStr(0, 'RIFF');
      header.setUint32(4, 36 + dataSize, Endian.little);
      writeStr(8, 'WAVE');
      writeStr(12, 'fmt ');
      header.setUint32(16, 16, Endian.little);
      header.setUint16(20, 1, Endian.little);
      header.setUint16(22, 1, Endian.little);
      header.setUint32(24, sampleRate, Endian.little);
      header.setUint32(28, sampleRate * 2, Endian.little);
      header.setUint16(32, 2, Endian.little);
      header.setUint16(34, 16, Endian.little);
      writeStr(36, 'data');
      header.setUint32(40, dataSize, Endian.little);
      final bytes = BytesBuilder()
        ..add(header.buffer.asUint8List())
        ..add(Uint8List(dataSize));
      await file.writeAsBytes(bytes.toBytes(), flush: true);
    }
    return file.uri;
  }

  Future<Uri> _ensureSilentWavUri() async {
    final file = File('${Directory.systemTemp.path}/noctune_silence.wav');
    if (!await file.exists()) {
      const sampleRate = 8000;
      const numSamples = 8000;
      const dataSize = numSamples * 2;
      final header = ByteData(44);
      void writeStr(int offset, String v) {
        for (int i = 0; i < v.length; i++) {
          header.setUint8(offset + i, v.codeUnitAt(i));
        }
      }
      writeStr(0, 'RIFF');
      header.setUint32(4, 36 + dataSize, Endian.little);
      writeStr(8, 'WAVE');
      writeStr(12, 'fmt ');
      header.setUint32(16, 16, Endian.little);
      header.setUint16(20, 1, Endian.little);
      header.setUint16(22, 1, Endian.little);
      header.setUint32(24, sampleRate, Endian.little);
      header.setUint32(28, sampleRate * 2, Endian.little);
      header.setUint16(32, 2, Endian.little);
      header.setUint16(34, 16, Endian.little);
      writeStr(36, 'data');
      header.setUint32(40, dataSize, Endian.little);
      final bytes = BytesBuilder()
        ..add(header.buffer.asUint8List())
        ..add(Uint8List(dataSize));
      await file.writeAsBytes(bytes.toBytes(), flush: true);
    }
    return file.uri;
  }

  Future<Uri> _ensureSilentWavUri() async {
    final file = File('${Directory.systemTemp.path}/noctune_silence.wav');
    if (!await file.exists()) {
      const sampleRate = 8000;
      const numSamples = 8000;
      const dataSize = numSamples * 2;
      final header = ByteData(44);
      void writeStr(int offset, String v) {
        for (int i = 0; i < v.length; i++) {
          header.setUint8(offset + i, v.codeUnitAt(i));
        }
      }
      writeStr(0, 'RIFF');
      header.setUint32(4, 36 + dataSize, Endian.little);
      writeStr(8, 'WAVE');
      writeStr(12, 'fmt ');
      header.setUint32(16, 16, Endian.little);
      header.setUint16(20, 1, Endian.little);
      header.setUint16(22, 1, Endian.little);
      header.setUint32(24, sampleRate, Endian.little);
      header.setUint32(28, sampleRate * 2, Endian.little);
      header.setUint16(32, 2, Endian.little);
      header.setUint16(34, 16, Endian.little);
      writeStr(36, 'data');
      header.setUint32(40, dataSize, Endian.little);
      final bytes = BytesBuilder()
        ..add(header.buffer.asUint8List())
        ..add(Uint8List(dataSize));
      await file.writeAsBytes(bytes.toBytes(), flush: true);
    }
    return file.uri;
  }

  Future<Uri> _ensureSilentWavUri() async {
    final file = File('${Directory.systemTemp.path}/noctune_silence.wav');
    if (!await file.exists()) {
      const sampleRate = 8000;
      const numSamples = 8000;
      const dataSize = numSamples * 2;
      final header = ByteData(44);
      void writeStr(int offset, String v) {
        for (int i = 0; i < v.length; i++) {
          header.setUint8(offset + i, v.codeUnitAt(i));
        }
      }
      writeStr(0, 'RIFF');
      header.setUint32(4, 36 + dataSize, Endian.little);
      writeStr(8, 'WAVE');
      writeStr(12, 'fmt ');
      header.setUint32(16, 16, Endian.little);
      header.setUint16(20, 1, Endian.little);
      header.setUint16(22, 1, Endian.little);
      header.setUint32(24, sampleRate, Endian.little);
      header.setUint32(28, sampleRate * 2, Endian.little);
      header.setUint16(32, 2, Endian.little);
      header.setUint16(34, 16, Endian.little);
      writeStr(36, 'data');
      header.setUint32(40, dataSize, Endian.little);
      final bytes = BytesBuilder()
        ..add(header.buffer.asUint8List())
        ..add(Uint8List(dataSize));
      await file.writeAsBytes(bytes.toBytes(), flush: true);
    }
    return file.uri;
  }

  Future<Uri> _ensureSilentWavUri() async {
    final file = File('${Directory.systemTemp.path}/noctune_silence.wav');
    if (!await file.exists()) {
      const sampleRate = 8000;
      const numSamples = 8000;
      const dataSize = numSamples * 2;
      final header = ByteData(44);
      void writeStr(int offset, String v) {
        for (int i = 0; i < v.length; i++) {
          header.setUint8(offset + i, v.codeUnitAt(i));
        }
      }
      writeStr(0, 'RIFF');
      header.setUint32(4, 36 + dataSize, Endian.little);
      writeStr(8, 'WAVE');
      writeStr(12, 'fmt ');
      header.setUint32(16, 16, Endian.little);
      header.setUint16(20, 1, Endian.little);
      header.setUint16(22, 1, Endian.little);
      header.setUint32(24, sampleRate, Endian.little);
      header.setUint32(28, sampleRate * 2, Endian.little);
      header.setUint16(32, 2, Endian.little);
      header.setUint16(34, 16, Endian.little);
      writeStr(36, 'data');
      header.setUint32(40, dataSize, Endian.little);
      final bytes = BytesBuilder()
        ..add(header.buffer.asUint8List())
        ..add(Uint8List(dataSize));
      await file.writeAsBytes(bytes.toBytes(), flush: true);
    }
    return file.uri;
  }

  Future<void> setExternalEntry(QueueEntry entry) async {
    _externalMode = true;
    _externalPlaying = true;
    _externalPosition = Duration.zero;
    mediaItem.add(entry.toMediaItem());
    try {
      final silentUri = await _ensureSilentWavUri();
      await player.setVolume(0.0);
      await player.setLoopMode(LoopMode.one);
      await player.setAudioSource(AudioSource.uri(silentUri));
      await player.play();
    } catch (_) {}
    _broadcastState();
  }

  void updateExternalState({required bool playing, Duration? position}) {
    if (!_externalMode) return;
    _externalPlaying = playing;
    if (position != null) _externalPosition = position;
    if (playing && !player.playing) {
      player.play();
    } else if (!playing && player.playing) {
      player.pause();
    }
    _broadcastState();
  }) {
    if (!_externalMode) return;
    _externalPlaying = playing;
    if (position != null) _externalPosition = position;
    if (playing && !player.playing) {
      player.play();
    } else if (!playing && player.playing) {
      player.pause();
    }
    _broadcastState();
  }) {
    if (!_externalMode) return;
    _externalPlaying = playing;
    if (position != null) _externalPosition = position;
    if (playing && !player.playing) {
      player.play();
    } else if (!playing && player.playing) {
      player.pause();
    }
    _broadcastState();
  }) {
    if (!_externalMode) return;
    _externalPlaying = playing;
    if (position != null) _externalPosition = position;
    if (playing && !player.playing) {
      player.play();
    } else if (!playing && player.playing) {
      player.pause();
    }
    _broadcastState();
  }) {
    if (!_externalMode) return;
    _externalPlaying = playing;
    if (position != null) _externalPosition = position;
    if (playing && !player.playing) {
      player.play();
    } else if (!playing && player.playing) {
      player.pause();
    }
    _broadcastState();
  }) {
    if (!_externalMode) return;
    _externalPlaying = playing;
    if (position != null) _externalPosition = position;
    if (playing && !player.playing) {
      player.play();
    } else if (!playing && player.playing) {
      player.pause();
    }
    _broadcastState();
  }) {
    if (!_externalMode) return;
    _externalPlaying = playing;
    _externalPosition = position;
    _broadcastState();
  }

  void clearExternalMode() {
    if (_externalMode) {
      player.setVolume(1.0);
      player.setLoopMode(LoopMode.off);
    }
    _externalMode = false;
    _externalPlaying = false;
    _externalPosition = Duration.zero;
  }

  final AudioPlayer _player = AudioPlayer();
  List<QueueEntry> _entries = const <QueueEntry>[];
  ConcatenatingAudioSource? _source;

  AudioPlayer get player => _player;
  List<QueueEntry> get entries => List<QueueEntry>.unmodifiable(_entries);

  QueueEntry? get currentEntry {
    final index = _player.currentIndex;
    if (index == null || index < 0 || index >= _entries.length) return null;
    return _entries[index];
  }

  // Stream untuk UI.
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<bool> get shuffleStream => _player.shuffleModeEnabledStream;
  Stream<LoopMode> get loopModeStream => _player.loopModeStream;
  Stream<double> get volumeStream => _player.volumeStream;

  /// Ganti antrean dengan [entries], mulai dari [initialIndex], lalu putar.
  /// Dipakai untuk: tap lagu lokal (antrean = daftar yang sedang tampil),
  /// tap stasiun radio (antrean = daftar stasiun, next/prev pindah
  /// stasiun), dan tap lagu server (antrean = hasil pencarian).
  Future<void> setQueueAndPlay(
    List<QueueEntry> entries,
    int initialIndex, {
    Duration initialPosition = Duration.zero,
  }) async {
    clearExternalMode();
    if (entries.isEmpty) return;
    final index = initialIndex.clamp(0, entries.length - 1);
    _entries = List<QueueEntry>.of(entries);
    queue.add(_entries.map((e) => e.toMediaItem()).toList());
    mediaItem.add(_entries[index].toMediaItem());

    final source = ConcatenatingAudioSource(
      children: _entries
          .map(
            (e) => AudioSource.uri(e.uri, tag: e.toMediaItem()),
          )
          .toList(),
    );
    _source = source;
    await _player.setAudioSource(
      source,
      initialIndex: index,
      initialPosition: initialPosition,
    );
    await play();
  }

  /// Sisipkan [entry] di posisi [index] antrean yang sedang jalan
  /// (untuk "Putar berikutnya" / "Tambah ke antrean").
  Future<bool> insertEntry(int index, QueueEntry entry) async {
    final source = _source;
    if (source == null || _entries.isEmpty) return false;
    final at = index.clamp(0, _entries.length);
    _entries = List<QueueEntry>.of(_entries)..insert(at, entry);
    await source.insert(at, AudioSource.uri(entry.uri, tag: entry.toMediaItem()));
    queue.add(_entries.map((e) => e.toMediaItem()).toList());
    return true;
  }

  @override
  Future<void> play() {
    if (_externalMode) {
      return onExternalPlay?.call() ?? Future<void>.value();
    }
    onLocalPlayRequested?.call();
    return _player.play();
  }

  @override
  Future<void> pause() {
    if (_externalMode) {
      return onExternalPause?.call() ?? Future<void>.value();
    }
    return _player.pause();
  }

  @override
  Future<void> stop() async {
    await _player.stop();
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) async {
    if (_externalMode) {
      await onExternalSeek?.call(position);
      return;
    }
    if (currentEntry?.isLive ?? false) return; // live tidak bisa di-seek
    await _player.seek(position);
  }

  @override
  Future<void> skipToNext() {
    final delegate = onSkipNextRequested;
    if (delegate != null) return delegate();
    return _player.seekToNext();
  }

  @override
  Future<void> skipToPrevious() {
    final delegate = onSkipPreviousRequested;
    if (delegate != null) return delegate();
    return _player.seekToPrevious();
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= _entries.length) return;
    await _player.seek(Duration.zero, index: index);
    await play();
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    final enabled = shuffleMode != AudioServiceShuffleMode.none;
    if (enabled) {
      await _player.shuffle();
    }
    await _player.setShuffleModeEnabled(enabled);
    _broadcastState();
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    await _player.setLoopMode(
      switch (repeatMode) {
        AudioServiceRepeatMode.none => LoopMode.off,
        AudioServiceRepeatMode.one => LoopMode.one,
        AudioServiceRepeatMode.all ||
        AudioServiceRepeatMode.group =>
          LoopMode.all,
      },
    );
    _broadcastState();
  }

  /// Volume 0.0–1.0, diteruskan ke just_audio.
  Future<void> setVolumeValue(double volume) =>
      _player.setVolume(volume.clamp(0.0, 1.0));

  void _broadcastState() {
    final playing = _externalMode ? _externalPlaying : _player.playing;
    playbackState.add(
      PlaybackState(
        controls: <MediaControl>[
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.stop,
          MediaControl.skipToNext,
        ],
        systemActions: const <MediaAction>{
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const <int>[0, 1, 3],
        processingState: _externalMode
            ? AudioProcessingState.ready
            : switch (_player.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
            },
        playing: playing,
        updatePosition: _externalMode ? _externalPosition : _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: _externalMode ? null : _player.currentIndex,
        shuffleMode: _player.shuffleModeEnabled
            ? AudioServiceShuffleMode.all
            : AudioServiceShuffleMode.none,
        repeatMode: switch (_player.loopMode) {
          LoopMode.off => AudioServiceRepeatMode.none,
          LoopMode.one => AudioServiceRepeatMode.one,
          LoopMode.all => AudioServiceRepeatMode.all,
        },
      ),
    );
  }
}
