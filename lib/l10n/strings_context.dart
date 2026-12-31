import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../state/settings_controller.dart';
import 'app_strings.dart';

/// Akses string UI sesuai bahasa pilihan user. Memakai watch
/// supaya mengganti bahasa di Pengaturan langsung menggambar
/// ulang layar yang sedang terbuka, tanpa restart.
extension StringsContext on BuildContext {
  AppStrings get strings => AppStrings(watch<SettingsController>().language);

  String tr(String key, [Map<String, Object?> params = const {}]) =>
      strings.t(key, params);
}
