import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/models/imported_playlist.dart';
import 'package:music_player/services/youtube_service.dart';

void main() {
  group('parsePlaylistId', () {
    test('URL playlist biasa', () {
      expect(
        YouTubeService.parsePlaylistId(
          'https://music.youtube.com/playlist?list=PLabc123_-XYZ',
        ),
        'PLabc123_-XYZ',
      );
    });

    test('URL album OLAK5uy_', () {
      expect(
        YouTubeService.parsePlaylistId(
          'https://music.youtube.com/playlist?list=OLAK5uy_abc123',
        ),
        'OLAK5uy_abc123',
      );
    });

    test('awalan VL dari browse YouTube Music dibuang', () {
      expect(
        YouTubeService.parsePlaylistId(
          'https://music.youtube.com/browse/VLPLabc123',
        ),
        'PLabc123',
      );
      expect(
        YouTubeService.parsePlaylistId('VLOLAK5uy_abc123'),
        'OLAK5uy_abc123',
      );
    });

    test('ID mentah dan Mix RD tetap dikenali', () {
      expect(YouTubeService.parsePlaylistId('PLabc123'), 'PLabc123');
      expect(YouTubeService.parsePlaylistId('RDabc123'), 'RDabc123');
    });

    test('input bukan playlist ditolak', () {
      expect(YouTubeService.parsePlaylistId(''), isNull);
      expect(
        YouTubeService.parsePlaylistId('https://music.youtube.com/'),
        isNull,
      );
      expect(YouTubeService.parsePlaylistId('Slank'), isNull);
    });
  });

  group('ImportedTrack youtubeVideoId', () {
    test('serialisasi round-trip menyimpan youtubeVideoId', () {
      const track = ImportedTrack(
        title: 'Ku Tak Bisa',
        artist: 'Slank',
        youtubeVideoId: 'abc123XYZ_-',
      );
      final restored = ImportedTrack.fromJson(track.toJson());
      expect(restored.youtubeVideoId, 'abc123XYZ_-');
      expect(restored.title, 'Ku Tak Bisa');
    });

    test('data lama tanpa youtubeVideoId tetap terbaca', () {
      final restored = ImportedTrack.fromJson(<String, dynamic>{
        'title': 'Lagu Lama',
        'artist': 'Artis Lama',
        'spotifyId': 'spotify123',
      });
      expect(restored.youtubeVideoId, isNull);
      expect(restored.spotifyId, 'spotify123');
      expect(restored.toJson().containsKey('youtubeVideoId'), isFalse);
    });
  });

  group('YouTubeEmbedStatus.canEmbed', () {
    test('hanya embeddable dan bukan madeForKids yang boleh', () {
      expect(
        const YouTubeEmbedStatus(
          found: true,
          embeddable: true,
          madeForKids: false,
        ).canEmbed,
        isTrue,
      );
      expect(
        const YouTubeEmbedStatus(
          found: true,
          embeddable: false,
          madeForKids: false,
        ).canEmbed,
        isFalse,
      );
      expect(
        const YouTubeEmbedStatus(
          found: true,
          embeddable: true,
          madeForKids: true,
        ).canEmbed,
        isFalse,
      );
      expect(
        const YouTubeEmbedStatus(
          found: false,
          embeddable: true,
          madeForKids: false,
        ).canEmbed,
        isFalse,
      );
    });
  });

  group('pickVideoForTrack', () {
    YouTubeResult video(String id, String title, String channel) =>
        YouTubeResult(
          id: id,
          kind: 'video',
          title: title,
          channelTitle: channel,
          thumbnailUrl: null,
        );

    test('memilih video resmi artis, bukan cover/karaoke', () {
      final picked = YouTubeService.pickVideoForTrack(
        <YouTubeResult>[
          video('cover1', 'Terbelah Jadi Dua (Cover)', 'Channel Cover'),
          video('karaoke1', 'Terbelah Jadi Dua Karaoke', 'Karaoke ID'),
          video('official1', 'Gloria Jessica - Terbelah Jadi Dua',
              'Gloria Jessica - Topic'),
        ],
        artist: 'Gloria Jessica;Ade Govinda',
        title: 'Terbelah Jadi Dua',
      );
      expect(picked?.id, 'official1');
    });

    test('hasil tanpa kata judul bersama ditolak', () {
      final picked = YouTubeService.pickVideoForTrack(
        <YouTubeResult>[
          video('lain', 'Lagu Lain Sekali', 'Artis Lain'),
        ],
        artist: 'Raim Laode',
        title: 'Dunia Yang Nanti',
      );
      expect(picked, isNull);
    });

    test('hasil non-video diabaikan', () {
      final picked = YouTubeService.pickVideoForTrack(
        const <YouTubeResult>[
          YouTubeResult(
            id: 'chan1',
            kind: 'channel',
            title: 'Dunia Yang Nanti',
            channelTitle: 'Raim Laode',
            thumbnailUrl: null,
          ),
        ],
        artist: 'Raim Laode',
        title: 'Dunia Yang Nanti',
      );
      expect(picked, isNull);
    });
  });
}
