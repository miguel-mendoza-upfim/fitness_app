import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/constants/app_constants.dart';
import '../../../data/models/route_point.dart';

/// Mapa interactivo con la ruta dibujada en tiempo real (RF-05).
///  • Línea de la ruta (Polyline)
///  • Marcador de inicio (verde) y posición actual (azul) con círculo de precisión
///  • Sigue al usuario; si mueves el mapa con el dedo deja de seguirlo y
///    aparece el botón para volver a centrar.
class LiveMap extends StatefulWidget {
  const LiveMap({
    super.key,
    required this.route,
    this.currentLat,
    this.currentLng,
    this.accuracyMeters = 0,
    this.height = 280,
  });

  final List<RoutePoint> route;
  final double? currentLat;
  final double? currentLng;
  final double accuracyMeters;
  final double height;

  @override
  State<LiveMap> createState() => _LiveMapState();
}

class _LiveMapState extends State<LiveMap> {
  final MapController _mapController = MapController();
  bool _mapReady = false;
  bool _follow = true;
  bool _centeredOnce = false;

  static const _defaultCenter = LatLng(23.6345, -102.5528); // centro de México
  static const _followZoom = 17.0;

  LatLng? get _current => widget.currentLat != null && widget.currentLng != null
      ? LatLng(widget.currentLat!, widget.currentLng!)
      : null;

  @override
  void didUpdateWidget(covariant LiveMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final current = _current;
    if (!_mapReady || current == null) return;

    final moved = oldWidget.currentLat != widget.currentLat ||
        oldWidget.currentLng != widget.currentLng;
    if (!_centeredOnce) {
      _centeredOnce = true;
      _mapController.move(current, _followZoom);
    } else if (_follow && moved) {
      _mapController.move(current, _mapController.camera.zoom);
    }
  }

  void _recenter() {
    final current = _current;
    if (current == null || !_mapReady) return;
    setState(() => _follow = true);
    _mapController.move(current, _followZoom);
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = _current;
    final points = [for (final p in widget.route) LatLng(p.latitude, p.longitude)];

    return SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                backgroundColor: const Color(0xFF0A0C10),
                initialCenter: current ?? _defaultCenter,
                initialZoom: current != null ? _followZoom : 5,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
                onMapReady: () {
                  _mapReady = true;
                  _centeredOnce = current != null;
                },
                onPositionChanged: (camera, hasGesture) {
                  // El usuario movió el mapa con el dedo → dejar de seguirlo.
                  if (hasGesture && _follow) setState(() => _follow = false);
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: AppConstants.mapTileUrl,
                  subdomains: AppConstants.mapSubdomains,
                  tileBuilder: darkModeTileBuilder,
                  userAgentPackageName: AppConstants.mapUserAgent,
                ),
                if (current != null && widget.accuracyMeters > 0)
                  CircleLayer(circles: [
                    CircleMarker(
                      point: current,
                      radius: widget.accuracyMeters,
                      useRadiusInMeter: true,
                      color: Colors.blue.withValues(alpha: 0.12),
                      borderColor: Colors.blue.withValues(alpha: 0.4),
                      borderStrokeWidth: 1,
                    ),
                  ]),
                if (points.length >= 2)
                  PolylineLayer(polylines: [
                    Polyline(
                      points: points,
                      strokeWidth: 6,
                      color: theme.colorScheme.primary,
                      borderStrokeWidth: 2,
                      borderColor: Colors.white,
                    ),
                  ]),
                MarkerLayer(markers: [
                  if (points.isNotEmpty)
                    Marker(
                      point: points.first,
                      width: 30,
                      height: 30,
                      child: const _Dot(color: Colors.green, icon: Icons.flag),
                    ),
                  if (current != null)
                    Marker(
                      point: current,
                      width: 26,
                      height: 26,
                      child: const _Dot(color: Colors.blue),
                    ),
                ]),
                RichAttributionWidget(
                  attributions: [
                    const TextSourceAttribution(AppConstants.mapAttribution),
                  ],
                ),
              ],
            ),
            if (!_follow && current != null)
              Positioned(
                right: 10,
                top: 10,
                child: FloatingActionButton.small(
                  heroTag: null,
                  tooltip: 'Centrar en mi ubicación',
                  onPressed: _recenter,
                  child: const Icon(Icons.my_location),
                ),
              ),
            if (current == null)
              Positioned.fill(
                child: Container(
                  color: Colors.black26,
                  alignment: Alignment.center,
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: Colors.white),
                      SizedBox(height: 10),
                      Text('Buscando señal GPS...',
                          style: TextStyle(color: Colors.white)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, this.icon});
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black38)],
      ),
      child: icon != null ? Icon(icon, size: 14, color: Colors.white) : null,
    );
  }
}


/// Mapa de una ruta YA GUARDADA (detalle del historial).
/// Encuadra automáticamente todo el recorrido.
class RouteMap extends StatelessWidget {
  const RouteMap({
    super.key,
    required this.route,
    this.height = 300,
    this.rounded = true,
  });

  final List<RoutePoint> route;
  final double height;

  /// false = portada a pantalla completa (detalle): sin esquinas y con más
  /// margen abajo porque ahí van el título y la hoja.
  final bool rounded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final points = [for (final p in route) LatLng(p.latitude, p.longitude)];

    if (points.isEmpty) {
      return Container(
        height: 140,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.location_off, size: 36),
            SizedBox(height: 8),
            Text('Este entrenamiento no tiene ruta GPS'),
          ],
        ),
      );
    }

    return SizedBox(
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(rounded ? 16 : 0),
        child: FlutterMap(
          options: MapOptions(
            backgroundColor: const Color(0xFF0A0C10),
            initialCenter: points.first,
            initialZoom: 16,
            initialCameraFit: points.length >= 2
                ? CameraFit.coordinates(
                    coordinates: points,
                    padding: rounded
                        ? const EdgeInsets.all(40)
                        : const EdgeInsets.fromLTRB(40, 90, 40, 140),
                    maxZoom: 18,
                  )
                : null,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: AppConstants.mapTileUrl,
                  subdomains: AppConstants.mapSubdomains,
                  tileBuilder: darkModeTileBuilder,
              userAgentPackageName: AppConstants.mapUserAgent,
            ),
            if (points.length >= 2)
              PolylineLayer(polylines: [
                Polyline(
                  points: points,
                  strokeWidth: 6,
                  color: theme.colorScheme.primary,
                  borderStrokeWidth: 2,
                  borderColor: Colors.white,
                ),
              ]),
            MarkerLayer(markers: [
              Marker(
                point: points.first,
                width: 30,
                height: 30,
                child: const _Dot(color: Colors.green, icon: Icons.flag),
              ),
              if (points.length >= 2)
                Marker(
                  point: points.last,
                  width: 30,
                  height: 30,
                  child: const _Dot(color: Colors.red, icon: Icons.sports_score),
                ),
            ]),
            RichAttributionWidget(
              attributions: [const TextSourceAttribution(AppConstants.mapAttribution)],
            ),
          ],
        ),
      ),
    );
  }
}
