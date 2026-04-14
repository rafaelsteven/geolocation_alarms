import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_map_tile_caching/flutter_map_tile_caching.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/providers/app_settings_provider.dart';
import '../../../../core/services/tile_cache_service.dart';
import '../../../alarms/presentation/providers/alarm_providers.dart';

const _uuid = Uuid();
const _kHistoryKey = 'map_downloads_history';

// ── Model ─────────────────────────────────────────────────────────────────────

class _DownloadRecord {
  final String id;
  final String label;
  final double lat;
  final double lng;
  final double radiusKm;
  final int tileCount;
  final double sizeMB;
  final DateTime downloadedAt;

  const _DownloadRecord({
    required this.id,
    required this.label,
    required this.lat,
    required this.lng,
    required this.radiusKm,
    required this.tileCount,
    required this.sizeMB,
    required this.downloadedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'lat': lat,
        'lng': lng,
        'radiusKm': radiusKm,
        'tileCount': tileCount,
        'sizeMB': sizeMB,
        'downloadedAt': downloadedAt.toIso8601String(),
      };

  factory _DownloadRecord.fromJson(Map<String, dynamic> j) => _DownloadRecord(
        id: j['id'] as String,
        label: j['label'] as String,
        lat: (j['lat'] as num).toDouble(),
        lng: (j['lng'] as num).toDouble(),
        radiusKm: (j['radiusKm'] as num).toDouble(),
        tileCount: j['tileCount'] as int,
        sizeMB: (j['sizeMB'] as num).toDouble(),
        downloadedAt: DateTime.parse(j['downloadedAt'] as String),
      );
}

// ── Page ──────────────────────────────────────────────────────────────────────

class OfflineMapPage extends ConsumerStatefulWidget {
  const OfflineMapPage({super.key});

  @override
  ConsumerState<OfflineMapPage> createState() => _OfflineMapPageState();
}

class _OfflineMapPageState extends ConsumerState<OfflineMapPage> {
  List<_DownloadRecord> _history = [];
  int _cachedTiles = 0;
  double _cacheSizeMB = 0;
  bool _loadingStats = true;

  // download state
  bool _downloading = false;
  double _downloadProgress = 0; // 0–1
  int _downloadedTiles = 0;
  int _totalTiles = 0;
  StreamSubscription<DownloadProgress>? _downloadSub;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _downloadSub?.cancel();
    super.dispose();
  }

  // ── Data loading ─────────────────────────────────────────────────────────

  Future<void> _loadData() async {
    setState(() => _loadingStats = true);
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_kHistoryKey) ?? [];
    final history = raw
        .map((e) => _DownloadRecord.fromJson(
            jsonDecode(e) as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => b.downloadedAt.compareTo(a.downloadedAt));

    int tiles = 0;
    double sizeMB = 0;
    if (!kIsWeb) {
      tiles = await TileCacheService.instance.cacheTileCount();
      sizeMB = await TileCacheService.instance.cacheSizeMB();
    }

    if (mounted) {
      setState(() {
        _history = history;
        _cachedTiles = tiles;
        _cacheSizeMB = sizeMB;
        _loadingStats = false;
      });
    }
  }

  Future<void> _saveHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _kHistoryKey,
      _history.map((r) => jsonEncode(r.toJson())).toList(),
    );
  }

  // ── Download ──────────────────────────────────────────────────────────────

  Future<void> _startDownload(
    LatLng center,
    double radiusKm,
    String label,
  ) async {
    setState(() {
      _downloading = true;
      _downloadProgress = 0;
      _downloadedTiles = 0;
      _totalTiles = 0;
    });

    final stream = TileCacheService.instance.downloadArea(
      center: center,
      radiusKm: radiusKm,
      minZoom: 10,
      maxZoom: 16,
    );

    int finalTiles = 0;
    double finalSizeMB = 0;

    _downloadSub = stream.listen(
      (progress) {
        if (!mounted) return;
        setState(() {
          _totalTiles = progress.maxTiles;
          _downloadedTiles = progress.attemptedTiles;
          _downloadProgress =
              progress.maxTiles > 0 ? progress.percentageProgress / 100 : 0;
        });
        if (progress.isComplete) {
          finalTiles = progress.cachedTiles;
          finalSizeMB = progress.cachedSize / 1024;
        }
      },
      onDone: () async {
        final record = _DownloadRecord(
          id: _uuid.v4(),
          label: label,
          lat: center.latitude,
          lng: center.longitude,
          radiusKm: radiusKm,
          tileCount: finalTiles,
          sizeMB: finalSizeMB,
          downloadedAt: DateTime.now(),
        );
        _history.insert(0, record);
        await _saveHistory();
        await _loadData();
        if (mounted) setState(() => _downloading = false);
      },
      onError: (e) {
        if (mounted) {
          setState(() => _downloading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e')),
          );
        }
      },
    );
  }

  Future<void> _clearCache() async {
    final locale = ref.read(appSettingsProvider).locale;
    final isEs = locale.languageCode == 'es';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(isEs ? 'Borrar caché' : 'Clear cache'),
        content: Text(
          isEs
              ? 'Se eliminarán todos los mosaicos descargados. ¿Continuar?'
              : 'All downloaded map tiles will be deleted. Continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(isEs ? 'Cancelar' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(isEs ? 'Borrar' : 'Delete',
                style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await TileCacheService.instance.clearCache();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kHistoryKey);
    await _loadData();
  }

  Future<void> _deleteRecord(_DownloadRecord record) async {
    _history.removeWhere((r) => r.id == record.id);
    await _saveHistory();
    if (mounted) setState(() {});
  }

  // ── Download dialog ───────────────────────────────────────────────────────

  Future<void> _showDownloadDialog() async {
    final locale = ref.read(appSettingsProvider).locale;
    final isEs = locale.languageCode == 'es';

    double radiusKm = 5;
    String? centerMode = 'gps'; // 'gps' | 'stops'

    final alarmsAsync = ref.read(alarmListProvider);
    final hasStops = alarmsAsync.valueOrNull
            ?.any((a) => a.stops.isNotEmpty) ??
        false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isEs ? 'Descargar mapa' : 'Download map',
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 20),

              // Center selection
              Text(
                isEs ? 'Centro de descarga' : 'Download center',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600),
              ),
              const SizedBox(height: 8),
              _OptionTile(
                selected: centerMode == 'gps',
                icon: Icons.my_location_rounded,
                label: isEs ? 'Mi ubicación actual' : 'My current location',
                onTap: () => setSheetState(() => centerMode = 'gps'),
              ),
              if (hasStops) ...[
                const SizedBox(height: 8),
                _OptionTile(
                  selected: centerMode == 'stops',
                  icon: Icons.location_pin,
                  label: isEs
                      ? 'Alrededor de mis paradas'
                      : 'Around my alarm stops',
                  onTap: () => setSheetState(() => centerMode = 'stops'),
                ),
              ],

              const SizedBox(height: 20),

              // Radius slider
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isEs ? 'Radio de descarga' : 'Download radius',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade600),
                  ),
                  Text(
                    '${radiusKm.round()} km',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              Slider(
                value: radiusKm,
                min: 1,
                max: 15,
                divisions: 14,
                activeColor: AppColors.primary,
                onChanged: (v) => setSheetState(() => radiusKm = v),
              ),
              Text(
                isEs
                    ? 'Un radio mayor descargará más mosaicos y usará más espacio.'
                    : 'A larger radius downloads more tiles and uses more storage.',
                style:
                    TextStyle(fontSize: 12, color: Colors.grey.shade500),
              ),

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await _resolveAndDownload(
                        centerMode!, radiusKm, isEs);
                  },
                  child: Text(
                    isEs ? 'Descargar' : 'Download',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _resolveAndDownload(
      String mode, double radiusKm, bool isEs) async {
    LatLng? center;

    if (mode == 'gps') {
      try {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings:
              const LocationSettings(accuracy: LocationAccuracy.medium),
        );
        center = LatLng(pos.latitude, pos.longitude);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(isEs
                ? 'No se pudo obtener la ubicación.'
                : 'Could not get your location.'),
          ));
        }
        return;
      }
    } else {
      // centroid of all stops
      final alarms = ref.read(alarmListProvider).valueOrNull ?? [];
      final stops =
          alarms.expand((a) => a.stops).toList();
      if (stops.isEmpty) return;
      final lat =
          stops.map((s) => s.lat).reduce((a, b) => a + b) / stops.length;
      final lng =
          stops.map((s) => s.lng).reduce((a, b) => a + b) / stops.length;
      center = LatLng(lat, lng);
    }

    final label = mode == 'gps'
        ? (isEs ? 'Mi ubicación (${radiusKm.round()} km)' : 'My location (${radiusKm.round()} km)')
        : (isEs ? 'Mis paradas (${radiusKm.round()} km)' : 'My stops (${radiusKm.round()} km)');

    await _startDownload(center, radiusKm, label);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(appSettingsProvider).locale;
    final isEs = locale.languageCode == 'es';

    if (kIsWeb) {
      return Scaffold(
        appBar: _appBar(isEs),
        body: Center(
          child: Text(
            isEs
                ? 'Los mapas offline no están disponibles en web.'
                : 'Offline maps are not available on web.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Scaffold(
      appBar: _appBar(isEs),
      body: _loadingStats
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 12),
                children: [
                  // ── Stats card ──────────────────────────────────────────
                  _StatsCard(
                    tiles: _cachedTiles,
                    sizeMB: _cacheSizeMB,
                    isEs: isEs,
                    onClear: _cachedTiles > 0 ? _clearCache : null,
                  ),

                  const SizedBox(height: 20),

                  // ── Download progress ───────────────────────────────────
                  if (_downloading) ...[
                    _DownloadProgressCard(
                      progress: _downloadProgress,
                      downloaded: _downloadedTiles,
                      total: _totalTiles,
                      isEs: isEs,
                      onCancel: () {
                        _downloadSub?.cancel();
                        setState(() => _downloading = false);
                      },
                    ),
                    const SizedBox(height: 20),
                  ],

                  // ── Download button ─────────────────────────────────────
                  if (!_downloading)
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.download_rounded),
                        label: Text(
                          isEs
                              ? 'Descargar nueva zona'
                              : 'Download new area',
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                        onPressed: _showDownloadDialog,
                      ),
                    ),

                  const SizedBox(height: 24),

                  // ── History header ──────────────────────────────────────
                  Text(
                    isEs
                        ? 'ZONAS DESCARGADAS'
                        : 'DOWNLOADED AREAS',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade500,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // ── History list ────────────────────────────────────────
                  if (_history.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: Column(
                          children: [
                            Icon(Icons.map_outlined,
                                size: 48,
                                color: Colors.grey.shade300),
                            const SizedBox(height: 12),
                            Text(
                              isEs
                                  ? 'Aún no has descargado ninguna zona.\nDescarga el mapa para usarlo sin internet.'
                                  : 'No areas downloaded yet.\nDownload the map to use it offline.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: Colors.grey.shade400,
                                  fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...(_history.map(
                      (r) => _HistoryTile(
                        record: r,
                        isEs: isEs,
                        onDelete: () => _deleteRecord(r),
                      ),
                    )),

                  const SizedBox(height: 32),
                ],
              ),
            ),
    );
  }

  AppBar _appBar(bool isEs) => AppBar(
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          isEs ? 'Mapas sin internet' : 'Offline Maps',
          style: const TextStyle(
              fontWeight: FontWeight.w700, fontSize: 17),
        ),
      );
}

// ── Stats card ─────────────────────────────────────────────────────────────────

class _StatsCard extends StatelessWidget {
  final int tiles;
  final double sizeMB;
  final bool isEs;
  final VoidCallback? onClear;

  const _StatsCard({
    required this.tiles,
    required this.sizeMB,
    required this.isEs,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isEs ? 'Caché del mapa' : 'Map cache',
            style: const TextStyle(
                fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _StatChip(
                icon: Icons.layers_rounded,
                label: '$tiles',
                sublabel: isEs ? 'mosaicos' : 'tiles',
                color: AppColors.primary,
              ),
              const SizedBox(width: 12),
              _StatChip(
                icon: Icons.storage_rounded,
                label: sizeMB < 1
                    ? '${(sizeMB * 1024).round()} KB'
                    : '${sizeMB.toStringAsFixed(1)} MB',
                sublabel: isEs ? 'almacenado' : 'stored',
                color: const Color(0xFF7C3AED),
              ),
            ],
          ),
          if (onClear != null) ...[
            const SizedBox(height: 12),
            GestureDetector(
              onTap: onClear,
              child: Text(
                isEs ? 'Borrar todo el caché' : 'Clear all cache',
                style: const TextStyle(
                  fontSize: 13,
                  color: Colors.red,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String sublabel;
  final Color color;

  const _StatChip({
    required this.icon,
    required this.label,
    required this.sublabel,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: color)),
                Text(sublabel,
                    style: TextStyle(
                        fontSize: 11, color: Colors.grey.shade500)),
              ],
            ),
          ],
        ),
      );
}

// ── Download progress card ─────────────────────────────────────────────────────

class _DownloadProgressCard extends StatelessWidget {
  final double progress;
  final int downloaded;
  final int total;
  final bool isEs;
  final VoidCallback onCancel;

  const _DownloadProgressCard({
    required this.progress,
    required this.downloaded,
    required this.total,
    required this.isEs,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isEs ? 'Descargando…' : 'Downloading…',
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 14),
              ),
              TextButton(
                onPressed: onCancel,
                style: TextButton.styleFrom(
                    foregroundColor: Colors.red,
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                child: Text(isEs ? 'Cancelar' : 'Cancel'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: AppColors.primary.withValues(alpha: 0.15),
              color: AppColors.primary,
              minHeight: 8,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            total > 0
                ? '$downloaded / $total ${isEs ? 'mosaicos' : 'tiles'} · ${(progress * 100).round()}%'
                : isEs
                    ? 'Calculando…'
                    : 'Calculating…',
            style:
                TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }
}

// ── History tile ───────────────────────────────────────────────────────────────

class _HistoryTile extends StatelessWidget {
  final _DownloadRecord record;
  final bool isEs;
  final VoidCallback onDelete;

  const _HistoryTile({
    required this.record,
    required this.isEs,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final date = record.downloadedAt;
    final dateStr =
        '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.map_rounded,
              color: AppColors.primary, size: 20),
        ),
        title: Text(
          record.label,
          style: const TextStyle(
              fontSize: 14, fontWeight: FontWeight.w600),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            '${record.tileCount} ${isEs ? 'mosaicos' : 'tiles'} · '
            '${record.sizeMB < 1 ? '${(record.sizeMB * 1024).round()} KB' : '${record.sizeMB.toStringAsFixed(1)} MB'} · '
            '${record.radiusKm.round()} km · $dateStr',
            style: TextStyle(
                fontSize: 12, color: Colors.grey.shade500),
          ),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline_rounded,
              color: Colors.red, size: 20),
          onPressed: onDelete,
          tooltip: isEs ? 'Eliminar registro' : 'Remove entry',
        ),
      ),
    );
  }
}

// ── Option tile ───────────────────────────────────────────────────────────────

class _OptionTile extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _OptionTile({
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.08)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? AppColors.primary
                : Colors.grey.shade300,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon,
                color: selected ? AppColors.primary : Colors.grey.shade500,
                size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected
                      ? FontWeight.w600
                      : FontWeight.w400,
                  color: selected ? AppColors.primary : null,
                ),
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle_rounded,
                  color: AppColors.primary, size: 18),
          ],
        ),
      ),
    );
  }
}
