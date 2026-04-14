import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_tile_caching/flutter_map_tile_caching.dart';
import 'package:latlong2/latlong.dart';

/// Singleton that manages offline tile caching via FMTC (ObjectBox backend).
///
/// On web the cache is unavailable; [tileProvider] returns null so callers
/// fall back to the default [NetworkTileProvider].
class TileCacheService {
  static const String _storeName = 'mapCache';
  static const String urlTemplate =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String _userAgent = 'com.example.geolocation_alarms';

  static TileCacheService? _instance;
  static TileCacheService get instance =>
      _instance ??= TileCacheService._();
  TileCacheService._();

  bool _initialized = false;

  Future<void> init() async {
    if (kIsWeb || _initialized) return;
    await FMTCObjectBoxBackend().initialise();
    await FMTCStore(_storeName).manage.create();
    _initialized = true;
  }

  /// Returns the FMTC tile provider (cache-first) or null on web / not inited.
  FMTCTileProvider? tileProvider() {
    if (kIsWeb || !_initialized) return null;
    return FMTCStore(_storeName).getTileProvider(
      settings: FMTCTileProviderSettings(
        behavior: CacheBehavior.cacheFirst,
        cachedValidDuration: const Duration(days: 30),
      ),
    );
  }

  /// Approximate cache size in MB (0 when unavailable).
  Future<double> cacheSizeMB() async {
    if (kIsWeb || !_initialized) return 0;
    final kib = await FMTCStore(_storeName).stats.size;
    return kib / 1024;
  }

  /// Number of cached tiles (0 when unavailable).
  Future<int> cacheTileCount() async {
    if (kIsWeb || !_initialized) return 0;
    return await FMTCStore(_storeName).stats.length;
  }

  /// Removes all cached tiles.
  Future<void> clearCache() async {
    if (kIsWeb || !_initialized) return;
    await FMTCStore(_storeName).manage.reset();
  }

  /// Downloads map tiles for a circular region around [center].
  ///
  /// [radiusKm]  – download radius in kilometres (default 5 km).
  /// [minZoom]   – lowest zoom level to cache (default 10).
  /// [maxZoom]   – highest zoom level to cache (default 16).
  ///
  /// Returns a [Stream<DownloadProgress>] you can listen to for progress.
  Stream<DownloadProgress> downloadArea({
    required LatLng center,
    double radiusKm = 5,
    int minZoom = 10,
    int maxZoom = 16,
  }) {
    if (kIsWeb || !_initialized) {
      throw StateError('TileCacheService not available on this platform.');
    }
    final downloadable = CircleRegion(center, radiusKm).toDownloadable(
      minZoom: minZoom,
      maxZoom: maxZoom,
      options: TileLayer(
        urlTemplate: urlTemplate,
        userAgentPackageName: _userAgent,
      ),
    );
    return FMTCStore(_storeName).download.startForeground(
          region: downloadable,
          parallelThreads: 2,
          maxBufferLength: 100,
          skipExistingTiles: true,
        );
  }
}
