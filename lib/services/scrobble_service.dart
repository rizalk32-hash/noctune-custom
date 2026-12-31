import 'dart:convert';

import 'package:http/http.dart' as http;

/// Scrobbling ListenBrainz dengan token milik user sendiri.
/// Tidak ada kredensial bawaan aplikasi.
class ScrobbleService {
  const ScrobbleService();

  Future<void> submitListenBrainz({
    required String token,
    required String artist,
    required String title,
    String? album,
    Duration? duration,
  }) async {
    if (token.isEmpty || artist.isEmpty || title.isEmpty) return;
    try {
      await http
          .post(
            Uri.parse('https://api.listenbrainz.org/1/submit-listens'),
            headers: <String, String>{
              'Authorization': 'Token $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(<String, dynamic>{
              'listen_type': 'single',
              'payload': <Map<String, dynamic>>[
                <String, dynamic>{
                  'listened_at': DateTime.now().millisecondsSinceEpoch ~/ 1000,
                  'track_metadata': <String, dynamic>{
                    'artist_name': artist,
                    'track_name': title,
                    if (album != null && album.isNotEmpty)
                      'release_name': album,
                    if (duration != null)
                      'additional_info': <String, dynamic>{
                        'duration_ms': duration.inMilliseconds,
                        'submission_client': 'Noctune Music Player',
                      },
                  },
                },
              ],
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      // Scrobble gagal tidak boleh mengganggu pemutaran.
    }
  }
}
