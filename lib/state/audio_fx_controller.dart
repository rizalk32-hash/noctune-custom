import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/audio_handler.dart';

/// Satu band equalizer dari perangkat.
class EqBand {
  const EqBand({
    required this.index,
    required this.centerFreqHz,
    required this.minDb,
    required this.maxDb,
    required this.levelDb,
  });

  final int index;
  final int centerFreqHz;
  final double minDb;
  final double maxDb;
  final double levelDb;

  String get freqLabel => centerFreqHz >= 1000
      ? '${(centerFreqHz / 1000).toStringAsFixed(centerFreqHz % 1000 == 0 ? 0 : 1)} kHz'
      : '$centerFreqHz Hz';

  EqBand copyWith({double? levelDb}) => EqBand(
        index: index,
        centerFreqHz: centerFreqHz,
        minDb: minDb,
        maxDb: maxDb,
        levelDb: levelDb ?? this.levelDb,
      );
}

/// Perangkat output audio terdeteksi (USB DAC/kabel/Bluetooth/speaker).
class AudioOutputDevice {
  const AudioOutputDevice({
    required this.id,
    required this.name,
    required this.kind,
    required this.typeLabel,
    required this.isActive,
    required this.sampleRates,
    required this.bitDepths,
    this.channelCounts = const <int>[],
  });

  final int id;
  final String name;

  /// usb_dac | wired | bluetooth | speaker | hdmi | other
  final String kind;
  final String typeLabel;
  final bool isActive;
  final List<int> sampleRates;
  final List<String> bitDepths;

  /// Jumlah channel yang dilaporkan Android (mis. [2] stereo).
  final List<int> channelCounts;

  bool get isExternal => kind != 'speaker';

  /// Mis. "32bit/384kHz" dari kemampuan maksimum yang dilaporkan sistem.
  String? get capabilityLabel {
    if (sampleRates.isEmpty && bitDepths.isEmpty) return null;
    final maxRate = sampleRates.isEmpty
        ? null
        : sampleRates.reduce((a, b) => a > b ? a : b);
    final depth = bitDepths.isEmpty ? null : bitDepths.last;
    final rate = maxRate == null
        ? null
        : maxRate % 1000 == 0
            ? '${maxRate ~/ 1000}kHz'
            : '${(maxRate / 1000).toStringAsFixed(1)}kHz';
    if (depth != null && rate != null) return '$depth/$rate';
    return depth ?? rate;
  }

  String get displayLabel {
    final cap = capabilityLabel;
    return cap == null ? name : '$name • $cap';
  }

  factory AudioOutputDevice.fromMap(Map<dynamic, dynamic> map) {
    return AudioOutputDevice(
      id: (map['id'] as num?)?.toInt() ?? 0,
      name: map['name'] as String? ?? 'Output audio',
      kind: map['kind'] as String? ?? 'other',
      typeLabel: map['typeLabel'] as String? ?? 'Output audio',
      isActive: map['isActive'] as bool? ?? false,
      sampleRates: ((map['sampleRates'] as List?) ?? const [])
          .whereType<num>()
          .map((e) => e.toInt())
          .toList(),
      bitDepths: ((map['bitDepths'] as List?) ?? const [])
          .whereType<String>()
          .toList(),
      channelCounts: ((map['channelCounts'] as List?) ?? const [])
          .whereType<num>()
          .map((e) => e.toInt())
          .toList(),
    );
  }
}

/// Preset equalizer (kurva dB untuk 5 band; band lain diinterpolasi
/// sederhana dengan mengulang nilai terdekat).
const Map<String, List<double>> eqPresets = <String, List<double>>{
  'Flat': <double>[0, 0, 0, 0, 0],
  'Bass Boost': <double>[6, 4, 1, 0, 0],
  'Vokal': <double>[-2, 0, 4, 3, 1],
  'Rock': <double>[4, 2, -1, 2, 4],
  'Jazz': <double>[3, 1, 2, 3, 2],
  'Akustik': <double>[3, 2, 1, 2, 3],
  'Pop': <double>[3, 2, 1, 2, 3],
  'Klasik': <double>[2, 1, 0, 1, 2],
  'Elektronik': <double>[6, 3, 0, 2, 5],
  'Hip-Hop': <double>[6, 4, 1, 1, 3],
  'Podcast': <double>[-3, -1, 3, 4, 2],
};

/// Preset EQ kustom buatan pengguna (level per band + preamp).
class CustomEqPreset {
  const CustomEqPreset({required this.levels, required this.preampDb});
  final List<double> levels;
  final double preampDb;
  Map<String, dynamic> toJson() =>
      <String, dynamic>{'levels': levels, 'preamp': preampDb};
  factory CustomEqPreset.fromJson(Map<String, dynamic> json) =>
      CustomEqPreset(
        levels: ((json['levels'] as List?) ?? const [])
            .whereType<num>()
            .map((e) => e.toDouble())
            .toList(),
        preampDb: (json['preamp'] as num?)?.toDouble() ?? 0,
      );
}

/// Profil koreksi headphone sederhana (preset kurva, BUKAN data
/// AutoEQ resmi). Menerapkan kurva EQ yang sama seperti preset.
const Map<String, List<double>> headphoneProfiles = <String, List<double>>{
  'Netral (tanpa koreksi)': <double>[0, 0, 0, 0, 0],
  'Headphone bass-heavy': <double>[-4, -2, 0, 1, 1],
  'Headphone bright/treble tajam': <double>[1, 0, 0, -2, -4],
  'IEM V-shaped': <double>[-3, -1, 2, -1, -3],
  'Headphone mendem/kurang detail': <double>[-1, -1, 1, 3, 4],
};

/// Equalizer native + deteksi DAC/headphone.
///
/// Equalizer Android terpasang ke audio session just_audio; bila session
/// berubah (lagu/sumber baru), efek dipasang ulang otomatis.
/// Semua pengaturan tersimpan persisten.
class AudioFxController extends ChangeNotifier {
  AudioFxController({required this.handler}) {
    _sessionSub = handler.player.androidAudioSessionIdStream.listen((sid) {
      if (sid != null && sid != 0 && sid != _attachedSession) {
        unawaited(attach(sid));
      }
    });
    _deviceSub = _eventChannel.receiveBroadcastStream().listen(
      (event) {
        if (event is List) {
          _setDevices(
            event
                .whereType<Map<dynamic, dynamic>>()
                .map(AudioOutputDevice.fromMap)
                .toList(),
          );
        }
      },
      onError: (Object _) {},
    );
  }

  final MusicAudioHandler handler;

  static const MethodChannel _channel =
      MethodChannel('com.kunam.noctune/audio_fx');
  static const EventChannel _eventChannel =
      EventChannel('com.kunam.noctune/audio_devices');

  static const String _kEq = 'v5_eq_json';

  StreamSubscription<int?>? _sessionSub;
  StreamSubscription<dynamic>? _deviceSub;

  bool _supported = false;
  String? _error;
  List<EqBand> _bands = const <EqBand>[];
  bool _enabled = true;
  String _preset = 'Flat';
  double _bassBoost = 0; // 0..1
  double _virtualizer = 0; // 0..1
  double _preampDb = 0; // -6..+6, diterapkan sebagai gain volume
  bool _bassSupported = false;
  bool _virtualizerSupported = false;
  int? _attachedSession;
  List<double> _savedLevels = const <double>[];
  String _headphoneProfile = 'Netral (tanpa koreksi)';
  Map<String, CustomEqPreset> _customPresets = <String, CustomEqPreset>{};

  List<AudioOutputDevice> _devices = const <AudioOutputDevice>[];
  String? _lastActiveKey;
  final StreamController<AudioOutputDevice> _deviceChanges =
      StreamController<AudioOutputDevice>.broadcast();

  bool get supported => _supported;
  String? get error => _error;
  List<EqBand> get bands => _bands;
  bool get enabled => _enabled;
  String get preset => _preset;
  double get bassBoost => _bassBoost;
  double get virtualizer => _virtualizer;
  double get preampDb => _preampDb;
  bool get bassSupported => _bassSupported;
  bool get virtualizerSupported => _virtualizerSupported;
  String get headphoneProfile => _headphoneProfile;
  Map<String, CustomEqPreset> get customPresets =>
      Map<String, CustomEqPreset>.unmodifiable(_customPresets);

  /// Perkiraan headroom: preamp + gain band tertinggi (dB).
  /// Di atas 0 dB berisiko clipping pada lagu yang sudah keras.
  double get peakGainDb {
    var peak = 0.0;
    for (final b in _bands) {
      if (b.levelDb > peak) peak = b.levelDb;
    }
    return _preampDb + peak;
  }

  String get headroomLabel {
    final peak = peakGainDb;
    if (peak <= 0) return 'Headroom aman (${peak.toStringAsFixed(0)} dB)';
    if (peak <= 3) {
      return 'Headroom sempit (+${peak.toStringAsFixed(0)} dB), '
          'lagu keras bisa clipping';
    }
    return 'Risiko clipping tinggi (+${peak.toStringAsFixed(0)} dB), '
        'turunkan preamp/band tertinggi';
  }
  List<AudioOutputDevice> get devices => _devices;

  AudioOutputDevice? get activeDevice {
    for (final d in _devices) {
      if (d.isActive) return d;
    }
    return _devices.isEmpty ? null : _devices.first;
  }

  /// Event saat output aktif berganti (untuk snackbar).
  Stream<AudioOutputDevice> get deviceChanges => _deviceChanges.stream;

  String get eqBadgeLabel => _enabled && _preset != 'Flat'
      ? 'EQ: ${_preset.toUpperCase()}'
      : 'EQ: FLAT';

  void _setDevices(List<AudioOutputDevice> devices) {
    _devices = devices;
    final active = activeDevice;
    final key = active == null ? null : '${active.kind}:${active.name}';
    if (key != null && _lastActiveKey != null && key != _lastActiveKey) {
      _deviceChanges.add(active!);
    }
    _lastActiveKey = key;
    notifyListeners();
  }

  Future<void> refreshDevices() async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('getDevices');
      if (raw != null) {
        _setDevices(
          raw
              .whereType<Map<dynamic, dynamic>>()
              .map(AudioOutputDevice.fromMap)
              .toList(),
        );
      }
    } catch (_) {
      // Deteksi perangkat gagal: UI menampilkan keadaan kosong.
    }
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kEq);
      if (raw != null && raw.isNotEmpty) {
        final json = jsonDecode(raw) as Map<String, dynamic>;
        _enabled = json['enabled'] as bool? ?? true;
        _preset = json['preset'] as String? ?? 'Flat';
        _bassBoost = (json['bass'] as num?)?.toDouble() ?? 0;
        _virtualizer = (json['virt'] as num?)?.toDouble() ?? 0;
        _preampDb = (json['preamp'] as num?)?.toDouble() ?? 0;
        _headphoneProfile =
            json['profile'] as String? ?? 'Netral (tanpa koreksi)';
        _savedLevels = ((json['levels'] as List?) ?? const [])
            .whereType<num>()
            .map((e) => e.toDouble())
            .toList();
        final rawCustom = json['customPresets'];
        if (rawCustom is Map<String, dynamic>) {
          _customPresets = <String, CustomEqPreset>{
            for (final e in rawCustom.entries)
              if (e.value is Map<String, dynamic>)
                e.key: CustomEqPreset.fromJson(
                  e.value as Map<String, dynamic>,
                ),
          };
        }
      }
    } catch (_) {}
    await refreshDevices();
    final sid = handler.player.androidAudioSessionId;
    if (sid != null && sid != 0) await attach(sid);
    notifyListeners();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kEq,
      jsonEncode(<String, dynamic>{
        'enabled': _enabled,
        'preset': _preset,
        'bass': _bassBoost,
        'virt': _virtualizer,
        'preamp': _preampDb,
        'profile': _headphoneProfile,
        'levels': _bands.isNotEmpty
            ? _bands.map((b) => b.levelDb).toList()
            : _savedLevels,
        'customPresets': <String, dynamic>{
          for (final e in _customPresets.entries) e.key: e.value.toJson(),
        },
      }),
    );
  }

  /// Pasang efek ke audio session [sessionId] dan terapkan simpanan.
  Future<void> attach(int sessionId) async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'attach',
        <String, dynamic>{'sessionId': sessionId},
      );
      if (result == null) return;
      _supported = result['supported'] as bool? ?? false;
      _error = result['error'] as String?;
      _bassSupported = result['bassSupported'] as bool? ?? false;
      _virtualizerSupported = result['virtualizerSupported'] as bool? ?? false;
      final rawBands = (result['bands'] as List?) ?? const [];
      _bands = rawBands.whereType<Map<dynamic, dynamic>>().map((m) {
        return EqBand(
          index: (m['index'] as num).toInt(),
          centerFreqHz: (m['centerFreqHz'] as num).toInt(),
          minDb: (m['minDb'] as num).toDouble(),
          maxDb: (m['maxDb'] as num).toDouble(),
          levelDb: (m['levelDb'] as num).toDouble(),
        );
      }).toList();
      if (_supported) {
        _attachedSession = sessionId;
        // Terapkan level tersimpan (atau preset) ke session baru.
        if (_savedLevels.length == _bands.length && _savedLevels.isNotEmpty) {
          for (var i = 0; i < _bands.length; i++) {
            await _applyBand(i, _savedLevels[i]);
          }
        } else if (eqPresets.containsKey(_preset)) {
          await _applyCurve(eqPresets[_preset]!);
        }
        await _channel.invokeMethod<void>(
          'setEnabled',
          <String, dynamic>{'enabled': _enabled},
        );
        await _channel.invokeMethod<void>(
          'setBassBoost',
          <String, dynamic>{'strength': (_bassBoost * 1000).round()},
        );
        await _channel.invokeMethod<void>(
          'setVirtualizer',
          <String, dynamic>{'strength': (_virtualizer * 1000).round()},
        );
      }
    } catch (e) {
      _supported = false;
      _error = 'Equalizer tidak tersedia: $e';
    }
    notifyListeners();
  }

  Future<void> _applyBand(int index, double db) async {
    if (index < 0 || index >= _bands.length) return;
    final band = _bands[index];
    final clamped = db.clamp(band.minDb, band.maxDb);
    _bands = <EqBand>[
      for (var i = 0; i < _bands.length; i++)
        i == index ? band.copyWith(levelDb: clamped) : _bands[i],
    ];
    try {
      await _channel.invokeMethod<void>(
        'setBandLevel',
        <String, dynamic>{'index': index, 'db': clamped},
      );
    } catch (_) {}
  }

  Future<void> _applyCurve(List<double> curve) async {
    for (var i = 0; i < _bands.length; i++) {
      final db = curve.isEmpty
          ? 0.0
          : curve[(i * curve.length / _bands.length)
              .floor()
              .clamp(0, curve.length - 1)];
      await _applyBand(i, db);
    }
  }

  Future<void> setEnabled(bool value) async {
    _enabled = value;
    notifyListeners();
    try {
      await _channel.invokeMethod<void>(
        'setEnabled',
        <String, dynamic>{'enabled': value},
      );
    } catch (_) {}
    await _save();
  }

  Future<void> setBandLevel(int index, double db) async {
    _preset = 'Kustom';
    await _applyBand(index, db);
    notifyListeners();
    await _save();
  }

  Future<void> applyPreset(String name) async {
    _preset = name;
    final curve = eqPresets[name];
    if (curve != null) await _applyCurve(curve);
    notifyListeners();
    await _save();
  }

  Future<void> applyHeadphoneProfile(String name) async {
    _headphoneProfile = name;
    final curve = headphoneProfiles[name];
    if (curve != null) {
      _preset = 'Kustom';
      await _applyCurve(curve);
    }
    notifyListeners();
    await _save();
  }

  Future<void> setBassBoost(double value) async {
    _bassBoost = value.clamp(0, 1);
    notifyListeners();
    try {
      await _channel.invokeMethod<void>(
        'setBassBoost',
        <String, dynamic>{'strength': (_bassBoost * 1000).round()},
      );
    } catch (_) {}
    await _save();
  }

  Future<void> setVirtualizer(double value) async {
    _virtualizer = value.clamp(0, 1);
    notifyListeners();
    try {
      await _channel.invokeMethod<void>(
        'setVirtualizer',
        <String, dynamic>{'strength': (_virtualizer * 1000).round()},
      );
    } catch (_) {}
    await _save();
  }

  /// Preamp diterapkan sebagai gain volume pemutar (dibatasi agar tidak
  /// clipping berlebihan). Nilai positif menaikkan volume efektif.
  Future<void> setPreampDb(double db, double baseVolume) async {
    _preampDb = db.clamp(-6, 6);
    notifyListeners();
    await applyPreamp(baseVolume);
    await _save();
  }

  Future<void> applyPreamp(double baseVolume) async {
    final gain = _enabled ? _preampDb : 0.0;
    final factor = gain <= 0 ? 1.0 + gain / 12 : 1.0;
    // Preamp negatif menurunkan level; positif dibatasi volume maks 1.0
    // oleh just_audio, jadi tidak memaksa clipping digital.
    await handler.setVolumeValue((baseVolume * factor).clamp(0.0, 1.0));
  }

  /// Simpan kurva saat ini sebagai preset kustom bernama.
  Future<void> saveCustomPreset(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || _bands.isEmpty) return;
    _customPresets = <String, CustomEqPreset>{
      ..._customPresets,
      trimmed: CustomEqPreset(
        levels: _bands.map((b) => b.levelDb).toList(),
        preampDb: _preampDb,
      ),
    };
    _preset = trimmed;
    notifyListeners();
    await _save();
  }

  Future<void> applyCustomPreset(String name, double baseVolume) async {
    final preset = _customPresets[name];
    if (preset == null) return;
    _preset = name;
    for (var i = 0; i < _bands.length && i < preset.levels.length; i++) {
      await _applyBand(i, preset.levels[i]);
    }
    _preampDb = preset.preampDb.clamp(-6, 6);
    await applyPreamp(baseVolume);
    notifyListeners();
    await _save();
  }

  Future<void> deleteCustomPreset(String name) async {
    _customPresets = <String, CustomEqPreset>{..._customPresets}
      ..remove(name);
    if (_preset == name) _preset = 'Kustom';
    notifyListeners();
    await _save();
  }

  /// Reset EQ ke flat: band 0 dB, preamp/bass/virtualizer 0.
  Future<void> resetEq(double baseVolume) async {
    _preset = 'Flat';
    _preampDb = 0;
    _bassBoost = 0;
    _virtualizer = 0;
    for (var i = 0; i < _bands.length; i++) {
      await _applyBand(i, 0);
    }
    try {
      await _channel.invokeMethod<void>(
        'setBassBoost',
        <String, dynamic>{'strength': 0},
      );
      await _channel.invokeMethod<void>(
        'setVirtualizer',
        <String, dynamic>{'strength': 0},
      );
    } catch (_) {}
    await applyPreamp(baseVolume);
    notifyListeners();
    await _save();
  }

  /// Ekspor EQ untuk cadangan JSON (tanpa rahasia apa pun).
  Map<String, dynamic> exportJson() => <String, dynamic>{
        'enabled': _enabled,
        'preset': _preset,
        'bass': _bassBoost,
        'virt': _virtualizer,
        'preamp': _preampDb,
        'profile': _headphoneProfile,
        'levels': _bands.isNotEmpty
            ? _bands.map((b) => b.levelDb).toList()
            : _savedLevels,
        'customPresets': <String, dynamic>{
          for (final e in _customPresets.entries) e.key: e.value.toJson(),
        },
      };

  /// Impor EQ dari cadangan; diterapkan ke session aktif bila ada.
  Future<void> importJson(Map<String, dynamic> json) async {
    _enabled = json['enabled'] as bool? ?? _enabled;
    _preset = json['preset'] as String? ?? _preset;
    _bassBoost = ((json['bass'] as num?)?.toDouble() ?? _bassBoost)
        .clamp(0, 1);
    _virtualizer =
        ((json['virt'] as num?)?.toDouble() ?? _virtualizer).clamp(0, 1);
    _preampDb =
        ((json['preamp'] as num?)?.toDouble() ?? _preampDb).clamp(-6, 6);
    _headphoneProfile =
        json['profile'] as String? ?? _headphoneProfile;
    _savedLevels = ((json['levels'] as List?) ?? const [])
        .whereType<num>()
        .map((e) => e.toDouble())
        .toList();
    final rawCustom = json['customPresets'];
    if (rawCustom is Map<String, dynamic>) {
      _customPresets = <String, CustomEqPreset>{
        for (final e in rawCustom.entries)
          if (e.value is Map<String, dynamic>)
            e.key:
                CustomEqPreset.fromJson(e.value as Map<String, dynamic>),
      };
    }
    if (_supported) {
      for (var i = 0; i < _bands.length && i < _savedLevels.length; i++) {
        await _applyBand(i, _savedLevels[i]);
      }
      try {
        await _channel.invokeMethod<void>(
          'setEnabled',
          <String, dynamic>{'enabled': _enabled},
        );
        await _channel.invokeMethod<void>(
          'setBassBoost',
          <String, dynamic>{'strength': (_bassBoost * 1000).round()},
        );
        await _channel.invokeMethod<void>(
          'setVirtualizer',
          <String, dynamic>{'strength': (_virtualizer * 1000).round()},
        );
      } catch (_) {}
    }
    notifyListeners();
    await _save();
  }

  @override
  void dispose() {
    _sessionSub?.cancel();
    _deviceSub?.cancel();
    _deviceChanges.close();
    super.dispose();
  }
}
