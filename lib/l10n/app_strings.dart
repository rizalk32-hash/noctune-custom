/// Lokalisasi sederhana Noctune (v19): map string per bahasa
/// untuk teks UI utama (navigasi, Beranda, Cari, Koleksi, Sedang
/// Diputar, Pengaturan, folder/filter scan, menu lagu, chip/info).
///
/// Cakupan jujur: Bahasa Indonesia lengkap; English, 日本語, dan
/// 한국어 mencakup UI utama di atas, sedangkan sebagian layar
/// lanjutan (mis. detail server pribadi, import Spotify, efek
/// audio rinci) masih Bahasa Indonesia. UI melabeli pilihan
/// selain Indonesia sebagai "(sebagian layar)". String yang
/// belum diterjemahkan jatuh ke English, lalu Indonesia.
enum AppLanguage {
  id('id', 'Bahasa Indonesia'),
  en('en', 'English'),
  ja('ja', '日本語'),
  ko('ko', '한국어');

  const AppLanguage(this.code, this.nativeName);

  final String code;
  final String nativeName;

  /// Label di pemilih bahasa; selain Indonesia dilabeli jujur
  /// cakupan sebagian.
  String get pickerLabel =>
      this == AppLanguage.id ? nativeName : '$nativeName (sebagian layar)';

  static AppLanguage fromCode(Object? raw) {
    for (final language in AppLanguage.values) {
      if (language.code == raw) return language;
    }
    return AppLanguage.id;
  }
}

class AppStrings {
  const AppStrings(this.language);

  final AppLanguage language;

  /// Teks untuk [key]; [params] mengganti placeholder {nama}.
  String t(String key, [Map<String, Object?> params = const {}]) {
    final entry = _strings[key];
    var text = entry == null
        ? key
        : entry[language.index].isNotEmpty
            ? entry[language.index]
            : entry[AppLanguage.en.index].isNotEmpty
                ? entry[AppLanguage.en.index]
                : entry[AppLanguage.id.index];
    params.forEach((name, value) {
      text = text.replaceAll('{$name}', '${value ?? ''}');
    });
    return text;
  }

  /// Semua kunci yang dikenal (untuk test kelengkapan).
  static Iterable<String> get keys => _strings.keys;

  /// Entri mentah [id, en, ja, ko] untuk test.
  static List<String>? rawEntry(String key) => _strings[key];
}

/// Urutan tiap entri: [Indonesia, English, 日本語, 한국어].
const Map<String, List<String>> _strings = <String, List<String>>{
  // Navigasi & umum
  'nav_home': ['Beranda', 'Home', 'ホーム', '홈'],
  'nav_search': ['Cari', 'Search', '検索', '검색'],
  'nav_collection': ['Koleksi', 'Collection', 'コレクション', '컬렉션'],
  'mode_section': ['MODE', 'MODE', 'モード', '모드'],
  'mode_local': ['Lokal', 'Local', 'ローカル', '로컬'],
  'mode_server': ['Server', 'Server', 'サーバー', '서버'],
  'mode_local_sub': [
    'Lagu dari folder Music di HP ini, tanpa koneksi server',
    'Songs from the Music folder on this phone, no server connection',
    'この端末のMusicフォルダの曲、サーバー接続なし',
    '이 휴대폰의 Music 폴더 곡, 서버 연결 없음',
  ],
  'mode_server_sub': [
    'Jellyfin/Navidrome, radio, dan YouTube seperti biasa',
    'Jellyfin/Navidrome, radio, and YouTube as usual',
    'Jellyfin/Navidrome、ラジオ、YouTubeを通常どおり',
    'Jellyfin/Navidrome, 라디오, YouTube를 평소대로',
  ],
  'mode_local_status': [
    'Mode Lokal aktif — {n} lagu di HP ini, diputar tanpa server.',
    'Local mode on — {n} songs on this phone, played without a server.',
    'ローカルモード — この端末に{n}曲、サーバーなしで再生。',
    '로컬 모드 — 이 휴대폰에 {n}곡, 서버 없이 재생.',
  ],
  'loading_library': [
    'Memuat perpustakaan…',
    'Loading library…',
    'ライブラリを読み込み中…',
    '라이브러리 불러오는 중…',
  ],
  'refreshing_library': [
    'Memperbarui perpustakaan di latar belakang…',
    'Refreshing library in the background…',
    'バックグラウンドでライブラリを更新中…',
    '백그라운드에서 라이브러리 새로고침 중…',
  ],
  'all_songs': ['Semua Lagu', 'All Songs', 'すべての曲', '모든 곡'],
  'settings': ['Pengaturan', 'Settings', '設定', '설정'],
  'close': ['Tutup', 'Close', '閉じる', '닫기'],
  'cancel': ['Batal', 'Cancel', 'キャンセル', '취소'],
  'retry': ['Coba Lagi', 'Retry', '再試行', '다시 시도'],
  'error_title': [
    'Terjadi kesalahan',
    'Something went wrong',
    'エラーが発生しました',
    '오류가 발생했습니다'
  ],
  'songs_count': ['{n} lagu', '{n} songs', '{n}曲', '{n}곡'],
  'artist': ['Artis', 'Artist', 'アーティスト', '아티스트'],
  'album': ['Album', 'Album', 'アルバム', '앨범'],
  'playlist': ['Playlist', 'Playlist', 'プレイリスト', '플레이리스트'],
  'play': ['Putar', 'Play', '再生', '재생'],
  'pause': ['Jeda', 'Pause', '一時停止', '일시정지'],
  'previous': ['Sebelumnya', 'Previous', '前へ', '이전'],
  'next': ['Berikutnya', 'Next', '次へ', '다음'],
  'shuffle': ['Acak', 'Shuffle', 'シャッフル', '셔플'],
  'repeat': ['Ulangi', 'Repeat', 'リピート', '반복'],
  'favorite': ['Favorit', 'Favorite', 'お気に入り', '즐겨찾기'],
  'queue': ['Antrean', 'Queue', 'キュー', '재생 목록'],
  'equalizer': ['Equalizer', 'Equalizer', 'イコライザー', '이퀄라이저'],
  'lyrics': ['Lirik', 'Lyrics', '歌詞', '가사'],
  'download': ['Download', 'Download', 'ダウンロード', '다운로드'],

  // Beranda
  'greeting_morning': ['Selamat pagi', 'Good morning', 'おはようございます', '좋은 아침입니다'],
  'greeting_afternoon': [
    'Selamat siang',
    'Good afternoon',
    'こんにちは',
    '좋은 오후입니다'
  ],
  'greeting_evening': ['Selamat sore', 'Good evening', 'こんばんは', '좋은 저녁입니다'],
  'greeting_night': ['Selamat malam', 'Good night', 'こんばんは', '좋은 밤입니다'],
  'chip_explore': ['Jelajahi', 'Explore', '探索', '탐색'],
  'chip_editor': ['Pilihan Editor', "Editor's Picks", 'エディターのおすすめ', '에디터 추천'],
  'permission_title': [
    'Izin akses lagu belum diberikan',
    'Music access not granted yet',
    '音楽へのアクセスが許可されていません',
    '음악 접근 권한이 아직 없습니다',
  ],
  'permission_msg': [
    'Noctune butuh izin audio dan gambar/foto untuk memindai lagu lokal dan cover albumnya. Izinkan keduanya saat diminta.',
    'Noctune needs audio and photo permissions to scan local songs and album covers. Please allow both when asked.',
    'ローカル曲とアルバムカバーをスキャンするには、オーディオと写真の許可が必要です。',
    '로컬 곡과 앨범 커버를 스캔하려면 오디오 및 사진 권한이 필요합니다.',
  ],
  'request_permission_scan': [
    'Minta Izin & Pindai',
    'Request Permission & Scan',
    '許可してスキャン',
    '권한 요청 및 스캔',
  ],
  'no_local_songs': [
    'Belum ada lagu lokal',
    'No local songs yet',
    'ローカル曲がまだありません',
    '로컬 곡이 아직 없습니다'
  ],
  'no_local_songs_msg': [
    'Tidak ditemukan file audio yang cocok dengan filter scan di HP ini. Tarik ke bawah untuk memindai ulang, ubah folder/filter di Pengaturan, atau jelajahi radio lossless.',
    'No audio files matching the scan filter were found on this phone. Pull down to rescan, change folders/filter in Settings, or explore lossless radio.',
    'スキャンフィルターに合うオーディオファイルが見つかりませんでした。下に引いて再スキャンするか、設定でフォルダー/フィルターを変更してください。',
    '스캔 필터와 일치하는 오디오 파일을 찾을 수 없습니다. 아래로 당겨 다시 스캔하거나 설정에서 폴더/필터를 변경하세요.',
  ],
  'rescan': ['Pindai Ulang', 'Rescan', '再スキャン', '다시 스캔'],
  'recommendations': [
    'Lagu rekomendasi',
    'Recommended songs',
    'おすすめの曲',
    '추천 곡'
  ],
  'continue_listening': [
    'Lanjutkan lagi',
    'Continue listening',
    '続きを聴く',
    '계속 듣기'
  ],
  'clear_history': ['Hapus riwayat', 'Clear history', '履歴を削除', '기록 삭제'],
  'play_history': ['Riwayat Putar', 'Play History', '再生履歴', '재생 기록'],
  'no_history': [
    'Belum ada riwayat',
    'No history yet',
    '履歴がまだありません',
    '기록이 아직 없습니다'
  ],
  'no_history_msg': [
    'Lagu yang kamu putar akan muncul di sini.',
    'Songs you play will appear here.',
    '再生した曲がここに表示されます。',
    '재생한 곡이 여기에 표시됩니다.',
  ],
  'lossless_picks': [
    'Lossless pilihan',
    'Lossless picks',
    'ロスレスのおすすめ',
    '무손실 추천'
  ],
  'your_favorites': ['Favoritmu', 'Your favorites', 'あなたのお気に入り', '내 즐겨찾기'],
  'newest_in_collection': [
    'Terbaru di koleksimu',
    'Newest in your collection',
    'コレクションの最新',
    '컬렉션 최신곡',
  ],
  'no_editor_picks': [
    'Belum ada pilihan editor',
    "No editor's picks yet",
    'おすすめがまだありません',
    '에디터 추천이 아직 없습니다'
  ],
  'no_editor_msg': [
    'Kurasi ini dibuat dari koleksi lokalmu. Tambahkan lagu ke HP ini lalu pindai ulang.',
    'These picks come from your local collection. Add songs to this phone, then rescan.',
    'このおすすめはローカルコレクションから作られます。曲を追加して再スキャンしてください。',
    '이 추천은 로컬 컬렉션에서 만들어집니다. 곡을 추가한 뒤 다시 스캔하세요.',
  ],
  'offline_mode_on': [
    'Mode offline aktif',
    'Offline mode is on',
    'オフラインモードが有効です',
    '오프라인 모드가 켜져 있습니다'
  ],
  'offline_msg': [
    'Streaming radio dan server dimatikan. Hanya lagu lokal dan unduhan yang bisa diputar. Matikan Mode offline di Pengaturan untuk streaming lagi.',
    'Radio and server streaming are off. Only local songs and downloads can play. Turn off Offline mode in Settings to stream again.',
    'ラジオとサーバーのストリーミングは無効です。ローカル曲とダウンロードのみ再生できます。',
    '라디오 및 서버 스트리밍이 꺼져 있습니다. 로컬 곡과 다운로드만 재생할 수 있습니다.',
  ],
  'explore_radio': [
    'Radio FLAC Lossless',
    'FLAC Lossless Radio',
    'FLACロスレスラジオ',
    'FLAC 무손실 라디오'
  ],
  'explore_radio_sub': [
    'Stasiun radio lossless gratis dan legal',
    'Free, legal lossless radio stations',
    '無料で合法なロスレスラジオ局',
    '무료 합법 무손실 라디오 방송국',
  ],
  'explore_server': ['Server Pribadi', 'Personal Server', '個人サーバー', '개인 서버'],
  'explore_server_sub': [
    'Navidrome/Subsonic atau Jellyfin milikmu (opsional)',
    'Your own Navidrome/Subsonic or Jellyfin (optional)',
    '自分のNavidrome/SubsonicまたはJellyfin（任意）',
    '내 Navidrome/Subsonic 또는 Jellyfin (선택)',
  ],
  'explore_own_url': [
    'URL Stream Sendiri',
    'Your Own Stream URL',
    '自分のストリームURL',
    '내 스트림 URL'
  ],
  'explore_own_url_sub': [
    'Stream http/https dari alamat milikmu',
    'http/https streams from your own address',
    '自分のアドレスからのhttp/httpsストリーム',
    '내 주소의 http/https 스트림',
  ],
  'explore_spotify': [
    'Import Playlist Spotify',
    'Import Spotify Playlist',
    'Spotifyプレイリストをインポート',
    'Spotify 플레이리스트 가져오기'
  ],
  'explore_spotify_sub': [
    'CSV/JSON atau URL, dicocokkan ke file milikmu',
    'CSV/JSON or URL, matched to your own files',
    'CSV/JSONまたはURLを自分のファイルに照合',
    'CSV/JSON 또는 URL을 내 파일과 매칭',
  ],
  'explore_youtube_sub': [
    'Cari & import playlist, player embed resmi',
    'Search & import playlists, official embed player',
    '検索とプレイリストのインポート、公式埋め込みプレーヤー',
    '검색 및 플레이리스트 가져오기, 공식 임베드 플레이어',
  ],
  'explore_fx': ['Efek Audio', 'Audio Effects', 'オーディオエフェクト', '오디오 효과'],
  'explore_fx_sub': [
    'Equalizer dan deteksi DAC/headphone',
    'Equalizer and DAC/headphone detection',
    'イコライザーとDAC/ヘッドホン検出',
    '이퀄라이저 및 DAC/헤드폰 감지',
  ],

  // Cari
  'search_hint': [
    'Artis, lagu, atau album',
    'Artist, song, or album',
    'アーティスト、曲、アルバム',
    '아티스트, 곡 또는 앨범'
  ],
  'find_music': ['Temukan musikmu', 'Find your music', '音楽を見つけよう', '음악 찾기'],
  'find_music_msg': [
    'Cari di perpustakaan lokalmu dalam kualitas lossless.',
    'Search your local library in lossless quality.',
    'ローカルライブラリをロスレス品質で検索。',
    '로컬 라이브러리에서 무손실 품질로 검색하세요.',
  ],
  'not_found': ['Tidak ditemukan', 'Not found', '見つかりません', '찾을 수 없습니다'],
  'not_found_msg': [
    'Tidak ada hasil untuk "{q}" di perpustakaan lokalmu.',
    'No results for "{q}" in your local library.',
    'ローカルライブラリに「{q}」の結果がありません。',
    '로컬 라이브러리에 "{q}" 결과가 없습니다.',
  ],
  'songs': ['Lagu', 'Songs', '曲', '곡'],
  'albums': ['Album', 'Albums', 'アルバム', '앨범'],
  'artists': ['Artis', 'Artists', 'アーティスト', '아티스트'],
  'search_youtube': [
    'Cari "{q}" di YouTube Music',
    'Search "{q}" on YouTube Music',
    'YouTube Musicで「{q}」を検索',
    'YouTube Music에서 "{q}" 검색',
  ],

  // Koleksi
  'liked_songs': ['Lagu Disukai', 'Liked Songs', 'お気に入りの曲', '좋아요한 곡'],
  'playlists_mix': [
    'Playlist dan Mix',
    'Playlists and Mixes',
    'プレイリストとミックス',
    '플레이리스트 및 믹스'
  ],
  'downloads': ['Unduhan', 'Downloads', 'ダウンロード', '다운로드'],

  // Statistik
  'statistics': ['Statistik', 'Statistics', '統計', '통계'],
  'stats_jellyfin_library': [
    'Library Jellyfin',
    'Jellyfin Library',
    'Jellyfinライブラリ',
    'Jellyfin 라이브러리'
  ],
  'stats_local_library': [
    'Perpustakaan Lokal Noctune',
    'Noctune Local Library',
    'Noctuneローカルライブラリ',
    'Noctune 로컬 라이브러리'
  ],
  'stats_total_songs': ['Total Lagu', 'Total Songs', '曲の合計', '총 곡'],
  'stats_total_albums': ['Total Album', 'Total Albums', 'アルバムの合計', '총 앨범'],
  'stats_total_artists': [
    'Total Artis',
    'Total Artists',
    'アーティストの合計',
    '총 아티스트'
  ],
  'stats_top_songs': [
    'Lagu Paling Sering Diputar',
    'Most Played Songs',
    'よく再生される曲',
    '가장 많이 재생된 곡'
  ],
  'stats_top_artists': [
    'Artis Paling Sering Diputar',
    'Most Played Artists',
    'よく再生されるアーティスト',
    '가장 많이 재생된 아티스트'
  ],
  'stats_plays': ['{n}× diputar', '{n} plays', '{n}回再生', '{n}회 재생'],
  'stats_favorites': ['Favorit', 'Favorites', 'お気に入り', '즐겨찾기'],
  'stats_playlists': [
    'Playlist Impor',
    'Imported Playlists',
    'インポートしたプレイリスト',
    '가져온 플레이리스트'
  ],
  'stats_history': ['Riwayat Terakhir', 'Recent History', '最近の履歴', '최근 기록'],
  'stats_local_plays': [
    'Total Putar Lokal',
    'Total Local Plays',
    'ローカル再生の合計',
    '로컬 총 재생'
  ],
  'stats_loading': [
    'Memuat statistik Jellyfin…',
    'Loading Jellyfin statistics…',
    'Jellyfinの統計を読み込み中…',
    'Jellyfin 통계를 불러오는 중…'
  ],
  'stats_not_connected': [
    'Jellyfin belum terhubung',
    'Jellyfin is not connected',
    'Jellyfinが接続されていません',
    'Jellyfin이 연결되어 있지 않습니다'
  ],
  'stats_not_connected_msg': [
    'Hubungkan Jellyfin di Pengaturan > Jellyfin untuk melihat lagu dan artis paling sering diputar serta total library server. Statistik lokal Noctune tetap tampil di bawah.',
    'Connect Jellyfin in Settings > Jellyfin to see most played songs and artists and server library totals. Noctune local statistics are still shown below.',
    '設定 > Jellyfinで接続すると、よく再生される曲やアーティストとサーバーライブラリの合計が表示されます。Noctuneのローカル統計は下に表示されます。',
    '설정 > Jellyfin에서 연결하면 가장 많이 재생된 곡과 아티스트, 서버 라이브러리 합계를 볼 수 있습니다. Noctune 로컬 통계는 아래에 표시됩니다.'
  ],
  'stats_open_settings': ['Buka Pengaturan', 'Open Settings', '設定を開く', '설정 열기'],
  'stats_artist_sample_note': [
    'Total play artis diagregasikan dari {n} lagu teratas menurut PlayCount, dari {total} lagu di library.',
    'Artist play totals are aggregated from the top {n} songs by PlayCount, out of {total} songs in the library.',
    'アーティストの再生合計は、ライブラリの{total}曲のうち再生回数上位{n}曲から集計しています。',
    '아티스트 재생 합계는 라이브러리 {total}곡 중 재생 횟수 상위 {n}곡에서 집계했습니다.'
  ],
  'stats_no_play_data': [
    'Belum ada data putar dari Jellyfin.',
    'No play data from Jellyfin yet.',
    'Jellyfinの再生データはまだありません。',
    'Jellyfin 재생 데이터가 아직 없습니다.'
  ],
  'no_liked': [
    'Belum ada lagu yang disukai.',
    'No liked songs yet.',
    'お気に入りの曲がまだありません。',
    '좋아요한 곡이 아직 없습니다.'
  ],
  'no_liked_msg': [
    'Ketuk ikon hati di lagu mana pun untuk menyimpannya di sini.',
    'Tap the heart icon on any song to save it here.',
    '曲のハートアイコンをタップしてここに保存しましょう。',
    '곡의 하트 아이콘을 눌러 여기에 저장하세요.',
  ],
  'no_albums': [
    'Belum ada album',
    'No albums yet',
    'アルバムがまだありません',
    '앨범이 아직 없습니다'
  ],
  'no_albums_msg': [
    'Album dari lagu lokalmu akan muncul di sini.',
    'Albums from your local songs will appear here.',
    'ローカル曲のアルバムがここに表示されます。',
    '로컬 곡의 앨범이 여기에 표시됩니다.',
  ],
  'no_artists': [
    'Belum ada artis',
    'No artists yet',
    'アーティストがまだありません',
    '아티스트가 아직 없습니다'
  ],
  'no_artists_msg': [
    'Artis dari lagu lokalmu akan muncul di sini.',
    'Artists from your local songs will appear here.',
    'ローカル曲のアーティストがここに表示されます。',
    '로컬 곡의 아티스트가 여기에 표시됩니다.',
  ],
  'play_all': ['Putar Semua', 'Play All', 'すべて再生', '모두 재생'],
  'save_album': ['Simpan Album', 'Save Album', 'アルバムを保存', '앨범 저장'],
  'album_saved_all': [
    'Semua lagu album masuk Lagu Disukai.',
    'All album songs added to Liked Songs.',
    'アルバムの全曲をお気に入りに追加しました。',
    '앨범의 모든 곡을 좋아요한 곡에 추가했습니다.',
  ],
  'album_saved': [
    'Album disimpan ke favorit.',
    'Album saved to favorites.',
    'アルバムをお気に入りに保存しました。',
    '앨범을 즐겨찾기에 저장했습니다.'
  ],

  // Folder scan kosong
  'no_scan_folder': [
    'Belum ada folder scan',
    'No scan folder yet',
    'スキャンフォルダーがまだありません',
    '스캔 폴더가 아직 없습니다'
  ],
  'no_scan_folder_msg': [
    'Mode Folder pilihan saja aktif, tetapi belum ada folder yang dipilih. Tambahkan folder musikmu agar hanya folder itu yang dipindai.',
    'Selected folders only mode is on, but no folder has been chosen yet. Add your music folder so only that folder is scanned.',
    '選択フォルダーのみモードですが、フォルダーが未選択です。音楽フォルダーを追加してください。',
    '선택한 폴더만 모드가 켜져 있지만 아직 폴더가 없습니다. 음악 폴더를 추가하세요.',
  ],
  'add_folder': ['Tambah Folder', 'Add Folder', 'フォルダーを追加', '폴더 추가'],
  'folder_no_songs': [
    'Tidak ada lagu di folder pilihan',
    'No songs in selected folders',
    '選択フォルダーに曲がありません',
    '선택한 폴더에 곡이 없습니다',
  ],
  'folder_no_songs_msg': [
    'Folder pilihan tidak berisi file yang cocok dengan filter scan. Periksa folder atau longgarkan filter format/durasi di Pengaturan > Koleksi lokal > Folder scan.',
    'The selected folders contain no files matching the scan filter. Check the folders or loosen the format/duration filter in Settings > Local collection > Scan folders.',
    '選択フォルダーにスキャンフィルターに合うファイルがありません。設定でフォルダーやフィルターを確認してください。',
    '선택한 폴더에 스캔 필터와 일치하는 파일이 없습니다. 설정에서 폴더나 필터를 확인하세요.',
  ],
  'scan_settings': [
    'Pengaturan Folder Scan',
    'Scan Folder Settings',
    'スキャンフォルダー設定',
    '스캔 폴더 설정'
  ],

  // Menu lagu
  'menu_like': ['Sukai lagu', 'Like song', '曲をお気に入り', '곡 좋아요'],
  'menu_unlike': [
    'Hapus dari Lagu Disukai',
    'Remove from Liked Songs',
    'お気に入りから削除',
    '좋아요한 곡에서 제거'
  ],
  'menu_block_song': [
    'Blokir lagu ini',
    'Block this song',
    'この曲をブロック',
    '이 곡 차단'
  ],
  'menu_block_artist': [
    'Blokir artis ini',
    'Block this artist',
    'このアーティストをブロック',
    '이 아티스트 차단'
  ],
  'blocked_song_msg': [
    '"{title}" diblokir dan disembunyikan.',
    '"{title}" blocked and hidden.',
    '「{title}」をブロックして非表示にしました。',
    '"{title}" 차단 및 숨김 처리했습니다.'
  ],
  'blocked_artist_msg': [
    'Artis "{artist}" diblokir.',
    'Artist "{artist}" blocked.',
    'アーティスト「{artist}」をブロックしました。',
    '아티스트 "{artist}"를 차단했습니다.'
  ],

  // Sedang Diputar
  'now_playing': ['Sedang Diputar', 'Now Playing', '再生中', '재생 중'],
  'nothing_playing': [
    'Belum ada lagu diputar',
    'Nothing playing yet',
    'まだ再生していません',
    '아직 재생 중인 곡이 없습니다'
  ],
  'song_menu': ['Menu lagu', 'Song menu', '曲メニュー', '곡 메뉴'],
  'song_info': ['Info lagu', 'Song info', '曲情報', '곡 정보'],
  'open_equalizer': [
    'Buka equalizer',
    'Open equalizer',
    'イコライザーを開く',
    '이퀄라이저 열기'
  ],
  'already_on_device': [
    'Sudah di perangkat',
    'Already on device',
    'デバイスにあります',
    '기기에 이미 있습니다'
  ],
  'already_on_device_sub': [
    'Lagu ini sudah ada sebagai file lokal',
    'This song is already a local file',
    'この曲はすでにローカルファイルです',
    '이 곡은 이미 로컬 파일입니다',
  ],
  'download_offline': [
    'Unduh untuk offline',
    'Download for offline',
    'オフライン用にダウンロード',
    '오프라인용 다운로드'
  ],
  'downloading': ['Mengunduh…', 'Downloading…', 'ダウンロード中…', '다운로드 중…'],
  'add_to_playlist': [
    'Tambah ke playlist',
    'Add to playlist',
    'プレイリストに追加',
    '플레이리스트에 추가'
  ],
  'like': ['Suka', 'Like', 'いいね', '좋아요'],
  'unlike': ['Batal suka', 'Unlike', 'いいねを取り消す', '좋아요 취소'],
  'play_next': ['Putar berikutnya', 'Play next', '次に再生', '다음에 재생'],
  'add_to_queue': ['Tambah ke antrean', 'Add to queue', 'キューに追加', '재생 목록에 추가'],
  'view_lyrics': ['Lihat lirik', 'View lyrics', '歌詞を見る', '가사 보기'],
  'share': ['Bagikan', 'Share', '共有', '공유'],
  'app_settings': ['Pengaturan aplikasi', 'App settings', 'アプリ設定', '앱 설정'],
  'create_playlist': [
    'Buat playlist baru',
    'Create new playlist',
    '新しいプレイリストを作成',
    '새 플레이리스트 만들기'
  ],
  'new_playlist': ['Playlist baru', 'New playlist', '新しいプレイリスト', '새 플레이리스트'],
  'create': ['Buat', 'Create', '作成', '만들기'],
  'queue_empty': [
    'Antrean kosong',
    'Queue is empty',
    'キューが空です',
    '재생 목록이 비어 있습니다'
  ],
  'open_fx_dac': [
    'Buka Efek Audio & DAC',
    'Open Audio Effects & DAC',
    'オーディオエフェクトとDACを開く',
    '오디오 효과 및 DAC 열기'
  ],

  // Pengaturan (utama)
  'section_local_collection': [
    'KOLEKSI LOKAL',
    'LOCAL COLLECTION',
    'ローカルコレクション',
    '로컬 컬렉션'
  ],
  'section_appearance': ['TAMPILAN', 'APPEARANCE', '外観', '화면'],
  'section_stream_quality': [
    'KUALITAS STREAMING',
    'STREAMING QUALITY',
    'ストリーミング品質',
    '스트리밍 품질'
  ],
  'section_playback': ['PEMUTARAN', 'PLAYBACK', '再生', '재생'],
  'section_downloads': ['UNDUHAN', 'DOWNLOADS', 'ダウンロード', '다운로드'],
  'section_storage': ['PENYIMPANAN', 'STORAGE', 'ストレージ', '저장공간'],
  'section_advanced': ['LANJUTAN', 'ADVANCED', '詳細', '고급'],
  'section_services': ['LAYANAN', 'SERVICES', 'サービス', '서비스'],
  'section_about': ['TENTANG', 'ABOUT', '情報', '정보'],
  'library_on_phone': [
    'Perpustakaan di HP ini',
    'Library on this phone',
    'この端末のライブラリ',
    '이 기기의 라이브러리'
  ],
  'library_summary': [
    '{songs} lagu • {albums} album • {artists} artis. Ketuk untuk pindai ulang.',
    '{songs} songs • {albums} albums • {artists} artists. Tap to rescan.',
    '{songs}曲 • {albums}アルバム • {artists}アーティスト。タップして再スキャン。',
    '{songs}곡 • {albums}앨범 • {artists}아티스트. 눌러서 다시 스캔.',
  ],
  'scan_done': [
    'Pindai selesai: {n} lagu.',
    'Scan complete: {n} songs.',
    'スキャン完了: {n}曲。',
    '스캔 완료: {n}곡.'
  ],
  'scan_folders': ['Folder scan', 'Scan folders', 'スキャンフォルダー', '스캔 폴더'],
  'scan_folders_sub': [
    '{mode} • {n} folder • Filter: {filter}',
    '{mode} • {n} folders • Filter: {filter}',
    '{mode} • {n}フォルダー • フィルター: {filter}',
    '{mode} • 폴더 {n}개 • 필터: {filter}',
  ],
  'import_spotify': [
    'Import playlist Spotify',
    'Import Spotify playlist',
    'Spotifyプレイリストをインポート',
    'Spotify 플레이리스트 가져오기'
  ],
  'import_spotify_sub': [
    'CSV/JSON atau URL, dicocokkan ke file milikmu',
    'CSV/JSON or URL, matched to your own files',
    'CSV/JSONまたはURLを自分のファイルに照合',
    'CSV/JSON 또는 URL을 내 파일과 매칭',
  ],
  'appearance': ['Tampilan', 'Appearance', '外観', '화면'],
  'language': ['Bahasa', 'Language', '言語', '언어'],
  'autoplay': ['Putar otomatis', 'Autoplay', '自動再生', '자동 재생'],
  'autoplay_sub': [
    'Terus putar lagu serupa saat antreanmu habis',
    'Keep playing similar songs when your queue ends',
    'キューが終わったら似た曲を再生し続けます',
    '재생 목록이 끝나면 비슷한 곡을 계속 재생합니다',
  ],
  'like_album_songs': [
    'Sukai lagu album',
    'Like album songs',
    'アルバムの曲をお気に入り',
    '앨범 곡 좋아요'
  ],
  'offline_mode': ['Mode offline', 'Offline mode', 'オフラインモード', '오프라인 모드'],
  'offline_mode_sub': [
    'Hanya putar lagu yang diunduh',
    'Only play downloaded songs',
    'ダウンロードした曲のみ再生',
    '다운로드한 곡만 재생',
  ],
  'data': ['Data', 'Data', 'データ', '데이터'],
  'data_sub': [
    'Cadangan, format ekspor, cache, dan data lokal',
    'Backup, export format, cache, and local data',
    'バックアップ、エクスポート形式、キャッシュ、ローカルデータ',
    '백업, 내보내기 형식, 캐시 및 로컬 데이터',
  ],
  'blocked_content': [
    'Konten diblokir',
    'Blocked content',
    'ブロックしたコンテンツ',
    '차단된 콘텐츠'
  ],
  'personal_server': ['Server pribadi', 'Personal server', '個人サーバー', '개인 서버'],
  'quality_badge': [
    'Badge kualitas audio',
    'Audio quality badge',
    '音質バッジ',
    '음질 배지'
  ],
  'quality_badge_sub': [
    'Tampilkan label FLAC/MP3 di daftar lagu',
    'Show FLAC/MP3 labels in song lists',
    '曲リストにFLAC/MP3ラベルを表示',
    '곡 목록에 FLAC/MP3 라벨 표시',
  ],
  'version_label': [
    'Versi 1.6.4 • v27',
    'Version 1.5.0 • v20',
    'バージョン 1.5.0 • v20',
    '버전 1.5.0 • v20'
  ],

  // Halaman bahasa
  'language_page_note': [
    'Bahasa Indonesia lengkap. English, 日本語, dan 한국어 mencakup UI utama (navigasi, Beranda, Cari, Koleksi, Sedang Diputar, Pengaturan, folder/filter scan, menu lagu); sebagian layar lanjutan masih Bahasa Indonesia. Pilihan langsung berlaku tanpa restart dan ikut cadangan.',
    'Indonesian is complete. English, 日本語, and 한국어 cover the main UI (navigation, Home, Search, Collection, Now Playing, Settings, scan folders/filter, song menu); some advanced screens remain in Indonesian. The choice applies immediately and is included in backups.',
    'インドネシア語は完全です。English、日本語、한국어は主要UIをカバーし、一部の詳細画面はインドネシア語のままです。選択はすぐに適用され、バックアップにも含まれます。',
    '인도네시아어는 완전합니다. English, 日本語, 한국어는 주요 UI를 지원하며 일부 고급 화면은 인도네시아어로 남습니다. 선택은 즉시 적용되고 백업에 포함됩니다.',
  ],

  // Halaman folder/filter scan
  'scan_mode_all': [
    'Semua audio di HP',
    'All audio on phone',
    '端末のすべてのオーディオ',
    '기기의 모든 오디오'
  ],
  'scan_mode_all_sub': [
    'Pindai seluruh perpustakaan MediaStore Android',
    'Scan the whole Android MediaStore library',
    'Android MediaStore全体をスキャン',
    'Android MediaStore 전체 스캔',
  ],
  'scan_mode_folders': [
    'Folder pilihan saja',
    'Selected folders only',
    '選択フォルダーのみ',
    '선택한 폴더만'
  ],
  'scan_mode_folders_sub': [
    'Hanya folder di bawah yang dipindai (rekursif)',
    'Only the folders below are scanned (recursively)',
    '下のフォルダーのみを再帰的にスキャン',
    '아래 폴더만 재귀적으로 스캔',
  ],
  'scan_folders_section': [
    'FOLDER PILIHAN',
    'SELECTED FOLDERS',
    '選択フォルダー',
    '선택한 폴더'
  ],
  'scan_no_folder_yet': [
    'Belum ada folder. Tambahkan folder musikmu; mode Folder pilihan saja otomatis aktif dan langsung dipindai.',
    'No folders yet. Add your music folder; Selected folders only mode turns on automatically and scans right away.',
    'フォルダーがまだありません。音楽フォルダーを追加すると、選択フォルダーのみモードが自動で有効になり、すぐにスキャンします。',
    '아직 폴더가 없습니다. 음악 폴더를 추가하면 선택한 폴더만 모드가 자동으로 켜지고 바로 스캔합니다.',
  ],
  'scan_folder_count': ['{n} lagu', '{n} songs', '{n}曲', '{n}곡'],
  'scan_folder_not_scanned': [
    'belum dipindai',
    'not scanned yet',
    '未スキャン',
    '아직 스캔 안 됨'
  ],
  'scan_folder_permission_lost': [
    'Izin folder tidak aktif — tambahkan lagi folder ini agar bisa dipindai (mis. setelah install ulang).',
    'Folder permission inactive — add this folder again so it can be scanned (e.g. after reinstalling).',
    'フォルダーの許可が無効です — 再度追加してください（再インストール後など）。',
    '폴더 권한이 비활성입니다 — 다시 추가하세요 (재설치 후 등).',
  ],
  'scan_remove_folder': ['Hapus folder', 'Remove folder', 'フォルダーを削除', '폴더 제거'],
  'scan_folder_added': [
    'Folder "{name}" ditambahkan. Pindai selesai: {n} lagu.',
    'Folder "{name}" added. Scan complete: {n} songs.',
    'フォルダー「{name}」を追加しました。スキャン完了: {n}曲。',
    '폴더 "{name}" 추가됨. 스캔 완료: {n}곡.',
  ],
  'scan_folder_removed': [
    'Folder "{name}" dihapus dari daftar scan.',
    'Folder "{name}" removed from scan list.',
    'フォルダー「{name}」をスキャンリストから削除しました。',
    '폴더 "{name}"를 스캔 목록에서 제거했습니다.',
  ],
  'scan_pick_failed': [
    'Folder tidak bisa dipilih: {error}',
    'Could not pick folder: {error}',
    'フォルダーを選択できませんでした: {error}',
    '폴더를 선택할 수 없습니다: {error}',
  ],
  'scan_filter_section': ['FILTER SCAN', 'SCAN FILTER', 'スキャンフィルター', '스캔 필터'],
  'scan_filter_note': [
    'Filter berlaku untuk kedua mode scan dan diterapkan saat pindai; mengubahnya langsung memindai ulang. Durasi minimal berguna menyaring rekaman suara/notifikasi pendek.',
    'The filter applies to both scan modes at scan time; changing it rescans immediately. Minimum duration helps exclude short voice recordings/notifications.',
    'フィルターは両モードに適用され、変更するとすぐに再スキャンします。最小再生時間は短い録音や通知を除外するのに役立ちます。',
    '필터는 두 스캔 모드 모두에 적용되며 변경 시 즉시 다시 스캔합니다. 최소 길이는 짧은 녹음/알림을 제외하는 데 도움이 됩니다.',
  ],
  'scan_formats': ['Format file', 'File formats', 'ファイル形式', '파일 형식'],
  'scan_min_duration': [
    'Durasi minimal',
    'Minimum duration',
    '最小再生時間',
    '최소 길이'
  ],
  'duration_0': ['Semua durasi', 'All durations', 'すべての長さ', '모든 길이'],
  'duration_30': ['>30 detik', '>30 seconds', '>30秒', '>30초'],
  'duration_60': ['>1 menit', '>1 minute', '>1分', '>1분'],
  'duration_120': ['>2 menit', '>2 minutes', '>2分', '>2분'],
  'duration_180': ['>3 menit', '>3 minutes', '>3分', '>3분'],
  'duration_300': ['>5 menit', '>5 minutes', '>5分', '>5분'],
  'scan_backup_note': [
    'Mode scan, daftar folder, dan filter ikut cadangan. Izin folder tidak ikut: setelah install ulang (atau di HP lain) folder mungkin perlu ditambah lagi agar izinnya aktif.',
    'Scan mode, folder list, and filter are included in backups. Folder permission is not: after reinstalling (or on another phone) folders may need to be added again to reactivate permission.',
    'スキャンモード、フォルダーリスト、フィルターはバックアップに含まれます。フォルダーの許可は含まれないため、再インストール後は再度追加が必要な場合があります。',
    '스캔 모드, 폴더 목록, 필터는 백업에 포함됩니다. 폴더 권한은 포함되지 않아 재설치 후 다시 추가해야 할 수 있습니다.',
  ],
};
