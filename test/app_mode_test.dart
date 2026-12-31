import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/state/settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Mode Lokal / Server', () {
    test('default Server agar perilaku lama tidak berubah', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final controller = SettingsController();
      await controller.load();
      expect(controller.appMode, AppMode.server);
      expect(controller.isLocalMode, isFalse);
    });

    test('pilihan Lokal persisten lewat load ulang', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final first = SettingsController();
      await first.load();
      await first.setAppMode(AppMode.local);
      expect(first.isLocalMode, isTrue);

      final second = SettingsController();
      await second.load();
      expect(second.appMode, AppMode.local);
      expect(second.isLocalMode, isTrue);

      await second.setAppMode(AppMode.server);
      final third = SettingsController();
      await third.load();
      expect(third.appMode, AppMode.server);
    });

    test('mode ikut ekspor/impor cadangan', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final source = SettingsController();
      await source.load();
      await source.setAppMode(AppMode.local);
      final exported = source.exportJson();
      expect(exported['appMode'], 'local');

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final restored = SettingsController();
      await restored.load();
      expect(restored.appMode, AppMode.server);
      await restored.importJson(exported);
      expect(restored.appMode, AppMode.local);
    });

    test('cadangan lama tanpa appMode mempertahankan mode saat ini', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final controller = SettingsController();
      await controller.load();
      await controller.setAppMode(AppMode.local);
      await controller.importJson(<String, dynamic>{
        'theme': 'emerald',
        'autoplaySimilar': false,
      });
      expect(controller.appMode, AppMode.local);
    });

    test('nilai mode tidak dikenal jatuh ke Server', () {
      expect(AppModeInfo.fromId('local'), AppMode.local);
      expect(AppModeInfo.fromId('server'), AppMode.server);
      expect(AppModeInfo.fromId('aneh'), AppMode.server);
      expect(AppModeInfo.fromId(null), AppMode.server);
    });
  });
}
