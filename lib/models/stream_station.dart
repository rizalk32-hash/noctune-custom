import 'queue_entry.dart';

/// Stasiun radio internet / URL stream live.
class StreamStation {
  const StreamStation({
    required this.name,
    required this.url,
    required this.qualityLabel,
    this.genre = '',
    this.city = '',
    this.isCustom = false,
    this.codec,
    this.bitDepth,
    this.sampleRateHz,
  });

  final String name;
  final String url;

  /// Label kualitas apa adanya, mis. "FLAC 16bit 44.1kHz • Lossless".
  final String qualityLabel;

  final String genre;

  /// Kota asal stasiun Indonesia (mis. 'Jakarta'); kosong untuk
  /// stasiun internasional/FLAC dan URL sendiri.
  final String city;

  /// True bila ditambahkan sendiri oleh user (bisa dihapus).
  final bool isCustom;

  final String? codec;
  final int? bitDepth;
  final int? sampleRateHz;

  QueueEntry toQueueEntry() {
    return QueueEntry(
      id: url,
      title: name,
      artist: genre.isEmpty ? 'Radio Internet' : genre,
      album: 'Streaming',
      uri: Uri.parse(url),
      sourceType: SourceType.liveRadio,
      qualityLabel: qualityLabel,
      codec: codec,
      bitDepth: bitDepth,
      sampleRateHz: sampleRateHz,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'url': url,
        'qualityLabel': qualityLabel,
        'genre': genre,
      };

  factory StreamStation.fromJson(Map<String, dynamic> json) {
    return StreamStation(
      name: (json['name'] as String?) ?? 'Stream Saya',
      url: (json['url'] as String?) ?? '',
      qualityLabel: (json['qualityLabel'] as String?) ?? 'Stream',
      genre: (json['genre'] as String?) ?? '',
      isCustom: true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is StreamStation && other.url == url && other.name == name;

  @override
  int get hashCode => Object.hash(name, url);
}
