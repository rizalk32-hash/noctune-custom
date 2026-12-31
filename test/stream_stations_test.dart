import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/data/stream_stations.dart';

void main() {
  group('Stasiun radio bawaan (v25)', () {
    test('tidak ada lagi Mother Earth yang sudah berhenti siaran', () {
      for (final station in builtInStations) {
        expect(station.url, isNot(contains('motherearthradio')));
        expect(station.name, isNot(contains('Mother Earth')));
      }
    });

    test('semua URL https, unik, dan berlabel kualitas jujur', () {
      final urls = builtInStations.map((s) => s.url).toSet();
      expect(urls.length, builtInStations.length);
      for (final station in builtInStations) {
        expect(station.url, startsWith('https://'));
        if (station.codec == 'flac') {
          expect(station.qualityLabel, contains('FLAC'));
          // Label bit depth/sample rate harus cocok dengan field-nya.
          if (station.bitDepth != null) {
            expect(station.qualityLabel, contains('${station.bitDepth}bit'));
          }
        } else {
          // Non-FLAC (radio Indonesia) tidak boleh diklaim hi-res.
          expect(station.codec, isIn(<String>['aac', 'mp3', 'ogg']));
          expect(station.qualityLabel,
              contains(station.codec!.toUpperCase()));
          expect(station.city, isNotEmpty);
          expect(station.qualityLabel, isNot(contains('Hi-Res')));
          expect(station.qualityLabel, isNot(contains('Lossless')));
          expect(station.bitDepth, isNull);
        }
      }
    });

    test('radio Indonesia HTTPS ada, RDI http tidak dimasukkan', () {
      final byName = {for (final s in builtInStations) s.name: s};
      expect(byName['RRI Pro 3 KBRN']?.url,
          'https://stream-node0.rri.co.id/streaming/14/9014/kbrn.mp3');
      expect(byName['RRI Pro 3 KBRN']?.qualityLabel, contains('128 kbps'));
      expect(byName['Prambors FM Jakarta']?.url,
          'https://stream.rcs.revma.com/h77wwp48kxcwv');
      expect(byName['Hard Rock FM Jakarta']?.url,
          'https://n06.radiojar.com/7csmg90fuqruv');
      expect(byName['I-Radio Jakarta 101.4 FM']?.url,
          'https://stream.radiojar.com/4ywdgup3bnzuv');
      for (final station in builtInStations) {
        expect(station.url, isNot(contains('202.147.199.99')));
        expect(station.genre, isNot(contains('RDI')));
      }
    });

    test('filter kota: kota Indonesia dan Internasional', () {
      expect(builtInStationCities,
          containsAll(<String>['Jakarta', 'Bandung', 'Surabaya',
            'Yogyakarta', 'Semarang', 'Medan', 'Makassar', 'Bali']));
      final jakarta = filterStationsByCity('Jakarta');
      expect(jakarta, isNotEmpty);
      expect(jakarta.every((s) => s.city == 'Jakarta'), isTrue);
      expect(jakarta.map((s) => s.name), contains('Prambors FM Jakarta'));
      final intl = filterStationsByCity('Internasional');
      expect(intl, isNotEmpty);
      expect(intl.every((s) => s.codec == 'flac'), isTrue);
      expect(filterStationsByCity('Semua').length, builtInStations.length);
      expect(filterStationsByCity(null).length, builtInStations.length);
      // Setiap kota di chip benar-benar punya stasiun.
      for (final city in builtInStationCities) {
        expect(filterStationsByCity(city), isNotEmpty, reason: city);
      }
    });

    test('pengganti v25 ada dengan kualitas hasil probe', () {
      final byName = {for (final s in builtInStations) s.name: s};
      expect(byName['EBS Radio 2']?.bitDepth, 24);
      expect(byName['EBS Radio 2']?.sampleRateHz, 96000);
      expect(byName['Radio TEDU Jazz']?.sampleRateHz, 48000);
      expect(byName['Radio TEDU Klasik']?.sampleRateHz, 48000);
      expect(byName['Ulia Radio']?.bitDepth, 16);
      expect(byName['La Populaire']?.sampleRateHz, 48000);
    });
  });
}
