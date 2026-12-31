import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Splash pembuka Noctune: ikon gelombang sonar di tengah membesar
/// dengan cincin gelombang yang menyebar keluar seperti suara/sonar,
/// lalu memudar. Berjalan ~1,6 detik sambil inisialisasi aplikasi,
/// bisa dilewati dengan ketuk, dan hanya tampil sekali saat aplikasi
/// dibuka (tidak mengulang saat kembali dari background).
class SonarSplash extends StatefulWidget {
  const SonarSplash({super.key, required this.onDone});

  final VoidCallback onDone;

  static const Duration duration = Duration(milliseconds: 1600);

  @override
  State<SonarSplash> createState() => _SonarSplashState();
}

class _SonarSplashState extends State<SonarSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _failsafeTimer;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: SonarSplash.duration,
    )
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _finish();
      })
      ..forward();
    // Failsafe keras: splash wajib selesai maksimal selama durasinya,
    // apa pun yang terjadi pada animasi (ticker berhenti, frame tidak
    // pernah digambar, dsb.). Timer ini independen dari animasi.
    _failsafeTimer = Timer(SonarSplash.duration, _finish);
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    _failsafeTimer?.cancel();
    widget.onDone();
  }

  @override
  void dispose() {
    _failsafeTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final background = theme.scaffoldBackgroundColor;
    final onBackground = theme.colorScheme.onSurface;
    return GestureDetector(
      onTap: _finish,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          // Memudar di 20% terakhir agar transisi ke Beranda mulus.
          final fade = t < 0.8 ? 1.0 : 1.0 - (t - 0.8) / 0.2;
          return Opacity(
            opacity: fade.clamp(0.0, 1.0),
            child: ColoredBox(
              color: background,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 280,
                      height: 280,
                      child: CustomPaint(
                        painter: SonarRipplePainter(progress: t),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Noctune',
                      style: TextStyle(
                        color: onBackground,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Music Player',
                      style: TextStyle(
                        color: onBackground.withValues(alpha: 0.65),
                        fontSize: 14,
                        letterSpacing: 3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Menggambar titik pusat sonar yang membesar plus tiga cincin
/// gelombang yang menyebar keluar dan memudar, berulang selama splash.
class SonarRipplePainter extends CustomPainter {
  const SonarRipplePainter({required this.progress});

  /// 0..1 selama splash berjalan.
  final double progress;

  static const List<Color> _ringColors = [
    Color(0xFF00C2CB),
    Color(0xFF0097A7),
    Color(0xFF00ACC1),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.shortestSide / 2;

    // Cincin menyebar: tiga gelombang dengan fase bergeser, masing-masing
    // membesar dari tengah lalu memudar (efek sonar ping).
    for (var i = 0; i < 3; i++) {
      final phase = (progress * 1.6 + i / 3) % 1.0;
      final radius = maxRadius * (0.18 + 0.82 * phase);
      final opacity = (1.0 - phase) * 0.85;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.0 - 2.5 * phase
        ..color = _ringColors[i].withValues(alpha: opacity);
      canvas.drawCircle(center, radius, paint);
    }

    // Ikon sonar tetap di tengah: tiga cincin statis + titik pusat,
    // membesar perlahan di awal (scale 0,8 -> 1,05).
    final scale = 0.8 + 0.25 * Curves.easeOut.transform(
      math.min(progress / 0.45, 1.0),
    );
    final iconRadius = maxRadius * 0.42 * scale;
    for (var i = 0; i < 3; i++) {
      final radius = iconRadius * (0.42 + 0.29 * i);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = _ringColors[i];
      canvas.drawCircle(center, radius, paint);
    }
    canvas.drawCircle(
      center,
      iconRadius * 0.17,
      Paint()..color = const Color(0xFF00E5EE),
    );
  }

  @override
  bool shouldRepaint(SonarRipplePainter oldDelegate) =>
      oldDelegate.progress != progress;
}
