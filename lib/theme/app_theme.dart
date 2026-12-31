import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Palet satu tema warna Noctune (6 tema, pilihan tersimpan permanen).
/// Warna ini dipakai jenis tema gelap (Kaca, AMOLED Flat); jenis tema
/// pastel terang memakai palet bawaannya sendiri agar kontras teks
/// tetap terbaca.
class NoctunePalette extends ThemeExtension<NoctunePalette> {
  const NoctunePalette({
    required this.id,
    required this.name,
    required this.background,
    required this.card,
    required this.cardAlt,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.onAccent,
  });

  final String id;
  final String name;
  final Color background;
  final Color card;
  final Color cardAlt;
  final Color textPrimary;
  final Color textSecondary;
  final Color accent;
  final Color onAccent;

  Color get surface => cardAlt;
  Color get surfaceLight => card;
  Color get accentDark => accent;

  @override
  NoctunePalette copyWith({
    String? id,
    String? name,
    Color? background,
    Color? card,
    Color? cardAlt,
    Color? textPrimary,
    Color? textSecondary,
    Color? accent,
    Color? onAccent,
  }) => NoctunePalette(
    id: id ?? this.id,
    name: name ?? this.name,
    background: background ?? this.background,
    card: card ?? this.card,
    cardAlt: cardAlt ?? this.cardAlt,
    textPrimary: textPrimary ?? this.textPrimary,
    textSecondary: textSecondary ?? this.textSecondary,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
  );

  @override
  NoctunePalette lerp(ThemeExtension<NoctunePalette>? other, double t) {
    if (other is! NoctunePalette) return this;
    return NoctunePalette(
      id: t < 0.5 ? id : other.id,
      name: t < 0.5 ? name : other.name,
      background: Color.lerp(background, other.background, t)!,
      card: Color.lerp(card, other.card, t)!,
      cardAlt: Color.lerp(cardAlt, other.cardAlt, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
    );
  }
}

const List<NoctunePalette> noctuneThemes = <NoctunePalette>[
  NoctunePalette(
    id: 'indigo',
    name: 'Indigo Monochrome',
    background: Color(0xFF171423),
    card: Color(0xFF2A2738),
    cardAlt: Color(0xFF232030),
    textPrimary: Color(0xFFE6E3F5),
    textSecondary: Color(0xFFA49FC0),
    accent: Color(0xFFCFC9F5),
    onAccent: Color(0xFF211D33),
  ),
  NoctunePalette(
    id: 'navy',
    name: 'Noctune Navy',
    background: Color(0xFF050B18),
    card: Color(0xFF0D1F42),
    cardAlt: Color(0xFF0A1730),
    textPrimary: Color(0xFFEAF2FF),
    textSecondary: Color(0xFF8499BB),
    accent: Color(0xFF57A8FF),
    onAccent: Color(0xFF04122E),
  ),
  NoctunePalette(
    id: 'emerald',
    name: 'Emerald Night',
    background: Color(0xFF04140F),
    card: Color(0xFF0D2B21),
    cardAlt: Color(0xFF092018),
    textPrimary: Color(0xFFE6FFF4),
    textSecondary: Color(0xFF84B8A2),
    accent: Color(0xFF2ECC8F),
    onAccent: Color(0xFF032117),
  ),
  NoctunePalette(
    id: 'crimson',
    name: 'Crimson Velvet',
    background: Color(0xFF18060C),
    card: Color(0xFF33101C),
    cardAlt: Color(0xFF280B15),
    textPrimary: Color(0xFFFFE9EE),
    textSecondary: Color(0xFFC08A97),
    accent: Color(0xFFFF5F7E),
    onAccent: Color(0xFF2E0510),
  ),
  NoctunePalette(
    id: 'amber',
    name: 'Amber Glow',
    background: Color(0xFF170F02),
    card: Color(0xFF33230A),
    cardAlt: Color(0xFF281B06),
    textPrimary: Color(0xFFFFF3DF),
    textSecondary: Color(0xFFC2A878),
    accent: Color(0xFFFFB340),
    onAccent: Color(0xFF2E1D03),
  ),
  NoctunePalette(
    id: 'violet',
    name: 'Violet Dream',
    background: Color(0xFF120826),
    card: Color(0xFF281650),
    cardAlt: Color(0xFF1D1040),
    textPrimary: Color(0xFFF0EAFF),
    textSecondary: Color(0xFFA393CC),
    accent: Color(0xFFA678FF),
    onAccent: Color(0xFF1A0B38),
  ),
];

NoctunePalette paletteById(String? id) => noctuneThemes.firstWhere(
  (p) => p.id == id,
  orElse: () => noctuneThemes.first,
);

/// Jenis tema: mengubah bentuk/tampilan nyata (radius, outline,
/// bayangan, latar, kepadatan), bukan cuma warna. Terpisah dari 6
/// tema warna; tema pastel terang memakai palet bawaannya.
enum NoctuneThemeStyle { pastelAnime, comicPop, cartoonSoft, glass, amoled }

extension NoctuneThemeStyleInfo on NoctuneThemeStyle {
  String get id => name;

  String get label => switch (this) {
    NoctuneThemeStyle.pastelAnime => 'Pastel Anime',
    NoctuneThemeStyle.comicPop => 'Comic Pop',
    NoctuneThemeStyle.cartoonSoft => 'Kartun Lembut',
    NoctuneThemeStyle.glass => 'Kaca',
    NoctuneThemeStyle.amoled => 'AMOLED Flat',
  };

  String get description => switch (this) {
    NoctuneThemeStyle.pastelAnime =>
      'Krem/pink pastel terang, kartu putih susu, doodle bintang & hati',
    NoctuneThemeStyle.comicPop =>
      'Krem komik, outline hitam tebal, bayangan offset keras, warna pop',
    NoctuneThemeStyle.cartoonSoft =>
      'Mint/lavender pastel, kartu empuk sangat membulat, tombol bulat',
    NoctuneThemeStyle.glass =>
      'Gelap kaca, outline tipis, radius besar, latar gradasi berbintang',
    NoctuneThemeStyle.amoled =>
      'Hitam pekat, kartu flat tanpa outline, radius kecil, teks tegas',
  };

  bool get isLight => switch (this) {
    NoctuneThemeStyle.pastelAnime ||
    NoctuneThemeStyle.comicPop ||
    NoctuneThemeStyle.cartoonSoft => true,
    NoctuneThemeStyle.glass || NoctuneThemeStyle.amoled => false,
  };

  static NoctuneThemeStyle fromId(String? id) =>
      NoctuneThemeStyle.values.firstWhere(
        (s) => s.name == id,
        orElse: () => NoctuneThemeStyle.pastelAnime,
      );
}

/// Spesifikasi bentuk satu jenis tema, tersedia sebagai
/// ThemeExtension agar komponen bersama bisa mengikuti gaya aktif
/// tanpa tahu detail tiap jenis.
class NoctuneStyleSpec extends ThemeExtension<NoctuneStyleSpec> {
  const NoctuneStyleSpec({
    required this.kind,
    required this.cardRadius,
    required this.buttonRadius,
    required this.chipRadius,
    required this.outlineWidth,
    required this.outlineAlpha,
    required this.elevation,
    required this.density,
    required this.titleWeight,
    required this.dividerThickness,
    this.hardShadow = false,
    this.outlineColor,
    this.popColor,
    this.onPopColor,
  });

  final NoctuneThemeStyle kind;
  final double cardRadius;
  final double buttonRadius;
  final double chipRadius;
  final double outlineWidth;

  /// Alpha outline dari warna aksen/teks (diabaikan bila
  /// [outlineColor] diisi, mis. hitam Comic Pop).
  final double outlineAlpha;
  final double elevation;
  final VisualDensity density;
  final FontWeight titleWeight;
  final double dividerThickness;

  /// Bayangan offset keras tanpa blur (Comic Pop).
  final bool hardShadow;
  final Color? outlineColor;

  /// Warna pop untuk indikator/chip terpilih (Comic Pop kuning).
  final Color? popColor;
  final Color? onPopColor;

  static NoctuneStyleSpec of(NoctuneThemeStyle kind) => switch (kind) {
    NoctuneThemeStyle.pastelAnime => const NoctuneStyleSpec(
      kind: NoctuneThemeStyle.pastelAnime,
      cardRadius: 24,
      buttonRadius: 999,
      chipRadius: 999,
      outlineWidth: 1,
      outlineAlpha: 0.18,
      elevation: 0,
      density: VisualDensity.standard,
      titleWeight: FontWeight.w700,
      dividerThickness: 1,
    ),
    NoctuneThemeStyle.comicPop => const NoctuneStyleSpec(
      kind: NoctuneThemeStyle.comicPop,
      cardRadius: 14,
      buttonRadius: 12,
      chipRadius: 10,
      outlineWidth: 2,
      outlineAlpha: 1,
      elevation: 0,
      density: VisualDensity.standard,
      titleWeight: FontWeight.w900,
      dividerThickness: 2,
      hardShadow: true,
      outlineColor: Color(0xFF211915),
      popColor: Color(0xFFFFC93C),
      onPopColor: Color(0xFF211915),
    ),
    NoctuneThemeStyle.cartoonSoft => const NoctuneStyleSpec(
      kind: NoctuneThemeStyle.cartoonSoft,
      cardRadius: 30,
      buttonRadius: 999,
      chipRadius: 999,
      outlineWidth: 0,
      outlineAlpha: 0,
      elevation: 0,
      density: VisualDensity.comfortable,
      titleWeight: FontWeight.w800,
      dividerThickness: 1,
    ),
    NoctuneThemeStyle.glass => const NoctuneStyleSpec(
      kind: NoctuneThemeStyle.glass,
      cardRadius: 22,
      buttonRadius: 16,
      chipRadius: 999,
      outlineWidth: 1,
      outlineAlpha: 0.28,
      elevation: 0,
      density: VisualDensity.standard,
      titleWeight: FontWeight.w700,
      dividerThickness: 1,
    ),
    NoctuneThemeStyle.amoled => const NoctuneStyleSpec(
      kind: NoctuneThemeStyle.amoled,
      cardRadius: 8,
      buttonRadius: 8,
      chipRadius: 8,
      outlineWidth: 0,
      outlineAlpha: 0,
      elevation: 0,
      density: VisualDensity.compact,
      titleWeight: FontWeight.w800,
      dividerThickness: 1,
    ),
  };

  Color outlineFor(NoctunePalette palette) =>
      outlineColor ??
      (kind.isLight ? palette.accent : palette.textPrimary).withValues(
        alpha: outlineAlpha,
      );

  BorderSide sideFor(NoctunePalette palette) => outlineWidth <= 0
      ? BorderSide.none
      : BorderSide(color: outlineFor(palette), width: outlineWidth);

  RoundedRectangleBorder shapeFor(NoctunePalette palette, [double? radius]) =>
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius ?? cardRadius),
        side: sideFor(palette),
      );

  List<BoxShadow> shadowsFor(NoctunePalette palette) => switch (kind) {
    NoctuneThemeStyle.comicPop => const <BoxShadow>[
      BoxShadow(color: Color(0xFF211915), offset: Offset(4, 4), blurRadius: 0),
    ],
    NoctuneThemeStyle.pastelAnime => <BoxShadow>[
      BoxShadow(
        color: palette.accent.withValues(alpha: 0.14),
        offset: const Offset(0, 6),
        blurRadius: 18,
      ),
    ],
    NoctuneThemeStyle.cartoonSoft => <BoxShadow>[
      BoxShadow(
        color: palette.accent.withValues(alpha: 0.20),
        offset: const Offset(0, 8),
        blurRadius: 24,
      ),
    ],
    NoctuneThemeStyle.glass => <BoxShadow>[
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.28),
        offset: const Offset(0, 8),
        blurRadius: 24,
      ),
    ],
    NoctuneThemeStyle.amoled => const <BoxShadow>[],
  };

  /// Dekorasi kartu bersama sesuai jenis tema aktif.
  BoxDecoration decoration(
    NoctunePalette palette, {
    Color? color,
    double? radius,
  }) => BoxDecoration(
    color: color ?? palette.card,
    borderRadius: BorderRadius.circular(radius ?? cardRadius),
    border: outlineWidth <= 0
        ? null
        : Border.all(color: outlineFor(palette), width: outlineWidth),
    boxShadow: shadowsFor(palette),
  );

  @override
  NoctuneStyleSpec copyWith({NoctuneThemeStyle? kind}) =>
      kind == null || kind == this.kind ? this : NoctuneStyleSpec.of(kind);

  @override
  NoctuneStyleSpec lerp(ThemeExtension<NoctuneStyleSpec>? other, double t) =>
      t < 0.5 ? this : (other is NoctuneStyleSpec ? other : this);
}

/// Palet efektif untuk [kind]: tema pastel memakai palet bawaannya
/// (teks gelap di latar terang agar kontras cukup), Kaca/AMOLED
/// memakai [palette] warna pilihan user yang disesuaikan bentuknya.
NoctunePalette effectivePalette(
  NoctunePalette palette,
  NoctuneThemeStyle kind, [
  Color? albumColor,
]) {
  final base = switch (kind) {
    NoctuneThemeStyle.pastelAnime => const NoctunePalette(
      id: 'pastel_anime',
      name: 'Pastel Anime',
      background: Color(0xFFFFF3E8),
      card: Color(0xFFFFFBF5),
      cardAlt: Color(0xFFFFE9EE),
      textPrimary: Color(0xFF4A2F35),
      textSecondary: Color(0xFF7D5A62),
      accent: Color(0xFFB83A68),
      onAccent: Color(0xFFFFFFFF),
    ),
    NoctuneThemeStyle.comicPop => const NoctunePalette(
      id: 'comic_pop',
      name: 'Comic Pop',
      background: Color(0xFFFFF1CF),
      card: Color(0xFFFFFDF4),
      cardAlt: Color(0xFFFFE3A3),
      textPrimary: Color(0xFF211915),
      textSecondary: Color(0xFF5C4A3A),
      accent: Color(0xFFC53030),
      onAccent: Color(0xFFFFFFFF),
    ),
    NoctuneThemeStyle.cartoonSoft => const NoctunePalette(
      id: 'cartoon_soft',
      name: 'Kartun Lembut',
      background: Color(0xFFEAF6F1),
      card: Color(0xFFFDFBFF),
      cardAlt: Color(0xFFE9E2FA),
      textPrimary: Color(0xFF3D3654),
      textSecondary: Color(0xFF655D84),
      accent: Color(0xFF6D4FB8),
      onAccent: Color(0xFFFFFFFF),
    ),
    NoctuneThemeStyle.glass => palette.copyWith(
      card: palette.card.withValues(alpha: 0.55),
      cardAlt: palette.cardAlt.withValues(alpha: 0.45),
    ),
    NoctuneThemeStyle.amoled => palette.copyWith(
      background: const Color(0xFF000000),
      card: const Color(0xFF0B0B0D),
      cardAlt: const Color(0xFF050506),
      textPrimary: const Color(0xFFF5F5F7),
    ),
  };
  if (albumColor == null) return base;
  return adaptPaletteToAlbum(base, kind, albumColor);
}

/// Sesuaikan palet dengan warna sampul album: aksen, latar, dan
/// kartu ditint warna album, teks tetap warna tema agar kontras
/// terjaga. Tema pastel terang memakai versi soft/pastel warna
/// album; tema gelap memakai versi terangnya.
NoctunePalette adaptPaletteToAlbum(
  NoctunePalette base,
  NoctuneThemeStyle kind,
  Color albumColor,
) {
  final hsl = HSLColor.fromColor(albumColor);
  final sat = hsl.saturation;
  if (kind.isLight) {
    final accent = hsl
        .withSaturation(sat < 0.12 ? sat : sat.clamp(0.35, 0.75))
        .withLightness(sat < 0.12 ? 0.38 : 0.40)
        .toColor();
    final pastelBg = hsl
        .withSaturation(sat < 0.12 ? 0.04 : sat.clamp(0.25, 0.55))
        .withLightness(0.93)
        .toColor();
    final pastelCardAlt = hsl
        .withSaturation(sat < 0.12 ? 0.05 : sat.clamp(0.30, 0.60))
        .withLightness(0.90)
        .toColor();
    return base.copyWith(
      background: Color.lerp(base.background, pastelBg, 0.65),
      cardAlt: Color.lerp(base.cardAlt, pastelCardAlt, 0.60),
      accent: accent,
      onAccent: Colors.white,
    );
  }
  final accent = hsl
      .withSaturation(sat < 0.12 ? sat : sat.clamp(0.40, 0.85))
      .withLightness(sat < 0.12 ? 0.78 : 0.72)
      .toColor();
  final deep = hsl
      .withSaturation(sat < 0.12 ? 0.03 : sat.clamp(0.30, 0.70))
      .withLightness(0.10)
      .toColor();
  final deepCard = hsl
      .withSaturation(sat < 0.12 ? 0.03 : sat.clamp(0.25, 0.60))
      .withLightness(0.16)
      .toColor();
  return base.copyWith(
    background: kind == NoctuneThemeStyle.amoled
        ? Color.lerp(base.background, deep, 0.45)
        : Color.lerp(base.background, deep, 0.70),
    card: Color.lerp(base.card, deepCard, 0.55),
    cardAlt: Color.lerp(base.cardAlt, deepCard, 0.55),
    accent: accent,
    onAccent: const Color(0xFF14100A),
  );
}

extension NoctuneThemeContext on BuildContext {
  NoctunePalette get palette =>
      Theme.of(this).extension<NoctunePalette>() ?? noctuneThemes.first;

  NoctuneStyleSpec get styleSpec =>
      Theme.of(this).extension<NoctuneStyleSpec>() ??
      NoctuneStyleSpec.of(NoctuneThemeStyle.pastelAnime);
}

/// Palet statis lama; kode baru memakai context.palette.
class AppColors {
  AppColors._();
  static const Color background = Color(0xFF171423);
  static const Color surface = Color(0xFF232030);
  static const Color surfaceLight = Color(0xFF2A2738);
  static const Color accent = Color(0xFFCFC9F5);
  static const Color accentDark = Color(0xFF9B93D9);
  static const Color textPrimary = Color(0xFFE6E3F5);
  static const Color textSecondary = Color(0xFFA49FC0);
}

ThemeData buildAppTheme(
  NoctunePalette palette, [
  NoctuneThemeStyle kind = NoctuneThemeStyle.pastelAnime,
  Color? albumColor,
]) {
  final p = effectivePalette(palette, kind, albumColor);
  final spec = NoctuneStyleSpec.of(kind);
  final brightness = kind.isLight ? Brightness.light : Brightness.dark;
  final selectedChip = spec.popColor ?? p.accent;
  final onSelectedChip = spec.onPopColor ?? p.onAccent;
  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(spec.buttonRadius),
    side: spec.sideFor(p),
  );
  final textTheme =
      (kind.isLight
              ? Typography.material2021().black
              : Typography.material2021().white)
          .apply(bodyColor: p.textPrimary, displayColor: p.textPrimary)
          .copyWith(
            titleLarge: TextStyle(
              color: p.textPrimary,
              fontWeight: spec.titleWeight,
              fontSize: 22,
            ),
            titleMedium: TextStyle(
              color: p.textPrimary,
              fontWeight: spec.titleWeight,
              fontSize: 16,
            ),
            titleSmall: TextStyle(
              color: p.textPrimary,
              fontWeight: spec.titleWeight,
              fontSize: 14,
            ),
          );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    visualDensity: spec.density,
    extensions: <ThemeExtension<dynamic>>[p, spec],
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: p.accent,
      onPrimary: p.onAccent,
      secondary: p.accent,
      onSecondary: p.onAccent,
      error: kind.isLight ? const Color(0xFFB3261E) : const Color(0xFFFF8A80),
      onError: kind.isLight ? Colors.white : const Color(0xFF3A0A08),
      surface: p.cardAlt,
      onSurface: p.textPrimary,
    ),
    // Latar dekoratif digambar NoctuneBackground di app shell;
    // scaffold transparan agar gradasi/doodle terlihat.
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: p.background,
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: p.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: p.textPrimary,
        fontSize: 20,
        fontWeight: spec.titleWeight,
      ),
    ),
    cardTheme: CardThemeData(
      color: p.card,
      elevation: spec.elevation,
      shadowColor: spec.hardShadow ? const Color(0xFF211915) : null,
      shape: spec.shapeFor(p),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.card,
      selectedColor: selectedChip,
      labelStyle: TextStyle(color: p.textSecondary),
      secondaryLabelStyle: TextStyle(
        color: onSelectedChip,
        fontWeight: FontWeight.w700,
      ),
      side: spec.sideFor(p),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(spec.chipRadius),
        side: spec.sideFor(p),
      ),
      padding: kind == NoctuneThemeStyle.cartoonSoft
          ? const EdgeInsets.symmetric(horizontal: 14, vertical: 10)
          : null,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.accent,
        foregroundColor: p.onAccent,
        shape: buttonShape,
        elevation: spec.hardShadow ? 0 : null,
        padding: EdgeInsets.symmetric(
          horizontal: kind == NoctuneThemeStyle.cartoonSoft ? 26 : 20,
          vertical: kind == NoctuneThemeStyle.cartoonSoft ? 16 : 12,
        ),
        textStyle: TextStyle(fontWeight: spec.titleWeight),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: p.card,
        foregroundColor: p.textPrimary,
        shape: buttonShape,
        elevation: spec.elevation,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.accent,
        side: BorderSide(
          color: spec.outlineColor ?? p.accent.withValues(alpha: 0.7),
          width: spec.outlineWidth == 0 ? 1 : spec.outlineWidth,
        ),
        shape: buttonShape,
        textStyle: TextStyle(fontWeight: spec.titleWeight),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.accent,
        shape: buttonShape,
        textStyle: TextStyle(fontWeight: spec.titleWeight),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: p.textPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(spec.buttonRadius),
        ),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: switch (kind) {
        NoctuneThemeStyle.glass => p.background.withValues(alpha: 0.72),
        NoctuneThemeStyle.amoled => const Color(0xFF000000),
        NoctuneThemeStyle.comicPop => p.card,
        _ => p.card.withValues(alpha: 0.92),
      },
      indicatorColor: spec.popColor ?? p.accent.withValues(alpha: 0.22),
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(spec.chipRadius),
        side: spec.sideFor(p),
      ),
      height: switch (kind) {
        NoctuneThemeStyle.cartoonSoft => 78,
        NoctuneThemeStyle.amoled => 64,
        _ => 72,
      },
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          color: states.contains(WidgetState.selected)
              ? p.textPrimary
              : p.textSecondary,
          fontWeight: states.contains(WidgetState.selected)
              ? spec.titleWeight
              : FontWeight.w500,
          fontSize: 12,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? (spec.popColor == null ? p.accent : p.textPrimary)
              : p.textSecondary,
        ),
      ),
    ),
    listTileTheme: ListTileThemeData(
      textColor: p.textPrimary,
      iconColor: p.textSecondary,
      dense: kind == NoctuneThemeStyle.amoled,
      visualDensity: spec.density,
      contentPadding: EdgeInsets.symmetric(
        horizontal: 16,
        vertical: switch (kind) {
          NoctuneThemeStyle.cartoonSoft => 6,
          NoctuneThemeStyle.amoled => 0,
          _ => 2,
        },
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(spec.cardRadius),
      ),
      titleTextStyle: TextStyle(
        color: p.textPrimary,
        fontWeight: FontWeight.w600,
        fontSize: 15,
      ),
      subtitleTextStyle: TextStyle(color: p.textSecondary, fontSize: 13),
    ),
    dividerTheme: DividerThemeData(
      color:
          spec.outlineColor?.withValues(alpha: 0.85) ??
          p.textSecondary.withValues(alpha: kind.isLight ? 0.25 : 0.18),
      thickness: spec.dividerThickness,
      space: spec.dividerThickness,
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: p.accent,
      inactiveTrackColor: p.accent.withValues(alpha: 0.25),
      thumbColor: p.accent,
      overlayColor: p.accent.withValues(alpha: 0.15),
      trackHeight: switch (kind) {
        NoctuneThemeStyle.cartoonSoft => 7,
        NoctuneThemeStyle.pastelAnime => 5,
        NoctuneThemeStyle.amoled => 2,
        _ => 3,
      },
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.onAccent : p.textSecondary,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.accent : p.cardAlt,
      ),
      trackOutlineColor: WidgetStateProperty.all(spec.outlineFor(p)),
      trackOutlineWidth: WidgetStateProperty.all(spec.outlineWidth),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.accent : p.textSecondary,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.card,
      hintStyle: TextStyle(color: p.textSecondary),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(spec.buttonRadius),
        borderSide: spec.sideFor(p),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(spec.buttonRadius),
        borderSide: spec.sideFor(p),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(spec.buttonRadius),
        borderSide: BorderSide(
          color: spec.outlineColor ?? p.accent,
          width: spec.outlineWidth < 1.5 ? 1.5 : spec.outlineWidth,
        ),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: p.textPrimary,
      unselectedLabelColor: p.textSecondary,
      indicatorColor: spec.popColor ?? p.accent,
      dividerColor: p.cardAlt,
      labelStyle: TextStyle(fontWeight: spec.titleWeight),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.card,
      contentTextStyle: TextStyle(color: p.textPrimary),
      behavior: SnackBarBehavior.floating,
      shape: spec.shapeFor(p, spec.cardRadius),
      elevation: spec.elevation,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.card,
      elevation: spec.elevation,
      shape: spec.shapeFor(p),
      titleTextStyle: TextStyle(
        color: p.textPrimary,
        fontSize: 18,
        fontWeight: spec.titleWeight,
      ),
      contentTextStyle: TextStyle(color: p.textSecondary),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.card,
      elevation: spec.elevation,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(spec.cardRadius),
        ),
        side: spec.sideFor(p),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.card,
      elevation: spec.elevation == 0 ? 4 : spec.elevation,
      shape: spec.shapeFor(p, spec.cardRadius),
      textStyle: TextStyle(color: p.textPrimary),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.accent),
  );
}

/// Latar aplikasi per jenis tema: gradasi + doodle halus untuk tema
/// pastel/kaca, titik halftone untuk Comic Pop, hitam pekat AMOLED.
/// Dekorasi sangat ringan (satu CustomPaint statis, tanpa animasi).
class NoctuneBackground extends StatelessWidget {
  const NoctuneBackground({
    super.key,
    required this.palette,
    required this.kind,
    required this.child,
    this.albumColor,
  });

  /// Palet warna pilihan user (sebelum penyesuaian jenis tema).
  final NoctunePalette palette;
  final NoctuneThemeStyle kind;
  final Widget child;

  /// Warna sampul album yang sedang diputar (bila fitur aktif).
  final Color? albumColor;

  @override
  Widget build(BuildContext context) {
    final p = effectivePalette(palette, kind, albumColor);
    final gradient = albumColor != null
        ? LinearGradient(
            colors: [
              p.background,
              Color.lerp(p.background, p.accent, kind.isLight ? 0.16 : 0.30)!,
              p.cardAlt,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          )
        : switch (kind) {
            NoctuneThemeStyle.pastelAnime => const LinearGradient(
              colors: [Color(0xFFFFF6EC), Color(0xFFFFE9F1), Color(0xFFEAF2FF)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            NoctuneThemeStyle.comicPop => const LinearGradient(
              colors: [Color(0xFFFFF6DC), Color(0xFFFFEDBE)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            NoctuneThemeStyle.cartoonSoft => const LinearGradient(
              colors: [Color(0xFFE7F7EE), Color(0xFFF0EAFB), Color(0xFFEAF2FF)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            NoctuneThemeStyle.glass => LinearGradient(
              colors: [
                palette.background,
                Color.lerp(palette.background, palette.accent, 0.22)!,
                Color.lerp(palette.background, Colors.black, 0.35)!,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            NoctuneThemeStyle.amoled => const LinearGradient(
              colors: [Colors.black, Colors.black],
            ),
          };
    return DecoratedBox(
      decoration: BoxDecoration(gradient: gradient),
      child: CustomPaint(
        painter: _DoodlePainter(kind: kind, palette: p),
        child: child,
      ),
    );
  }
}

class _DoodlePainter extends CustomPainter {
  const _DoodlePainter({required this.kind, required this.palette});

  final NoctuneThemeStyle kind;
  final NoctunePalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    if (kind == NoctuneThemeStyle.amoled || size.isEmpty) return;
    // Posisi deterministik (LCG) agar doodle tidak berubah tiap frame.
    var seed = 1234567;
    double next() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed / 0x7fffffff;
    }

    if (kind == NoctuneThemeStyle.comicPop) {
      final paint = Paint()
        ..color = const Color(0xFF211915).withValues(alpha: 0.07);
      const gap = 26.0;
      for (var y = gap / 2; y < size.height; y += gap) {
        for (var x = gap / 2; x < size.width; x += gap) {
          canvas.drawCircle(Offset(x, y), 2.2, paint);
        }
      }
      return;
    }

    final colors = switch (kind) {
      NoctuneThemeStyle.pastelAnime => const [
        Color(0xFFF2A7C3),
        Color(0xFF9CC4F2),
        Color(0xFFF6C177),
      ],
      NoctuneThemeStyle.cartoonSoft => const [
        Color(0xFF9ADBB5),
        Color(0xFFC4B2F2),
        Color(0xFFA8CDF0),
      ],
      _ => [palette.accent, Colors.white],
    };
    final alpha = kind == NoctuneThemeStyle.glass ? 0.35 : 0.30;
    for (var i = 0; i < 42; i++) {
      final center = Offset(next() * size.width, next() * size.height);
      final r = 4 + next() * 9;
      final paint = Paint()
        ..color = colors[i % colors.length].withValues(
          alpha: alpha * (0.4 + next() * 0.6),
        )
        ..style = PaintingStyle.fill;
      switch (kind) {
        case NoctuneThemeStyle.pastelAnime:
          if (i % 3 == 0) {
            _heart(canvas, center, r, paint);
          } else {
            _star(canvas, center, r, paint);
          }
        case NoctuneThemeStyle.cartoonSoft:
          canvas.drawCircle(center, r * 1.4, paint);
        case NoctuneThemeStyle.glass:
          canvas.drawCircle(center, r * 0.22, paint);
        case NoctuneThemeStyle.comicPop || NoctuneThemeStyle.amoled:
          break;
      }
    }
  }

  void _star(Canvas canvas, Offset center, double r, Paint paint) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final radius = i.isEven ? r : r * 0.45;
      final angle = -math.pi / 2 + i * math.pi / 5;
      final point = center + Offset(math.cos(angle), math.sin(angle)) * radius;
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  void _heart(Canvas canvas, Offset center, double r, Paint paint) {
    final path = Path()
      ..moveTo(center.dx, center.dy + r * 0.85)
      ..cubicTo(
        center.dx - r * 1.5,
        center.dy - r * 0.15,
        center.dx - r * 0.65,
        center.dy - r * 1.25,
        center.dx,
        center.dy - r * 0.35,
      )
      ..cubicTo(
        center.dx + r * 0.65,
        center.dy - r * 1.25,
        center.dx + r * 1.5,
        center.dy - r * 0.15,
        center.dx,
        center.dy + r * 0.85,
      )
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_DoodlePainter old) =>
      old.kind != kind ||
      old.palette.id != palette.id ||
      old.palette.accent != palette.accent ||
      old.palette.background != palette.background;
}

String formatDuration(Duration d) {
  if (d.isNegative) d = Duration.zero;
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '${d.inMinutes}:$s';
}

String formatRemaining(Duration d) => '-${formatDuration(d)}';
