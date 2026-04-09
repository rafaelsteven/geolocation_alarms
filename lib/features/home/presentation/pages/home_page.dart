import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../alarms/presentation/pages/alarm_ringing_page.dart';
import '../../../alarms/presentation/pages/edit_alarm_page.dart';
import '../../../alarms/presentation/providers/alarm_providers.dart';
import '../widgets/location_card_widget.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.listenManual(alarmTriggeredProvider, (_, next) {
        next.whenData((data) => _showRingingPage(data));
      });
    });
  }

  void _showRingingPage(Map<String, dynamic> data) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AlarmRingingPage(
          alarmId: data['alarmId'] as String,
          stopId: data['stopId'] as String,
          stopName: data['stopName'] as String,
          distanceMeters: (data['distance'] as num).toInt(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final alarmsAsync = ref.watch(alarmListProvider);

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: _buildAppBar(),
      body: alarmsAsync.when(
        loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.primary)),
        error: (e, _) => Center(
            child: Text('Error: $e',
                style: const TextStyle(color: AppColors.textMuted))),
        data: (alarms) {
          final active = alarms.where((a) => a.isActive).toList();
          final inactive = alarms.where((a) => !a.isActive).toList();

          return RefreshIndicator(
            color: AppColors.primary,
            backgroundColor: AppColors.cardDark,
            onRefresh: () =>
                ref.read(alarmListProvider.notifier).refresh(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              children: [
                const LocationCardWidget(
                  locationName: 'Your location',
                  accuracy: 'High',
                  gpsActive: true,
                ),
                const SizedBox(height: 28),
                if (alarms.isEmpty)
                  _EmptyState(onAdd: () => _openEditPage(context))
                else ...[
                  if (active.isNotEmpty) ...[
                    const Text('Active Alarms',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textLight,
                        )),
                    const SizedBox(height: 12),
                    ...active.map((alarm) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _AlarmCard(
                            alarmId: alarm.id,
                            label: alarm.label,
                            stopsCount: alarm.stops.length,
                            radiusMeters: alarm.settings.defaultRadiusMeters,
                            isOneTime: alarm.settings.isOneTime,
                            isActive: alarm.isActive,
                            onToggle: (_) => ref
                                .read(alarmListProvider.notifier)
                                .toggleActive(alarm.id),
                            onTap: () => _openEditPage(context, id: alarm.id),
                            onDelete: () => _confirmDelete(alarm.id),
                          ),
                        )),
                  ],
                  if (inactive.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    const Text('INACTIVE',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textMuted,
                          letterSpacing: 1.2,
                        )),
                    const SizedBox(height: 12),
                    ...inactive.map((alarm) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _AlarmCard(
                            alarmId: alarm.id,
                            label: alarm.label,
                            stopsCount: alarm.stops.length,
                            radiusMeters: alarm.settings.defaultRadiusMeters,
                            isOneTime: alarm.settings.isOneTime,
                            isActive: alarm.isActive,
                            onToggle: (_) => ref
                                .read(alarmListProvider.notifier)
                                .toggleActive(alarm.id),
                            onTap: () => _openEditPage(context, id: alarm.id),
                            onDelete: () => _confirmDelete(alarm.id),
                          ),
                        )),
                  ],
                ],
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openEditPage(context),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 4,
        shape: const CircleBorder(),
        child: const Icon(Icons.add_rounded, size: 28),
      ),
    );
  }

  Future<void> _openEditPage(BuildContext context, {String? id}) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
          builder: (_) => EditAlarmPage(existingAlarmId: id)),
    );
    ref.read(alarmListProvider.notifier).refresh();
  }

  Future<void> _confirmDelete(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete alarm?'),
        content: const Text(
            'This alarm and all its stops will be permanently removed.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete',
                  style: TextStyle(color: AppColors.error))),
        ],
      ),
    );
    if (ok == true) {
      ref.read(alarmListProvider.notifier).delete(id);
    }
  }

  AppBar _buildAppBar() {
    return AppBar(
      backgroundColor: AppColors.backgroundDark,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 16,
      title: const Text(
        'GeoAlarm',
        style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: AppColors.textLight),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.search_rounded, color: AppColors.textLight),
          onPressed: () {},
        ),
        IconButton(
          icon: const Icon(Icons.account_circle_outlined,
              color: AppColors.textLight),
          onPressed: () {},
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}

// ── Widgets ───────────────────────────────────────────────────────────────────

class _AlarmCard extends StatelessWidget {
  final String alarmId;
  final String label;
  final int stopsCount;
  final double radiusMeters;
  final bool isOneTime;
  final bool isActive;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _AlarmCard({
    required this.alarmId,
    required this.label,
    required this.stopsCount,
    required this.radiusMeters,
    required this.isOneTime,
    required this.isActive,
    required this.onToggle,
    required this.onTap,
    required this.onDelete,
  });

  String get _radiusLabel =>
      radiusMeters >= 1000 ? '${(radiusMeters / 1000).toStringAsFixed(0)}km' : '${radiusMeters.toInt()}m';

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPress: onDelete,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.cardDarkSecondary,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: isActive ? AppColors.iconBlueBg : AppColors.iconGreyBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.location_on_rounded,
                color: isActive ? AppColors.primary : AppColors.textMuted,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: GestureDetector(
                onTap: onTap,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AppTextStyles.alarmName.copyWith(
                        color: isActive
                            ? AppColors.textLight
                            : AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$stopsCount stop(s) · $_radiusLabel · ${isOneTime ? "One-time" : "Repeat"}',
                      style: AppTextStyles.alarmSubtitle,
                    ),
                  ],
                ),
              ),
            ),
            Switch(
              value: isActive,
              onChanged: onToggle,
              activeThumbColor: Colors.white,
              activeTrackColor: AppColors.primary,
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: AppColors.alarmInactive,
              trackOutlineColor:
                  WidgetStateProperty.all(Colors.transparent),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onAdd;

  const _EmptyState({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 40),
        const Icon(Icons.location_off_rounded,
            color: AppColors.textMuted, size: 64),
        const SizedBox(height: 16),
        const Text('No alarms yet',
            style: TextStyle(
                color: AppColors.textLight,
                fontSize: 18,
                fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        const Text('Tap + to create your first geofence alarm.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 14)),
        const SizedBox(height: 24),
        ElevatedButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Create Alarm'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ],
    );
  }
}
