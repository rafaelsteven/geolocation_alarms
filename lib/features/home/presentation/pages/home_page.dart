import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../../app/app.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/services/tile_cache_service.dart';
import '../../../../core/utils/distance_utils.dart';
import '../../../alarms/domain/entities/alarm.dart';
import '../../../alarms/domain/entities/alarm_stop.dart';
import '../../../alarms/presentation/pages/alarm_ringing_page.dart';
import '../../../alarms/presentation/pages/edit_alarm_page.dart';
import '../../../alarms/presentation/providers/alarm_providers.dart';
import '../../../settings/presentation/pages/settings_page.dart';
import 'alarm_map_page.dart';

// Provider that streams the distance (in meters) to the nearest pending stop
// of the currently active alarm. Emits null when location is unavailable.
final _nearestStopDistanceProvider =
    StreamProvider.family<_StopDistance?, Alarm>((ref, alarm) async* {
  yield null;

  // Ensure location permission
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.deniedForever) { return; }
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) return;
  }

  _StopDistance? calcNearest(Position pos) {
    final pending = alarm.pendingStops;
    if (pending.isEmpty) return null;
    _StopDistance? best;
    for (final stop in pending) {
      final d = DistanceUtils.distanceInMeters(
          pos.latitude, pos.longitude, stop.lat, stop.lng);
      if (best == null || d < best.distanceM) {
        best = _StopDistance(stop: stop, distanceM: d);
      }
    }
    return best;
  }

  // 1) Last known position — instant, no GPS wait
  try {
    final last = await Geolocator.getLastKnownPosition();
    if (last != null) yield calcNearest(last);
  } catch (_) {}

  // 2) Fresh fix with short timeout — gets real position quickly
  try {
    final current = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
      ),
    ).timeout(const Duration(seconds: 8));
    yield calcNearest(current);
  } catch (_) {}

  // 3) Keep updating as user moves
  await for (final pos in Geolocator.getPositionStream(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 15,
    ),
  )) {
    yield calcNearest(pos);
  }
});

class _StopDistance {
  final AlarmStop stop;
  final double distanceM;
  const _StopDistance({required this.stop, required this.distanceM});
}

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
      _ensurePermissions();
      ref.listenManual(alarmTriggeredProvider, (_, next) {
        next.whenData((data) => _showRingingPage(data));
      });
    });
  }

  Future<void> _ensurePermissions() async {
    // Request all permissions needed: location (foreground + background) + notifications
    final statuses = await [
      Permission.locationWhenInUse,
      Permission.notification,
    ].request();

    // Only ask background location if foreground was granted
    final fgGranted = statuses[Permission.locationWhenInUse]?.isGranted ?? false;
    if (fgGranted) {
      final bg = await Permission.locationAlways.status;
      if (!bg.isGranted) {
        await Permission.locationAlways.request();
      }
    }
  }

  void _showRingingPage(Map<String, dynamic> data) {
    // Use the global navigator key so the ringing page always appears on top,
    // regardless of which screen the user is currently viewing.
    final nav = geoAlarmNavigatorKey.currentState ?? Navigator.of(context);
    nav.push(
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
                // ── Active alarm map card ──────────────────────────────
                if (active.isNotEmpty)
                  _ActiveAlarmCard(
                    alarm: active.first,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            AlarmMapPage(alarm: active.first),
                      ),
                    ),
                  )
                else
                  _NoActiveAlarmCard(onAdd: () => _openEditPage(context)),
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
          onPressed: () async {
            final alarms = ref.read(alarmListProvider).value ?? [];
            final result = await showSearch<Alarm?>(
              context: context,
              delegate: _AlarmSearchDelegate(alarms),
            );
            if (result != null && mounted) {
              _openEditPage(context, id: result.id);
            }
          },
        ),
        IconButton(
          icon: const Icon(Icons.account_circle_outlined,
              color: AppColors.textLight),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SettingsPage()),
          ),
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}

// ── Search delegate ───────────────────────────────────────────────────────────

class _AlarmSearchDelegate extends SearchDelegate<Alarm?> {
  final List<Alarm> alarms;

  _AlarmSearchDelegate(this.alarms);

  @override
  String get searchFieldLabel => 'Search alarms…';

  @override
  List<Widget> buildActions(BuildContext context) => [
        if (query.isNotEmpty)
          IconButton(
            icon: const Icon(Icons.clear_rounded),
            onPressed: () => query = '',
          ),
      ];

  @override
  Widget buildLeading(BuildContext context) => IconButton(
        icon: const Icon(Icons.arrow_back_rounded),
        onPressed: () => close(context, null),
      );

  @override
  Widget buildResults(BuildContext context) => _buildList(context);

  @override
  Widget buildSuggestions(BuildContext context) => _buildList(context);

  Widget _buildList(BuildContext context) {
    final q = query.toLowerCase().trim();
    final filtered = q.isEmpty
        ? alarms
        : alarms
            .where((a) => a.label.toLowerCase().contains(q))
            .toList();

    if (filtered.isEmpty) {
      return Center(
        child: Text(
          'No alarms match "$query"',
          style: TextStyle(color: Colors.grey.shade500),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: filtered.length,
      separatorBuilder: (context, i) => const Divider(height: 1, indent: 56),
      itemBuilder: (_, i) {
        final alarm = filtered[i];
        return ListTile(
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: alarm.isActive
                  ? AppColors.primary.withValues(alpha: 0.15)
                  : Colors.grey.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.location_on_rounded,
              color: alarm.isActive ? AppColors.primary : Colors.grey,
              size: 20,
            ),
          ),
          title: Text(
            alarm.label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            '${alarm.stops.length} stop(s) · '
            '${alarm.settings.defaultRadiusMeters.toInt()}m · '
            '${alarm.isActive ? "Active" : "Inactive"}',
            style: const TextStyle(fontSize: 12),
          ),
          onTap: () => close(context, alarm),
        );
      },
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

// ── Active alarm map card ─────────────────────────────────────────────────────

class _ActiveAlarmCard extends ConsumerWidget {
  final Alarm alarm;
  final VoidCallback onTap;

  const _ActiveAlarmCard({required this.alarm, required this.onTap});

  LatLng get _center {
    final stops = alarm.stops;
    if (stops.isEmpty) return const LatLng(-2.1894, -79.8891);
    final avgLat =
        stops.map((s) => s.lat).reduce((a, b) => a + b) / stops.length;
    final avgLng =
        stops.map((s) => s.lng).reduce((a, b) => a + b) / stops.length;
    return LatLng(avgLat, avgLng);
  }

  String _distanceLabel(_StopDistance nd) {
    final remaining = (nd.distanceM - _radiusFor(nd.stop)).clamp(0, double.infinity);
    if (remaining < 50) return 'Llegando a ${nd.stop.name}';
    if (remaining >= 1000) {
      return '${(remaining / 1000).toStringAsFixed(1)} km para ${nd.stop.name}';
    }
    return '${remaining.toInt()} m para ${nd.stop.name}';
  }

  double _radiusFor(AlarmStop s) {
    if (alarm.settings.sameRadiusForAll) return alarm.settings.defaultRadiusMeters;
    return s.radiusMeters ?? alarm.settings.defaultRadiusMeters;
  }

  @override
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final distAsync = ref.watch(_nearestStopDistanceProvider(alarm));
    final nearest = distAsync.valueOrNull;

    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: 200,
          child: Stack(
            children: [
              // Map
              FlutterMap(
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
                    circles: alarm.stops
                        .map((s) {
                          final color = s.isTriggered
                              ? AppColors.success
                              : AppColors.primary;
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
                    markers: alarm.stops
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
              // Bottom gradient + info
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.75),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              alarm.label,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            if (nearest != null)
                              Row(
                                children: [
                                  const Icon(Icons.near_me_rounded,
                                      color: Color(0xFF00E5FF), size: 12),
                                  const SizedBox(width: 4),
                                  Text(
                                    _distanceLabel(nearest),
                                    style: const TextStyle(
                                        color: Color(0xFF00E5FF),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600),
                                  ),
                                ],
                              )
                            else
                              Text(
                                '${alarm.stops.length} parada(s) · '
                                '${alarm.settings.defaultRadiusMeters.toInt()}m',
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 12),
                              ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.fullscreen_rounded,
                                color: Colors.white, size: 14),
                            SizedBox(width: 4),
                            Text('View map',
                                style: TextStyle(
                                    color: Colors.white, fontSize: 11)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── No active alarm placeholder ───────────────────────────────────────────────

class _NoActiveAlarmCard extends StatelessWidget {
  final VoidCallback onAdd;

  const _NoActiveAlarmCard({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onAdd,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.cardDark,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.my_location_rounded,
                    size: 14, color: AppColors.primary),
                const SizedBox(width: 6),
                Text('CURRENT LOCATION',
                    style: AppTextStyles.sectionLabel),
              ],
            ),
            const SizedBox(height: 10),
            Text('No active alarm', style: AppTextStyles.locationName),
            const SizedBox(height: 6),
            Text('Tap to create a new alarm',
                style: AppTextStyles.locationDetail),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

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
