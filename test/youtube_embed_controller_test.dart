import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/services/youtube_service.dart';
import 'package:music_player/state/youtube_embed_controller.dart';

const okStatus = YouTubeEmbedStatus(
  found: true,
  embeddable: true,
  madeForKids: false,
);

YouTubeEmbedItem item(String id) =>
    YouTubeEmbedItem(videoId: id, title: 'Lagu $id', artist: 'Artis');

/// Controller dengan seam test: tanpa WebView platform asli, API key
/// selalu ada, dan status embed bisa diatur per videoId.
class Harness {
  Harness({Map<String, YouTubeEmbedStatus>? statuses, String? apiKey = 'key'})
      : statuses = statuses ?? <String, YouTubeEmbedStatus>{} {
    controller = YoutubeEmbedController(
      apiKeyProvider: () async => apiKey,
      checkEmbedFn: (videoId, key) async {
        checkedIds.add(videoId);
        return this.statuses[videoId] ?? okStatus;
      },
      searchVideoFn: (
          {required artist, required title, required apiKey}) async {
        searchCount++;
        return const YouTubeResult(
          id: 'resolved1',
          kind: 'video',
          title: 'Artis - Lagu Impor',
          channelTitle: 'Artis',
          thumbnailUrl: null,
        );
      },
      webViewFactory: (videoId, onMessage) {
        createdFor.add(videoId);
        return null; // state saja; platform view tidak dibuat di test
      },
      pauseLocalPlayback: () async => pauseLocalCount++,
    );
  }

  final Map<String, YouTubeEmbedStatus> statuses;
  late final YoutubeEmbedController controller;
  final List<String> checkedIds = <String>[];
  final List<String> createdFor = <String>[];
  int searchCount = 0;
  int pauseLocalCount = 0;

  Future<void> start(List<YouTubeEmbedItem> queue, [int index = 0]) async {
    controller.startQueue(queue, index);
    await pumpEventQueue();
  }
}

void main() {
  group('YoutubeEmbedController mini player', () {
    test('mulai embed: pause lokal, player aktif di halaman besar', () async {
      final h = Harness();
      await h.start([item('a'), item('b')]);
      expect(h.pauseLocalCount, 1);
      expect(h.controller.mode, YoutubeEmbedMode.expanded);
      expect(h.controller.hasActivePlayer, isTrue);
      expect(h.controller.isMiniVisible, isFalse);
      expect(h.createdFor, ['a']);
      h.controller.dispose();
    });

    test('minimize lalu expand: sesi sama tanpa reload', () async {
      final h = Harness();
      await h.start([item('a'), item('b')], 1);
      expect(h.controller.minimize(), isTrue);
      expect(h.controller.mode, YoutubeEmbedMode.minimized);
      expect(h.controller.isMiniVisible, isTrue);
      expect(h.controller.index, 1);
      expect(h.controller.hasActivePlayer, isTrue);

      expect(h.controller.expand(), isTrue);
      expect(h.controller.mode, YoutubeEmbedMode.expanded);
      expect(h.controller.isMiniVisible, isFalse);
      // Tidak ada cek embed / WebView baru: video yang sama lanjut.
      expect(h.checkedIds, ['b']);
      expect(h.createdFor, ['b']);
      h.controller.dispose();
    });

    test('ended saat mini: antrean lanjut ke lagu berikutnya', () async {
      final h = Harness();
      await h.start([item('a'), item('b')]);
      h.controller.minimize();
      h.controller.handlePlayerMessage('ended');
      await pumpEventQueue();
      expect(h.controller.index, 1);
      expect(h.controller.mode, YoutubeEmbedMode.minimized);
      expect(h.controller.isMiniVisible, isTrue);
      expect(h.createdFor, ['a', 'b']);

      // Lagu terakhir selesai: mini tetap tampil, tidak error.
      h.controller.handlePlayerMessage('ended');
      await pumpEventQueue();
      expect(h.controller.index, 1);
      expect(h.controller.isMiniVisible, isTrue);
      h.controller.dispose();
    });

    test('X (close): player dihancurkan, sesi bersih', () async {
      final h = Harness();
      await h.start([item('a')]);
      h.controller.minimize();
      h.controller.close();
      expect(h.controller.mode, YoutubeEmbedMode.idle);
      expect(h.controller.hasActivePlayer, isFalse);
      expect(h.controller.hasSession, isFalse);
      expect(h.controller.isMiniVisible, isFalse);
      expect(h.controller.currentItem, isNull);
      h.controller.dispose();
    });

    test('tidak embeddable: terblokir, mini tidak pernah muncul', () async {
      final h = Harness(
        statuses: {
          'x': const YouTubeEmbedStatus(
            found: true,
            embeddable: false,
            madeForKids: false,
          ),
        },
      );
      await h.start([item('x')]);
      expect(h.controller.blockedMessage, contains('mematikan embedding'));
      expect(h.controller.hasActivePlayer, isFalse);
      expect(h.createdFor, isEmpty);
      // Kembali dari halaman besar: sesi ditutup, bukan jadi mini.
      expect(h.controller.minimize(), isFalse);
      expect(h.controller.isMiniVisible, isFalse);
      expect(h.controller.mode, YoutubeEmbedMode.idle);
      h.controller.dispose();
    });

    test('madeForKids: terblokir dengan pesan khusus', () async {
      final h = Harness(
        statuses: {
          'k': const YouTubeEmbedStatus(
            found: true,
            embeddable: true,
            madeForKids: true,
          ),
        },
      );
      await h.start([item('k')]);
      expect(h.controller.blockedMessage, contains('made for kids'));
      expect(h.controller.canMinimize, isFalse);
      h.controller.dispose();
    });

    test('API key kosong: terblokir, tanpa player', () async {
      final h = Harness(apiKey: null);
      await h.start([item('a')]);
      expect(h.controller.blockedMessage, contains('API key'));
      expect(h.controller.hasActivePlayer, isFalse);
      expect(h.checkedIds, isEmpty);
      h.controller.dispose();
    });

    test('videoId lazy: dicarikan, dicek, dan di-cache per sesi', () async {
      final h = Harness();
      await h.start([
        const YouTubeEmbedItem(title: 'Lagu Impor', artist: 'Artis'),
        item('b'),
      ]);
      expect(h.searchCount, 1);
      expect(h.checkedIds, ['resolved1']);
      expect(h.controller.resolvedVideoId, 'resolved1');
      expect(h.createdFor, ['resolved1']);

      h.controller.goTo(1);
      await pumpEventQueue();
      h.controller.goTo(0);
      await pumpEventQueue();
      // Bolak-balik antrean tidak menghabiskan kuota pencarian lagi.
      expect(h.searchCount, 1);
      h.controller.dispose();
    });

    test('lagu berikutnya terblokir saat mini: auto-expand ke halaman',
        () async {
      final h = Harness(
        statuses: {
          'b': const YouTubeEmbedStatus(
            found: true,
            embeddable: false,
            madeForKids: false,
          ),
        },
      );
      var expandRequests = 0;
      h.controller.onRequestExpand = () => expandRequests++;
      await h.start([item('a'), item('b')]);
      h.controller.minimize();
      h.controller.handlePlayerMessage('ended');
      await pumpEventQueue();
      expect(h.controller.index, 1);
      expect(h.controller.blockedMessage, isNotNull);
      expect(h.controller.isMiniVisible, isFalse);
      expect(h.controller.mode, YoutubeEmbedMode.expanded);
      expect(expandRequests, 1);
      h.controller.dispose();
    });

    test('error player saat mini: terblokir dan auto-expand', () async {
      final h = Harness();
      var expandRequests = 0;
      h.controller.onRequestExpand = () => expandRequests++;
      await h.start([item('a')]);
      h.controller.minimize();
      h.controller.handlePlayerMessage('error:150');
      expect(h.controller.blockedMessage, contains('error 150'));
      expect(h.controller.hasActivePlayer, isFalse);
      expect(h.controller.isMiniVisible, isFalse);
      expect(expandRequests, 1);
      h.controller.dispose();
    });

    test('aplikasi ke background: pause, player tidak dihancurkan', () async {
      final h = Harness();
      await h.start([item('a')]);
      h.controller.minimize();
      h.controller.handlePlayerMessage('playing');
      expect(h.controller.isPlaying, isTrue);
      h.controller.handleLifecycleState(AppLifecycleState.paused);
      expect(h.controller.pausedForBackground, isTrue);
      expect(h.controller.isPlaying, isFalse);
      // Mini tetap ada saat kembali; tidak auto-resume.
      h.controller.handleLifecycleState(AppLifecycleState.resumed);
      expect(h.controller.isMiniVisible, isTrue);
      expect(h.controller.hasActivePlayer, isTrue);
      expect(h.controller.isPlaying, isFalse);
      h.controller.dispose();
    });

    test('goTo di luar batas diabaikan', () async {
      final h = Harness();
      await h.start([item('a')]);
      h.controller.goTo(5);
      h.controller.goTo(-1);
      await pumpEventQueue();
      expect(h.controller.index, 0);
      expect(h.createdFor, ['a']);
      h.controller.dispose();
    });
  });
}
