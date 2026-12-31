import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/widgets/sonar_splash.dart';

void main() {
  testWidgets('splash sonar selesai sendiri setelah durasinya',
      (tester) async {
    var done = false;
    await tester.pumpWidget(
      MaterialApp(home: SonarSplash(onDone: () => done = true)),
    );
    expect(find.text('Noctune'), findsOneWidget);
    expect(done, isFalse);
    await tester.pump(SonarSplash.duration + const Duration(milliseconds: 100));
    await tester.pump();
    expect(done, isTrue);
  });

  testWidgets('splash sonar bisa dilewati dengan ketuk', (tester) async {
    var done = false;
    await tester.pumpWidget(
      MaterialApp(home: SonarSplash(onDone: () => done = true)),
    );
    await tester.tap(find.byType(SonarSplash));
    expect(done, isTrue);
  });

  testWidgets('failsafe: splash tetap selesai walau animasi tidak jalan',
      (tester) async {
    var done = false;
    await tester.pumpWidget(
      MaterialApp(
        home: TickerMode(
          enabled: false,
          child: SonarSplash(onDone: () => done = true),
        ),
      ),
    );
    // Animasi beku (ticker mati): hanya timer failsafe yang bisa
    // menyelesaikan splash, maksimal selama durasinya.
    await tester.pump(SonarSplash.duration + const Duration(milliseconds: 100));
    expect(done, isTrue);
  });

  test('painter ripple menggambar ulang saat progress berubah', () {
    const a = SonarRipplePainter(progress: 0.2);
    const b = SonarRipplePainter(progress: 0.6);
    expect(b.shouldRepaint(a), isTrue);
    expect(a.shouldRepaint(a), isFalse);
  });
}
