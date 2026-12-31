import '../models/stream_station.dart';

/// Stasiun radio gratis & legal yang dibundel aplikasi: radio
/// Indonesia (AAC) di urutan atas, lalu radio FLAC lossless.
///
/// Radio Indonesia per kota (semua HTTPS, kandidat dari direktori
/// Radio Browser dan dicek langsung merespons audio pada
/// 31 Des 2026; kualitas AAC/MP3/OGG biasa, BUKAN hi-res/lossless):
/// Jakarta, Bandung, Surabaya, Yogyakarta, Semarang, Medan,
/// Makassar, Bali, Palembang, Banjarmasin, Manado.
/// Yang gagal verifikasi tidak dimasukkan (mis. RDI 97.1 FM
/// stream-nya http cleartext, 96.3 Medan FM tidak merespons,
/// Venus FM Makassar 401).
///
/// Semua URL di bawah diverifikasi dari sumber publik stasiun/direktori
/// radio dan dicek langsung (header + probe codec) saat proyek ini dibuat:
///
/// - Radio Paradise (Main/Mellow/Rock/Global): FLAC 16bit/44.1kHz
///   (kualitas CD, lossless, BUKAN hi-res). Server: stream.radioparadise.com
/// - Naim Radio/Classical/Jazz: FLAC 16bit/44.1kHz (kualitas CD, lossless).
///   URL https dari daftar resmi Naim (mscp3.live-streams.nl).
/// - JB Radio: FLAC 24bit/44.1kHz saat dicek (hi-res dari sisi bit depth).
/// - EBS Radio 2: FLAC 24bit/96kHz saat dicek 31 Des 2026
///   (probe file stream: flac, 96000 Hz, 24bit).
/// - Radio TEDU Jazz & Klasik: FLAC 24bit/48kHz saat dicek
///   31 Des 2026. Stasiun radio universitas TED (Ankara).
/// - Ulia Radio (dulu OpenSky Radio, Prancis): FLAC 16bit/44.1kHz
///   saat dicek 31 Des 2026 (kualitas CD, lossless).
/// - La Populaire (Prancis): FLAC 16bit/48kHz saat dicek
///   31 Des 2026 (lossless, bukan hi-res bit depth).
///
/// Mother Earth Radio DIHAPUS di v25: stasiun itu berhenti siaran
/// Juli 2026. Penerusnya, Munich Vinyl Radio, stream-nya geo-lock
/// khusus IP Jerman, jadi tidak dimasukkan untuk user Indonesia.
///
/// Linn Radio SENGAJA tidak dimasukkan: stream publiknya MP3 320 kbps,
/// bukan lossless.
///
/// Kualitas selalu tergantung stasiunnya, bukan aplikasi. Daftar ini bisa
/// berubah sewaktu-waktu bila stasiun mengganti URL; perbarui di file ini.
const List<StreamStation> builtInStations = <StreamStation>[
  StreamStation(
    name: 'RRI Pro 3 KBRN',
    url: 'https://stream-node0.rri.co.id/streaming/14/9014/kbrn.mp3',
    qualityLabel: 'AAC 128 kbps • Jakarta',
    codec: 'aac',
    city: 'Jakarta',
    genre: 'Jakarta • Berita nasional',
  ),
  StreamStation(
    name: 'Prambors FM Jakarta',
    url: 'https://stream.rcs.revma.com/h77wwp48kxcwv',
    qualityLabel: 'AAC • Jakarta',
    codec: 'aac',
    city: 'Jakarta',
    genre: 'Jakarta • Pop / Hits',
  ),
  StreamStation(
    name: 'Hard Rock FM Jakarta',
    url: 'https://n06.radiojar.com/7csmg90fuqruv',
    qualityLabel: 'AAC • Jakarta',
    codec: 'aac',
    city: 'Jakarta',
    genre: 'Jakarta • Rock',
  ),
  StreamStation(
    name: 'I-Radio Jakarta 101.4 FM',
    url: 'https://stream.radiojar.com/4ywdgup3bnzuv',
    qualityLabel: 'AAC • Jakarta',
    codec: 'aac',
    city: 'Jakarta',
    genre: 'Jakarta • Pop Indonesia',
  ),
  StreamStation(
    name: 'Gen 98.7 FM Jakarta',
    url: 'https://ic2.mari.co.id:8443/genfm',
    qualityLabel: 'AAC • Jakarta',
    codec: 'aac',
    city: 'Jakarta',
    genre: 'Jakarta • Pop / Hits',
  ),
  StreamStation(
    name: 'RRI Pro 1 Bandung',
    url: 'https://stream-node0.rri.co.id/streaming/15/9015/rribandungpro1.mp3',
    qualityLabel: 'AAC 128 kbps • Bandung',
    codec: 'aac',
    city: 'Bandung',
    genre: 'Bandung • Umum',
  ),
  StreamStation(
    name: 'CAKRA 90.5 FM Bandung',
    url: 'https://stream.rcs.revma.com/chuzgcqd6k3vv',
    qualityLabel: 'AAC • Bandung',
    codec: 'aac',
    city: 'Bandung',
    genre: 'Bandung • Pop / Dangdut',
  ),
  StreamStation(
    name: 'Prambors Bandung 98.4 FM',
    url: 'https://stream-pd-bdg.dimasalfaridzi.my.id/prambors',
    qualityLabel: 'AAC 64 kbps • Bandung',
    codec: 'aac',
    city: 'Bandung',
    genre: 'Bandung • Pop / Hits',
  ),
  StreamStation(
    name: 'Hard Rock FM Surabaya',
    url: 'https://n0c.radiojar.com/yg8ne2v80k8uv',
    qualityLabel: 'AAC • Surabaya',
    codec: 'aac',
    city: 'Surabaya',
    genre: 'Surabaya • Rock',
  ),
  StreamStation(
    name: 'Global FM Surabaya',
    url: 'https://svara-stream.radioddns.net/surabaya_globalfm_',
    qualityLabel: 'AAC 128 kbps • Surabaya',
    codec: 'aac',
    city: 'Surabaya',
    genre: 'Surabaya • Pop',
  ),
  StreamStation(
    name: 'Prima Radio Surabaya',
    url: 'https://svara-stream.radioddns.net/surabaya_prima',
    qualityLabel: 'MP3 128 kbps • Surabaya',
    codec: 'mp3',
    city: 'Surabaya',
    genre: 'Surabaya • Pop / Dangdut',
  ),
  StreamStation(
    name: 'RRI Pro 2 Yogyakarta',
    url: 'https://stream-node0.rri.co.id/streaming/17/9017/rrijogjapro2.mp3',
    qualityLabel: 'AAC 64 kbps • Yogyakarta',
    codec: 'aac',
    city: 'Yogyakarta',
    genre: 'Yogyakarta • Pop / Anak muda',
  ),
  StreamStation(
    name: 'Voks Radio Jogja 105.3 FM',
    url: 'https://svara-stream.radioddns.net/yogyakarta_voksradio',
    qualityLabel: 'AAC • Yogyakarta',
    codec: 'aac',
    city: 'Yogyakarta',
    genre: 'Yogyakarta • Pop',
  ),
  StreamStation(
    name: 'POP FM Jogja',
    url: 'https://i.klikhost.com:9154/stream',
    qualityLabel: 'AAC 64 kbps • Yogyakarta',
    codec: 'aac',
    city: 'Yogyakarta',
    genre: 'Yogyakarta • Pop / Dangdut',
  ),
  StreamStation(
    name: 'Gajahmada FM Semarang',
    url: 'https://server.radioimeldafm.co.id/radio/8040/gajahmadafm',
    qualityLabel: 'MP3 112 kbps • Semarang',
    codec: 'mp3',
    city: 'Semarang',
    genre: 'Semarang • Pop / Dangdut',
  ),
  StreamStation(
    name: 'Prambors Semarang',
    url: 'https://stream.tujuhcahaya.com/radio/8020/radio.mp3',
    qualityLabel: 'MP3 128 kbps • Semarang',
    codec: 'mp3',
    city: 'Semarang',
    genre: 'Semarang • Pop / Hits',
  ),
  StreamStation(
    name: 'Radio Idola Semarang',
    url: 'https://livestreaming.radioidola.com/live.mp3',
    qualityLabel: 'MP3 128 kbps • Semarang',
    codec: 'mp3',
    city: 'Semarang',
    genre: 'Semarang • Pop / Berita',
  ),
  StreamStation(
    name: 'Voks Radio Medan',
    url: 'https://svara-stream.radioddns.net/medan_voksradio',
    qualityLabel: 'AAC 80 kbps • Medan',
    codec: 'aac',
    city: 'Medan',
    genre: 'Medan • Pop',
  ),
  StreamStation(
    name: 'iSWARA Medan',
    url: 'https://stream.radiojar.com/hkuevehswk8uv',
    qualityLabel: 'AAC • Medan',
    codec: 'aac',
    city: 'Medan',
    genre: 'Medan • Pop Indonesia',
  ),
  StreamStation(
    name: 'RRI Pro 2 Makassar',
    url: 'https://stream-node0.rri.co.id/streaming/22/9022/rrimakasarpro2.mp3',
    qualityLabel: 'AAC 64 kbps • Makassar',
    codec: 'aac',
    city: 'Makassar',
    genre: 'Makassar • Pop / Anak muda',
  ),
  StreamStation(
    name: 'Insania FM Makassar 100.8',
    url: 'https://stream-sg1.galuhmedia.co.id/listen/insaniamakassar/1008makassar',
    qualityLabel: 'AAC 96 kbps • Makassar',
    codec: 'aac',
    city: 'Makassar',
    genre: 'Makassar • Pop',
  ),
  StreamStation(
    name: 'Voks Radio Bali 99.3 FM',
    url: 'https://svara-stream.radioddns.net/bali_voksradio_993fm',
    qualityLabel: 'OGG 160 kbps • Bali',
    codec: 'ogg',
    city: 'Bali',
    genre: 'Bali • Pop',
  ),
  StreamStation(
    name: 'The Beat Radio Bali',
    url: 'https://c1.siar.us/radio/8030/stream',
    qualityLabel: 'MP3 128 kbps • Bali',
    codec: 'mp3',
    city: 'Bali',
    genre: 'Bali • Dance / Pop',
  ),
  StreamStation(
    name: 'Suara Dangdut RRI Palembang',
    url: 'https://stream-node2.rri.co.id/streaming/40/9340/dangdut.mp3',
    qualityLabel: 'AAC 64 kbps • Palembang',
    codec: 'aac',
    city: 'Palembang',
    genre: 'Palembang • Dangdut',
  ),
  StreamStation(
    name: 'RRI Pro 1 Banjarmasin',
    url: 'https://stream-node0.rri.co.id/streaming/19/9019/rribanjarmasinpro1.mp3',
    qualityLabel: 'AAC 64 kbps • Banjarmasin',
    codec: 'aac',
    city: 'Banjarmasin',
    genre: 'Banjarmasin • Umum',
  ),
  StreamStation(
    name: 'RRI Pro 1 Manado',
    url: 'https://stream-node1.rri.co.id/streaming/40/9040/rrimanadopro1.mp3',
    qualityLabel: 'AAC 128 kbps • Manado',
    codec: 'aac',
    city: 'Manado',
    genre: 'Manado • Umum',
  ),
  StreamStation(
    name: 'EBS Radio 2',
    url: 'https://radio.ebssystems.co/radio.flac',
    qualityLabel: 'FLAC 24bit 96kHz • Hi-Res Lossless',
    codec: 'flac',
    bitDepth: 24,
    sampleRateHz: 96000,
    genre: 'Ekletik',
  ),
  StreamStation(
    name: 'Radio TEDU Jazz',
    url: 'https://stream.radiotedu.com/cazz-flac',
    qualityLabel: 'FLAC 24bit 48kHz • Hi-Res Lossless',
    codec: 'flac',
    bitDepth: 24,
    sampleRateHz: 48000,
    genre: 'Jazz',
  ),
  StreamStation(
    name: 'Radio TEDU Klasik',
    url: 'https://stream.radiotedu.com/classic-flac',
    qualityLabel: 'FLAC 24bit 48kHz • Hi-Res Lossless',
    codec: 'flac',
    bitDepth: 24,
    sampleRateHz: 48000,
    genre: 'Klasik',
  ),
  StreamStation(
    name: 'Ulia Radio',
    url: 'https://audio.opensky.radio:8082/flac',
    qualityLabel: 'FLAC 16bit 44.1kHz • Lossless (kualitas CD)',
    codec: 'flac',
    bitDepth: 16,
    sampleRateHz: 44100,
    genre: 'Ekletik • Independen',
  ),
  StreamStation(
    name: 'La Populaire',
    url: 'https://icecast.lapopulai.re/radio.flac',
    qualityLabel: 'FLAC 16bit 48kHz • Lossless',
    codec: 'flac',
    bitDepth: 16,
    sampleRateHz: 48000,
    genre: 'Pop • Prancis & Internasional',
  ),
  StreamStation(
    name: 'JB Radio',
    url: 'https://mediacp.jb-radio.net:8001/flac',
    qualityLabel: 'FLAC 24bit 44.1kHz • Hi-Res Lossless',
    codec: 'flac',
    bitDepth: 24,
    sampleRateHz: 44100,
    genre: 'Ekletik • Rock • Blues',
  ),
  StreamStation(
    name: 'Radio Paradise — Main Mix',
    url: 'https://stream.radioparadise.com/flac',
    qualityLabel: 'FLAC 16bit 44.1kHz • Lossless (kualitas CD)',
    codec: 'flac',
    bitDepth: 16,
    sampleRateHz: 44100,
    genre: 'Ekletik',
  ),
  StreamStation(
    name: 'Radio Paradise — Mellow Mix',
    url: 'https://stream.radioparadise.com/mellow-flac',
    qualityLabel: 'FLAC 16bit 44.1kHz • Lossless (kualitas CD)',
    codec: 'flac',
    bitDepth: 16,
    sampleRateHz: 44100,
    genre: 'Mellow',
  ),
  StreamStation(
    name: 'Radio Paradise — Rock Mix',
    url: 'https://stream.radioparadise.com/rock-flac',
    qualityLabel: 'FLAC 16bit 44.1kHz • Lossless (kualitas CD)',
    codec: 'flac',
    bitDepth: 16,
    sampleRateHz: 44100,
    genre: 'Rock',
  ),
  StreamStation(
    name: 'Radio Paradise — Global Mix',
    url: 'https://stream.radioparadise.com/global-flac',
    qualityLabel: 'FLAC 16bit 44.1kHz • Lossless (kualitas CD)',
    codec: 'flac',
    bitDepth: 16,
    sampleRateHz: 44100,
    genre: 'Global / World',
  ),
  StreamStation(
    name: 'Naim Radio',
    url: 'https://mscp3.live-streams.nl:8362/flac.flac',
    qualityLabel: 'FLAC 16bit 44.1kHz • Lossless (kualitas CD)',
    codec: 'flac',
    bitDepth: 16,
    sampleRateHz: 44100,
    genre: 'Ekletik • Naim Records',
  ),
  StreamStation(
    name: 'Naim Classical',
    url: 'https://mscp3.live-streams.nl:8252/class-flac.flac',
    qualityLabel: 'FLAC 16bit 44.1kHz • Lossless (kualitas CD)',
    codec: 'flac',
    bitDepth: 16,
    sampleRateHz: 44100,
    genre: 'Klasik',
  ),
  StreamStation(
    name: 'Naim Jazz',
    url: 'https://mscp3.live-streams.nl:8342/jazz-flac.flac',
    qualityLabel: 'FLAC 16bit 44.1kHz • Lossless (kualitas CD)',
    codec: 'flac',
    bitDepth: 16,
    sampleRateHz: 44100,
    genre: 'Jazz',
  ),
];

/// Daftar kota radio Indonesia yang benar-benar ada stasiunnya,
/// urut sesuai kemunculan di [builtInStations] (untuk chip filter).
List<String> get builtInStationCities {
  final cities = <String>[];
  for (final station in builtInStations) {
    if (station.city.isNotEmpty && !cities.contains(station.city)) {
      cities.add(station.city);
    }
  }
  return cities;
}

/// Filter stasiun bawaan menurut kota. [city] null/'Semua' = semua;
/// 'Internasional' = stasiun FLAC tanpa kota; selain itu kota persis.
List<StreamStation> filterStationsByCity(String? city) {
  if (city == null || city == 'Semua') return builtInStations;
  if (city == 'Internasional') {
    return builtInStations.where((s) => s.city.isEmpty).toList();
  }
  return builtInStations.where((s) => s.city == city).toList();
}
