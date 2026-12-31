/// Romanisasi lokal tanpa server: kana Jepang (Hepburn), Hangul Korea
/// (Revised Romanization pendekatan), dan Kiril (Rusia/Ukraina).
///
/// Batas jujur: Kanji/Hanzi TIDAK diromanisasi karena bacaannya butuh
/// kamus/konteks; karakter itu dibiarkan apa adanya, tidak dikarang.
class Romanizer {
  const Romanizer();

  static const Map<String, String> _kana = <String, String>{
    'あ': 'a',
    'い': 'i',
    'う': 'u',
    'え': 'e',
    'お': 'o',
    'か': 'ka',
    'き': 'ki',
    'く': 'ku',
    'け': 'ke',
    'こ': 'ko',
    'さ': 'sa',
    'し': 'shi',
    'す': 'su',
    'せ': 'se',
    'そ': 'so',
    'た': 'ta',
    'ち': 'chi',
    'つ': 'tsu',
    'て': 'te',
    'と': 'to',
    'な': 'na',
    'に': 'ni',
    'ぬ': 'nu',
    'ね': 'ne',
    'の': 'no',
    'は': 'ha',
    'ひ': 'hi',
    'ふ': 'fu',
    'へ': 'he',
    'ほ': 'ho',
    'ま': 'ma',
    'み': 'mi',
    'む': 'mu',
    'め': 'me',
    'も': 'mo',
    'や': 'ya',
    'ゆ': 'yu',
    'よ': 'yo',
    'ら': 'ra',
    'り': 'ri',
    'る': 'ru',
    'れ': 're',
    'ろ': 'ro',
    'わ': 'wa',
    'を': 'wo',
    'ん': 'n',
    'が': 'ga',
    'ぎ': 'gi',
    'ぐ': 'gu',
    'げ': 'ge',
    'ご': 'go',
    'ざ': 'za',
    'じ': 'ji',
    'ず': 'zu',
    'ぜ': 'ze',
    'ぞ': 'zo',
    'だ': 'da',
    'ぢ': 'ji',
    'づ': 'zu',
    'で': 'de',
    'ど': 'do',
    'ば': 'ba',
    'び': 'bi',
    'ぶ': 'bu',
    'べ': 'be',
    'ぼ': 'bo',
    'ぱ': 'pa',
    'ぴ': 'pi',
    'ぷ': 'pu',
    'ぺ': 'pe',
    'ぽ': 'po',
    'ぁ': 'a',
    'ぃ': 'i',
    'ぅ': 'u',
    'ぇ': 'e',
    'ぉ': 'o',
    'ゎ': 'wa',
    'ゔ': 'vu',
    'きゃ': 'kya',
    'きゅ': 'kyu',
    'きょ': 'kyo',
    'しゃ': 'sha',
    'しゅ': 'shu',
    'しょ': 'sho',
    'ちゃ': 'cha',
    'ちゅ': 'chu',
    'ちょ': 'cho',
    'にゃ': 'nya',
    'にゅ': 'nyu',
    'にょ': 'nyo',
    'ひゃ': 'hya',
    'ひゅ': 'hyu',
    'ひょ': 'hyo',
    'みゃ': 'mya',
    'みゅ': 'myu',
    'みょ': 'myo',
    'りゃ': 'rya',
    'りゅ': 'ryu',
    'りょ': 'ryo',
    'ぎゃ': 'gya',
    'ぎゅ': 'gyu',
    'ぎょ': 'gyo',
    'じゃ': 'ja',
    'じゅ': 'ju',
    'じょ': 'jo',
    'ぢゃ': 'ja',
    'ぢゅ': 'ju',
    'ぢょ': 'jo',
    'びゃ': 'bya',
    'びゅ': 'byu',
    'びょ': 'byo',
    'ぴゃ': 'pya',
    'ぴゅ': 'pyu',
    'ぴょ': 'pyo',
    'ふぁ': 'fa',
    'ふぃ': 'fi',
    'ふぇ': 'fe',
    'ふぉ': 'fo',
    'うぃ': 'wi',
    'うぇ': 'we',
    'うぉ': 'wo',
    'ゔぁ': 'va',
    'ゔぃ': 'vi',
    'ゔぇ': 've',
    'ゔぉ': 'vo',
    'てぃ': 'ti',
    'でぃ': 'di',
    'とぅ': 'tu',
    'どぅ': 'du',
    'しぇ': 'she',
    'ちぇ': 'che',
    'じぇ': 'je',
  };

  static const Map<String, String> _cyrillic = <String, String>{
    'а': 'a', 'б': 'b', 'в': 'v', 'г': 'g', 'д': 'd', 'е': 'e',
    'ё': 'yo', 'ж': 'zh', 'з': 'z', 'и': 'i', 'й': 'y', 'к': 'k',
    'л': 'l', 'м': 'm', 'н': 'n', 'о': 'o', 'п': 'p', 'р': 'r',
    'с': 's', 'т': 't', 'у': 'u', 'ф': 'f', 'х': 'kh', 'ц': 'ts',
    'ч': 'ch', 'ш': 'sh', 'щ': 'shch', 'ъ': '', 'ы': 'y', 'ь': '',
    'э': 'e', 'ю': 'yu', 'я': 'ya',
    // Ukraina
    'ґ': 'g', 'є': 'ye', 'і': 'i', 'ї': 'yi',
  };

  static const List<String> _hangulInitial = <String>[
    'g',
    'kk',
    'n',
    'd',
    'tt',
    'r',
    'm',
    'b',
    'pp',
    's',
    'ss',
    '',
    'j',
    'jj',
    'ch',
    'k',
    't',
    'p',
    'h',
  ];
  // Medial lengkap 21 jamo.
  static const List<String> _hangulMedialFull = <String>[
    'a',
    'ae',
    'ya',
    'yae',
    'eo',
    'e',
    'yeo',
    'ye',
    'o',
    'wa',
    'wae',
    'oe',
    'yo',
    'u',
    'wo',
    'we',
    'wi',
    'yu',
    'eu',
    'ui',
    'i',
  ];
  static const List<String> _hangulFinal = <String>[
    '',
    'k',
    'k',
    'k',
    'n',
    'n',
    'n',
    't',
    'l',
    'l',
    'l',
    'l',
    'l',
    'l',
    'l',
    'l',
    'm',
    'p',
    'p',
    't',
    't',
    'ng',
    't',
    't',
    'k',
    't',
    'p',
    't',
  ];

  /// True bila teks mengandung Kanji/Hanzi (tidak diromanisasi).
  static bool containsKanjiOrHanzi(String text) {
    for (final rune in text.runes) {
      if ((rune >= 0x4E00 && rune <= 0x9FFF) ||
          (rune >= 0x3400 && rune <= 0x4DBF)) {
        return true;
      }
    }
    return false;
  }

  String romanize(String input) {
    final buffer = StringBuffer();
    final chars = input.split('');
    var i = 0;
    while (i < chars.length) {
      final ch = chars[i];
      final rune = ch.runes.first;

      // Katakana -> hiragana untuk lookup tabel yang sama.
      var lookup = ch;
      if (rune >= 0x30A1 && rune <= 0x30F6) {
        lookup = String.fromCharCode(rune - 0x60);
      }

      // Sokuon: gandakan konsonan berikutnya.
      if (lookup == 'っ') {
        final next = i + 1 < chars.length ? _kanaAt(chars, i + 1) : null;
        if (next != null && next.$1.isNotEmpty) {
          final romaji = next.$1;
          buffer.write(romaji.startsWith('ch') ? 't' : romaji[0]);
        }
        i++;
        continue;
      }

      // Choonpu: panjangkan vokal sebelumnya.
      if (ch == 'ー') {
        final current = buffer.toString();
        if (current.isNotEmpty &&
            'aiueo'.contains(current[current.length - 1])) {
          buffer.write(current[current.length - 1]);
        }
        i++;
        continue;
      }

      final kanaMatch = _kanaAt(chars, i);
      if (kanaMatch != null) {
        buffer.write(kanaMatch.$1);
        i += kanaMatch.$2;
        continue;
      }

      // Hangul syllable decomposition.
      if (rune >= 0xAC00 && rune <= 0xD7A3) {
        final offset = rune - 0xAC00;
        final initial = offset ~/ (21 * 28);
        final medial = (offset % (21 * 28)) ~/ 28;
        final fin = offset % 28;
        buffer
          ..write(_hangulInitial[initial])
          ..write(_hangulMedialFull[medial])
          ..write(_hangulFinal[fin]);
        i++;
        continue;
      }

      // Kiril (huruf besar dipertahankan kapital awalnya).
      final lower = ch.toLowerCase();
      final cyr = _cyrillic[lower];
      if (cyr != null) {
        if (ch != lower && cyr.isNotEmpty) {
          buffer.write(cyr[0].toUpperCase() + cyr.substring(1));
        } else {
          buffer.write(cyr);
        }
        i++;
        continue;
      }

      buffer.write(ch);
      i++;
    }
    return buffer.toString();
  }

  /// Cocokkan kana 2 karakter (yoon) dulu, lalu 1 karakter.
  (String, int)? _kanaAt(List<String> chars, int i) {
    String normalize(String ch) {
      final rune = ch.runes.first;
      if (rune >= 0x30A1 && rune <= 0x30F6) {
        return String.fromCharCode(rune - 0x60);
      }
      return ch;
    }

    if (i + 1 < chars.length) {
      final two = normalize(chars[i]) + normalize(chars[i + 1]);
      final value = _kana[two];
      if (value != null) return (value, 2);
    }
    final one = _kana[normalize(chars[i])];
    if (one != null) return (one, 1);
    return null;
  }
}
