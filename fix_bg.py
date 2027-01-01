import glob, re

# 1. Perbaiki lib/main.dart: androidStopForegroundOnPause -> false
p_main = "lib/main.dart"
s_main = open(p_main, encoding="utf-8").read()
s_main = s_main.replace("androidStopForegroundOnPause: true,", "androidStopForegroundOnPause: false,")
open(p_main, "w", encoding="utf-8").write(s_main)

# 2. Tambahkan method 'minimize' (moveTaskToBack) di MainActivity.kt
p_ma = glob.glob("android/app/src/main/**/MainActivity.kt", recursive=True)[0]
s_ma = open(p_ma, encoding="utf-8").read()
assert '"stop" -> {' in s_ma, "Blok stop tidak ditemukan"
s_ma = s_ma.replace(
    '"stop" -> {',
    '"minimize" -> {\n                    moveTaskToBack(true)\n                    result.success(true)\n                }\n                "stop" -> {',
    1
)
open(p_ma, "w", encoding="utf-8").write(s_ma)

# 3. Bungkus Scaffold di home_shell.dart dengan PopScope
p_hs = "lib/screens/home_shell.dart"
s_hs = open(p_hs, encoding="utf-8").read()
if "package:flutter/services.dart" not in s_hs:
    s_hs = "import 'package:flutter/services.dart';\n" + s_hs

s_hs = s_hs.replace(
    "    return Scaffold(\n      body: SafeArea(",
    """    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (tab != 0) {
          setState(() {
            tab = 0;
            _builtTabs.add(0);
          });
          return;
        }
        const MethodChannel('com.kunan.noctune/bg_keepalive').invokeMethod('minimize');
      },
      child: Scaffold(
      body: SafeArea(""",
    1
)

s_hs = re.sub(
    r'(\s*\]\s*,\s*\)\s*,\s*\)\s*;\s*\}\s*String _greeting)',
    r'\1'.replace('    );\n  }', '    ),\n    );\n  }'),
    s_hs,
    count=1
)
# Pastikan kurung tutup PopScope terpasang tepat sebelum String _greeting
s_hs = s_hs.replace(
    "      ),\n    );\n  }\n\n  String _greeting",
    "      ),\n    ),\n    );\n  }\n\n  String _greeting",
    1
)
assert "PopScope(" in s_hs and "),\n    );\n  }\n\n  String _greeting" in s_hs, "Gagal membungkus Scaffold"
open(p_hs, "w", encoding="utf-8").write(s_hs)

print("SUKSES BACKGROUND & MINIMIZE FIX!")
