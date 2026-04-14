import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/tile_cache_service.dart';
import '../../../alarms/domain/entities/alarm.dart';
import '../../../alarms/domain/entities/alarm_stop.dart';
import '../../../alarms/presentation/pages/edit_alarm_page.dart';

/// Full-screen interactive map showing all stops of [alarm] with radius circles.
class AlarmMapPage extends StatefulWidget {
  final Alarm alarm;

  const AlarmMapPage({super.key, required this.alarm});

  @override
  State<AlarmMapPage> createState() => _AlarmMapPageState();
}

class _AlarmMapPageState extends State<AlarmMapPage> {
  final _mapController = MapController();
  String? _selectedStopId;
  LatLng? _currentPos;

  static const _selectedColor = Color(0xFFFF6B35);

  @override
  void initState() {
    super.initState();
    _fetchLocation();
  }

  Future<void> _fetchLocation() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      if (mounted) {
        setState(() => _currentPos = LatLng(pos.latitude, pos.longitude));
      }
    } catch (_) {}
  }

  LatLng get _center {
    final stops = widget.alarm.stops;
    if (stops.isEmpty) return const LatLng(-2.1894, -79.8891);
    final avgLat =
        stops.map((s) => s.lat).reduce((a, b) => a + b) / stops.length;
    final avgLng =
        stops.map((s) => s.lng).reduce((a, b) => a + b) / stops.length;
    return LatLng(avgLat, avgLng);
  }

  double _radiusFor(AlarmStop s) {
    if (widget.alarm.settings.sameRadiusForAll) {
      return widget.alarm.settings.defaultRadiusMeters;
    }
    return s.radiusMeters ?? widget.alarm.settings.defaultRadiusMeters;
  }

  void _selectStop(AlarmStop s) {
    setState(() => _selectedStopId = s.id);
    _mapController.move(LatLng(s.lat, s.lng), 15);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.black.withValues(alpha: 0.55),
        elevation: 0,
        centerTitle: true,
        title: Text(
          widget.alarm.label,
          style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    EditAlarmPage(existingAlarmId: widget.alarm.id),
              ),
            ),
            icon: const Icon(Icons.edit_rounded, color: Colors.white, size: 16),
            label: const Text('Edit',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        children: [
          // ── Full-screen map ─────────────────────────────────────────────
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(initialCenter: _center, initialZoom: 13),
            children: [
              TileLayer(
                urlTemplate: TileCacheService.urlTemplate,
                userAgentPackageName: 'com.example.geolocation_alarms',
                tileProvider: TileCacheService.instance.tileProvider() ??
                    NetworkTileProvider(),
              ),
              // Circles — selected one gets the accent color
              CircleLayer(
                circles: widget.alarm.stops.map((s) {
                  final isSelected = s.id == _selectedStopId;
                  final color =
                      isSelected ? _selectedColor : AppColors.primary;
                  return CircleMarker(
                    point: LatLng(s.lat, s.lng),
                    radius: _radiusFor(s),
                    useRadiusInMeter: true,
                    color: color.withValues(alpha: isSelected ? 0.22 : 0.15),
                    borderColor: color.withValues(alpha: 0.85),
                    borderStrokeWidth: isSelected ? 3 : 2,
                  );
                }).toList(),
              ),
              // Current location blue dot
              if (_currentPos != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _currentPos!,
                      width: 20,
                      height: 20,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.blue,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2.5),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.blue.withValues(alpha: 0.4),
                              blurRadius: 8,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              // Markers — selected pin uses accent color and is slightly bigger
              MarkerLayer(
                markers: widget.alarm.stops.map((s) {
                  final isSelected = s.id == _selectedStopId;
                  return Marker(
                    point: LatLng(s.lat, s.lng),
                    width: isSelected ? 48 : 38,
                    height: isSelected ? 48 : 38,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      child: Icon(
                        Icons.location_pin,
                        color: isSelected ? _selectedColor : AppColors.primary,
                        size: isSelected ? 48 : 38,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),

          // ── Stops list at bottom ────────────────────────────────────────
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              constraints: const BoxConstraints(maxHeight: 230),
              decoration: BoxDecoration(
                color: AppColors.backgroundDark.withValues(alpha: 0.93),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Handle
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      itemCount: widget.alarm.stops.length,
                      itemBuilder: (_, i) {
                        final s = widget.alarm.stops[i];
                        final isSelected = s.id == _selectedStopId;
                        final radius = _radiusFor(s);
                        final accent = isSelected
                            ? _selectedColor
                            : (s.isTriggered
                                ? AppColors.success
                                : AppColors.primary);

                        return GestureDetector(
                          onTap: () => _selectStop(s),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? _selectedColor.withValues(alpha: 0.12)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              border: isSelected
                                  ? Border.all(
                                      color: _selectedColor.withValues(alpha: 0.4),
                                      width: 1)
                                  : null,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    s.isTriggered
                                        ? Icons.check_circle_rounded
                                        : Icons.location_on_rounded,
                                    color: accent,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s.name,
                                        style: TextStyle(
                                          color: isSelected
                                              ? Colors.white
                                              : AppColors.textLight,
                                          fontWeight: isSelected
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                                      Text(
                                        '${radius.toInt()}m radius · '
                                        '${s.lat.toStringAsFixed(4)}, '
                                        '${s.lng.toStringAsFixed(4)}',
                                        style: TextStyle(
                                          color: isSelected
                                              ? _selectedColor
                                                  .withValues(alpha: 0.8)
                                              : AppColors.textMuted,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (s.isTriggered)
                                  const Text('Done',
                                      style: TextStyle(
                                          color: AppColors.success,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600))
                                else if (isSelected)
                                  const Icon(Icons.my_location_rounded,
                                      color: _selectedColor, size: 16),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
