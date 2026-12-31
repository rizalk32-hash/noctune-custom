import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Tombol lingkaran mengikuti tema aktif.
class CircleButton extends StatelessWidget {
  const CircleButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.size = 52,
    this.iconSize = 24,
    this.active = false,
    this.tooltip,
    this.filled = false,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final double size;
  final double iconSize;
  final bool active;
  final String? tooltip;

  /// True: lingkaran penuh warna aksen (tombol play utama).
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final spec = context.styleSpec;
    final enabled = onPressed != null;
    final Color bg;
    final Color fg;
    if (filled) {
      bg = palette.accent;
      fg = palette.onAccent;
    } else if (active) {
      bg = palette.accent.withValues(alpha: 0.18);
      fg = palette.accent;
    } else {
      bg = palette.cardAlt;
      fg = enabled
          ? palette.textPrimary
          : palette.textSecondary.withValues(alpha: 0.4);
    }
    // Tombol bulat untuk pastel/kartun/kaca; kotak membulat kecil
    // untuk AMOLED; outline hitam tebal + bayangan keras Comic Pop.
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(
        spec.buttonRadius > size / 2 ? size / 2 : spec.buttonRadius,
      ),
      side: filled && spec.outlineWidth == 0
          ? BorderSide.none
          : BorderSide(
              color: spec.outlineColor ??
                  palette.accent.withValues(alpha: active ? 0.9 : 0.35),
              width: spec.outlineWidth == 0 ? 1.2 : spec.outlineWidth,
            ),
    );
    final button = Material(
      color: bg,
      elevation: spec.hardShadow ? 0 : spec.elevation,
      shadowColor: spec.hardShadow ? const Color(0xFF211915) : null,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onPressed,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: iconSize, color: fg),
        ),
      ),
    );
    final wrapped = spec.hardShadow
        ? Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(
                spec.buttonRadius > size / 2 ? size / 2 : spec.buttonRadius,
              ),
              boxShadow: spec.shadowsFor(palette),
            ),
            child: button,
          )
        : button;
    if (tooltip == null) return wrapped;
    return Tooltip(message: tooltip!, child: wrapped);
  }
}

class LabeledCircleButton extends StatelessWidget {
  const LabeledCircleButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleButton(
          icon: icon,
          onPressed: onPressed,
          active: active,
          size: 48,
          iconSize: 21,
          tooltip: label,
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: TextStyle(color: palette.textSecondary, fontSize: 10.5),
        ),
      ],
    );
  }
}
