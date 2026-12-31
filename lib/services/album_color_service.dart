import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:on_audio_query_pluse/on_audio_query.dart';

import '../models/queue_entry.dart';
import 'folder_scan_service.dart';

/// Warna dominan/vibrant dari sampul album, diekstrak sendiri dari
/// piksel sampul (tanpa dependensi palette baru): sampul di-decode
/// kecil (48x48), piksel dikelompokkan ke 24 bin hue dengan bobot
/// saturasi, lalu bin terkuat dirata-rata. Sampul abu-abu/hitam-putih
/// menghasilkan warna netral apa adanya.
class AlbumColorService {
  AlbumColorService({OnAudioQuery? audioQuery, http.Client? client})
      : _audioQuery = audioQuery ?? OnAudioQuery(),
        _client = client;

  final OnAudioQuery _audioQuery;
  final http.Client? _client;
  final Map<String, Color?> _cache = <String, Color?>{};

  /// Warna sampul lagu yang sedang diputar; null untuk radio live,
  /// lagu tanpa sampul, atau ekstraksi gagal (tema kembali normal).
  Future<Color?> colorFor(QueueEntry? entry) async {
    if (entry == null || entry.isLive) return null;
    if (entry.localSongId == null &&
        entry.artUri == null &&
        entry.artworkContentUri == null) {
      return null;
    }
    final key = '${entry.id}|${entry.localSongId}|${entry.artUri}';
    if (_cache.containsKey(key)) return _cache[key];
    Color? color;
    try {
      Uint8List? bytes;
      if (entry.artworkContentUri != null) {
        // Lagu folder: sampul tertanam dari URI dokumennya.
        bytes = await FolderScanService().artwork(entry.artworkContentUri!);
      } else if (entry.localSongId != null) {
        bytes = await _audioQuery.queryArtwork(
          entry.localSongId!,
          ArtworkType.AUDIO,
          size: 96,
        );
      } else if (entry.artUri != null) {
        // URL cover server bisa berisi token: diambil, tidak di-log.
        final response =
            await (_client?.get(entry.artUri!) ?? http.get(entry.artUri!))
                .timeout(const Duration(seconds: 8));
        if (response.statusCode == 200) bytes = response.bodyBytes;
      }
      if (bytes != null && bytes.isNotEmpty) {
        color = await dominantColorFromImageBytes(bytes);
      }
    } catch (_) {
      color = null;
    }
    if (_cache.length > 60) _cache.clear();
    _cache[key] = color;
    return color;
  }

  static Future<Color?> dominantColorFromImageBytes(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: 48,
      targetHeight: 48,
    );
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    frame.image.dispose();
    codec.dispose();
    if (data == null) return null;
    return dominantColorFromRgba(data.buffer.asUint8List());
  }

  /// Inti ekstraksi (murni, teruji): [rgba] piksel RGBA berurutan.
  static Color? dominantColorFromRgba(List<int> rgba) {
    const bins = 24;
    final weights = List<double>.filled(bins, 0);
    final sums = List<List<double>>.generate(bins, (_) => <double>[0, 0, 0, 0]);
    var grayWeight = 0.0;
    final gray = <double>[0, 0, 0];
    for (var i = 0; i + 3 < rgba.length; i += 4) {
      final a = rgba[i + 3];
      if (a < 128) continue;
      final r = rgba[i].toDouble();
      final g = rgba[i + 1].toDouble();
      final b = rgba[i + 2].toDouble();
      final hsl = HSLColor.fromColor(
        Color.fromARGB(255, r.round(), g.round(), b.round()),
      );
      // Piksel hampir hitam/putih kurang mewakili warna sampul.
      final lightnessWeight = 1 - (hsl.lightness - 0.5).abs() * 1.2;
      if (hsl.saturation < 0.12) {
        final w = math.max(0.05, lightnessWeight);
        grayWeight += w;
        gray[0] += r * w;
        gray[1] += g * w;
        gray[2] += b * w;
        continue;
      }
      final bin = (hsl.hue / 360 * bins).floor() % bins;
      final w =
          hsl.saturation * hsl.saturation * math.max(0.1, lightnessWeight);
      weights[bin] += w;
      sums[bin][0] += r * w;
      sums[bin][1] += g * w;
      sums[bin][2] += b * w;
      sums[bin][3] += w;
    }
    var best = -1;
    var bestWeight = 0.0;
    for (var i = 0; i < bins; i++) {
      if (weights[i] > bestWeight) {
        bestWeight = weights[i];
        best = i;
      }
    }
    // Warna jenuh harus cukup dominan; kalau sampulnya memang
    // monokrom, pakai rata-rata netralnya.
    if (best < 0 || bestWeight < grayWeight * 0.08) {
      if (grayWeight <= 0) return null;
      return Color.fromARGB(
        255,
        (gray[0] / grayWeight).round().clamp(0, 255),
        (gray[1] / grayWeight).round().clamp(0, 255),
        (gray[2] / grayWeight).round().clamp(0, 255),
      );
    }
    final s = sums[best];
    return Color.fromARGB(
      255,
      (s[0] / s[3]).round().clamp(0, 255),
      (s[1] / s[3]).round().clamp(0, 255),
      (s[2] / s[3]).round().clamp(0, 255),
    );
  }
}
