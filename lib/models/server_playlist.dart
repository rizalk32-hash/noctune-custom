/// Playlist di server pribadi user (Navidrome/Subsonic,
/// endpoint getPlaylists.view).
class ServerPlaylist {
  const ServerPlaylist({
    required this.id,
    required this.name,
    this.songCount,
    this.coverId,
  });

  /// ID playlist di server (Subsonic id).
  final String id;
  final String name;

  /// Jumlah lagu menurut server (field songCount), bila dilaporkan.
  final int? songCount;

  /// ID cover art (field coverArt), bila ada.
  final String? coverId;

  /// "25 lagu" / "Jumlah lagu tidak dilaporkan server".
  String get subtitle =>
      songCount == null ? 'Playlist server' : '$songCount lagu';
}
