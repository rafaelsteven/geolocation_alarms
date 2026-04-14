import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/alarm_audio_service.dart';
import '../../../../core/services/tile_cache_service.dart';
import '../../domain/entities/alarm_settings.dart';
import '../../domain/entities/alarm_stop.dart';
import '../providers/alarm_providers.dart';
import '../providers/edit_alarm_provider.dart';
import '../widgets/one_time_repeat_toggle.dart';
import '../widgets/radius_slider_widget.dart';
import '../widgets/stop_tile_widget.dart';
import 'add_stop_page.dart';

String _t(BuildContext context, String en, String es) {
  final lang = Localizations.localeOf(context).languageCode;
  return lang == 'es' ? es : en;
}

class EditAlarmPage extends ConsumerStatefulWidget {
  /// Null = create new alarm; non-null = edit existing.
  final String? existingAlarmId;

  const EditAlarmPage({super.key, this.existingAlarmId});

  @override
  ConsumerState<EditAlarmPage> createState() => _EditAlarmPageState();
}

class _EditAlarmPageState extends ConsumerState<EditAlarmPage> {
  late final TextEditingController _labelCtrl;

  @override
  void initState() {
    super.initState();
    _labelCtrl = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final notifier = ref.read(editAlarmProvider.notifier);
      if (widget.existingAlarmId != null) {
        final alarms = ref.read(alarmListProvider).value ?? [];
        final existing =
            alarms.firstWhere((a) => a.id == widget.existingAlarmId);
        notifier.load(existing);
        _labelCtrl.text = existing.label;
      } else {
        notifier.reset();
      }
    });
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final notifier = ref.read(editAlarmProvider.notifier);
    notifier.setLabel(_labelCtrl.text.trim());
    final draft = ref.read(editAlarmProvider);

    if (draft.label.isEmpty) {
      _showError(context, 'Please enter a label for the alarm.',
          'Por favor ingresa un nombre para la alarma.');
      return;
    }
    if (draft.stops.isEmpty) {
      _showError(context, 'Add at least one destination stop.',
          'Agrega al menos una parada de destino.');
      return;
    }

    notifier.setSaving(true);
    try {
      await ref.read(alarmListProvider.notifier).add(draft.toAlarm());
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) _showError(context, 'Error saving alarm: $e', 'Error al guardar: $e');
    } finally {
      notifier.setSaving(false);
    }
  }

  void _showError(BuildContext ctx, String en, String es) {
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(
        content: Text(_t(ctx, en, es)),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _addStop() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AddStopPage()),
    );
    if (result == true) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(editAlarmProvider);
    final settings = draft.settings;
    final isNew = widget.existingAlarmId == null;

    return Scaffold(
      appBar: AppBar(
        leading: TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(_t(context, 'Cancel', 'Cancelar'),
              style: const TextStyle(color: AppColors.primary, fontSize: 15)),
        ),
        leadingWidth: 80,
        centerTitle: true,
        title: Text(
          isNew
              ? _t(context, 'New Alarm', 'Nueva Alarma')
              : _t(context, 'Edit Alarm', 'Editar Alarma'),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Stops map ───────────────────────────────────────────────────
          _StopsMap(stops: draft.stops, settings: draft.settings),
          const SizedBox(height: 16),

          // ── Stops section ────────────────────────────────────────────────
          _SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _t(context, 'DESTINATIONS', 'DESTINOS'),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                        letterSpacing: 1.2,
                      ),
                    ),
                    if (draft.stops.length > 1)
                      Switch(
                        value: settings.sameRadiusForAll,
                        onChanged: (v) => ref
                            .read(editAlarmProvider.notifier)
                            .setSameRadiusForAll(v),
                        activeThumbColor: AppColors.primary,
                      ),
                    if (draft.stops.length > 1)
                      Text(_t(context, 'Same radius', 'Mismo radio'),
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ),
                const SizedBox(height: 8),
                if (draft.stops.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: Text(
                        _t(context, 'No stops yet. Tap + to add one.',
                            'Sin paradas. Toca + para agregar.'),
                        style: TextStyle(
                            color: Colors.grey.shade500, fontSize: 13),
                      ),
                    ),
                  )
                else
                  ReorderableListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: draft.stops.length,
                    onReorder: (oldI, newI) => ref
                        .read(editAlarmProvider.notifier)
                        .reorderStops(oldI, newI),
                    itemBuilder: (ctx, i) {
                      final stop = draft.stops[i];
                      return StopTileWidget(
                        key: ValueKey(stop.id),
                        stop: stop,
                        index: i,
                        showRadiusField: !settings.sameRadiusForAll,
                      );
                    },
                  ),
                const Divider(height: 1),
                TextButton.icon(
                  onPressed: _addStop,
                  icon: const Icon(Icons.add_circle_outline_rounded,
                      color: AppColors.primary, size: 18),
                  label: Text(_t(context, 'Add stop', 'Agregar parada'),
                      style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ── Trigger Zone slider ─────────────────────────────────────────
          _SectionCard(
            child: RadiusSliderWidget(
              value: settings.defaultRadiusMeters,
              onChanged: (v) =>
                  ref.read(editAlarmProvider.notifier).setRadius(v),
            ),
          ),

          const SizedBox(height: 16),

          // ── One-time / Repeat toggle ────────────────────────────────────
          _SectionCard(
            child: OneTimeRepeatToggle(
              isOneTime: settings.isOneTime,
              onChanged: (v) =>
                  ref.read(editAlarmProvider.notifier).setOneTime(v),
            ),
          ),

          const SizedBox(height: 16),

          // ── Label / Sound / Vibration ───────────────────────────────────
          _SectionCard(
            child: Column(
              children: [
                // Label
                _SettingRow(
                  icon: Icons.label_outline_rounded,
                  iconColor: AppColors.primary,
                  iconBg: AppColors.primaryLight,
                  label: _t(context, 'Label', 'Nombre'),
                  trailing: Expanded(
                    child: TextField(
                      controller: _labelCtrl,
                      textAlign: TextAlign.right,
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: _t(context, 'e.g. Arriving at Work',
                            'Ej. Llegando al trabajo'),
                        hintStyle:
                            TextStyle(color: AppColors.textMuted, fontSize: 14),
                      ),
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                ),
                const Divider(height: 1),

                // Sound
                _SettingRow(
                  icon: Icons.music_note_rounded,
                  iconColor: const Color(0xFFF59E0B),
                  iconBg: const Color(0xFFFEF3C7),
                  label: _t(context, 'Sound', 'Sonido'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _soundDisplayName(context, settings.sound),
                        style: const TextStyle(
                            color: AppColors.textSecondary, fontSize: 14),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right_rounded,
                          color: AppColors.textMuted, size: 18),
                    ],
                  ),
                  onTap: () => _showSoundPicker(context, settings.sound),
                ),
                const Divider(height: 1),

                // Vibration
                _SettingRow(
                  icon: Icons.vibration_rounded,
                  iconColor: const Color(0xFF7C3AED),
                  iconBg: const Color(0xFFF3E8FF),
                  label: _t(context, 'Vibration', 'Vibración'),
                  trailing: Switch(
                    value: settings.vibration,
                    onChanged: (v) =>
                        ref.read(editAlarmProvider.notifier).setVibration(v),
                    activeThumbColor: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),

          // ── Save button ─────────────────────────────────────────────────
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: draft.isSaving ? null : _save,
              icon: draft.isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.save_rounded, size: 20),
              label: Text(
                isNew
                    ? _t(context, 'Create Alarm', 'Crear Alarma')
                    : _t(context, 'Save Changes', 'Guardar Cambios'),
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  String _soundDisplayName(BuildContext context, String? sound) {
    if (sound == null) return _t(context, 'Default', 'Por defecto');
    final idx = AlarmAudioService.sounds.indexOf(sound);
    if (idx >= 0) return AlarmAudioService.soundLabels[idx];
    if (AlarmAudioService.isCustomPath(sound)) return sound.split('/').last;
    return sound;
  }

  void _showSoundPicker(BuildContext context, String? current) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 12),
              // Built-in system sounds (null = default alarm)
              _SoundOption(
                label: _t(context, 'Default (System Alarm)', 'Alarma del sistema (predeterminado)'),
                soundKey: null,
                current: current,
                onTap: () {
                  ref.read(editAlarmProvider.notifier).setSound(null);
                  Navigator.pop(context);
                },
              ),
              for (var i = 0; i < AlarmAudioService.sounds.length; i++)
                _SoundOption(
                  label: AlarmAudioService.soundLabels[i],
                  soundKey: AlarmAudioService.sounds[i],
                  current: current,
                  onTap: () {
                    ref.read(editAlarmProvider.notifier)
                        .setSound(AlarmAudioService.sounds[i]);
                    Navigator.pop(context);
                  },
                ),
              // Custom file
              ListTile(
                leading: const Icon(Icons.folder_open_rounded,
                    color: AppColors.primary),
                title: Text(
                  AlarmAudioService.isCustomPath(current)
                      ? current!.split('/').last
                      : _t(context, 'Choose from device…', 'Elegir del dispositivo…'),
                  style: TextStyle(
                    fontWeight: AlarmAudioService.isCustomPath(current)
                        ? FontWeight.w700
                        : FontWeight.w400,
                  ),
                ),
                trailing: AlarmAudioService.isCustomPath(current)
                    ? const Icon(Icons.check_rounded, color: AppColors.primary)
                    : null,
                onTap: () async {
                  Navigator.pop(context);
                  final result = await FilePicker.platform.pickFiles(
                    type: FileType.audio,
                    allowMultiple: false,
                  );
                  if (result != null && result.files.single.path != null) {
                    ref.read(editAlarmProvider.notifier)
                        .setSound(result.files.single.path!);
                  }
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }
}

// ── Local widgets ─────────────────────────────────────────────────────────────

class _StopsMap extends StatelessWidget {
  final List<AlarmStop> stops;
  final AlarmSettings settings;

  const _StopsMap({required this.stops, required this.settings});

  LatLng get _center {
    if (stops.isEmpty) return const LatLng(-2.1894, -79.8891);
    final avgLat =
        stops.map((s) => s.lat).reduce((a, b) => a + b) / stops.length;
    final avgLng =
        stops.map((s) => s.lng).reduce((a, b) => a + b) / stops.length;
    return LatLng(avgLat, avgLng);
  }

  double _radiusFor(AlarmStop s) {
    if (settings.sameRadiusForAll) return settings.defaultRadiusMeters;
    return s.radiusMeters ?? settings.defaultRadiusMeters;
  }

  @override
  Widget build(BuildContext context) {
    if (stops.isEmpty) {
      return Container(
        height: 180,
        decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.map_rounded, size: 48, color: Colors.grey.shade400),
              const SizedBox(height: 8),
              Builder(builder: (ctx) => Text(
                _t(ctx, 'Add stops to see them on the map',
                    'Agrega paradas para verlas en el mapa'),
                style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
              )),
            ],
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 180,
        child: FlutterMap(
          options: MapOptions(
            initialCenter: _center,
            initialZoom: 13,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.none,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: TileCacheService.urlTemplate,
              userAgentPackageName: 'com.example.geolocation_alarms',
              tileProvider: TileCacheService.instance.tileProvider() ??
                  NetworkTileProvider(),
            ),
            CircleLayer(
              circles: stops
                  .map((s) {
                    final color =
                        s.isTriggered ? AppColors.success : AppColors.primary;
                    return CircleMarker(
                      point: LatLng(s.lat, s.lng),
                      radius: _radiusFor(s),
                      useRadiusInMeter: true,
                      color: color.withValues(alpha: 0.15),
                      borderColor: color.withValues(alpha: 0.7),
                      borderStrokeWidth: 2,
                    );
                  })
                  .toList(),
            ),
            MarkerLayer(
              markers: stops
                  .map((s) => Marker(
                        point: LatLng(s.lat, s.lng),
                        width: 32,
                        height: 32,
                        child: Icon(
                          s.isTriggered
                              ? Icons.check_circle_rounded
                              : Icons.location_pin,
                          color: s.isTriggered
                              ? AppColors.success
                              : AppColors.primary,
                          size: 32,
                        ),
                      ))
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final Widget child;

  const _SectionCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: child,
    );
  }
}

class _SoundOption extends StatelessWidget {
  final String label;
  final String? soundKey;
  final String? current;
  final VoidCallback onTap;

  const _SoundOption({
    required this.label,
    required this.soundKey,
    required this.current,
    required this.onTap,
  });

  bool get _isSelected => current == soundKey;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(Icons.music_note_rounded,
          color: _isSelected ? AppColors.primary : Colors.grey.shade500),
      title: Text(label,
          style: TextStyle(
              fontWeight:
                  _isSelected ? FontWeight.w700 : FontWeight.w400)),
      trailing: _isSelected
          ? const Icon(Icons.check_rounded, color: AppColors.primary)
          : null,
      onTap: onTap,
    );
  }
}

class _SettingRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String label;
  final Widget trailing;
  final VoidCallback? onTap;

  const _SettingRow({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.label,
    required this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                  color: iconBg, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: iconColor, size: 18),
            ),
            const SizedBox(width: 12),
            Text(label,
                style:
                    const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
            const Spacer(),
            trailing,
          ],
        ),
      ),
    );
  }
}
