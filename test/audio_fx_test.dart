import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/state/audio_fx_controller.dart';

void main() {
  test('preset EQ lengkap termasuk Pop/Klasik/Elektronik/Hip-Hop/Podcast',
      () {
    for (final name in <String>[
      'Flat', 'Bass Boost', 'Vokal', 'Rock', 'Jazz', 'Akustik',
      'Pop', 'Klasik', 'Elektronik', 'Hip-Hop', 'Podcast',
    ]) {
      expect(eqPresets[name], isNotNull, reason: name);
      expect(eqPresets[name]!.length, 5, reason: name);
    }
  });

  test('preset kustom round-trip JSON', () {
    const preset = CustomEqPreset(levels: <double>[3, 1, 0, 2, 4], preampDb: -2);
    final restored = CustomEqPreset.fromJson(preset.toJson());
    expect(restored.levels, preset.levels);
    expect(restored.preampDb, -2);
  });
}
