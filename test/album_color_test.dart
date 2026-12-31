import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/services/album_color_service.dart';
import 'package:music_player/state/settings_controller.dart';
import 'package:music_player/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<int> rgba(List<List<int>> pixels) =>
    pixels.expand((p) => <int>[...p, 255]).toList();

void main() {
  group('ekstraksi warna sampul', () {
    test('warna jenuh dominan menang atas latar abu-abu', () {
      final pixels = <List<int>>[
        for (var i = 0; i < 60; i++) <int>[120, 120, 120],
        for (var i = 0; i < 40; i++) <int>[200, 30, 60],
      ];
      final color = AlbumColorService.dominantColorFromRgba(rgba(pixels))!;
      final hsl = HSLColor.fromColor(color);
      expect(hsl.saturation, greaterThan(0.5));
      expect(hsl.hue, anyOf(lessThan(20), greaterThan(330)));
    });

    test('sampul monokrom menghasilkan warna netral', () {
      final pixels = <List<int>>[
        for (var i = 0; i < 50; i++) <int>[30, 30, 30],
        for (var i = 0; i < 50; i++) <int>[230, 230, 230],
      ];
      final color = AlbumColorService.dominantColorFromRgba(rgba(pixels))!;
      expect(HSLColor.fromColor(color).saturation, lessThan(0.12));
    });

    test('piksel transparan diabaikan', () {
      expect(
        AlbumColorService.dominantColorFromRgba(<int>[255, 0, 0, 0]),
        isNull,
      );
    });
  });

  group('adaptasi palet warna album', () {
    test('tema pastel: aksen soft terbaca, latar pastel album', () {
      final p = effectivePalette(
        noctuneThemes.first,
        NoctuneThemeStyle.cartoonSoft,
        const Color(0xFFD81B60),
      );
      final accentHsl = HSLColor.fromColor(p.accent);
      expect(accentHsl.lightness, closeTo(0.40, 0.02));
      expect(HSLColor.fromColor(p.background).lightness, greaterThan(0.85));
      // Teks tema tidak berubah: kontras tetap terjaga.
      expect(p.textPrimary, const Color(0xFF3D3654));
    });

    test('tema gelap: aksen versi terang warna album', () {
      final p = effectivePalette(
        noctuneThemes.first,
        NoctuneThemeStyle.glass,
        const Color(0xFF1B5E20),
      );
      expect(HSLColor.fromColor(p.accent).lightness, closeTo(0.72, 0.02));
      expect(HSLColor.fromColor(p.background).lightness, lessThan(0.2));
    });

    test('tanpa warna album palet sama seperti sebelumnya', () {
      final p = effectivePalette(
        noctuneThemes.first,
        NoctuneThemeStyle.cartoonSoft,
      );
      expect(p.accent, const Color(0xFF6D4FB8));
    });
  });

  test('toggle warna album default ON dan ikut cadangan', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final settings = SettingsController();
    await settings.load();
    expect(settings.albumColorTheme, isTrue);
    await settings.setAlbumColorTheme(false);
    expect(settings.exportJson()['albumColorTheme'], isFalse);
    await settings.importJson(<String, dynamic>{'albumColorTheme': true});
    expect(settings.albumColorTheme, isTrue);
    // Cadangan lama tanpa field tidak mengubah pilihan.
    await settings.importJson(<String, dynamic>{});
    expect(settings.albumColorTheme, isTrue);
  });
}
