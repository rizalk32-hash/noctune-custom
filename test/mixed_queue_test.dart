import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/models/queue_entry.dart';
import 'package:music_player/services/youtube_service.dart';
import 'package:music_player/state/youtube_embed_controller.dart';

QueueEntry local(String id) => QueueEntry(
      id: id,
      title: 'Lokal $id',
      artist: 'Artis',
      album: '',
      uri: Uri.file('/music/$id.flac'),
      sourceType: SourceType.local,
      qualityLabel: 'FLAC • Lossless',
    );

void main() {
  group('Antrean campuran lokal/Jellyfin/YouTube', () {
    final queue = <QueueEntry>[
      local('a'),
      local('b'),
      QueueEntry.youtube(videoId: 'vid1', title: 'YT', artist: 'Channel'),
      local('c'),
      QueueEntry.youtube(title: 'Impor', artist: 'Artis'),
    ];

    test('segmen just_audio berhenti sebelum item YouTube', () {
      expect(MixedQueueLogic.segmentEnd(queue, 0), 2);
      expect(MixedQueueLogic.segmentEnd(queue, 3), 4);
      // Mulai di item YouTube: segmen kosong, embed yang memutar.
      expect(MixedQueueLogic.segmentEnd(queue, 2), 2);
    });

    test('next berurutan melintasi sumber dua arah', () {
      int? next(int current, {bool repeatAll = false}) =>
          MixedQueueLogic.nextIndex(
            length: queue.length,
            current: current,
            shuffle: false,
            repeatAll: repeatAll,
            randomBelow: (_) => 0,
          );
      expect(next(1), 2); // lokal -> YouTube
      expect(next(2), 3); // YouTube -> lokal
      expect(next(4), isNull); // habis
      expect(next(4, repeatAll: true), 0);
    });

    test('shuffle tidak memilih lagu yang sama', () {
      final picks = <int>[2, 2, 4];
      var i = 0;
      final next = MixedQueueLogic.nextIndex(
        length: queue.length,
        current: 2,
        shuffle: true,
        repeatAll: false,
        randomBelow: (_) => picks[i++],
      );
      expect(next, 4);
    });

    test('entri YouTube: badge jujur, videoId lazy boleh null', () {
      final yt = queue[2];
      expect(yt.isYouTube, isTrue);
      expect(yt.sourceLabel, 'YouTube Music');
      expect(yt.qualityLabel, contains('bukan hi-res'));
      expect(queue[4].youtubeVideoId, isNull);
    });
  });

  group('Embed terpadu: posisi, ended, blocked', () {
    YoutubeEmbedController make({
      Map<String, YouTubeEmbedStatus> statuses = const {},
    }) {
      return YoutubeEmbedController(
        apiKeyProvider: () async => 'key',
        checkEmbedFn: (videoId, key) async =>
            statuses[videoId] ??
            const YouTubeEmbedStatus(
              found: true,
              embeddable: true,
              madeForKids: false,
            ),
        webViewFactory: (videoId, onMessage) => null,
        pauseLocalPlayback: () async {},
      );
    }

    test('time: mengisi posisi+durasi seekbar; ended ke antrean',
        () async {
      final embed = make();
      var ended = 0;
      embed.onEnded = () => ended++;
      embed.loadUnifiedItem(
        const YouTubeEmbedItem(videoId: 'v1', title: 'T', artist: 'A'),
      );
      await pumpEventQueue();
      expect(embed.hasActivePlayer, isTrue);
      embed.handlePlayerMessage('time:42.5:180');
      expect(embed.position, const Duration(milliseconds: 42500));
      expect(embed.duration, const Duration(seconds: 180));
      embed.handlePlayerMessage('ended');
      expect(ended, 1);
      embed.dispose();
    });

    test('terblokir: onBlocked terpanggil, tidak macet diam', () async {
      final embed = make(
        statuses: const {
          'x': YouTubeEmbedStatus(
            found: true,
            embeddable: false,
            madeForKids: false,
          ),
        },
      );
      String? blocked;
      embed.onBlocked = (m) => blocked = m;
      embed.loadUnifiedItem(
        const YouTubeEmbedItem(videoId: 'x', title: 'T', artist: 'A'),
      );
      await pumpEventQueue();
      expect(blocked, isNotNull);
      expect(embed.blockedMessage, isNotNull);
      expect(embed.isMiniVisible, isFalse);
      embed.dispose();
    });

    test('mini tetap mini saat antrean maju ke YouTube berikutnya',
        () async {
      final embed = make();
      embed.loadUnifiedItem(
        const YouTubeEmbedItem(videoId: 'v1', title: 'T', artist: 'A'),
      );
      await pumpEventQueue();
      expect(embed.minimize(), isTrue);
      embed.loadUnifiedItem(
        const YouTubeEmbedItem(videoId: 'v2', title: 'T2', artist: 'A'),
        keepMinimized: embed.isMiniVisible,
      );
      await pumpEventQueue();
      expect(embed.mode, YoutubeEmbedMode.minimized);
      expect(embed.currentItem?.videoId, 'v2');
      embed.dispose();
    });
  });
}
