p = "lib/widgets/youtube_embed_mini_player.dart"
s = open(p, encoding="utf-8").read()

# Ubah posisi pojok kanan bawah menjadi bar horizontal ramping di bawah
s = s.replace("right: 12,\n      bottom: 8,", "left: 10,\n      right: 10,\n      bottom: 6,", 1)

# Ganti kotak 200x200 menjadi baris horizontal setinggi 60dp
old_block = """        child: SizedBox(
          width: 200,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 40,
                child: Row(
                  children: [
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item == null
                            ? 'YouTube'
                            : '${item.title} - ${item.artist}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Perbesar player YouTube',
                      iconSize: 18,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 40,
                      ),
                      onPressed: () {
                        if (embed.expand()) onExpand();
                      },
                      icon: Icon(
                        Icons.open_in_full,
                        color: palette.textPrimary,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Berhenti dan tutup player YouTube',
                      iconSize: 20,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 40,
                      ),
                      onPressed: embed.close,
                      icon: Icon(Icons.close, color: palette.textPrimary),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 200,
                height: 200,
                child: Container(
                  color: Colors.black,
                  child: embed.checking
                      ? const Center(child: CircularProgressIndicator())
                      : webViewController == null
                          ? Center(
                              child: Icon(
                                Icons.play_circle_outline,
                                color: palette.accent,
                                size: 48,
                              ),
                            )
                          : WebViewWidget(
                              key: embed.webViewKey,
                              controller: webViewController,
                            ),
                ),
              ),
            ],
          ),
        ),"""

new_block = """        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              const SizedBox(width: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 46,
                  height: 46,
                  child: FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox(
                      width: 200,
                      height: 200,
                      child: Container(
                        color: Colors.black,
                        child: embed.checking
                            ? const Center(child: CircularProgressIndicator())
                            : webViewController == null
                                ? Center(
                                    child: Icon(
                                      Icons.play_circle_outline,
                                      color: palette.accent,
                                      size: 48,
                                    ),
                                  )
                                : WebViewWidget(
                                    key: embed.webViewKey,
                                    controller: webViewController,
                                  ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item == null ? 'YouTube' : '${item.title} - ${item.artist}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Perbesar player YouTube',
                iconSize: 18,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
                onPressed: () {
                  if (embed.expand()) onExpand();
                },
                icon: Icon(Icons.open_in_full, color: palette.textPrimary),
              ),
              IconButton(
                tooltip: 'Berhenti dan tutup player YouTube',
                iconSize: 20,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
                onPressed: embed.close,
                icon: Icon(Icons.close, color: palette.textPrimary),
              ),
            ],
          ),
        ),"""

assert old_block in s, "Blok tidak cocok!"
s = s.replace(old_block, new_block, 1)
open(p, "w", encoding="utf-8").write(s)
print("SUKSES BERSIH!")
