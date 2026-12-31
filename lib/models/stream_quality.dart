/// Klasifikasi kualitas stream secara jujur.
///
/// - [hiResLossless]: lossless di atas kualitas CD
///   (bit depth > 16 dan/atau sample rate > 44.1kHz).
/// - [losslessCd]: lossless 16bit/44.1kHz (kualitas CD, BUKAN hi-res).
/// - [lossless]: codec lossless, tetapi bit depth/sample rate tidak
///   dilaporkan sumbernya.
/// - [lossy]: codec terkompresi lossy (MP3/AAC/Opus/dll).
/// - [unknown]: kualitas tidak bisa diverifikasi dari metadata/URL.
enum StreamQualityClass {
  hiResLossless,
  losslessCd,
  lossless,
  lossy,
  unknown,
}

extension StreamQualityClassX on StreamQualityClass {
  bool get isLossless =>
      this == StreamQualityClass.hiResLossless ||
      this == StreamQualityClass.losslessCd ||
      this == StreamQualityClass.lossless;

  bool get isHiRes => this == StreamQualityClass.hiResLossless;

  /// Label singkat untuk badge.
  String get badgeLabel => switch (this) {
        StreamQualityClass.hiResLossless => 'Hi-Res Lossless',
        StreamQualityClass.losslessCd => 'Lossless (CD)',
        StreamQualityClass.lossless => 'Lossless',
        StreamQualityClass.lossy => 'Bukan Lossless',
        StreamQualityClass.unknown => 'Kualitas ?',
      };
}

const Set<String> _losslessCodecs = <String>{
  'flac',
  'alac',
  'wav',
  'wave',
  'aiff',
  'aif',
  'ape',
  'wv',
  'tta',
  'dsd',
  'dsf',
  'dff',
};

const Set<String> _lossyCodecs = <String>{
  'mp3',
  'aac',
  'm4a',
  'opus',
  'ogg',
  'vorbis',
  'wma',
  'mp4',
};

/// Klasifikasikan kualitas dari metadata yang benar-benar tersedia.
///
/// Urutan bukti: codec eksplisit > label kualitas > ekstensi URL.
/// Bit depth/sample rate diambil dari field eksplisit, atau diparsing
/// dari label (mis. "FLAC 24bit 96kHz", "16bit/44.1kHz").
StreamQualityClass classifyStreamQuality({
  String? codec,
  int? bitDepth,
  int? sampleRateHz,
  String? qualityLabel,
  String? url,
}) {
  final label = (qualityLabel ?? '').toLowerCase();
  var effectiveCodec = codec?.toLowerCase().trim();

  if (effectiveCodec == null || effectiveCodec.isEmpty) {
    for (final c in <String>[..._losslessCodecs, ..._lossyCodecs]) {
      if (RegExp('(^|[^a-z])$c([^a-z]|\$)').hasMatch(label)) {
        effectiveCodec = c;
        break;
      }
    }
  }
  if ((effectiveCodec == null || effectiveCodec.isEmpty) && url != null) {
    final path = Uri.tryParse(url)?.path.toLowerCase() ?? url.toLowerCase();
    for (final c in <String>[..._losslessCodecs, ..._lossyCodecs]) {
      if (path.endsWith('.$c') ||
          path.contains('.$c/') ||
          path.contains('/$c')) {
        effectiveCodec = c;
        break;
      }
    }
  }

  final isLosslessCodec =
      effectiveCodec != null && _losslessCodecs.contains(effectiveCodec);
  final isLossyCodec =
      effectiveCodec != null && _lossyCodecs.contains(effectiveCodec);

  if (isLossyCodec) return StreamQualityClass.lossy;
  if (!isLosslessCodec) {
    // Label menyebut lossless/hi-res tanpa codec eksplisit: percaya
    // labelnya, tetapi kelas hi-res hanya bila angkanya mendukung.
    if (!label.contains('lossless') && !label.contains('hi-res')) {
      return StreamQualityClass.unknown;
    }
  }

  final bd = bitDepth ?? _parseBitDepth(label);
  final sr = sampleRateHz ?? _parseSampleRateHz(label);
  if ((bd != null && bd > 16) || (sr != null && sr > 44100)) {
    return StreamQualityClass.hiResLossless;
  }
  if (bd == 16 && sr == 44100) return StreamQualityClass.losslessCd;
  if (label.contains('kualitas cd')) return StreamQualityClass.losslessCd;
  return StreamQualityClass.lossless;
}

int? _parseBitDepth(String label) {
  final match = RegExp(r'(\d{1,2})\s*-?\s*bit').firstMatch(label);
  return match == null ? null : int.tryParse(match.group(1)!);
}

int? _parseSampleRateHz(String label) {
  final khz = RegExp(r'(\d+(?:[.,]\d+)?)\s*khz').firstMatch(label);
  if (khz != null) {
    final value = double.tryParse(khz.group(1)!.replaceAll(',', '.'));
    if (value != null) return (value * 1000).round();
  }
  final hz = RegExp(r'(\d{4,6})\s*hz').firstMatch(label);
  return hz == null ? null : int.tryParse(hz.group(1)!);
}
