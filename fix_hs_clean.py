p = "lib/screens/home_shell.dart"
s = open(p, encoding="utf-8").read()

old_str = "    return Scaffold(\n      body: SafeArea("
new_str = """    return PopScope(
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
      body: SafeArea("""

assert old_str in s, "Blok return Scaffold tidak ditemukan"
s = s.replace(old_str, new_str, 1)

old_close = """        ],
      ),
    );
  }

  String _greeting"""

new_close = """        ],
      ),
    ),
    );
  }

  String _greeting"""

assert old_close in s, "Blok penutup Scaffold tidak ditemukan"
s = s.replace(old_close, new_close, 1)

open(p, "w", encoding="utf-8").write(s)
print("HOME_SHELL 100% UTUH & BERSIH!")
