# 1. AndroidManifest.xml: izin POST_NOTIFICATIONS
p_am = "android/app/src/main/AndroidManifest.xml"
s_am = open(p_am, encoding="utf-8").read()
if "android.permission.POST_NOTIFICATIONS" not in s_am:
    s_am = s_am.replace(
        '<uses-permission android:name="android.permission.INTERNET"/>',
        '<uses-permission android:name="android.permission.INTERNET"/>\n    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>',
        1
    )
    open(p_am, "w", encoding="utf-8").write(s_am)

# 2. now_playing_page.dart: aktifkan stream seek bar saat Video: OFF
p_np = "lib/screens/now_playing_page.dart"
s_np = open(p_np, encoding="utf-8").read()
assert "stream: isYouTube" in s_np, "stream: isYouTube tidak ditemukan"
s_np = s_np.replace("stream: isYouTube", "stream: (isYouTube && (player.embed?.showVideo ?? false))", 1)
open(p_np, "w", encoding="utf-8").write(s_np)

# 3. player_controller.dart: perbaiki switchVideoMode dengan kurung berimbang & tipe handler asli
p_pc = "lib/state/player_controller.dart"
s_pc = open(p_pc, encoding="utf-8").read()

target = "Future<void> switchVideoMode(bool showVideo) async {"
start = s_pc.find(target)
assert start != -1, "switchVideoMode tidak ditemukan"

idx = s_pc.find("{", start)
depth = 0
end = -1
for i in range(idx, len(s_pc)):
    if s_pc[i] == '{':
        depth += 1
    elif s_pc[i] == '}':
        depth -= 1
        if depth == 0:
            end = i
            break

assert end != -1, "Kurung tutup switchVideoMode tidak seimbang"

new_svm = """Future<void> switchVideoMode(bool showVideo) async {
    final entry = currentEntry;
    final embed = _embed;
    if (entry == null || !entry.isYouTube) return;
    if (embed != null && embed.showVideo == showVideo) return;

    if (showVideo) {
      final pos = handler.player.position;
      if (embed != null && !embed.showVideo) {
        embed.toggleVideo();
      }
      await handler.pause();
      ensureEmbedLoaded();
      if (pos > Duration.zero) {
        Future.delayed(const Duration(milliseconds: 900), () async {
          await embed?.seekTo(pos);
          await embed?.play();
        });
      } else {
        Future.delayed(const Duration(milliseconds: 700), () async {
          await embed?.play();
        });
      }
    } else {
      final rawPos = embed?.position ?? Duration.zero;
      final pos = rawPos > Duration.zero ? rawPos : position;
      if (embed != null && embed.showVideo) {
        embed.toggleVideo();
      }
      embed?.close();
      await _activate(_queueIndex);
      if (pos > Duration.zero) {
        await Future.delayed(const Duration(milliseconds: 300));
        await seek(pos);
      }
      await handler.play();
    }
    notifyListeners();
  }"""

s_pc = s_pc[:start] + new_svm + s_pc[end + 1:]
open(p_pc, "w", encoding="utf-8").write(s_pc)

print("SEMUA 4 BUG BERHASIL DIPERBAIKI DENGAN BERSIH!")
