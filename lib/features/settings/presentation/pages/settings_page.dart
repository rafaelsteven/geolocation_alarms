import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/providers/app_settings_provider.dart';
import '../../../../core/services/alarm_audio_service.dart';
import '../../../../core/services/notification_service.dart';
import 'offline_map_page.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final notifier = ref.read(appSettingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Settings',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          // ── PREFERENCES ─────────────────────────────────────────────────
          _SectionHeader(label: _t(settings.locale, 'PREFERENCES', 'PREFERENCIAS')),
          _SettingsCard(children: [
            _SettingRow(
              icon: Icons.volume_up_rounded,
              iconBg: const Color(0xFFDCEAFE),
              iconColor: AppColors.primary,
              label: _t(settings.locale, 'Default Sound', 'Sonido predeterminado'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _soundDisplayName(settings.defaultSound, settings.locale),
                    style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 14),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right_rounded,
                      color: Color(0xFFC7C7CC), size: 20),
                ],
              ),
              onTap: () => _showSoundPicker(context, ref, settings),
            ),
            _Divider(),
            _SettingRow(
              icon: Icons.vibration_rounded,
              iconBg: const Color(0xFFEDE9FE),
              iconColor: const Color(0xFF7C3AED),
              label: _t(settings.locale, 'Vibration', 'Vibración'),
              trailing: Switch(
                value: settings.vibration,
                onChanged: notifier.setVibration,
                activeThumbColor: Colors.white,
                activeTrackColor: AppColors.primary,
              ),
            ),
            _Divider(),
            _SettingRow(
              icon: Icons.speaker_rounded,
              iconBg: const Color(0xFFFEF3C7),
              iconColor: const Color(0xFFD97706),
              label: _t(settings.locale, 'High Volume', 'Volumen alto'),
              trailing: Switch(
                value: settings.highVolume,
                onChanged: notifier.setHighVolume,
                activeThumbColor: Colors.white,
                activeTrackColor: AppColors.primary,
              ),
            ),
            _Divider(),
            _SettingRow(
              icon: Icons.lock_open_rounded,
              iconBg: const Color(0xFFFFEDD5),
              iconColor: const Color(0xFFEA580C),
              label: _t(settings.locale, 'Show on Lock Screen',
                  'Mostrar en pantalla de bloqueo'),
              trailing: Switch(
                value: settings.lockScreenEnabled,
                onChanged: notifier.setLockScreenEnabled,
                activeThumbColor: Colors.white,
                activeTrackColor: AppColors.primary,
              ),
            ),
          ]),

          const SizedBox(height: 24),

          // ── APPEARANCE ──────────────────────────────────────────────────
          _SectionHeader(label: _t(settings.locale, 'APPEARANCE', 'APARIENCIA')),
          _SettingsCard(children: [
            _SettingRow(
              icon: Icons.language_rounded,
              iconBg: const Color(0xFFDCFCE7),
              iconColor: const Color(0xFF16A34A),
              label: _t(settings.locale, 'Language', 'Idioma'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    settings.locale.languageCode == 'es'
                        ? 'Español'
                        : 'English',
                    style: const TextStyle(
                        color: Color(0xFF8E8E93), fontSize: 14),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right_rounded,
                      color: Color(0xFFC7C7CC), size: 20),
                ],
              ),
              onTap: () => _showLanguagePicker(context, ref, settings),
            ),
            _Divider(),
            // Theme selector
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE5E7EB),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.palette_rounded,
                        color: Color(0xFF6B7280), size: 18),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    _t(settings.locale, 'Theme', 'Tema'),
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w500),
                  ),
                  const Spacer(),
                  _ThemeSegment(
                    current: settings.themeMode,
                    locale: settings.locale,
                    onChanged: notifier.setThemeMode,
                  ),
                ],
              ),
            ),
          ]),

          const SizedBox(height: 24),

          // ── ALARM TEST ───────────────────────────────────────────────────
          _SectionHeader(
              label: _t(settings.locale, 'ALARM TEST', 'PRUEBA DE ALARMA')),
          _SettingsCard(children: [
            Padding(
              padding: const EdgeInsets.all(4),
              child: _AlarmTestWidget(locale: settings.locale),
            ),
          ]),

          const SizedBox(height: 24),

          // ── OFFLINE MAPS ─────────────────────────────────────────────────
          _SectionHeader(
              label: _t(settings.locale, 'OFFLINE MAPS', 'MAPAS SIN INTERNET')),
          _SettingsCard(children: [
            _SettingRow(
              icon: Icons.download_for_offline_rounded,
              iconBg: const Color(0xFFDCFCE7),
              iconColor: const Color(0xFF16A34A),
              label: _t(settings.locale, 'Manage offline maps',
                  'Gestionar mapas sin internet'),
              trailing: const Icon(Icons.chevron_right_rounded,
                  color: Color(0xFFC7C7CC), size: 20),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const OfflineMapPage()),
              ),
            ),
          ]),

          const SizedBox(height: 24),

          // ── SUPPORT ─────────────────────────────────────────────────────
          _SectionHeader(label: _t(settings.locale, 'SUPPORT', 'SOPORTE')),
          _SettingsCard(children: [
            _SettingRow(
              icon: Icons.help_outline_rounded,
              iconBg: const Color(0xFFDCEAFE),
              iconColor: AppColors.primary,
              label: 'FAQ',
              trailing: const Icon(Icons.open_in_new_rounded,
                  color: Color(0xFFC7C7CC), size: 18),
              onTap: () => _showFaqDialog(context, settings.locale),
            ),
            _Divider(),
            _SettingRow(
              icon: Icons.mail_outline_rounded,
              iconBg: const Color(0xFFDCFCE7),
              iconColor: const Color(0xFF16A34A),
              label: _t(settings.locale, 'Contact Us', 'Contáctanos'),
              trailing: const Icon(Icons.chevron_right_rounded,
                  color: Color(0xFFC7C7CC), size: 20),
              onTap: () => _showContactDialog(context, settings.locale),
            ),
          ]),

          const SizedBox(height: 40),

          // Version
          Center(
            child: Text(
              'GeoAlarm v1.0.0',
              style: TextStyle(
                  color: Colors.grey.shade400,
                  fontSize: 12),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  String _t(Locale locale, String en, String es) =>
      locale.languageCode == 'es' ? es : en;

  String _soundDisplayName(String? sound, Locale locale) {
    if (sound == null) return _t(locale, 'Default', 'Por defecto');
    final idx = AlarmAudioService.sounds.indexOf(sound);
    if (idx >= 0) return AlarmAudioService.soundLabels[idx];
    if (AlarmAudioService.isCustomPath(sound)) return sound.split('/').last;
    return sound;
  }

  void _showSoundPicker(
      BuildContext context, WidgetRef ref, AppSettings settings) {
    final notifier = ref.read(appSettingsProvider.notifier);
    final current = settings.defaultSound;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 8),
            // Default system alarm
            ListTile(
              leading: Icon(Icons.music_note_rounded,
                  color: current == null
                      ? AppColors.primary
                      : Colors.grey.shade500),
              title: Text(
                _t(settings.locale, 'Default (System Alarm)',
                    'Alarma del sistema (predeterminado)'),
                style: TextStyle(
                    fontWeight:
                        current == null ? FontWeight.w700 : FontWeight.w400),
              ),
              trailing: current == null
                  ? const Icon(Icons.check_rounded, color: AppColors.primary)
                  : null,
              onTap: () {
                notifier.setDefaultSound(null);
                Navigator.pop(context);
              },
            ),
            // Built-in system sounds
            for (var i = 0; i < AlarmAudioService.sounds.length; i++)
              ListTile(
                leading: Icon(Icons.music_note_rounded,
                    color: current == AlarmAudioService.sounds[i]
                        ? AppColors.primary
                        : Colors.grey.shade500),
                title: Text(
                  AlarmAudioService.soundLabels[i],
                  style: TextStyle(
                      fontWeight: current == AlarmAudioService.sounds[i]
                          ? FontWeight.w700
                          : FontWeight.w400),
                ),
                trailing: current == AlarmAudioService.sounds[i]
                    ? const Icon(Icons.check_rounded, color: AppColors.primary)
                    : null,
                onTap: () {
                  notifier.setDefaultSound(AlarmAudioService.sounds[i]);
                  Navigator.pop(context);
                },
              ),
            // Custom file from device
            ListTile(
              leading: const Icon(Icons.folder_open_rounded,
                  color: AppColors.primary),
              title: Text(
                AlarmAudioService.isCustomPath(current)
                    ? current!.split('/').last
                    : _t(settings.locale, 'Choose from device…',
                        'Elegir del dispositivo…'),
                style: TextStyle(
                    fontWeight: AlarmAudioService.isCustomPath(current)
                        ? FontWeight.w700
                        : FontWeight.w400),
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
                  notifier.setDefaultSound(result.files.single.path!);
                }
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _showLanguagePicker(
      BuildContext context, WidgetRef ref, AppSettings settings) {
    final notifier = ref.read(appSettingsProvider.notifier);

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 8),
            for (final entry in [
              (const Locale('en'), '🇺🇸  English'),
              (const Locale('es'), '🇪🇸  Español'),
            ]) ...[
              ListTile(
                title: Text(entry.$2,
                    style: TextStyle(
                        fontWeight:
                            settings.locale.languageCode == entry.$1.languageCode
                                ? FontWeight.w700
                                : FontWeight.w400)),
                trailing:
                    settings.locale.languageCode == entry.$1.languageCode
                        ? const Icon(Icons.check_rounded,
                            color: AppColors.primary)
                        : null,
                onTap: () {
                  notifier.setLocale(entry.$1);
                  Navigator.pop(context);
                },
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _showFaqDialog(BuildContext context, Locale locale) {
    final isEs = locale.languageCode == 'es';
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('FAQ'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _FaqItem(
              q: isEs
                  ? '¿Cómo funciona GeoAlarm?'
                  : 'How does GeoAlarm work?',
              a: isEs
                  ? 'GeoAlarm monitorea tu ubicación GPS y suena cuando te acercas a una parada configurada.'
                  : 'GeoAlarm monitors your GPS location and triggers when you approach a configured stop.',
            ),
            const SizedBox(height: 12),
            _FaqItem(
              q: isEs
                  ? '¿Necesito internet?'
                  : 'Do I need internet?',
              a: isEs
                  ? 'Solo para cargar el mapa. La detección de geofence funciona sin internet.'
                  : 'Only for loading the map. Geofence detection works offline.',
            ),
            const SizedBox(height: 12),
            _FaqItem(
              q: isEs
                  ? '¿Por qué no suena la alarma?'
                  : 'Why doesn\'t the alarm sound?',
              a: isEs
                  ? 'Asegúrate de que la ubicación esté en "Siempre" y que la batería no esté en modo ahorro.'
                  : 'Make sure location is set to "Always" and battery optimization is off.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(isEs ? 'Cerrar' : 'Close'),
          ),
        ],
      ),
    );
  }

  void _showContactDialog(BuildContext context, Locale locale) {
    final isEs = locale.languageCode == 'es';
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(isEs ? 'Contáctanos' : 'Contact Us'),
        content: Text(
          isEs
              ? 'Para soporte o comentarios escríbenos a:\nsupport@geoalarm.app'
              : 'For support or feedback, reach us at:\nsupport@geoalarm.app',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(isEs ? 'Cerrar' : 'Close'),
          ),
        ],
      ),
    );
  }
}

// ── Local widgets ─────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String label;
  const _SectionHeader({required this.label});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 6),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.grey.shade400
                : Colors.grey.shade500,
            letterSpacing: 0.8,
          ),
        ),
      );
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> children;
  const _SettingsCard({required this.children});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(children: children),
      );
}

class _SettingRow extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final Widget trailing;
  final VoidCallback? onTap;

  const _SettingRow({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: iconColor, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w500)),
              ),
              trailing,
            ],
          ),
        ),
      );
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.only(left: 62),
        child: Divider(height: 1, color: Color(0xFFF2F2F7)),
      );
}

class _ThemeSegment extends StatelessWidget {
  final ThemeMode current;
  final Locale locale;
  final ValueChanged<ThemeMode> onChanged;

  const _ThemeSegment({
    required this.current,
    required this.locale,
    required this.onChanged,
  });

  String _label(ThemeMode m) {
    final isEs = locale.languageCode == 'es';
    switch (m) {
      case ThemeMode.light:
        return isEs ? 'Claro' : 'Light';
      case ThemeMode.dark:
        return isEs ? 'Oscuro' : 'Dark';
      case ThemeMode.system:
        return isEs ? 'Auto' : 'System';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF3A3A3C) : const Color(0xFFE5E7EB),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final mode in ThemeMode.values)
            GestureDetector(
              onTap: () => onChanged(mode),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: current == mode
                      ? (isDark ? const Color(0xFF636366) : Colors.white)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: current == mode
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 4,
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  _label(mode),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: current == mode
                        ? FontWeight.w700
                        : FontWeight.w400,
                    color: current == mode
                        ? (isDark ? Colors.white : Colors.black87)
                        : Colors.grey.shade500,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Alarm test widget ──────────────────────────────────────────────────────────

class _AlarmTestWidget extends ConsumerStatefulWidget {
  final Locale locale;
  const _AlarmTestWidget({required this.locale});

  @override
  ConsumerState<_AlarmTestWidget> createState() => _AlarmTestWidgetState();
}

class _AlarmTestWidgetState extends ConsumerState<_AlarmTestWidget> {
  Timer? _timer;
  int _remaining = 0; // seconds left in countdown
  bool _active = false; // test is playing
  int _delaySec = 5; // countdown duration

  String get _t => widget.locale.languageCode == 'es' ? 'es' : 'en';
  String _l(String en, String es) => _t == 'es' ? es : en;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCountdown() {
    setState(() {
      _remaining = _delaySec;
      _active = false;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) async {
      if (!mounted) { t.cancel(); return; }
      if (_remaining <= 1) {
        t.cancel();
        final sound = ref.read(appSettingsProvider).defaultSound;
        final vibration = ref.read(appSettingsProvider).vibration;
        // Fire notification + sound + vibration simultaneously.
        NotificationService.instance
            .showTestNotification(stopName: _l('Test stop', 'Parada de prueba'));
        AlarmAudioService.instance.play(soundName: sound);
        if (vibration) AlarmAudioService.instance.vibrate();
        if (mounted) setState(() { _remaining = 0; _active = true; });
      } else {
        if (mounted) setState(() => _remaining--);
      }
    });
  }

  void _stop() {
    _timer?.cancel();
    AlarmAudioService.instance.stop();
    NotificationService.instance.cancelAlarmNotification();
    setState(() { _remaining = 0; _active = false; });
  }

  @override
  Widget build(BuildContext context) {
    final isCountdown = _remaining > 0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Delay selector
          Row(
            children: [
              Text(
                _l('Delay', 'Retraso'),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
              ),
              const Spacer(),
              for (final sec in [5, 10, 15])
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: GestureDetector(
                    onTap: (isCountdown || _active)
                        ? null
                        : () => setState(() => _delaySec = sec),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: _delaySec == sec
                            ? AppColors.primary
                            : Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${sec}s',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _delaySec == sec
                              ? Colors.white
                              : Colors.grey.shade600,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 12),

          // Status / countdown
          if (isCountdown)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: AppColors.primary),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    _l('Firing in $_remaining s…',
                        'Sonará en $_remaining s…'),
                    style: const TextStyle(
                        fontSize: 13, color: AppColors.primary,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),

          if (_active)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  const Icon(Icons.volume_up_rounded,
                      color: AppColors.primary, size: 16),
                  const SizedBox(width: 8),
                  Text(
                    _l('Alarm active — tap Stop to silence',
                        'Alarma activa — toca Detener para silenciar'),
                    style: const TextStyle(
                        fontSize: 13, color: AppColors.primary,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),

          // Action button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    (isCountdown || _active) ? Colors.red : AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              icon: Icon((isCountdown || _active)
                  ? Icons.stop_rounded
                  : Icons.alarm_rounded),
              label: Text(
                (isCountdown || _active)
                    ? _l('Stop', 'Detener')
                    : _l('Test alarm', 'Probar alarma'),
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w600),
              ),
              onPressed:
                  (isCountdown || _active) ? _stop : _startCountdown,
            ),
          ),
        ],
      ),
    );
  }
}

class _FaqItem extends StatelessWidget {
  final String q;
  final String a;
  const _FaqItem({required this.q, required this.a});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(q,
              style: const TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 13)),
          const SizedBox(height: 4),
          Text(a,
              style: TextStyle(
                  color: Colors.grey.shade600, fontSize: 13)),
        ],
      );
}
