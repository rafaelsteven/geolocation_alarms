import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/tile_cache_service.dart';
import '../../domain/entities/alarm_stop.dart';
import '../providers/edit_alarm_provider.dart';

const _uuid = Uuid();

String _tCtx(BuildContext context, String en, String es) =>
    Localizations.localeOf(context).languageCode == 'es' ? es : en;

class AddStopPage extends ConsumerStatefulWidget {
  /// Null = add new stop; non-null = edit existing stop.
  final AlarmStop? existingStop;

  const AddStopPage({super.key, this.existingStop});

  @override
  ConsumerState<AddStopPage> createState() => _AddStopPageState();
}

class _AddStopPageState extends ConsumerState<AddStopPage> {
  final _mapController = MapController();
  final _searchCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  // Default: Guayaquil, Ecuador
  LatLng _pinPosition = const LatLng(-2.1894, -79.8891);
  LatLng? _currentPos;
  bool _loadingLocation = false;
  bool _loadingSearch = false;
  List<Map<String, dynamic>> _searchResults = [];
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    final s = widget.existingStop;
    if (s != null) {
      _pinPosition = LatLng(s.lat, s.lng);
      _nameCtrl.text = s.name;
    } else {
      _tryGetCurrentLocation();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _nameCtrl.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  // ── Location ──────────────────────────────────────────────────────────────

  Future<void> _tryGetCurrentLocation() async {
    setState(() => _loadingLocation = true);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (mounted) setState(() => _loadingLocation = false);
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.high),
      );
      if (!mounted) return;
      setState(() {
        _pinPosition = LatLng(pos.latitude, pos.longitude);
        _currentPos = _pinPosition;
        _loadingLocation = false;
      });
      _mapController.move(_pinPosition, 15);
      _reverseGeocode(_pinPosition);
    } catch (_) {
      if (mounted) setState(() => _loadingLocation = false);
    }
  }

  Future<void> _reverseGeocode(LatLng point) async {
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse'
        '?lat=${point.latitude}&lon=${point.longitude}&format=json',
      );
      final res = await http.get(uri, headers: {
        'Accept-Language': 'es',
        'User-Agent': 'GeoAlarm/1.0',
      });
      if (res.statusCode == 200 && mounted) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final address = data['address'] as Map<String, dynamic>?;
        final short = address?['road'] as String? ??
            address?['suburb'] as String? ??
            address?['town'] as String? ??
            (data['display_name'] as String? ?? '').split(',').first;
        if (mounted && _nameCtrl.text.isEmpty) {
          setState(() => _nameCtrl.text = short);
        }
      }
    } catch (_) {}
  }

  // ── Search ────────────────────────────────────────────────────────────────

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    if (query.length < 3) {
      setState(() => _searchResults = []);
      return;
    }
    _debounce =
        Timer(const Duration(milliseconds: 500), () => _search(query));
  }

  Future<void> _search(String query) async {
    setState(() => _loadingSearch = true);
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/search'
        '?q=${Uri.encodeComponent(query)}&format=json&limit=5',
      );
      final res = await http.get(uri, headers: {
        'Accept-Language': 'es',
        'User-Agent': 'GeoAlarm/1.0',
      });
      if (res.statusCode == 200 && mounted) {
        final list = jsonDecode(res.body) as List;
        setState(() {
          _searchResults = list.cast<Map<String, dynamic>>();
          _loadingSearch = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingSearch = false);
    }
  }

  void _selectSearchResult(Map<String, dynamic> result) {
    final lat = double.parse(result['lat'] as String);
    final lon = double.parse(result['lon'] as String);
    final name =
        (result['display_name'] as String? ?? '').split(',').first.trim();
    setState(() {
      _pinPosition = LatLng(lat, lon);
      _searchResults = [];
      _searchCtrl.clear();
      _nameCtrl.text = name;
    });
    _mapController.move(_pinPosition, 15);
  }

  // ── Map tap ───────────────────────────────────────────────────────────────

  void _onMapTap(TapPosition _, LatLng point) {
    setState(() {
      _pinPosition = point;
      _nameCtrl.text = '';
    });
    _reverseGeocode(point);
  }

  // ── Save ──────────────────────────────────────────────────────────────────

  void _save() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_tCtx(context, 'Enter a name for this stop',
              'Ingresa un nombre para esta parada')),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final stop = AlarmStop(
      id: widget.existingStop?.id ?? _uuid.v4(),
      name: name,
      lat: _pinPosition.latitude,
      lng: _pinPosition.longitude,
    );

    final notifier = ref.read(editAlarmProvider.notifier);
    if (widget.existingStop != null) {
      notifier.updateStop(stop);
    } else {
      notifier.addStop(stop);
    }
    Navigator.of(context).pop(true);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Text(
          widget.existingStop == null
              ? _tCtx(context, 'Add Stop', 'Agregar Parada')
              : _tCtx(context, 'Edit Stop', 'Editar Parada'),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Stack(
        children: [
          // ── Map ────────────────────────────────────────────────────────
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _pinPosition,
              initialZoom: 14,
              onTap: _onMapTap,
            ),
            children: [
              TileLayer(
                urlTemplate: TileCacheService.urlTemplate,
                userAgentPackageName: 'com.example.geolocation_alarms',
                tileProvider: TileCacheService.instance.tileProvider() ??
                    NetworkTileProvider(),
              ),
              MarkerLayer(
                markers: [
                  // Current location blue dot
                  if (_currentPos != null)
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
                  // Destination pin
                  Marker(
                    point: _pinPosition,
                    width: 40,
                    height: 40,
                    child: const Icon(
                      Icons.location_pin,
                      color: AppColors.primary,
                      size: 40,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // ── Search bar ─────────────────────────────────────────────────
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Column(
              children: [
                Material(
                  elevation: 4,
                  borderRadius: BorderRadius.circular(12),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: _onSearchChanged,
                    decoration: InputDecoration(
                      hintText: _tCtx(context, 'Search location…', 'Buscar lugar…'),
                      prefixIcon: const Icon(Icons.search_rounded,
                          color: AppColors.primary),
                      suffixIcon: _loadingSearch
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2),
                              ),
                            )
                          : _searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _searchResults = []);
                                  },
                                )
                              : null,
                      border: InputBorder.none,
                      contentPadding:
                          const EdgeInsets.symmetric(vertical: 14),
                      filled: true,
                      fillColor: Theme.of(context).cardColor,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                if (_searchResults.isNotEmpty)
                  Material(
                    elevation: 4,
                    borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(12)),
                    child: Column(
                      children: _searchResults.map((r) {
                        final name = r['display_name'] as String? ?? '';
                        return ListTile(
                          dense: true,
                          leading: const Icon(Icons.place_rounded,
                              color: AppColors.primary, size: 18),
                          title: Text(name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13)),
                          onTap: () => _selectSearchResult(r),
                        );
                      }).toList(),
                    ),
                  ),
              ],
            ),
          ),

          // ── Current location button ────────────────────────────────────
          Positioned(
            right: 12,
            bottom: 200,
            child: FloatingActionButton.small(
              heroTag: 'location_btn',
              onPressed: _loadingLocation ? null : _tryGetCurrentLocation,
              backgroundColor: Theme.of(context).cardColor,
              foregroundColor: AppColors.primary,
              elevation: 4,
              child: _loadingLocation
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.my_location_rounded),
            ),
          ),

          // ── Bottom panel ───────────────────────────────────────────────
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                  16, 16, 16, kIsWeb ? 24 : MediaQuery.of(context).padding.bottom + 16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(20)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 16,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Drag handle
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  // Coordinates
                  Row(
                    children: [
                      const Icon(Icons.location_on_rounded,
                          color: AppColors.primary, size: 14),
                      const SizedBox(width: 4),
                      Text(
                        '${_pinPosition.latitude.toStringAsFixed(5)}, '
                        '${_pinPosition.longitude.toStringAsFixed(5)}',
                        style: TextStyle(
                            color: Colors.grey.shade500, fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Name field
                  TextField(
                    controller: _nameCtrl,
                    decoration: InputDecoration(
                      hintText: _tCtx(context, 'Stop name', 'Nombre de la parada'),
                      prefixIcon: const Icon(Icons.label_outline_rounded,
                          color: AppColors.primary),
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Save button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _save,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      child: Text(
                        widget.existingStop == null
                            ? _tCtx(context, 'Add Stop', 'Agregar Parada')
                            : _tCtx(context, 'Save Stop', 'Guardar Parada'),
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700),
                      ),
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
