import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Badge kualitas audio jujur, mis. "FLAC • Lossless".
class QualityBadge extends StatelessWidget {
  const QualityBadge({
    super.key,
    required this.label,
    this.live = false,
    this.onTap,
    this.tooltip,
  });

  final String label;
  final bool live;

  /// Bila diisi, badge bisa diklik (ripple + chevron kecil).
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final spec = context.styleSpec;
    Widget chip(String text, Color color) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(spec.chipRadius),
            border: Border.all(
              color: spec.outlineColor ?? color.withValues(alpha: 0.65),
              width: spec.outlineWidth == 0 ? 1 : spec.outlineWidth,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                text,
                style: TextStyle(
                  color: color,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 2),
                Icon(Icons.chevron_right, size: 12, color: color),
              ],
            ],
          ),
        );
    final content = Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (live) chip('● LIVE', const Color(0xFFFF5252)),
        chip(label, palette.accent),
      ],
    );
    if (onTap == null) return content;
    return Tooltip(
      message: tooltip ?? label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(spec.chipRadius),
          child: content,
        ),
      ),
    );
  }
}
