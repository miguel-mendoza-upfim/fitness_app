import 'dart:async';
import 'dart:math';

import 'package:sensors_plus/sensors_plus.dart';

import '../../core/constants/app_constants.dart';
import 'accelerometer_service.dart';

/// Lectura procesada del giroscopio.
class GyroscopeReading {
  final double x, y, z; // velocidad angular (rad/s) por eje
  final double angularSpeedDeg; // magnitud total (°/s)
  final double frontalTiltDeg; // inclinación adelante/atrás (+ = pantalla hacia arriba)
  final double lateralTiltDeg; // inclinación lateral (+ = hacia la izquierda)
  final double turnRateDeg; // giro alrededor del eje vertical (+ = izquierda)
  final int turns; // giros corporales detectados (≥ 75°)
  final String posture; // orientación del dispositivo
  final bool available;
  final String? error;

  const GyroscopeReading({
    this.x = 0,
    this.y = 0,
    this.z = 0,
    this.angularSpeedDeg = 0,
    this.frontalTiltDeg = 0,
    this.lateralTiltDeg = 0,
    this.turnRateDeg = 0,
    this.turns = 0,
    this.posture = '—',
    this.available = true,
    this.error,
  });

  String get turnLabel {
    if (turnRateDeg.abs() < AppConstants.turnRateMinDeg) return 'Sin giro';
    return turnRateDeg > 0 ? 'Girando a la izquierda' : 'Girando a la derecha';
  }
}

/// RF-04: Giroscopio (sensor GYROSCOPE).
///
/// • Velocidad angular X, Y, Z en tiempo real.
/// • Inclinación frontal y lateral con un FILTRO COMPLEMENTARIO:
///     ángulo = 98 % (ángulo + giroscopio·dt) + 2 % (ángulo según la gravedad)
///   El giroscopio es rápido pero se desvía con el tiempo; la gravedad del
///   acelerómetro es lenta pero estable. Combinados dan un ángulo bueno.
/// • Giros corporales: rotación alrededor del eje VERTICAL (producto punto
///   entre la velocidad angular y la gravedad), sin importar cómo lleves el teléfono.
class GyroscopeService {
  GyroscopeService({required AccelerometerService accelerometer})
      : _accel = accelerometer;

  final AccelerometerService _accel;
  final _controller = StreamController<GyroscopeReading>.broadcast();
  StreamSubscription<GyroscopeEvent>? _sub;

  double _theta = 0; // rotación sobre X (grados)
  double _phi = 0; // rotación sobre Z (grados)
  bool _anglesReady = false;
  DateTime? _lastTime;
  DateTime _lastEmit = DateTime.fromMillisecondsSinceEpoch(0);

  double _turnAccum = 0;
  int _turns = 0;
  double _turnRate = 0;

  bool _available = true;
  String? _error;
  GyroscopeReading _last = const GyroscopeReading();

  /// Historial de velocidad angular (°/s) para la gráfica.
  final List<double> speedHistory = [];

  Stream<GyroscopeReading> get stream => _controller.stream;
  GyroscopeReading get last => _last;
  bool get isListening => _sub != null;

  void start() {
    if (_sub != null) return;
    _lastTime = null;
    try {
      _sub = gyroscopeEventStream(
        samplingPeriod: SensorInterval.gameInterval, // ~50 Hz
      ).listen(_onEvent, onError: _onError, cancelOnError: true);
    } catch (e) {
      _onError(e);
    }
  }

  static double _deg(double rad) => rad * 180 / pi;

  void _onEvent(GyroscopeEvent e) {
    final now = DateTime.now();
    final dt = _lastTime == null
        ? 0.0
        : (now.difference(_lastTime!).inMicroseconds / 1e6).clamp(0.0, 0.1).toDouble();
    _lastTime = now;

    // --- Ángulos según la gravedad (acelerómetro) ---
    final g = _accel.gravity;
    final gLen = g.length;
    final hasGravity = _accel.isListening && gLen > 1;
    final accTheta = _deg(atan2(-g.z, g.y));
    final accPhi = _deg(atan2(g.x, g.y));

    if (!_anglesReady) {
      _theta = hasGravity ? accTheta : 0;
      _phi = hasGravity ? accPhi : 0;
      _anglesReady = true;
    }

    // --- Filtro complementario ---
    const k = AppConstants.complementaryAlpha;
    final gyroTheta = _theta + _deg(e.x) * dt;
    final gyroPhi = _phi + _deg(e.z) * dt;
    _theta = hasGravity ? k * gyroTheta + (1 - k) * accTheta : gyroTheta;
    _phi = hasGravity ? k * gyroPhi + (1 - k) * accPhi : gyroPhi;

    // --- Giro alrededor del eje vertical: ω · ĝ ---
    if (hasGravity) {
      _turnRate = _deg((e.x * g.x + e.y * g.y + e.z * g.z) / gLen);
    } else {
      _turnRate = _deg(e.z);
    }
    if (_turnRate.abs() >= AppConstants.turnRateMinDeg) {
      _turnAccum += _turnRate * dt;
      if (_turnAccum.abs() >= AppConstants.turnDetectDeg) {
        _turns++;
        _turnAccum = 0;
      }
    } else {
      _turnAccum *= 0.9; // se "olvida" si deja de girar
    }

    if (now.difference(_lastEmit).inMilliseconds >= AppConstants.uiUpdateMs) {
      _lastEmit = now;
      _emit(e, g, hasGravity);
    }
  }

  String _posture(Vector3 g, bool hasGravity) {
    if (!hasGravity) return 'Desconocida';
    final len = g.length;
    if (g.z.abs() / len > 0.85) {
      return g.z > 0 ? 'Horizontal (pantalla arriba)' : 'Horizontal (pantalla abajo)';
    }
    if (g.y.abs() / len > 0.85) {
      return g.y > 0 ? 'Vertical' : 'Vertical (invertido)';
    }
    if (g.x.abs() / len > 0.85) return 'De lado (horizontal)';
    return 'Inclinado';
  }

  void _emit(GyroscopeEvent e, Vector3 g, bool hasGravity) {
    if (_controller.isClosed) return;
    final speed = _deg(sqrt(e.x * e.x + e.y * e.y + e.z * e.z));
    speedHistory.add(speed);
    if (speedHistory.length > AppConstants.chartPoints) speedHistory.removeAt(0);

    _last = GyroscopeReading(
      x: e.x,
      y: e.y,
      z: e.z,
      angularSpeedDeg: speed,
      frontalTiltDeg: -_theta,
      lateralTiltDeg: _phi,
      turnRateDeg: _turnRate,
      turns: _turns,
      posture: _posture(g, hasGravity),
      available: _available,
      error: _error,
    );
    _controller.add(_last);
  }

  void _onError(Object error) {
    _sub = null;
    _available = false;
    _error = 'Giroscopio no disponible en este dispositivo';
    if (_controller.isClosed) return;
    _last = GyroscopeReading(available: false, error: _error);
    _controller.add(_last);
  }

  /// Libera el listener del sensor (ahorro de batería).
  void stop() {
    _sub?.cancel();
    _sub = null;
    _lastTime = null;
    _anglesReady = false;
    _turnAccum = 0;
  }

  void reset() {
    _turns = 0;
    _turnAccum = 0;
    speedHistory.clear();
  }

  void dispose() {
    stop();
    _controller.close();
  }
}
