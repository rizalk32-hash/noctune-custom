import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/state/audio_fx_controller.dart';
import 'package:music_player/theme/app_theme.dart';
import 'package:music_player/widgets/quality_badge.dart';

void main() {
  testWidgets('badge kualitas dengan onTap bisa diklik dan ber-chevron',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(noctuneThemes.first),
        home: Scaffold(
          body: Center(
            child: QualityBadge(
              label: 'FLAC • Lossless',
              tooltip: 'Info kualitas lagu',
              onTap: () => taps++,
            ),
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    await tester.tap(find.text('FLAC • Lossless'));
    expect(taps, 1);
  });

  testWidgets('badge tanpa onTap tidak ber-chevron', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(noctuneThemes.first),
        home: const Scaffold(
          body: Center(child: QualityBadge(label: 'MP3')),
        ),
      ),
    );
    expect(find.byIcon(Icons.chevron_right), findsNothing);
  });

  test('AudioOutputDevice membaca channelCounts dari platform', () {
    final device = AudioOutputDevice.fromMap(<dynamic, dynamic>{
      'id': 7,
      'name': 'USB-Audio - DAC',
      'kind': 'usb_dac',
      'typeLabel': 'USB DAC',
      'isActive': true,
      'sampleRates': <int>[44100, 192000],
      'bitDepths': <String>['16bit', '32bit'],
      'channelCounts': <int>[2],
    });
    expect(device.channelCounts, <int>[2]);
    expect(device.displayLabel, contains('32bit/192kHz'));
  });
}
