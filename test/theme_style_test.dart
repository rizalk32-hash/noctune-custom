import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/state/settings_controller.dart';
import 'package:music_player/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

double contrast(Color a, Color b) {
  double lum(Color c) {
    double channel(double v) => v <= 0.03928
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * channel(c.r) +
        0.7152 * channel(c.g) +
        0.0722 * channel(c.b);
  }

  final la = lum(a);
  final lb = lum(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Jenis tema', () {
    test('lima jenis final dengan id stabil dan fallback aman', () {
      expect(
        NoctuneThemeStyle.values.map((s) => s.id),
        ['pastelAnime', 'comicPop', 'cartoonSoft', 'glass', 'amoled'],
      );
      for (final style in NoctuneThemeStyle.values) {
        expect(NoctuneThemeStyleInfo.fromId(style.id), style);
        expect(style.label, isNotEmpty);
        expect(style.description, isNotEmpty);
      }
      expect(
        NoctuneThemeStyleInfo.fromId('tidak-ada'),
        NoctuneThemeStyle.pastelAnime,
      );
      expect(NoctuneThemeStyleInfo.fromId(null), NoctuneThemeStyle.pastelAnime);
    });

    test('tema terang: teks gelap kontras cukup di latar & kartu', () {
      for (final style in NoctuneThemeStyle.values.where((s) => s.isLight)) {
        final p = effectivePalette(noctuneThemes.first, style);
        expect(contrast(p.textPrimary, p.background), greaterThan(7),
            reason: style.label);
        expect(contrast(p.textPrimary, p.card), greaterThan(7),
            reason: style.label);
        expect(contrast(p.textSecondary, p.background), greaterThan(4.5),
            reason: style.label);
        expect(contrast(p.accent, p.background), greaterThan(3.5),
            reason: style.label);
      }
    });

    test('pastel memakai palet bawaan, gelap memakai warna pilihan', () {
      final navy = paletteById('navy');
      final pastel = effectivePalette(navy, NoctuneThemeStyle.pastelAnime);
      expect(pastel.background, const Color(0xFFFFF3E8));
      expect(pastel.accent, isNot(navy.accent));

      final glass = effectivePalette(navy, NoctuneThemeStyle.glass);
      expect(glass.accent, navy.accent);
      expect(glass.card.a, lessThan(1)); // kartu kaca tembus pandang

      final amoled = effectivePalette(navy, NoctuneThemeStyle.amoled);
      expect(amoled.background, Colors.black);
      expect(amoled.accent, navy.accent);
    });

    test('ThemeData tiap jenis berbeda bentuk nyata', () {
      final palette = noctuneThemes.first;
      double cardRadius(NoctuneThemeStyle s) {
        final shape =
            buildAppTheme(palette, s).cardTheme.shape as RoundedRectangleBorder;
        return shape.borderRadius.resolve(TextDirection.ltr).topLeft.x;
      }

      expect(buildAppTheme(palette, NoctuneThemeStyle.pastelAnime).brightness,
          Brightness.light);
      expect(buildAppTheme(palette, NoctuneThemeStyle.glass).brightness,
          Brightness.dark);
      expect(cardRadius(NoctuneThemeStyle.cartoonSoft),
          greaterThan(cardRadius(NoctuneThemeStyle.pastelAnime)));
      expect(cardRadius(NoctuneThemeStyle.pastelAnime),
          greaterThan(cardRadius(NoctuneThemeStyle.comicPop)));
      expect(cardRadius(NoctuneThemeStyle.amoled), 8);

      final comic = buildAppTheme(palette, NoctuneThemeStyle.comicPop);
      final comicShape = comic.cardTheme.shape as RoundedRectangleBorder;
      expect(comicShape.side.width, 2);
      expect(comicShape.side.color, const Color(0xFF211915));
      expect(comic.navigationBarTheme.indicatorColor, const Color(0xFFFFC93C));
      expect(
        NoctuneStyleSpec.of(NoctuneThemeStyle.comicPop)
            .shadowsFor(effectivePalette(palette, NoctuneThemeStyle.comicPop))
            .single
            .blurRadius,
        0,
      );

      final amoled = buildAppTheme(palette, NoctuneThemeStyle.amoled);
      expect(amoled.scaffoldBackgroundColor, Colors.transparent);
      expect(amoled.navigationBarTheme.backgroundColor, Colors.black);
      expect(amoled.visualDensity, VisualDensity.compact);
    });

    test('pilihan persisten dan ikut ekspor/impor cadangan', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'v5_theme_style': 'comicPop',
      });
      final settings = SettingsController();
      await settings.load();
      expect(settings.themeStyle, NoctuneThemeStyle.comicPop);
      expect(settings.exportJson()['themeStyle'], 'comicPop');

      await settings.importJson(<String, dynamic>{
        'themeStyle': 'cartoonSoft',
      });
      expect(settings.themeStyle, NoctuneThemeStyle.cartoonSoft);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('v5_theme_style'), 'cartoonSoft');

      // Cadangan lama tanpa themeStyle tidak mengubah pilihan.
      await settings.importJson(<String, dynamic>{'theme': 'navy'});
      expect(settings.themeStyle, NoctuneThemeStyle.cartoonSoft);
      settings.dispose();
    });
  });
}
