import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings_context.dart';
import '../models/scan_settings.dart';
import '../services/folder_scan_service.dart';
import '../state/player_controller.dart';
import '../state/settings_controller.dart';

/// Alur tambah folder scan: buka pemilih folder sistem (SAF),
/// simpan folder + aktifkan mode Folder pilihan saja, lalu
/// langsung pindai. Dipakai Pengaturan dan empty state
/// Beranda/Cari/Koleksi. Batal memilih bukan error.
Future<void> addScanFolderFlow(BuildContext context) async {
  final settings = context.read<SettingsController>();
  final player = context.read<PlayerController>();
  final messenger = ScaffoldMessenger.of(context);
  final strings = context.strings;
  try {
    final folder = await FolderScanService().pickFolder();
    if (folder == null) return;
    await settings.addScanFolder(folder);
    await player.scan();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          strings.t('scan_folder_added', <String, Object?>{
            'name': folder.name,
            'n': player.songs.length,
          }),
        ),
      ),
    );
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          strings.t('scan_pick_failed', <String, Object?>{'error': e}),
        ),
      ),
    );
  }
}

/// Hapus folder dari daftar scan: lepas izin persistennya, simpan,
/// lalu pindai ulang bila mode folder aktif.
Future<void> removeScanFolderFlow(
  BuildContext context,
  ScanFolder folder,
) async {
  final settings = context.read<SettingsController>();
  final player = context.read<PlayerController>();
  final messenger = ScaffoldMessenger.of(context);
  final strings = context.strings;
  await FolderScanService().releaseFolder(folder.uri);
  await settings.removeScanFolder(folder);
  if (settings.scanSettings.usesFolders) {
    await player.scan();
  }
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        strings.t('scan_folder_removed', <String, Object?>{
          'name': folder.name,
        }),
      ),
    ),
  );
}
