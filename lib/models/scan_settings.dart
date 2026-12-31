// Pengaturan pindai perpustakaan lokal (v19): mode scan, folder
// pilihan (SAF), dan filter format + durasi minimal.
//
// Logika di file ini murni (tanpa platform channel/penyimpanan)
// supaya bisa diuji unit test. Persistensi ada di
// SettingsController; pemindaian folder ada di FolderScanService
// (native) dan SongRepository (MediaStore).

// Mode pindai perpustakaan lokal.
enum ScanMode {
  /// Semua audio di HP (MediaStore), perilaku lama.
  all,

  /// Hanya folder yang dipilih user lewat pemilih folder sistem.
  folders,
}

extension ScanModeInfo on ScanMode {
  String get id => name;

  String get label => switch (this) {
        ScanMode.all => 'Semua audio di HP',
        ScanMode.folders => 'Folder pilihan saja',
      };

  static ScanMode fromId(Object? raw) => switch (raw) {
        'folders' => ScanMode.folders,
        _ => ScanMode.all,
      };
}

/// Kelompok format yang bisa dicentang/dimatikan di filter scan.
enum ScanFormat {
  flac,
  wav,
  mp3,
  aacM4a,
  oggOpus,
}

extension ScanFormatInfo on ScanFormat {
  String get id => switch (this) {
        ScanFormat.flac => 'flac',
        ScanFormat.wav => 'wav',
        ScanFormat.mp3 => 'mp3',
        ScanFormat.aacM4a => 'aac_m4a',
        ScanFormat.oggOpus => 'ogg_opus',
      };

  String get label => switch (this) {
        ScanFormat.flac => 'FLAC',
        ScanFormat.wav => 'WAV',
        ScanFormat.mp3 => 'MP3',
        ScanFormat.aacM4a => 'AAC/M4A',
        ScanFormat.oggOpus => 'OGG/Opus',
      };

  String get extensionsLabel => switch (this) {
        ScanFormat.flac => '.flac',
        ScanFormat.wav => '.wav',
        ScanFormat.mp3 => '.mp3',
        ScanFormat.aacM4a => '.aac, .m4a',
        ScanFormat.oggOpus => '.ogg, .oga, .opus',
      };

  /// Ekstensi huruf kecil tanpa titik yang termasuk kelompok ini.
  Set<String> get extensions => switch (this) {
        ScanFormat.flac => const <String>{'flac'},
        ScanFormat.wav => const <String>{'wav', 'wave'},
        ScanFormat.mp3 => const <String>{'mp3'},
        ScanFormat.aacM4a => const <String>{'aac', 'm4a'},
        ScanFormat.oggOpus => const <String>{'ogg', 'oga', 'opus'},
      };

  static ScanFormat? fromId(Object? raw) {
    for (final format in ScanFormat.values) {
      if (format.id == raw) return format;
    }
    return null;
  }

  static ScanFormat? forExtension(String extension) {
    final ext = extension.trim().toLowerCase().replaceFirst('.', '');
    for (final format in ScanFormat.values) {
      if (format.extensions.contains(ext)) return format;
    }
    return null;
  }
}

/// Satu folder scan pilihan user: URI tree SAF (content://...) +
/// nama tampil. Izin persistennya dipegang Android; setelah
/// install ulang izin itu hilang dan folder mungkin perlu
/// ditambah lagi (UI/README menyatakannya terus terang).
class ScanFolder {
  const ScanFolder({required this.uri, required this.name});

  final String uri;
  final String name;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'uri': uri,
        'name': name,
      };

  /// Parse defensif: null bila uri kosong/bukan string.
  static ScanFolder? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final uri = raw['uri'];
    if (uri is! String || uri.trim().isEmpty) return null;
    final name = raw['name'];
    return ScanFolder(
      uri: uri.trim(),
      name: name is String && name.trim().isNotEmpty ? name.trim() : 'Folder',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ScanFolder && other.uri == uri && other.name == name;

  @override
  int get hashCode => Object.hash(uri, name);
}

/// Filter scan: format yang diterima + durasi minimal.
/// Berlaku untuk kedua mode scan, diterapkan saat pindai.
class ScanFilter {
  const ScanFilter({
    this.formats = const <ScanFormat>{
      ScanFormat.flac,
      ScanFormat.wav,
      ScanFormat.mp3,
      ScanFormat.aacM4a,
      ScanFormat.oggOpus,
    },
    this.minDurationSeconds = 0,
  });

  /// Pilihan durasi minimal yang ditawarkan UI (detik).
  static const List<int> durationOptions = <int>[0, 30, 60, 120, 180, 300];

  final Set<ScanFormat> formats;

  /// 0 = semua durasi. Selain itu lagu harus LEBIH dari nilai ini
  /// (label UI ">30 detik", ">1 menit", dst).
  final int minDurationSeconds;

  static String durationLabel(int seconds) => switch (seconds) {
        0 => 'Semua durasi',
        30 => '>30 detik',
        60 => '>1 menit',
        120 => '>2 menit',
        180 => '>3 menit',
        300 => '>5 menit',
        _ => '>$seconds detik',
      };

  String get summary {
    final formatText = formats.isEmpty
        ? 'tidak ada format'
        : formats.length == ScanFormat.values.length
            ? 'semua format'
            : (ScanFormat.values
                .where(formats.contains)
                .map((f) => f.label)
                .join(', '));
    return '$formatText • ${durationLabel(minDurationSeconds)}';
  }

  /// Ekstensi yang diterima filter (untuk pemindaian native agar
  /// file format lain tidak perlu dibaca metadatanya).
  Set<String> get acceptedExtensions => <String>{
        for (final format in formats) ...format.extensions,
      };

  /// Apakah file berekstensi [extension] berdurasi [durationMs]
  /// lolos filter. Durasi tidak diketahui (null/0) hanya lolos
  /// bila tidak ada durasi minimal.
  bool accepts(String extension, int? durationMs) {
    final format = ScanFormatInfo.forExtension(extension);
    if (format == null || !formats.contains(format)) return false;
    if (minDurationSeconds <= 0) return true;
    return (durationMs ?? 0) > minDurationSeconds * 1000;
  }

  ScanFilter copyWith({
    Set<ScanFormat>? formats,
    int? minDurationSeconds,
  }) {
    return ScanFilter(
      formats: formats ?? this.formats,
      minDurationSeconds: minDurationSeconds ?? this.minDurationSeconds,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'formats':
            ScanFormat.values.where(formats.contains).map((f) => f.id).toList(),
        'minDurationSeconds': minDurationSeconds,
      };

  /// Parse defensif dari cadangan/prefs. Nilai durasi yang bukan
  /// salah satu pilihan UI dibulatkan ke pilihan terdekat di
  /// bawahnya (atau 0); format tak dikenal dilewati. Field hilang
  /// = default (semua format, semua durasi), supaya cadangan lama
  /// tetap terbaca.
  static ScanFilter fromJson(Object? raw) {
    if (raw is! Map) return const ScanFilter();
    Set<ScanFormat> formats;
    final rawFormats = raw['formats'];
    if (rawFormats is List) {
      formats =
          rawFormats.map(ScanFormatInfo.fromId).whereType<ScanFormat>().toSet();
    } else {
      formats = const ScanFilter().formats;
    }
    var minDuration = 0;
    final rawDuration = raw['minDurationSeconds'];
    if (rawDuration is num) {
      final value = rawDuration.toInt();
      for (final option in durationOptions) {
        if (value >= option) minDuration = option;
      }
    }
    return ScanFilter(formats: formats, minDurationSeconds: minDuration);
  }

  @override
  bool operator ==(Object other) =>
      other is ScanFilter &&
      other.minDurationSeconds == minDurationSeconds &&
      other.formats.length == formats.length &&
      other.formats.containsAll(formats);

  @override
  int get hashCode =>
      Object.hash(minDurationSeconds, Object.hashAllUnordered(formats));
}

/// Gabungan mode + folder + filter scan.
class ScanSettings {
  const ScanSettings({
    this.mode = ScanMode.all,
    this.folders = const <ScanFolder>[],
    this.filter = const ScanFilter(),
  });

  final ScanMode mode;
  final List<ScanFolder> folders;
  final ScanFilter filter;

  bool get usesFolders => mode == ScanMode.folders;

  ScanSettings copyWith({
    ScanMode? mode,
    List<ScanFolder>? folders,
    ScanFilter? filter,
  }) {
    return ScanSettings(
      mode: mode ?? this.mode,
      folders: folders ?? this.folders,
      filter: filter ?? this.filter,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'mode': mode.id,
        'folders': folders.map((f) => f.toJson()).toList(),
        'filter': filter.toJson(),
      };

  /// Parse defensif; folder ganda (uri sama) didedupe, entri rusak
  /// dilewati. Cadangan lama tanpa field scan tidak sampai ke sini
  /// (pemanggil memeriksa keberadaan field-nya).
  static ScanSettings fromJson(Object? raw) {
    if (raw is! Map) return const ScanSettings();
    final folders = <ScanFolder>[];
    final seen = <String>{};
    final rawFolders = raw['folders'];
    if (rawFolders is List) {
      for (final item in rawFolders) {
        final folder = ScanFolder.fromJson(item);
        if (folder != null && seen.add(folder.uri)) folders.add(folder);
      }
    }
    return ScanSettings(
      mode: ScanModeInfo.fromId(raw['mode']),
      folders: folders,
      filter: ScanFilter.fromJson(raw['filter']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ScanSettings &&
      other.mode == mode &&
      other.filter == filter &&
      other.folders.length == folders.length &&
      other.folders.every(folders.contains);

  @override
  int get hashCode =>
      Object.hash(mode, filter, Object.hashAllUnordered(folders));
}

/// Ekstensi huruf kecil tanpa titik dari nama file; '' bila tidak ada.
String extensionOfFileName(String name) {
  final dot = name.lastIndexOf('.');
  if (dot <= 0 || dot == name.length - 1) return '';
  return name.substring(dot + 1).toLowerCase();
}

/// ID stabil positif untuk lagu folder (yang tidak punya ID
/// MediaStore), dari URI dokumennya: FNV-1a 32-bit. Dipakai untuk
/// favorit/riwayat sama seperti ID MediaStore lagu biasa.
int stableSongIdForUri(String uri) {
  var hash = 0x811c9dc5;
  for (final unit in uri.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return hash == 0 ? 1 : hash;
}
