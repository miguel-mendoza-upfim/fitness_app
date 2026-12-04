import 'dart:async';
import 'dart:io' show Platform;

import 'package:geolocator/geolocator.dart';
import 'package:geolocator_android/geolocator_android.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/geo_utils.dart';
import '../../data/models/route_point.dart';

/// Lectura del GPS para la UI.
class LocationReading {
  final double? latitude; // posición actual (null = aún sin señal)
  final double? longitude;
  final double accuracyMeters;
  final double speedMps; // velocidad actual (suavizada)
  final double avgSpeedMps; // velocidad promedio en movimiento
  final double distanceMeters; // distancia de la ruta
  final int points;
  final bool waitingFix; // buscando señal
  final bool available;
  final String? error;

  const LocationReading({
    this.latitude,
    this.longitude,
    this.accuracyMeters = 0,
    this.speedMps = 0,
    this.avgSpeedMps = 0,
    this.distanceMeters = 0,
    this.points = 0,
    this.waitingFix = true,
    this.available = true,
    this.error,
  });

  bool get hasPosition => latitude != null && longitude != null;
}

/// RF-05: GPS (Location API) — coordenadas en tiempo real y ruta.
///
/// Filtros para que la ruta y la distancia sean confiables:
///   • Se ignoran lecturas con precisión peor a 25 m.
///   • Se ignoran "saltos" imposibles (más de 43 km/h).
///   • Al reanudar después de una pausa, el hueco NO suma distancia.
class LocationService {
  final _controller = StreamController<LocationReading>.broadcast();
  StreamSubscription<Position>? _sub;
  int _startToken = 0; // evita carreras si se llama stop() mientras start() espera

  /// Ruta aceptada (se guarda en SQLite al terminar el entrenamiento).
  final List<RoutePoint> route = [];

  double _distance = 0;
  double _speed = 0;
  double _accuracy = 0;
  Duration _movingTime = Duration.zero;
  bool _resumeGap = false;
  double? _lat;
  double? _lng;
  bool _waitingFix = true;
  bool _available = true;
  String? _error;

  LocationReading _last = const LocationReading();

  Stream<LocationReading> get stream => _controller.stream;
  LocationReading get last => _last;
  bool get isListening => _sub != null;
  double get distanceMeters => _distance;

  LocationSettings _settings() {
    if (Platform.isAndroid) {
      return AndroidSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: AppConstants.gpsDistanceFilterM,
        intervalDuration:
            const Duration(seconds: AppConstants.gpsIntervalSeconds),
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.best,
      distanceFilter: AppConstants.gpsDistanceFilterM,
    );
  }

  /// Empieza a escuchar el GPS. Los permisos se piden ANTES (permission_dialog).
  Future<void> start() async {
    if (_sub != null) return;
    final token = ++_startToken;
    _resumeGap = route.isNotEmpty;
    _error = null;
    _available = true;

    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return _setError('El GPS del teléfono está apagado.');
      }
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        return _setError('Sin permiso de ubicación.');
      }

      // Posición rápida (la última conocida) para centrar el mapa mientras
      // llega la primera lectura real.
      if (!_hasPosition) {
        final lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown != null && !_hasPosition) {
          _lat = lastKnown.latitude;
          _lng = lastKnown.longitude;
        }
      }
      if (token != _startToken) return; // se llamó stop() mientras esperábamos

      _waitingFix = true;
      _sub = Geolocator.getPositionStream(locationSettings: _settings()).listen(
        _onPosition,
        onError: (Object e) {
          _sub = null;
          _setError(e is LocationServiceDisabledException
              ? 'El GPS del teléfono se apagó.'
              : 'No se pudo obtener la ubicación.');
        },
        cancelOnError: true,
      );
      _emit();
    } catch (_) {
      _setError('No se pudo iniciar el GPS.');
    }
  }

  bool get _hasPosition => _lat != null && _lng != null;

  void _onPosition(Position p) {
    _lat = p.latitude;
    _lng = p.longitude;
    _accuracy = p.accuracy;

    // Señal mala → se muestra la posición pero NO se agrega a la ruta.
    if (p.accuracy > AppConstants.gpsMaxAccuracyM) {
      _waitingFix = true;
      _emit();
      return;
    }
    _waitingFix = false;

    final point = RoutePoint(
      latitude: p.latitude,
      longitude: p.longitude,
      timestamp: p.timestamp,
    );

    double rawSpeed = p.speed >= 0 ? p.speed : 0;

    if (route.isNotEmpty && !_resumeGap) {
      final prev = route.last;
      final d = GeoUtils.distanceBetween(
          prev.latitude, prev.longitude, point.latitude, point.longitude);
      final dt =
          point.timestamp.difference(prev.timestamp).inMilliseconds / 1000;

      if (dt > 0) {
        // Salto imposible → error del GPS, se descarta.
        if (d / dt > AppConstants.gpsMaxSpeedMps) {
          _emit();
          return;
        }
        if (p.speed < 0) rawSpeed = d / dt;
        if (dt < 30) {
          _movingTime += Duration(milliseconds: (dt * 1000).round());
        }
      }
      _distance += d;
    }
    _resumeGap = false;
    route.add(point);

    // Suavizado para que la velocidad no "brinque".
    _speed = 0.7 * _speed + 0.3 * rawSpeed;
    if (_speed < 0.2) _speed = 0;

    _emit();
  }

  void _setError(String message) {
    _available = false;
    _error = message;
    _emit();
  }

  void _emit() {
    if (_controller.isClosed) return;
    final seconds = _movingTime.inMilliseconds / 1000;
    _last = LocationReading(
      latitude: _lat,
      longitude: _lng,
      accuracyMeters: _accuracy,
      speedMps: _sub == null ? 0 : _speed,
      avgSpeedMps: seconds > 0 ? _distance / seconds : 0,
      distanceMeters: _distance,
      points: route.length,
      waitingFix: _waitingFix,
      available: _available,
      error: _error,
    );
    _controller.add(_last);
  }

  /// Libera el GPS (el sensor que MÁS batería gasta).
  void stop() {
    _startToken++;
    _sub?.cancel();
    _sub = null;
    _speed = 0;
    _emit();
  }

  /// Borra la ruta de la sesión.
  void reset() {
    route.clear();
    _distance = 0;
    _speed = 0;
    _movingTime = Duration.zero;
    _resumeGap = false;
    _emit();
  }

  void dispose() {
    stop();
    _controller.close();
  }
}
