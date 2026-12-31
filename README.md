# Noctune Music Player (Flutter Android)

## Versi 27 (1.6.4) — Import playlist Spotify dari URL tanpa Client ID/Secret

- "Cara 2 — URL playlist publik Spotify" kini cukup tempel URL
  playlist publik (termasuk format /intl-xx/ dan URI
  spotify:playlist:) lalu tekan Import dari URL. Daftar lagu
  (judul, artis, durasi) dibaca dari halaman embed publik
  Spotify (__NEXT_DATA__), fallback metadata halaman publik.
  Tidak perlu Client ID/Secret, tidak perlu Premium, dan tidak
  kena 403 Web API. Kolom Client ID/Secret pindah ke bagian
  "Lanjutan (opsional)" yang terlipat; bila keduanya diisi,
  jalur Web API lama tetap dipakai.
- Hasilnya masuk pencocokan existing (lokal + server
  Jellyfin/Subsonic + badge YouTube Music), urutan dipertahankan,
  disimpan sebagai playlist impor seperti biasa. Hanya metadata
  playlist publik yang ditempel pengguna; audio/DRM/token
  Spotify tidak pernah diambil.
- Batas jujur: halaman embed bisa berubah/dibatasi Spotify dan
  daftar lagu bisa tidak selengkap CSV; Cara 1 (CSV Exportify)
  tetap cara paling lengkap. Fitur lain tidak diubah.

## Versi 26 (1.6.3) — Playlist Server Navidrome/Subsonic

- Bagian **Playlist Server** baru di Koleksi > Playlist dan Mix
  (di bawah Playlist Impor) dan Streaming > Server, hanya tampil
  saat terhubung ke Navidrome/Subsonic (disembunyikan bila belum
  terhubung atau server aktif Jellyfin).
- Daftar playlist dari `GET /rest/getPlaylists.view` (nama, jumlah
  lagu, cover), ketuk untuk isi dari `GET /rest/getPlaylist.view`;
  lagu diputar sebagai antrean playlist itu lewat `stream.view`
  format raw, tombol unduh offline sama seperti hasil pencarian
  server. Auth token MD5/salt existing, `v=1.16.1`, `c=Noctune`,
  `f=json`; kredensial tetap di secure storage, tidak ikut cadangan.
- Loading, error jujur + Coba lagi, dan tombol muat ulang.
  Fitur lain (Import Playlist Spotify, Mix, Jellyfin, antrean
  campuran YouTube, Mode Lokal/Server, Statistik, radio kota)
  tidak diubah.

## Versi 25 (1.6.2) — Stasiun radio FLAC diperbarui

Empat stasiun Mother Earth Radio dihapus karena stasiun itu
berhenti siaran Juli 2026 (penerusnya, Munich Vinyl Radio,
geo-lock khusus IP Jerman). Penggantinya, semua terverifikasi
probe stream pada 31 Des 2026: EBS Radio 2 (FLAC 24bit/96kHz),
Radio TEDU Jazz dan Klasik (FLAC 24bit/48kHz), Ulia Radio
(FLAC 16bit/44.1kHz), dan La Populaire (FLAC 16bit/48kHz).
Label kualitas sesuai hasil probe, tidak dikarang. Ditambah
radio Indonesia per kota dengan chip filter kota (Semua,
Jakarta, Bandung, Surabaya, Yogyakarta, Semarang, Medan,
Makassar, Bali, Palembang, Banjarmasin, Manado, Internasional;
pilihan terakhir diingat): 26 stasiun HTTPS terverifikasi
merespons audio pada 31 Des 2026 (kandidat dari direktori
Radio Browser), kualitas AAC/MP3/OGG biasa, bukan hi-res.
Yang gagal verifikasi tidak dimasukkan (RDI http cleartext,
96.3 Medan FM tidak merespons, Venus FM Makassar 401).
Semua fitur
v24 (cache Beranda, antrean campuran YouTube, Jellyfin 179 lagu,
Statistik, Mode Lokal/Server) ikut terbawa tanpa diubah.

## Versi 24 (1.6.1) — Beranda tampil segera

Perbaikan performa buka aplikasi: Beranda tidak lagi menunggu
scan perpustakaan lokal selesai. Snapshot perpustakaan terakhir
di-cache (hanya dipakai bila mode/folder/filter scan sama) dan
ditampilkan segera, sementara scan segar berjalan di latar
belakang dengan indikator "Memperbarui perpustakaan…" dan
menggantikan isinya. Muatan data lokal + pengaturan berjalan
paralel, tab Cari/Koleksi dibangun malas saat pertama dibuka,
izin notifikasi tidak lagi ditunggu di setiap scan, scan
MediaStore timeout 20 detik dan folder pilihan 45 detik
(bukan spinner selamanya), timeout request Jellyfin 15 detik,
artwork di-decode seukuran tampilannya, dan loading awal
memakai skeleton yang jelas sesuai tema. Fitur lain tidak
berubah.

## Versi 23 (1.6.0) — YouTube menyatu dengan player

Sumber YouTube tidak lagi halaman terpisah. Hasil pencarian
YouTube (Data API, API key user) dan lagu impor badge YouTube
Music masuk **antrean terpadu yang sama** dengan lagu
lokal/Jellyfin/radio; antrean boleh campuran dan transisi antar
sumber otomatis dua arah (YouTube habis lanjut lagu berikutnya
apa pun sumbernya, begitu juga sebaliknya). **Now Playing satu
untuk semua sumber**: lokal/Jellyfin menampilkan cover album,
lagu YouTube menampilkan player embed resmi YouTube (IFrame
Player API lewat webview_flutter yang sudah ada, bukan
youtube_player_flutter) di posisi dan ukuran yang sama dengan
cover — video terlihat penuh minimum 200x200, tanpa overlay,
kontrol/branding/iklan utuh. Tombol play/pause, next, previous,
shuffle, repeat, dan seekbar yang sama mengendalikan player
YouTube juga (IFrame JS API); posisi+durasi seekbar mengikuti
video. Kembali dari Now Playing saat lagu YouTube mengecilkan
player jadi mini melayang 200x200 dan lagu+antrean lanjut;
ketuk perbesar untuk kembali ke Now Playing. Judul dan
artis/channel tampil di tempat yang sama; badge sumber
"YouTube Music", kualitas dilabeli jujur bukan hi-res, dan EQ
dilabeli tidak berlaku untuk embed. Batas legal tetap: tidak
ada audio-only/background/lock-screen untuk YouTube (keluar
aplikasi/layar kunci pause), lagu tidak embeddable/madeForKids
menampilkan pesan + tombol aplikasi resmi + tombol Lewati di
Now Playing. Segmen non-YouTube berurutan tetap dimuat sekaligus
ke just_audio (gapless di dalam segmen).

## Versi 22 (1.5.2) — Pagination Jellyfin + Statistik + Mode Lokal

Pilihan **Mode Lokal / Server** ada di Beranda (segmented
control) dan Pengaturan > Mode; pilihan terakhir diingat
persisten dan ikut cadangan. Default Server, jadi perilaku
lama tidak berubah. **Mode Lokal**: Beranda/Cari/Koleksi hanya
menampilkan lagu dari HP ini — folder Music lewat MediaStore
(mode semua audio) atau folder pilihan SAF yang sudah diatur,
dengan filter format/durasi yang sama — metadata
judul/artis/album/cover dari file, daftar Semua Lagu di
Beranda, diputar langsung tanpa koneksi server
(background/EQ/lirik tetap). Bagian Jelajahi/Pilihan Editor,
hasil Jellyfin, dan YouTube Music disembunyikan di mode ini.
Bila izin media/audio belum diberikan, empty state menjelaskan
dan memberi tombol Minta Izin & Pindai; bila folder pilihan
kosong, tombol Tambah Folder. **Mode Server**: perilaku
sebelumnya (Jellyfin/Navidrome/radio/YouTube), tidak diubah.
Beralih mode tidak menghentikan lagu yang sedang diputar.

Daftar Semua Lagu Jellyfin (kata kunci kosong di Streaming >
Server) sebelumnya memakai satu request pencarian `Limit=50`,
sehingga hanya 50 lagu pertama yang tampil. Sekarang diambil
dengan pagination `StartIndex` + `Limit=100`,
`SortBy=SortName` Ascending, berhenti setelah terkumpul
`TotalRecordCount` lagu (pengaman: halaman kosong/kurang dari
100 dan maks 1000 halaman; dedupe per Id). Pencarian dengan
kata kunci tidak berubah (`Limit=50`).

Halaman **Statistik** (ikon grafik di Koleksi) menampilkan data
Jellyfin dan Noctune sendiri, terlabel sumbernya. Dari Jellyfin:
top 10 lagu `GET /Users/{userId}/Items` dengan
`SortBy=PlayCount&SortOrder=Descending` (ketuk lagu memutar
antrean top 10), top 5 artis dari agregasi `UserData.PlayCount`
atas sampel 200 lagu teratas menurut PlayCount (bila library
lebih besar dari sampel, halaman melabeli agregasi sampel itu),
serta total lagu/album/artis dari `TotalRecordCount`. Dari
Noctune lokal: total lagu/album/artis perpustakaan, favorit,
playlist impor, riwayat terakhir, dan total putar lokal. Bila
Jellyfin belum terhubung, statistik lokal tetap tampil dengan
catatan menghubungkan Jellyfin di Pengaturan.

## Versi 21 (1.5.1) — Perbaikan login Jellyfin

Login memakai header `Authorization: MediaBrowser Client="Noctune",
Device="Android", DeviceId="noctune-android", Version="1.0"` plus
`Accept: application/json` (sebelumnya hanya `X-Emby-Authorization`
tanpa Accept, penyebab Tes Koneksi HTTP 400). Username di-trim,
password tidak. Request setelah login mengirim
`Authorization: MediaBrowser Token="<AccessToken>"` dan
`X-Emby-Token`. Error menampilkan status + body server apa adanya.

## Versi 20 (1.5.0) — Jellyfin sesuai spesifikasi + cleartext dipersempit

Bagian khusus **Pengaturan > Jellyfin**:

- Kolom URL server (default `http://127.0.0.1:8096`), Username,
  Password (obscure), tombol **Tes Koneksi** dan **Simpan**, plus
  **Keluar / Hapus kredensial** bila terhubung. Form server lama di
  Streaming > Server tetap ada dan memakai koneksi yang sama
  (satu `ServerController`); menyimpan Jellyfin menggantikan
  koneksi Navidrome/Subsonic yang tersimpan (satu server aktif).
- **Tes Koneksi** = login percobaan yang menampilkan hasil/error
  asli server (HTTP status + isi pesan server, dipotong wajar)
  **tanpa menyimpan** apa pun. **Simpan** = login, lalu menyimpan
  URL/username (SharedPreferences) dan password + AccessToken +
  UserId di `flutter_secure_storage`. Password/token tidak pernah
  masuk SharedPreferences, log, atau ekspor cadangan, dan password
  tidak ditampilkan kembali di form.
- Login persis: `POST {server}/Users/AuthenticateByName` body
  `{"Username","Pw"}`, header `Content-Type: application/json` dan
  `X-Emby-Authorization: MediaBrowser Client="Noctune",
  Device="Android", DeviceId="noctune-android", Version="1.0"`.
  URL dinormalisasi (trailing slash dibuang).
- Pencarian persis: `GET {server}/Items?userId={UserId}&
  Recursive=true&IncludeItemTypes=Audio&SearchTerm={query}&
  Fields=MediaStreams,Album,Artists&Limit=50` dengan header
  `X-Emby-Token`. Hasil Jellyfin berlabel jelas muncul di tab
  **Cari** (bila terhubung; ketuk "Cari di Jellyfin", ketuk lagu
  memutar antrean hasil) dan tetap di Streaming > Server.
  HTTP 401 saat pencarian = sesi kedaluwarsa, diminta login ulang.
- Cover `{server}/Items/{Id}/Images/Primary?maxWidth=500&
  quality=90` (+`api_key` untuk auth gambar; gagal tampil ikon
  nada bawaan). Putar lewat player yang sama (just_audio/
  audio_service, background + EQ seperti stream server lain) URL
  `{server}/Audio/{Id}/stream?static=true&api_key={AccessToken}`
  (file asli, tanpa transcode), badge sumber **Jellyfin**, dan
  unduhan offline memakai fungsi unduh lagu server yang sudah ada.
- Badge dari `MediaStreams[0]` (Codec, SampleRate, BitDepth,
  Channels, BitRate; fallback `MediaSources` lama dipertahankan):
  `FLAC • 24bit/96kHz` bila bit depth + sample rate dilaporkan,
  `FLAC • Lossless` bila tidak (tidak mengarang angka). Hi-res
  hanya di atas kualitas CD (16bit/44.1kHz bukan hi-res).
  Channel/bitrate tampil di info lagu.
- **Cleartext dipersempit:** `usesCleartextTraffic` global
  dihapus, diganti `network_security_config.xml`: http hanya
  untuk `127.0.0.1`, `localhost`, `10.0.2.2`. Radio bawaan
  semuanya https (`stream.motherearthradio.de`,
  `mediacp.jb-radio.net`, `stream.radioparadise.com`,
  `mscp3.live-streams.nl`), jadi tidak ada domain radio yang
  perlu cleartext dan radio tidak regresi. Jujur soal batasnya:
  domain-config Android **tidak mendukung CIDR/rentang IP**,
  jadi http ke IP LAN `192.168.x.x`/`10.x.x.x` tidak bisa
  diizinkan secara umum — ini juga berlaku untuk Navidrome LAN
  dan URL Sendiri http. Sarankan server di HP yang sama
  (`http://127.0.0.1:8096`), HTTPS lewat reverse proxy, atau
  VPN (Tailscale/WireGuard). Cleartext tidak dibuka ke semua
  domain.

Fitur lain tidak berubah: impor playlist Spotify, YouTube
(search + embed resmi), Navidrome/Subsonic, radio FLAC, lagu
lokal/folder scan, dan startup defensif v18/v19 dipertahankan.
Noctune tidak punya fitur Telegram (tidak ada yang dihapus/
ditambah soal itu).

## Versi 19 (1.4.0) — folder scan pilihan, filter scan, pilihan bahasa

Pengaturan > Koleksi lokal > Folder scan:

- Mode "Semua audio di HP" (MediaStore, perilaku lama) atau
  "Folder pilihan saja". Folder ditambah lewat pemilih folder
  sistem Android (SAF/OpenDocumentTree) dengan izin persisten;
  bisa banyak folder, dipindai rekursif, lagu ganda antar folder
  yang tumpang tindih hanya masuk sekali, dan jumlah lagu per
  folder ditampilkan. Menambah folder otomatis mengaktifkan mode
  folder pilihan dan langsung memindai. Menghapus folder melepas
  izin persistennya. Mode folder tidak butuh izin MediaStore.
- Lagu folder diputar dari URI dokumen content://-nya; judul/
  artis/album/durasi/format/sampul tertanam dibaca native
  (MediaMetadataRetriever). Badge kualitas jujur dari metadata
  nyata: bit depth/sample rate hanya tampil bila Android
  melaporkannya (API 31+), bitrate laporan apa adanya, estimasi
  ditandai "~". Beranda/Cari/Koleksi/statistik hanya berisi lagu
  folder pilihan; belum ada folder = empty state dengan tombol
  Tambah Folder. Favorit/playlist lama di luar folder tidak
  crash, hanya tidak muncul sampai foldernya dipindai lagi.
- Filter scan (persisten, berlaku kedua mode, diterapkan saat
  pindai, perubahan langsung pindai ulang): format checkbox
  FLAC, WAV, MP3, AAC/M4A, OGG/Opus (default semua tercentang;
  mode semua audio kini juga menemukan AAC/M4A/OGG/Opus) dan
  durasi minimal Semua/>30 detik/>1/>2/>3/>5 menit untuk
  menyaring rekaman suara/notifikasi pendek.
- Cadangan ekspor/impor (format v7) ikut menyimpan mode scan,
  daftar folder, filter, dan bahasa; cadangan lama tanpa field
  baru tetap bisa diimpor. Jujur: izin folder SAF tidak ikut
  cadangan — setelah install ulang atau di HP lain folder
  mungkin perlu ditambah lagi agar izinnya aktif (folder yang
  izinnya mati ditandai di daftar folder).

Pengaturan > Bahasa: Bahasa Indonesia (default, lengkap),
English, 日本語, dan 한국어. Tiga bahasa terakhir mencakup UI
utama (navigasi, Beranda, Cari, Koleksi, Sedang Diputar,
Pengaturan, folder/filter scan, menu lagu, chip/info) dan
dilabeli "(sebagian layar)" karena sebagian layar lanjutan
(detail server pribadi, import Spotify, efek audio rinci, lirik,
YouTube) masih Bahasa Indonesia. Pilihan persisten, langsung
berlaku tanpa restart, dan ikut cadangan.

Startup tetap pola defensif v18 (runApp segera, inisialisasi
non-esensial post-frame, splash failsafe); settings dimuat
dengan timeout sebelum scan pertama agar mode folder/filter/
bahasa tersimpan langsung berlaku.

Belum terverifikasi di perangkat: pemilih folder SAF dan
izin persistennya, pemutaran content://, sampul tertanam, dan
metadata folder di HP Kunam (build APK lewat GitHub Actions).

## Versi 18 (1.3.4) — startup se-defensif mungkin

v16/v17 tertahan di splash native di HP Kunam padahal v15 jalan dan
diff startup-nya minim. v18: semua inisialisasi non-esensial (settings,
scan, EQ, server, unduhan, listener warna album/scrobbling) ditunda
sampai frame pertama tergambar; TweenAnimationBuilder yang membungkus
MaterialApp di root dihapus (warna album diterapkan langsung); splash
native hanya latar polos tanpa bitmap; registrasi plugin native
dibungkus try/catch; error platform ditampilkan sebagai banner.

## Versi 17 (1.3.3) — perbaikan stuck di splash

- UI kini digambar segera; inisialisasi sesi audio dan audio_service berjalan async di belakang dan tidak lagi menahan frame pertama (sebelumnya aplikasi bisa stuck di splash native layar hitam ikon sonar bila bind service lambat/menggantung).
- Splash sonar punya failsafe keras: timer independen dari animasi memastikan splash hilang maksimal ~1,6 detik, plus failsafe tingkat aplikasi 2,5 detik. Ketuk untuk lewati tetap jalan.
- Kegagalan inisialisasi audio hanya menampilkan banner mode terbatas, tidak memblokir Beranda.

## Versi 16 (1.3.2) — chip bisa diklik + tema warna album

Di layar Sedang Diputar, tiga chip kini bisa diklik (ripple +
chevron kecil sebagai penanda), seperti music player lain:

- Chip kualitas (mis. "FLAC • Lossless") membuka bottom sheet
  info kualitas lagu: label kualitas jujur, format, sumber
  (lokal/server/radio), durasi, ukuran file, dan bit depth/sample
  rate/bitrate hanya bila metadata nyata ada — bila Android tidak
  melaporkannya, sheet mengatakannya terus terang, bukan mengarang
  angka.
- Chip "EQ: ..." membuka halaman Efek Audio/Equalizer detail.
- Baris output (mis. "USB-Audio - JadeAudio JA11 • 32bit/192kHz
  HI-RES") membuka bottom sheet info output aktif: nama, jenis,
  sample rate/bit depth/channel yang dilaporkan Android, output
  lain yang terhubung, catatan jujur bukan bit-perfect/USB
  exclusive, dan tombol menuju halaman Efek Audio & DAC.

Tombol titik tiga di kanan atas Sedang Diputar kini membuka menu
lagu (bukan langsung Pengaturan): Info lagu, Unduh untuk offline
(hanya lagu server pribadi/URL legal yang belum ada file lokalnya;
lagu lokal tampil "Sudah di perangkat" non-aktif, radio live tidak
bisa diunduh, tidak ada unduhan YouTube), Tambah ke playlist
(playlist tersimpan atau buat baru), Suka/Batal suka (lagu lokal),
Putar berikutnya, Tambah ke antrean, Lihat lirik, Equalizer,
Bagikan (teks judul-artis lewat share sheet Android), dan
Pengaturan aplikasi terpisah di paling bawah. Semua aksi nyata.

Tema kini bisa menyesuaikan warna album: toggle "Warna mengikuti
sampul album" di Pengaturan > Tampilan (default menyala, tersimpan
dan ikut cadangan). Warna dominan/vibrant diekstrak sendiri dari
piksel sampul lokal/server (tanpa dependensi baru), lalu aksen,
tombol play, seekbar, chip aktif, bottom nav aktif, dan latar
gradasi menyesuaikan dengan transisi halus 600ms. Tema pastel
terang memakai versi soft/pastel warna album, tema gelap versi
terangnya; teks tetap warna tema agar kontras terjaga. Lagu tanpa
sampul, radio, dan embed YouTube kembali ke warna tema biasa.

Semua fitur v15 dipertahankan.

## Versi 15 (1.3.1) — ikon sonar + splash animasi + equalizer detail

Ikon launcher diganti gaya gelombang sonar: titik pusat cyan +
tiga cincin teal/cyan melingkar di latar gelap (adaptive icon +
mipmap semua densitas), ikon notifikasi mengikuti bentuk yang
sama (monokrom putih). Nama aplikasi tetap Noctune Music Player.

Saat aplikasi dibuka ada splash animasi singkat (~1,6 detik):
ikon sonar di tengah membesar dengan cincin gelombang menyebar
keluar seperti suara/sonar, lalu memudar masuk ke Beranda.
Splash berjalan sambil inisialisasi (tidak memperlambat startup),
bisa dilewati dengan ketuk, hanya tampil sekali saat dibuka
(tidak mengulang saat kembali dari background), dan warna
latarnya mengikuti jenis tema aktif. Splash native Android
(launch background) memakai latar gelap + ikon sonar yang sama
agar transisinya mulus. Semua fitur v14 dipertahankan.

Equalizer diperluas: kurva EQ visual (garis mengikuti gain tiap
band, titik per band bisa digeser, label frekuensi), label dB per
band, preset Flat/Bass Boost/Vokal/Rock/Jazz/Akustik/Pop/Klasik/
Elektronik/Hip-Hop/Podcast, slider preamp (dB), bass boost dan
virtualizer (persen), indikator headroom/clipping sederhana dari
preamp + gain band tertinggi, tombol Reset, dan preset kustom
bernama (simpan/terapkan/hapus, persisten). EQ dan preset kustom
ikut ekspor/impor cadangan JSON. Semua lewat efek Android yang
sudah ada (Equalizer/BassBoost/Virtualizer); perangkat yang tidak
mendukung tetap menampilkan pesan jujur. EQ tidak berlaku untuk
embed YouTube dan dilabeli di halaman Efek Audio.

## Versi 14 (1.3.0) — mini player embed YouTube + jenis tema pastel/kartun

Berbasis v13 (restore cadangan penuh tetap dipertahankan; tanpa
login Spotify). Lagu badge YouTube sekarang bisa diminimize:
kembali dari halaman embed besar tidak lagi mematikan lagu —
player embed resmi yang sama mengecil jadi kotak melayang tepat
**200x200** (ukuran minimum aturan embed) di atas layar utama,
lagu dan antreannya tetap lanjut (lagu selesai -> berikutnya
dimuat di kotak yang sama). Bar kecil di atas kotak berisi judul,
tombol perbesar (kembali ke halaman embed besar, WebView sama
tanpa reload), dan tombol X (berhenti + hancurkan player).
Kontrol/branding/iklan embed utuh dan tidak ada overlay di atas
area video; toggle ukuran Besar/Kecil di halaman besar tetap ada.

Batasnya tetap jujur: ini bukan background/audio-only playback —
aplikasi ke background atau HP dikunci membuat player pause dan
tidak lanjut otomatis; memutar lagu lokal/radio menghentikan
embed, dan memulai embed mem-pause pemutaran lokal. Video yang
tidak embeddable / madeForKids / error tidak pernah masuk mini
player (perilaku lama: pesan di halaman besar + tombol buka
aplikasi YouTube Music resmi; bila lagu berikutnya dalam antrean
mini ternyata terblokir, halaman besar dibuka lagi agar pesan dan
tombol lewati terlihat). Resolusi videoId lazy, cek
`status.embeddable` + `status.madeForKids`, dan pemilihan video
lagu impor sama seperti v11/v13. Kualitas mengikuti YouTube,
bukan FLAC/hi-res.

Selain mini player, v14 menambah **jenis tema** di Pengaturan >
Tampilan (tersimpan permanen dan ikut ekspor/impor cadangan),
terpisah dari 6 tema warna lama. Jenis tema mengubah bentuk nyata
(radius kartu/tombol, outline, bayangan, latar, kepadatan, gaya
bottom nav/mini player), bukan cuma warna:

1. **Pastel Anime** (default) — latar krem/pink pastel terang,
   kartu putih susu radius besar, aksen pink, doodle bintang/hati
   halus, teks coklat tua lembut.
2. **Comic Pop** — latar krem, outline hitam tebal 2dp, bayangan
   offset keras, aksen merah/kuning/biru pop yang soft, judul
   sangat tebal, titik halftone halus.
3. **Kartun Lembut** — pastel mint/lavender, kartu empuk radius
   sangat besar, tombol bulat, bayangan lembut berwarna.
4. **Kaca** — gelap glass, outline tipis, radius besar, latar
   gradasi berbintang; memakai tema warna pilihan.
5. **AMOLED Flat** — hitam pekat, kartu flat tanpa outline,
   radius kecil, kepadatan ringkas; memakai tema warna pilihan.

Tema pastel terang memakai palet bawaannya sendiri (teks gelap di
latar terang, kontras dicek di test) agar tetap nyaman dibaca;
tema warna hanya berlaku untuk Kaca/AMOLED. Penerapan terpusat
lewat ThemeData + extension gaya, jadi kartu/chip/tombol/dialog/
bottom nav/mini player lokal & embed mengikuti jenis aktif;
sebagian dekorasi kustom lama di layar tertentu masih memakai
radius lamanya.

Build dari HP: unggah `build-apk-v14.yml` ke `.github/workflows`,
lalu unggah `noctune_source_v14.zip` ke root repo; workflow
"Build APK Noctune v14" menghasilkan artifact `music_player_apk`.
Uninstall versi lama dulu (signature CI berubah tiap run) dan
ekspor cadangan dulu agar favorit/playlist impor/stasiun custom
bisa dipulihkan; API key YouTube tetap diisi ulang setelah
install ulang.

## Versi 13 (1.2.3) — restore cadangan penuh

Berbasis v11 (tanpa login Spotify; import playlist Spotify tetap lewat
CSV Exportify). Ekspor cadangan JSON (Pengaturan > Penyimpanan/Data)
sekarang berisi pengaturan + `favoriteSongIds` + `importedPlaylists` +
`customStations` (URL stream buatan user), dan **impor cadangan
memulihkan semuanya**: favorit digabung, playlist impor digabung per
id (versi cadangan menang bila id sama), stasiun custom digabung per
URL, lalu disimpan persisten. Cadangan lama (v11 ke bawah, tanpa
`customStations`) tetap bisa diimpor; field yang hilang/rusak dilewati
tanpa menggagalkan impor, dan ringkasan jumlah yang dipulihkan tampil
setelah impor. Cadangan tidak pernah berisi token/API key/password,
jadi API key YouTube tetap harus diisi ulang setelah install ulang.
Alur upgrade: ekspor cadangan di versi lama **setelah** import CSV
selesai, uninstall versi lama, install versi baru, lalu impor cadangan.

## Versi 5 (1.1.0) — redesign + tema + equalizer + DAC + YouTube Music + lirik online

Tampilan mengikuti referensi user: **Beranda** ("Selamat malam", chip
Beranda/Jelajahi/Pilihan Editor, grid album, "Lanjutkan lagi", "Lagu
rekomendasi" dari koleksi lokal), **Cari**, **Koleksi** (Lagu Disukai,
Album, Artis, Playlist dan Mix, Unduhan), navigasi bawah 3 menu, dan
**Pengaturan berkelompok sama seperti foto referensi** (Koleksi lokal,
Tampilan, Kualitas Streaming, Pemutaran, Unduhan, Penyimpanan,
Lanjutan, Layanan, Tentang). Isinya tetap legal: lagu lokal, radio
FLAC legal, server pribadi Navidrome/Jellyfin opsional, import
playlist Spotify/YouTube dicocokkan ke file milik user, download
legal. Tidak ada akun/katalog Monochrome.

- **Kualitas Streaming** di Pengaturan: pilihan Lossless/Tinggi/
  Hemat data untuk stream berikutnya. Semua sumber legal yang ada
  (lokal, radio, URL sendiri, server pribadi, embed YouTube) bisa
  diputar langsung apa pun kualitasnya — tidak ada mode pemblokir
  kualitas. Label kualitas aktual tetap jujur: FLAC 16bit/44.1kHz
  = lossless kualitas CD, bukan hi-res; hi-res hanya di atas itu
  (mis. JB Radio 24bit/44.1kHz), dan YouTube bukan FLAC/hi-res.
- **6 tema** tersimpan permanen: Indigo Monochrome (default),
  Noctune Navy, Emerald Night, Crimson Velvet, Amber Glow, Violet
  Dream + ukuran teks Kecil/Sedang/Besar.
- **Equalizer native Android** (band sesuai perangkat, preset,
  Bass Boost, Virtualizer, Preamp) terpasang ke audio session
  just_audio; **deteksi DAC/headphone** (USB DAC, kabel, Bluetooth,
  speaker) dengan nama + kemampuan sample rate/bit depth yang
  dilaporkan sistem, chip output di Now Playing, dan pemberitahuan
  saat output berganti. Android umumnya tetap me-resample lewat
  mixer sistem, jadi ini bukan klaim bit-perfect.
- **Import playlist Spotify/YouTube tetap utuh**: urutan asli
  dipertahankan walau lagu tidak ketemu di file lokal, dan format
  non-FLAC (MP3) diterima. Per lagu: file lokal/unduhan/server
  pribadi yang cocok diputar di Noctune (lossless diutamakan bila
  ada pilihan setara); sisanya berlabel "YouTube Music" dan diputar
  di player embed resmi YouTube di dalam Noctune saat diketuk.
  Lagu impor yang belum punya youtubeVideoId (impor Spotify /
  playlist lama) dicarikan videonya malas (lazy) dari artis + judul
  hanya saat lagu itu diputar/dilewati antrean — kuota Data API
  terpakai per lagu yang diputar, hasil resolusi di-cache selama
  sesi, dan versi videonya bisa sedikit berbeda dari playlist
  asal. Bila API key kosong/pencarian gagal/tidak ketemu/kuota
  habis, halaman embed menampilkan pesan jelas + tombol manual
  "Buka di aplikasi YouTube Music" (tidak membuka aplikasi lain
  secara otomatis). Badge sumber per
  lagu: Lokal FLAC/MP3/WAV, Server, YouTube Music. Tombol "Putar
  di Noctune" memainkan yang bisa diputar di Noctune berurutan;
  tidak ada background playback YouTube di dalam Noctune.
- **YouTube Music (legal)**: pencarian & import playlist memakai
  YouTube Data API v3 dengan **API key milik user sendiri**
  (Pengaturan > Layanan > YouTube Music, tersimpan di secure
  storage). Lagu/video hasil pencarian dan lagu impor
  (YouTube maupun Spotify) diputar di **player embed resmi YouTube (IFrame Player API)** di
  dalam Noctune: player terlihat penuh di layar, kontrol/branding/
  iklan utuh, berhenti saat keluar layar/kunci HP. Ukuran video
  bisa dipilih Besar (16:9 selebar layar) atau Kecil (200x200,
  minimum aturan embed, tersimpan persisten); video tidak bisa
  dimatikan/disembunyikan karena player resmi wajib terlihat penuh. Sebelum embed,
  `status.embeddable` + `status.madeForKids` dicek via
  `videos.list`; yang tidak boleh di-embed diarahkan ke aplikasi
  YouTube Music resmi (channel/playlist juga dibuka di aplikasi
  resmi). Kualitas/iklan mengikuti akun YouTube user, bukan
  FLAC/hi-res, dan equalizer Noctune tidak berlaku di player
  embed. Tidak ada ekstraksi stream, download audio YouTube,
  background playback YouTube, atau bypass iklan/Premium. Cara membuat key gratis:
  console.cloud.google.com > buat proyek > aktifkan "YouTube Data
  API v3" > buat kredensial "API key" > tempel di aplikasi.
- **Lirik online LRCLIB** (lrclib.net, API publik gratis tanpa key,
  atribusi "LRCLIB" tampil di layar lirik) dengan cache lokal dan
  toggle di Pengaturan > Layanan. Prioritas: file `.lrc` lokal >
  cache > LRCLIB. Lirik tersinkron dengan highlight baris aktif +
  ketuk baris untuk seek; lirik polos juga didukung; cari manual
  bila tidak ketemu.
- **Romanisasi lirik** Original / Romanisasi / Keduanya (tersimpan):
  kana Jepang -> romaji Hepburn, Hangul Korea -> Revised
  Romanization pendekatan, Kiril Rusia/Ukraina -> Latin, semuanya
  lokal tanpa server. **Kanji/Hanzi dibiarkan apa adanya** karena
  bacaannya butuh kamus; aplikasi tidak mengarang bacaan.
- Pengaturan berfungsi: kualitas streaming/unduhan, putar otomatis
  lagu serupa, sukai lagu album, kecepatan 0,5-2x, bagian Beranda,
  mode offline, lokasi unduhan, hapus unduhan, cache nyata,
  ekspor/impor cadangan JSON (pengaturan + favorit + playlist impor +
stasiun custom, tanpa token/API key), konten diblokir, scrobbling
  ListenBrainz dengan token user (Last.fm belum aktif, dilabeli
  jelas). Crossfade tersimpan tapi belum diterapkan (satu player);
  dilabeli jujur di UI.

### Build v5 lewat GitHub Actions (dari HP)

1. Unggah `build-apk-v6.yml` ke `.github/workflows` di repo, commit.
   (Build yang terpicu commit ini gagal karena zip belum ada; abaikan.)
2. Unggah `noctune_source_v6.zip` ke root repo, commit. Build
   "Build APK Noctune v6" berjalan dan menghasilkan artifact
   `music_player_apk` berisi `app-release.apk` (arm64).
3. **Uninstall versi lama dulu** sebelum install versi baru: APK CI
   ditandatangani debug key yang dibuat ulang tiap run, jadi update
   di atas instalasi lama akan ditolak (signature mismatch).
4. Buka aplikasi, izinkan izin **audio dan gambar/foto** (keduanya
   dibutuhkan pemindai lagu) serta notifikasi.

---

## Struktur folder

```
music_player_flutter/
├── pubspec.yaml
├── analysis_options.yaml
├── README.md
├── lib/
│   ├── main.dart                        # entry point + init audio_service
│   ├── theme/
│   │   └── app_theme.dart               # dark navy #050B18 + aksen biru muda
│   ├── models/
│   │   ├── song_item.dart               # lagu lokal + badge kualitas
│   │   ├── queue_entry.dart             # item antrean (lokal/radio/server)
│   │   ├── stream_station.dart          # stasiun radio / URL sendiri
│   │   ├── server_song.dart             # lagu server (Subsonic & Jellyfin)
│   │   ├── imported_playlist.dart       # lagu impor Spotify + playlist tersimpan
│   │   └── downloaded_track.dart        # lagu terunduh (offline)
│   ├── data/
│   │   └── stream_stations.dart         # daftar radio FLAC bawaan
│   ├── services/
│   │   ├── audio_handler.dart           # just_audio + audio_service
│   │   ├── song_repository.dart         # scan MediaStore + permission
│   │   ├── favorites_service.dart       # favorit, settings, URL sendiri
│   │   ├── music_server_service.dart    # antarmuka server + error
│   │   ├── subsonic_service.dart        # klien Navidrome/Subsonic
│   │   ├── jellyfin_service.dart        # klien Jellyfin
│   │   ├── spotify_import_service.dart  # baca CSV/JSON + Spotify Web API
│   │   ├── playlist_matcher.dart        # cocokkan ke lokal/server user
│   │   ├── imported_playlist_service.dart # simpan playlist hasil impor
│   │   └── download_service.dart        # unduh file milik user (.part + rename)
│   ├── state/
│   │   ├── player_controller.dart       # state pemutar (provider)
│   │   └── server_controller.dart       # state koneksi server + pencarian
│   ├── screens/
│   │   ├── song_list_page.dart          # daftar lagu + search + mini player
│   │   ├── now_playing_page.dart        # now playing (seekbar/volume/dll)
│   │   ├── streaming_page.dart          # tab Radio FLAC | Server (Opsional) | URL Sendiri
│   │   ├── spotify_import_page.dart     # import playlist Spotify (CSV/URL)
│   │   ├── downloads_page.dart          # lagu terunduh, putar offline, hapus
│   │   ├── playlists_page.dart          # Playlist impor, Favorit, Semua Lagu, Antrean
│   │   ├── lyrics_page.dart             # lirik dari file .lrc
│   │   └── settings_page.dart           # badge, urutan lagu, volume, server
│   └── widgets/
│       ├── circle_button.dart           # tombol lingkaran outline biru
│       ├── quality_badge.dart           # badge kualitas + LIVE
│       ├── artwork_image.dart           # cover lokal/server/fallback
│       ├── song_tile.dart               # baris lagu lokal
│       └── mini_player.dart             # mini player bawah
└── android/app/src/main/
    ├── AndroidManifest.xml              # permission + service audio_service
    └── kotlin/com/example/music_player/
        └── MainActivity.kt              # extends AudioServiceActivity
```

Paket ini sengaja **tidak** menyertakan folder `android/` hasil generate
Flutter secara utuh (gradle wrapper, dll) supaya tidak bentrok dengan versi
Flutter di komputermu. Kamu membuat proyek Flutter kosong dulu, lalu
menimpa file-file di atas. Langkahnya di bawah.

## pubspec.yaml

Isi `pubspec.yaml` di paket ini sudah lengkap. Versi paket yang dipilih:

| Paket | Versi | Kegunaan |
|---|---|---|
| just_audio | ^0.9.46 | pemutar audio |
| audio_service | ^0.18.15 | background + notifikasi media |
| audio_session | ^0.1.25 | fokus audio |
| on_audio_query_pluse | ^3.0.7 | scan lagu + cover dari MediaStore |
| permission_handler | ^11.3.1 | izin audio/storage/notifikasi |
| provider | ^6.1.2 | state management |
| shared_preferences | ^2.3.3 | favorit, settings, URL sendiri |
| flutter_secure_storage | ^9.2.2 | password Subsonic / token Jellyfin |
| http | ^1.2.2 | klien API server |
| crypto | ^3.0.6 | token md5 Subsonic |
| rxdart | ^0.28.0 | gabungan stream posisi+durasi seekbar |
| file_picker | ^8.3.7 | pilih file CSV/JSON ekspor playlist Spotify |
| path_provider | ^2.1.5 | folder unduhan aplikasi |

> **Penting soal just_audio:** kode memakai API 0.9.x
> (`ConcatenatingAudioSource` + `setAudioSource`). just_audio 0.10+
> mengubah API ini menjadi `setAudioSources(...)`. Jangan menaikkan versi
> just_audio ke 0.10+ tanpa menyesuaikan `lib/services/audio_handler.dart`.

Syarat: Flutter **3.32+** (Dart 3.8+; kode memakai `TabBarThemeData`), Android SDK, HP/emulator Android.

Catatan build terverifikasi: `flutter analyze` bersih dengan Flutter 3.32.8 / Dart 3.8.1 / JDK 17 (Temurin) pada 2026-12-28.

---

## Cara menjalankan sampai APK

### 1. Buat proyek Flutter kosong

```bash
flutter create music_player
cd music_player
```

### 2. Timpa dengan isi paket ini

Salin dari folder paket ini ke proyek barumu:

- `lib/` → timpa `lib/` proyek (hapus `lib/main.dart` bawaan, diganti punya paket).
- `pubspec.yaml`, `analysis_options.yaml` → timpa file proyek.
- `android/app/src/main/AndroidManifest.xml` → timpa manifest proyek.
- `MainActivity.kt` → salin ke
  `android/app/src/main/kotlin/com/example/music_player/MainActivity.kt`
  (sesuaikan folder + baris `package` dengan `applicationId` proyekmu
  bila kamu memakai `--org` lain saat `flutter create`).

### 3. Sesuaikan `android/app/build.gradle.kts`

Buka file itu dan pastikan bagian `android { ... }` kurang lebih:

```kotlin
android {
    namespace = "com.example.music_player"
    compileSdk = flutter.compileSdkVersion   // minimal 34 untuk paket di atas
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Hanya bila ada error "core library desugaring" dari paket:
        // isCoreLibraryDesugaringEnabled = true
    }
    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.example.music_player"
        minSdk = 23                    // flutter_secure_storage & audio_service
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }
    // ...
}
```

Catatan:

- `minSdk = 23` (Android 6) dipilih karena `flutter_secure_storage`.
  Bila template Flutter kamu menulis `minSdk = flutter.minSdkVersion`,
  ganti angkanya seperti di atas.
- Desugaring (`isCoreLibraryDesugaringEnabled`) umumnya **tidak** perlu
  untuk paket-paket ini. Aktifkan hanya bila build mengeluh soal itu,
  dan tambahkan dependensinya:
  `coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")`
  di blok `dependencies { ... }` file yang sama.
- Paket scan lagu memakai `on_audio_query_pluse` (fork terawat dari
  `on_audio_query`), bukan `on_audio_query` 2.9.0 yang lama: plugin
  Android versi lama itu tidak punya `namespace` di build.gradle-nya,
  sehingga build gagal di Android Gradle Plugin modern dengan error
  "Namespace not specified" pada proyek `:on_audio_query_android`.
  Fork ini API-nya sama (import-nya
  `package:on_audio_query_pluse/on_audio_query.dart`) dan plugin
  Android-nya sudah menetapkan namespace.

### 4. Ambil paket & jalankan

```bash
flutter pub get
flutter analyze        # cek error sebelum jalan
flutter run            # HP terhubung USB debugging / emulator
```

Saat pertama dibuka, aplikasi meminta izin membaca audio
(Android 13+: `READ_MEDIA_AUDIO`; Android ≤12: storage) dan izin
notifikasi. Izinkan supaya lagu lokal terpindai dan notifikasi
pemutaran muncul.

### 5. Build APK release

```bash
flutter build apk --release
```

Hasilnya di:

```
build/app/outputs/flutter-apk/app-release.apk
```

Untuk Play Store gunakan App Bundle:

```bash
flutter build appbundle --release
```

### Alternatif tanpa PC: GitHub Actions

Repo ini menyertakan `.github/workflows/build-apk.yml`. Push isi paket
ini ke repo GitHub kamu, buka tab **Actions → Build APK → Run workflow**,
tunggu selesai, lalu unduh artifact `music_player_apk` berisi
`app-release.apk`. Ini cara paling praktis bila kamu cuma punya HP.

### 6. Signing release (singkat)

APK release di atas masih ditandatangani kunci debug. Untuk distribusi:

```bash
keytool -genkey -v -keystore ~/music-player-key.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias music_player
```

Buat `android/key.properties` (jangan commit file ini & file `.jks`):

```properties
storePassword=<password keystore>
keyPassword=<password key>
keyAlias=music_player
storeFile=/path/ke/music-player-key.jks
```

Lalu di `android/app/build.gradle.kts` tambahkan pembacaan
`key.properties` dan `signingConfigs { create("release") { ... } }`,
dan arahkan `buildTypes.release.signingConfig` ke `release`.
Panduan resmi: <https://docs.flutter.dev/deployment/android#signing-the-app>

---

## Cuma punya HP? Mulai dari sini

Kamu **tidak perlu** PC, server, atau akun apa pun. Pengalaman utamanya
memang dari HP saja:

1. **Taruh file lagu di folder Music di HP** (FLAC/MP3/WAV), buka
   aplikasi, izinkan akses audio — lagu langsung terpindai dan bisa
   diputar, termasuk background + notifikasi.
2. **Radio FLAC gratis** di tab Streaming bisa langsung diputar tanpa
   file apa pun (utamakan Wi-Fi, FLAC boros data).
3. **Import playlist Spotify** (lihat bagian di bawah): lagu yang file-nya
   ada di HP akan ketemu dan diputar dalam kualitas file kamu; yang
   belum ada masuk daftar "belum ketemu" — tambahkan file FLAC lagu itu
   ke folder Music lalu import ulang.

Perkiraan ukuran file per lagu (±4 menit), perhatikan sisa storage/microSD:

| Format | Perkiraan ukuran |
|---|---|
| MP3 320 kbps | ±10 MB |
| FLAC 16bit/44.1kHz (lossless kualitas CD) | ±20–35 MB |
| FLAC 24bit/96kHz (hi-res) | ±50–100 MB |

Sumber FLAC legal untuk dibeli/diunduh ke HP: **Bandcamp** (banyak artis
menjual FLAC langsung), toko unduhan **Qobuz**, **HDtracks**, **7digital**,
situs resmi artis/label, dan **Internet Archive** untuk rekaman public
domain. Aplikasi ini tidak mengarahkan ke unduhan bajakan.

## Import Playlist Spotify

Di halaman **Playlist → Import Playlist Spotify**. Yang diimpor hanya
**daftar lagunya** (judul, artis, album, durasi) — audio Spotify ber-DRM
dan tidak pernah diunduh/di-stream oleh aplikasi ini. Tiap lagu lalu
dicocokkan ke perpustakaan milik kamu sendiri:

- **Lagu lokal di HP** (selalu), dan
- **Server pribadi Navidrome/Jellyfin** hanya bila sedang terhubung
  (opsional; tanpa server pun import berfungsi penuh ke lokal).

Di antara kandidat yang setara, yang kualitasnya tertinggi yang dipilih
(FLAC hi-res > FLAC/WAV lossless > format lain), dan badge menampilkan
kualitas aslinya. Hasilnya: daftar ketemu (urutan asli playlist, bisa
langsung **Putar Semua** dan **Simpan Playlist**) dan daftar **belum
ketemu**. Playlist tersimpan muncul di halaman Playlist dan bisa diputar
lagi kapan pun. Kualitas FLAC hi-res sepenuhnya tergantung file di
HP/server kamu; lagu yang hanya ada di Spotify tidak bisa diputar dari
Spotify-nya.

Dua cara import, keduanya tersedia:

### Cara 1 — File CSV / JSON ekspor playlist (paling andal)

1. Ekspor playlist Spotify kamu ke CSV, mis. lewat
   [Exportify](https://exportify.net) (login Spotify di sana, pilih
   playlist, unduh CSV-nya). Format kolom Exportify
   (`Track Name`, `Artist Name(s)`, `Album Name`, `Duration (ms)`, ...)
   dikenali otomatis, begitu juga JSON array lagu.
2. Di aplikasi pilih **Pilih File CSV / JSON**, atau tempel isi
   CSV/JSON-nya langsung di kolom teks.

### Cara 2 — URL playlist publik + Client ID/Secret milikmu

1. Buat app gratis di
   [developer.spotify.com/dashboard](https://developer.spotify.com/dashboard)
   (login akun Spotify kamu → Create app → salin **Client ID** dan
   **Client Secret**). Tidak ada kredensial bawaan di aplikasi ini;
   punyamu disimpan di secure storage HP.
2. Tempel URL playlist publik
   (`https://open.spotify.com/playlist/...`), isi Client ID/Secret,
   tekan **Import dari URL**.
3. Catatan: Spotify membatasi sebagian akses API untuk app baru, jadi
   sebagian playlist bisa membalas 403/404. Bila itu terjadi, pakai
   Cara 1 (CSV) — hasilnya sama.

Cara kerja pencocokan: judul/artis dinormalisasi (huruf kecil, buang
"(Remastered)", "feat. ...", tanda baca), lalu diberi skor dari
kesamaan judul + artis + selisih durasi (≤3 detik menambah skor).
Di bawah ambang minimum lagu dianggap belum ketemu, supaya tidak
salah cocok ke lagu lain.

---

## Download (offline)

Halaman **Playlist → Downloads**. Download hanya untuk **file milikmu
sendiri yang kamu berhak atasnya**. Yang bisa didownload:

1. **Lagu dari server pribadi kamu** (Navidrome/Jellyfin) — tombol
   download di hasil pencarian server; yang diunduh file aslinya
   (tanpa transcode), kualitas mengikuti file di server.
2. **URL file langsung yang kamu masukkan** — tombol **Download dari
   URL**, tempel link file FLAC/WAV/MP3 mis. link unduhan pembelian
   Bandcamp/Qobuz/HDtracks, file di cloud sendiri, atau Internet
   Archive (public domain). URL stream sendiri yang berupa file
   langsung juga punya tombol download.
3. Yang **tidak** bisa: download dari Spotify, layanan berbayar/
   katalog bajakan, atau merekam radio live.

Teknis: file diunduh sebagai `.part` lalu di-rename saat selesai, ada
progres persen + MB dan tombol batal. File disimpan di folder unduhan
aplikasi (tidak butuh izin storage luas), metadata unduhan dicatat di
aplikasi. Lagu terunduh bisa diputar offline sebagai antrean, dihapus
(file + catatannya), dan ikut dicocokkan saat import playlist Spotify.
Badge kualitas mengikuti format/metadata yang diketahui
(`FLAC • Lossless`; angka 24bit/96kHz hanya bila metadata server
menyatakannya). File hi-res besar (FLAC 24bit bisa 50–100 MB/lagu) —
pakai WiFi dan perhatikan sisa storage.

---

## Radio FLAC lossless gratis

Tab **Streaming → Radio FLAC** berisi stasiun publik yang URL-nya
diverifikasi dari sumber stasiun/direktori radio dan dicek langsung
(header HTTP + probe codec) saat proyek ini dibuat:

| Stasiun | Format terverifikasi | Keterangan |
|---|---|---|
| Mother Earth Radio / Klassik / Jazz / Instrumental | FLAC hi-res, diklaim stasiun hingga 24bit/192kHz (sumber vinyl) | URL di domain resmi `stream.motherearthradio.de`. Dari sebagian jaringan/IP servernya bisa membalas 403; dari HP/koneksi rumahan umumnya bisa. |
| JB Radio | FLAC 24bit/44.1kHz saat dicek | `mediacp.jb-radio.net` |
| Radio Paradise Main/Mellow/Rock/Global | FLAC 16bit/44.1kHz | Lossless kualitas CD, **bukan** hi-res |
| Naim Radio/Classical/Jazz | FLAC 16bit/44.1kHz | Lossless kualitas CD, **bukan** hi-res |

Linn Radio sengaja tidak dimasukkan: stream publiknya MP3 320 kbps,
bukan lossless.

Hal yang perlu diketahui:

- **FLAC 16bit/44.1kHz itu lossless tapi bukan hi-res.** Hi-res berarti
  di atas kualitas CD (mis. 24bit/96kHz). Badge di aplikasi melabeli
  keduanya apa adanya.
- Kualitas selalu tergantung stasiunnya, bukan aplikasi. Stasiun bisa
  mengganti URL sewaktu-waktu; daftarnya ada di
  `lib/data/stream_stations.dart` dan mudah diperbarui.
- Streaming FLAC memakai data besar (kira-kira 0,5–2 GB/jam tergantung
  stasiun). Utamakan Wi-Fi.
- Saat radio live diputar: badge **LIVE** tampil, seekbar diganti
  indikator live (tidak bisa di-seek), tombol next/previous pindah
  stasiun, dan judul/artis lagu tampil bila stasiun mengirim metadata
  ICY; bila tidak, nama stasiun yang tampil.
- Semua stasiun bawaan memakai `https://`. Sejak v20 cleartext
  http hanya diizinkan ke 127.0.0.1/localhost/10.0.2.2
  (network security config), jadi URL Sendiri http ke IP LAN
  bisa ditolak Android; utamakan `https://`.

### URL Sendiri

Tab **Streaming → URL Sendiri** untuk menambahkan stream http/https
buatanmu (nama + URL, tersimpan, bisa dihapus). Ini jalur utama hi-res
bila stasiun bawaan terbatas — misalnya URL stream FLAC dari server
atau radio favoritmu sendiri.

---

## Server Pribadi (Opsional): Navidrome/Subsonic & Jellyfin

**Navidrome dan Jellyfin bukan layanan/akun publik yang perlu didaftar.**
Keduanya software server gratis yang kamu pasang sendiri di PC/laptop/
NAS/Raspberry Pi di rumah, diarahkan ke folder musikmu. HP dan server
sebaiknya satu WiFi untuk awal. Kalau kamu cuma punya HP, lewati bagian
ini — lagu lokal, radio FLAC, dan import Spotify tetap jalan.

Mode ini memberi pengalaman seperti aplikasi streaming modern, tapi
katalognya adalah **server musik milik kamu sendiri**. Kualitas hi-res
sepenuhnya tergantung file di server kamu: file FLAC 24bit/96kHz di
server akan ter-stream apa adanya (tanpa transcode), file MP3 tetap MP3.

### Navidrome (Subsonic)

1. Pasang Navidrome di komputer/server rumah kamu. Paling mudah dengan
   Docker: `docker run -d --name navidrome -p 4533:4533 \
   -v /path/ke/folder/musik:/music:ro -v navidrome-data:/data \
   deluan/navidrome:latest`, atau unduh binary-nya dari
   <https://www.navidrome.org/docs/installation/>. Buka
   `http://IP-lokal-komputer:4533` di browser, buat user pertama.
2. Di aplikasi: **Streaming → Server (Opsional) → Navidrome**, isi:
   - URL server, mis. `http://192.168.1.10:4533`
   - Username & password Navidrome kamu
3. Tekan **Tes & Hubungkan**, lalu cari lagu di kolom pencarian dan
   tap untuk memutar. Antrean = hasil pencarian; seekbar, next/previous,
   shuffle, repeat, background, dan notifikasi semua bekerja.
4. Teknis: auth token Subsonic `md5(password+salt)`, endpoint
   `ping.view`, `search3.view`, `stream.view?format=raw` (file asli),
   `getCoverArt.view`. Password disimpan di secure storage karena
   diperlukan untuk membuat token tiap request. Server kompatibel
   Subsonic lain (Airsonic, Gonic) juga bisa.

### Jellyfin

1. Jalankan Jellyfin (<https://jellyfin.org/downloads/>) — di HP
   yang sama (mis. lewat Termux/container) atau perangkat lain —
   selesaikan wizard, buat library musik dan user.
2. Di aplikasi: **Pengaturan > Jellyfin** (atau Streaming >
   Server > Jellyfin, koneksinya sama), isi:
   - URL server, default `http://127.0.0.1:8096` untuk server di
     HP yang sama; untuk perangkat lain pakai URL HTTPS/VPN
   - Username & password Jellyfin kamu
3. **Tes Koneksi** mencoba login tanpa menyimpan dan menampilkan
   error asli server bila gagal. **Simpan** login lalu menyimpan
   kredensial (password/token di secure storage). Cari lagu di
   tab Cari (bagian Jellyfin) atau Streaming > Server, tap untuk
   memutar; unduh untuk offline dari daftar hasil di Streaming.
4. Teknis: login `POST /Users/AuthenticateByName` (header
   `X-Emby-Authorization: MediaBrowser Client="Noctune",
   Device="Android", DeviceId="noctune-android", Version="1.0"`),
   pencarian `GET /Items?userId=..&Recursive=true&
   IncludeItemTypes=Audio&SearchTerm=..&
   Fields=MediaStreams,Album,Artists&Limit=50` (header
   `X-Emby-Token`), stream file asli
   `/Audio/{id}/stream?static=true&api_key=..`, cover
   `/Items/{id}/Images/Primary?maxWidth=500&quality=90`.
   Badge memakai MediaStreams (codec, bit depth, sample rate,
   channel, bitrate) bila dilaporkan server.

### Keamanan akses server

- Sejak v20 aplikasi hanya mengizinkan http ke
  `127.0.0.1`/`localhost`/`10.0.2.2`; http ke IP LAN
  `192.168.x.x`/`10.x.x.x` tidak bisa diizinkan generik karena
  domain-config Android tidak mendukung CIDR. Untuk server di
  perangkat lain pakai HTTPS (reverse proxy) atau VPN, atau
  jalankan server di HP yang sama lewat `127.0.0.1`.
- Untuk akses dari luar rumah, **jangan** mengekspos http server pribadi
  langsung ke internet. Pakai HTTPS lewat reverse proxy
  (mis. Caddy/Nginx + sertifikat) atau VPN (mis. Tailscale/WireGuard),
  lalu isi URL https/VPN itu di aplikasi.
- URL stream berisi token di query string; aplikasi tidak pernah
  menuliskannya ke log.

---

## Badge kualitas: keterbatasan yang jujur

Badge tidak pernah mengarang angka:

- **Lagu lokal:** MediaStore Android umumnya tidak menyediakan bit depth
  dan sample rate, jadi FLAC/WAV tampil `FLAC • Lossless` dan MP3 tampil
  estimasi bitrate dari ukuran file ÷ durasi, mis. `MP3 • ~320 kbps`
  (tanda `~` = estimasi). Titik ekstensinya ada di
  `lib/models/song_item.dart`: field `bitDepth`/`sampleRateHz` — bila
  kamu menambahkan pembaca metadata FLAC (mis. package
  `metadata_god`/`flutter_media_metadata`) dan mengisi dua field itu,
  badge otomatis menjadi mis. `Lossless 24bit 96kHz`.
- **Server:** badge memakai metadata server. Jellyfin biasanya
  melaporkan codec + bit depth + sample rate, jadi
  `FLAC • 24bit/96kHz` hanya muncul bila data itu memang ada;
  tanpa data itu tampil `FLAC • Lossless`.
  Subsonic/Navidrome melaporkan suffix + bitRate (dan samplingRate/
  bitDepth di versi OpenSubsonic baru).
- **Radio:** label mengikuti format stasiun yang terverifikasi (lihat
  tabel di atas).

## Lirik

Letakkan file `.lrc` dengan nama sama di folder lagu, mis.
`lagu.flac` → `lagu.lrc`, lalu tap tombol Lirik di Now Playing.
Timestamp `[mm:ss.xx]` dibuang otomatis. Catatan: scoped storage
Android bisa membuat file `.lrc` tidak terbaca di sebagian HP; halaman
lirik akan menjelaskan, bukan crash.

## Troubleshooting

- **Lagu lokal tidak muncul** — izinkan akses audio di
  Pengaturan HP → Aplikasi → Noctune Music Player → Izin, lalu tap ikon refresh.
  Pastikan file berekstensi `.mp3`, `.flac`, atau `.wav`.
- **Notifikasi pemutaran tidak muncul** — izinkan notifikasi
  (Android 13+). Pastikan `MainActivity` extends `AudioServiceActivity`
  dan blok `<service>`/`<receiver>` audio_service ada di manifest.
- **Radio tidak bunyi / buffering lama** — FLAC butuh bandwidth besar;
  coba Wi-Fi. Mother Earth bisa membalas 403 dari sebagian jaringan;
  coba stasiun lain atau jaringan lain. Stasiun juga bisa sedang down
  atau mengganti URL (perbarui `lib/data/stream_stations.dart`).
- **Server tidak terhubung** — periksa port (Navidrome 4533,
  Jellyfin 8096), username/password, dan firewall server. Pesan
  error membedakan jaringan/timeout vs balasan HTTP server
  (status + pesan asli). Ingat batas cleartext v20: http hanya
  ke 127.0.0.1/localhost/10.0.2.2; server di perangkat lain
  perlu HTTPS/VPN.
- **Build error "Namespace not specified" (:on_audio_query_android)** —
  itu error paket lama `on_audio_query` 2.9.0. Paket ini sudah memakai
  `on_audio_query_pluse` yang plugin Android-nya punya namespace;
  pastikan `pubspec.yaml` kamu tidak kembali ke `on_audio_query`.
- **Build error desugaring** — aktifkan
  `isCoreLibraryDesugaringEnabled = true` + dependensi
  `desugar_jdk_libs` seperti catatan di langkah 3.
- **Error API just_audio setelah `pub upgrade`** — kamu kemungkinan
  naik ke just_audio 0.10+. Kembalikan ke `^0.9.46` atau sesuaikan
  `audio_handler.dart` ke API `setAudioSources`.
- **Aplikasi langsung tertutup saat dibuka (force close)** — penyebab
  yang pernah terjadi: action intent-filter `<service>` audio_service
  di manifest harus `android.media.browse.MediaBrowserService`. Action
  lain membuat `AudioService.init` gagal bind sebelum UI tampil.
  Versi sekarang juga menangkap error startup dan menampilkannya di
  layar (banner/layar error) agar bisa di-screenshot tanpa logcat.
- **Update APK gagal / "App not installed" saat menimpa versi lama** —
  APK dari GitHub Actions ditandatangani debug key yang dibuat ulang
  tiap run, jadi tanda tangannya berbeda tiap build. Uninstall dulu
  versi lama sebelum install versi baru. ApplicationId resmi sekarang
  `com.kunam.noctune`.
- **Cover lagu lokal kosong** — file memang tidak punya cover tertanam;
  aplikasi menampilkan ikon fallback.

## Lisensi & catatan

Kode contoh ini bebas kamu pakai dan ubah. Nama dan stream stasiun radio
adalah milik masing-masing stasiun; aplikasi hanya memutar stream publik
yang mereka siarkan. Dukung stasiun favoritmu (mis. donasi ke Radio
Paradise/Mother Earth) bila kamu menikmatinya.
