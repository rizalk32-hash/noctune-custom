import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/services/lyrics_service.dart';
import 'package:music_player/services/romanizer.dart';

void main() {
  const romanizer = Romanizer();

  group('Romanizer kana', () {
    test('hiragana dasar', () {
      expect(romanizer.romanize('さくら'), 'sakura');
      expect(romanizer.romanize('ありがとう'), 'arigatou');
    });

    test('yoon dan sokuon', () {
      expect(romanizer.romanize('きょう'), 'kyou');
      expect(romanizer.romanize('がっこう'), 'gakkou');
      expect(romanizer.romanize('まっちゃ'), 'matcha');
    });

    test('katakana dan choonpu', () {
      expect(romanizer.romanize('カタカナ'), 'katakana');
      expect(romanizer.romanize('コーヒー'), 'koohii');
    });

    test('kanji dibiarkan apa adanya', () {
      expect(romanizer.romanize('桜'), '桜');
      expect(Romanizer.containsKanjiOrHanzi('桜の花'), isTrue);
    });
  });

  group('Romanizer Hangul', () {
    test('suku kata umum', () {
      expect(romanizer.romanize('사랑'), 'sarang');
      expect(romanizer.romanize('한국'), 'hanguk');
      expect(romanizer.romanize('안녕'), 'annyeong');
    });
  });

  group('Romanizer Kiril', () {
    test('Rusia', () {
      expect(romanizer.romanize('привет'), 'privet');
      expect(romanizer.romanize('Москва'), 'Moskva');
    });

    test('Ukraina', () {
      expect(romanizer.romanize('її'), 'yiyi');
    });
  });

  group('LyricsService.parseLrc', () {
    test('parse timestamp dan urutan', () {
      final lines = LyricsService.parseLrc(
        '[00:10.50]Baris kedua\n[00:05.00]Baris pertama\n[ar:Artis]',
      );
      expect(lines.length, 2);
      expect(lines.first.text, 'Baris pertama');
      expect(lines.first.time, const Duration(seconds: 5));
      expect(lines.last.time, const Duration(milliseconds: 10500));
    });
  });
}
