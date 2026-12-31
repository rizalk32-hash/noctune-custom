import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../state/audio_fx_controller.dart';
import '../state/player_controller.dart';
import '../state/settings_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/mini_player.dart';
import '../widgets/song_tile.dart';

/// Layar Efek Audio: deteksi DAC/headphone + equalizer native.
class AudioFxPage extends StatefulWidget {
  const AudioFxPage({super.key});

  @override
  State<AudioFxPage> createState() => _AudioFxPageState();
}

class _AudioFxPageState extends State<AudioFxPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final fx = context.read<AudioFxController>();
      final player = context.read<PlayerController>();
      // Nama perangkat Bluetooth butuh izin ini di Android 12+.
      try {
        await Permission.bluetoothConnect.request();
      } catch (_) {}
      await fx.refreshDevices();
      final sid = player.handler.player.androidAudioSessionId;
      if (sid != null && sid != 0) await fx.attach(sid);
    });
  }

  IconData _deviceIcon(String kind) => switch (kind) {
        'usb_dac' => Icons.usb,
        'wired' => Icons.headphones,
        'bluetooth' => Icons.bluetooth_audio,
        'hdmi' => Icons.tv,
        'speaker' => Icons.smartphone,
        _ => Icons.speaker,
      };

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fx = context.watch<AudioFxController>();
    final player = context.watch<PlayerController>();
    final settings = context.watch<SettingsController>();
    final active = fx.activeDevice;

    return Scaffold(
      appBar: AppBar(title: const Text('Efek Audio')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Text(
                  'Equalizer, output DAC/headphone, dan kualitas '
                  'pemutaran.',
                  style: TextStyle(color: palette.textSecondary),
                ),
                const SizedBox(height: 16),
                if (active != null)
                  Card(
                    color: palette.cardAlt,
                    child: ListTile(
                      leading: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: palette.card,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          _deviceIcon(active.kind),
                          color: palette.accent,
                          size: 26,
                        ),
                      ),
                      title: Text(
                        active.isExternal
                            ? '${active.typeLabel} terdeteksi'
                            : 'Speaker HP',
                      ),
                      subtitle: Text(active.displayLabel),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: const Color(0xFF2ECC8F),
                          ),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'AKTIF',
                          style: TextStyle(
                            color: Color(0xFF2ECC8F),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                Card(
                  color: palette.cardAlt,
                  child: Column(
                    children: [
                      for (final device in fx.devices)
                        ListTile(
                          leading: Icon(
                            _deviceIcon(device.kind),
                            color: palette.textSecondary,
                          ),
                          title: Text(device.name),
                          subtitle: Text(
                            device.isActive
                                ? 'Output saat ini • ${device.typeLabel}'
                                : device.typeLabel,
                          ),
                          trailing: device.isActive
                              ? const Icon(
                                  Icons.check,
                                  color: Color(0xFF2ECC8F),
                                )
                              : null,
                        ),
                      if (fx.devices.isEmpty)
                        const ListTile(
                          leading: Icon(Icons.speaker_outlined),
                          title: Text('Belum ada output terdeteksi'),
                          subtitle: Text(
                            'Hubungkan DAC/headphone, lalu buka lagi '
                            'halaman ini.',
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Catatan: Android umumnya tetap melewatkan audio '
                    'lewat mixer sistem yang bisa me-resample, jadi '
                    'info DAC di sini adalah kemampuan perangkat yang '
                    'dilaporkan sistem, bukan jaminan bit-perfect.',
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Equalizer',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Switch(
                      value: fx.enabled,
                      onChanged: fx.supported ? fx.setEnabled : null,
                    ),
                  ],
                ),
                if (!fx.supported)
                  EmptyState(
                    icon: Icons.graphic_eq,
                    title: 'Equalizer belum tersedia',
                    message: fx.error ??
                        'Putar lagu dulu, lalu buka lagi Efek Audio '
                            'agar equalizer terpasang ke sesi audio.',
                    actionLabel: 'Coba Lagi',
                    onAction: () async {
                      final sid = player.handler.player.androidAudioSessionId;
                      if (sid != null && sid != 0) await fx.attach(sid);
                    },
                  )
                else ...[
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      for (final name in eqPresets.keys)
                        ChoiceChip(
                          label: Text(name),
                          selected: fx.preset == name,
                          showCheckmark: false,
                          onSelected: (_) => fx.applyPreset(name),
                        ),
                      ChoiceChip(
                        label: const Text('Kustom'),
                        selected: fx.preset == 'Kustom',
                        showCheckmark: false,
                        onSelected: (_) {},
                      ),
                    ],
                  ),
                  if (fx.customPresets.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: [
                        for (final name in fx.customPresets.keys)
                          InputChip(
                            label: Text(name),
                            selected: fx.preset == name,
                            showCheckmark: false,
                            onSelected: (_) =>
                                fx.applyCustomPreset(name, player.volume),
                            onDeleted: () => fx.deleteCustomPreset(name),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  // Kurva EQ visual: garis mengikuti gain tiap band,
                  // titik bisa digeser naik/turun per band.
                  _EqCurve(
                    bands: fx.bands,
                    enabled: fx.enabled,
                    onChanged: fx.setBandLevel,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        fx.peakGainDb <= 0
                            ? Icons.check_circle_outline
                            : Icons.warning_amber_outlined,
                        size: 16,
                        color: fx.peakGainDb <= 0
                            ? const Color(0xFF2ECC8F)
                            : const Color(0xFFFFC46B),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          fx.headroomLabel,
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: fx.enabled
                            ? () => fx.resetEq(player.volume)
                            : null,
                        icon: const Icon(Icons.restart_alt, size: 18),
                        label: const Text('Reset'),
                      ),
                      TextButton.icon(
                        onPressed: fx.enabled
                            ? () => _savePresetDialog(context)
                            : null,
                        icon: const Icon(Icons.bookmark_add_outlined,
                            size: 18),
                        label: const Text('Simpan preset'),
                      ),
                    ],
                  ),
                  Text(
                    'EQ berlaku untuk lagu lokal/radio/server. '
                    'Embed YouTube tidak terpengaruh EQ.',
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 238,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final band in fx.bands)
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  '${band.levelDb > 0 ? '+' : ''}'
                                  '${band.levelDb.toStringAsFixed(0)} dB',
                                  style: TextStyle(
                                    color: palette.accent,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Expanded(
                                  child: RotatedBox(
                                    quarterTurns: 3,
                                    child: Slider(
                                      value: band.levelDb
                                          .clamp(band.minDb, band.maxDb),
                                      min: band.minDb,
                                      max: band.maxDb,
                                      divisions:
                                          (band.maxDb - band.minDb).round(),
                                      onChanged: fx.enabled
                                          ? (v) =>
                                              fx.setBandLevel(band.index, v)
                                          : null,
                                    ),
                                  ),
                                ),
                                Text(
                                  band.freqLabel,
                                  style: TextStyle(
                                    color: palette.textSecondary,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _FxSlider(
                    label: 'Bass Boost',
                    value: fx.bassBoost,
                    valueLabel: '${(fx.bassBoost * 100).round()}%',
                    enabled: fx.enabled && fx.bassSupported,
                    onChanged: fx.setBassBoost,
                  ),
                  _FxSlider(
                    label: 'Virtualizer',
                    value: fx.virtualizer,
                    valueLabel: '${(fx.virtualizer * 100).round()}%',
                    enabled: fx.enabled && fx.virtualizerSupported,
                    onChanged: fx.setVirtualizer,
                  ),
                  _FxSlider(
                    label: 'Preamp',
                    value: (fx.preampDb + 6) / 12,
                    valueLabel:
                        '${fx.preampDb > 0 ? '+' : ''}${fx.preampDb.toStringAsFixed(0)} dB',
                    enabled: fx.enabled,
                    onChanged: (v) => fx.setPreampDb(v * 12 - 6, player.volume),
                  ),
                  if (!fx.bassSupported || !fx.virtualizerSupported)
                    Text(
                      'Sebagian efek (Bass Boost/Virtualizer) tidak '
                      'didukung perangkat ini.',
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                ],
                const SectionTitle(title: 'Output & Kualitas'),
                SwitchListTile(
                  title: const Text('Deteksi DAC/headphone otomatis'),
                  subtitle: const Text(
                    'Beri tahu saat output berganti',
                  ),
                  value: settings.dacNotify,
                  onChanged: settings.setDacNotify,
                ),
                SwitchListTile(
                  title: const Text('Info sample rate output'),
                  subtitle: const Text(
                    'Tampilkan sample rate file vs output perangkat '
                    'di Now Playing',
                  ),
                  value: settings.showOutputInfo,
                  onChanged: settings.setShowOutputInfo,
                ),
                ListTile(
                  title: const Text('Profil headphone'),
                  subtitle: Text(
                    '${fx.headphoneProfile} • preset koreksi kurva, '
                    'bukan data AutoEQ resmi',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _profileSheet(context),
                ),
              ],
            ),
          ),
          const MiniPlayer(),
        ],
      ),
    );
  }

  Future<void> _savePresetDialog(BuildContext context) async {
    final fx = context.read<AudioFxController>();
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Simpan preset EQ'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nama preset',
            hintText: 'Mis. Bass santai',
          ),
          onSubmitted: (v) => Navigator.of(dialogContext).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      await fx.saveCustomPreset(name);
    }
  }

  void _profileSheet(BuildContext context) {
    final fx = context.read<AudioFxController>();
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text('Profil headphone'),
              subtitle: Text(
                'Preset koreksi kurva sederhana, bukan data AutoEQ '
                'resmi per model.',
              ),
            ),
            for (final name in headphoneProfiles.keys)
              ListTile(
                title: Text(name),
                trailing: fx.headphoneProfile == name
                    ? const Icon(Icons.check)
                    : null,
                onTap: () async {
                  await fx.applyHeadphoneProfile(name);
                  if (sheetContext.mounted) {
                    Navigator.of(sheetContext).pop();
                  }
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _FxSlider extends StatelessWidget {
  const _FxSlider({
    required this.label,
    required this.value,
    required this.valueLabel,
    required this.enabled,
    required this.onChanged,
  });

  final String label;
  final double value;
  final String valueLabel;
  final bool enabled;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      children: [
        SizedBox(
          width: 104,
          child: Text(
            label,
            style: TextStyle(color: palette.textPrimary, fontSize: 13),
          ),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(0, 1),
            onChanged: enabled ? onChanged : null,
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(
            valueLabel,
            textAlign: TextAlign.right,
            style: TextStyle(color: palette.textSecondary, fontSize: 12),
          ),
        ),
      ],
    );
  }
}

/// Grafik kurva EQ: garis halus mengikuti gain tiap band, titik per
/// band bisa digeser vertikal untuk mengubah gain-nya.
class _EqCurve extends StatelessWidget {
  const _EqCurve({
    required this.bands,
    required this.enabled,
    required this.onChanged,
  });

  final List<EqBand> bands;
  final bool enabled;
  final void Function(int index, double db) onChanged;

  void _handle(Offset pos, Size size) {
    if (!enabled || bands.isEmpty) return;
    final stepX = size.width / bands.length;
    final index = (pos.dx / stepX).floor().clamp(0, bands.length - 1);
    final band = bands[index];
    final frac = 1 - (pos.dy / size.height).clamp(0.0, 1.0);
    final db = band.minDb + frac * (band.maxDb - band.minDb);
    onChanged(index, db.roundToDouble());
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      height: 150,
      decoration: BoxDecoration(
        color: palette.cardAlt,
        borderRadius: BorderRadius.circular(16),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, 150);
          return GestureDetector(
            onTapDown: (d) => _handle(d.localPosition, size),
            onPanUpdate: (d) => _handle(d.localPosition, size),
            child: CustomPaint(
              size: size,
              painter: _EqCurvePainter(
                bands: bands,
                lineColor: palette.accent,
                gridColor: palette.textSecondary.withValues(alpha: 0.25),
                labelColor: palette.textSecondary,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _EqCurvePainter extends CustomPainter {
  const _EqCurvePainter({
    required this.bands,
    required this.lineColor,
    required this.gridColor,
    required this.labelColor,
  });

  final List<EqBand> bands;
  final Color lineColor;
  final Color gridColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (bands.isEmpty) return;
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    // Garis 0 dB di tengah + garis bantu atas/bawah.
    for (final frac in <double>[0.25, 0.5, 0.75]) {
      final y = size.height * frac;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final stepX = size.width / bands.length;
    Offset pointFor(int i) {
      final band = bands[i];
      final frac = (band.levelDb - band.minDb) / (band.maxDb - band.minDb);
      return Offset(
        stepX * (i + 0.5),
        size.height * (1 - frac.clamp(0.0, 1.0)),
      );
    }

    final points = <Offset>[for (var i = 0; i < bands.length; i++) pointFor(i)];
    // Isian lembut di bawah kurva.
    final fill = Path()..moveTo(points.first.dx, size.height);
    for (final p in points) {
      fill.lineTo(p.dx, p.dy);
    }
    fill
      ..lineTo(points.last.dx, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()..color = lineColor.withValues(alpha: 0.18),
    );
    // Garis kurva halus (quadratic antar titik).
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final prev = points[i - 1];
      final cur = points[i];
      final mid = Offset((prev.dx + cur.dx) / 2, (prev.dy + cur.dy) / 2);
      line.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
    }
    line.lineTo(points.last.dx, points.last.dy);
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = lineColor,
    );
    for (var i = 0; i < points.length; i++) {
      canvas.drawCircle(points[i], 7, Paint()..color = lineColor);
      canvas.drawCircle(
        points[i],
        3,
        Paint()..color = Colors.white,
      );
      final label = TextPainter(
        text: TextSpan(
          text: bands[i].freqLabel,
          style: TextStyle(color: labelColor, fontSize: 9),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(
        canvas,
        Offset(points[i].dx - label.width / 2, size.height - 14),
      );
    }
  }

  @override
  bool shouldRepaint(_EqCurvePainter oldDelegate) =>
      oldDelegate.bands != bands || oldDelegate.lineColor != lineColor;
}
