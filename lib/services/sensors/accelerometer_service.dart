import 'dart:async';
import 'dart:math';

import 'package:sensors_plus/sensors_plus.dart';

import '../../core/constants/app_constants.dart';

/// Vector simple de 3 ejes.
class Vector3 {
  final double x, y, z;
  const Vector3(this.x, this.y, this.z);
  double get length => sqrt(x * x + y * y + z * z);
}

/// Lectura procesada del acelerómetro.
class AccelerometerReading {
  final double x, y, z; // m/s² (incluye gravedad) — aceleración triaxial
  final double linearMagnitude; // m/s² sin gravedad (pico reciente)
  final double rms; // intensidad promedio de los últimos ~2 s
  final Intensity intensity;
  final bool isActive;
  final int detectedSteps; // zancadas detectadas por picos
  final double cadenceSpm; // ritmo de zancada (pasos/min)
  final bool available;
  final String? error;

  const AccelerometerReading({
    this.x = 0,
    this.y = 0,
    this.z = 0,
    this.linearMagnitude = 0,
    this.rms = 0,
    this.intensity = Intensity.descanso,
    this.isActive = false,
    this.detectedSteps = 0,
    this.cadenceSpm = 0,
    this.available = true,
    this.error,
  });
}

/// RF-03: Acelerómetro (sensor ACCELEROMETER).
///
/// 1. Lee X, Y, Z a ~50 Hz.
/// 2. Separa la gravedad con un filtro paso-bajo → queda la aceleración del cuerpo.
/// 3. Calcula el RMS de los últimos 2 s → clasifica DESCANSO / CAMINATA / TROTE.
/// 4. Detecta zancadas por picos → ritmo de zancada (pasos/min).
/// 5. Envía datos a la UI solo 10 veces por segundo (UI fluida, RNF-03).
class AccelerometerService {
  final _controller = StreamController<AccelerometerReading>.broadcast();
  StreamSubscription<AccelerometerEvent>? _sub;

  Vector3 _gravity = const Vector3(0, AppConstants.gravity, 0);
  bool _gravityReady = false;

  final List<double> _window = [];
  final List<DateTime> _stepTimes = [];
  int _steps = 0;
  bool _aboveThreshold = false;
  DateTime _lastStep = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastEmit = DateTime.fromMillisecondsSinceEpoch(0);
  double _peakSinceEmit = 0;

  bool _available = true;
  String? _error;
  AccelerometerReading _last = const AccelerometerReading();

  /// Historial para las gráficas (últimos 10 s).
  final List<double> magnitudeHistory = [];
  final List<double> rmsHistory = [];

  Stream<AccelerometerReading> get stream => _controller.stream;
  AccelerometerReading get last => _last;
  bool get isListening => _sub != null;
  bool get isAvailable => _available;

  /// Vector de gravedad estimado (lo usa el giroscopio para la orientación).
  Vector3 get gravity => _gravity;

  void start() {
    if (_sub != null) return;
    try {
      _sub = accelerometerEventStream(
        samplingPeriod: SensorInterval.gameInterval, // ~50 Hz
      ).listen(_onEvent, onError: _onError, cancelOnError: true);
    } catch (e) {
      _onError(e);
    }
  }

  void _onEvent(AccelerometerEvent e) {
    final now = DateTime.now();

    // --- 1. Gravedad (paso-bajo) ---
    if (!_gravityReady) {
      _gravity = Vector3(e.x, e.y, e.z);
      _gravityReady = true;
    }
    const a = AppConstants.gravityFilterAlpha;
    _gravity = Vector3(
      a * _gravity.x + (1 - a) * e.x,
      a * _gravity.y + (1 - a) * e.y,
      a * _gravity.z + (1 - a) * e.z,
    );

    // --- 2. Aceleración lineal (cuerpo) ---
    final linear =
        Vector3(e.x - _gravity.x, e.y - _gravity.y, e.z - _gravity.z);
    final mag = linear.length;

    _window.add(mag);
    if (_window.length > AppConstants.accelWindowSamples) _window.removeAt(0);
    if (mag > _peakSinceEmit) _peakSinceEmit = mag;

    // --- 4. Detección de zancadas por picos ---
    if (mag > AppConstants.stepPeakThreshold) {
      if (!_aboveThreshold &&
          now.difference(_lastStep).inMilliseconds >
              AppConstants.minStepIntervalMs) {
        _steps++;
        _lastStep = now;
        _stepTimes.add(now);
      }
      _aboveThreshold = true;
    } else if (mag < AppConstants.stepPeakThreshold * 0.5) {
      _aboveThreshold = false;
    }

    // --- 5. Throttle: solo 10 actualizaciones por segundo a la UI ---
    if (now.difference(_lastEmit).inMilliseconds >= AppConstants.uiUpdateMs) {
      _lastEmit = now;
      _emit(e.x, e.y, e.z, now);
    }
  }

  void _emit(double x, double y, double z, DateTime now) {
    if (_controller.isClosed) return;

    // --- 3. RMS y clasificación ---
    double sumSq = 0;
    for (final v in _window) {
      sumSq += v * v;
    }
    final rms = _window.isEmpty ? 0.0 : sqrt(sumSq / _window.length);
    final Intensity intensity;
    if (rms < AppConstants.restThreshold) {
      intensity = Intensity.descanso;
    } else if (rms < AppConstants.jogThreshold) {
      intensity = Intensity.caminata;
    } else {
      intensity = Intensity.trote;
    }

    // Ritmo de zancada: zancadas en los últimos 10 s × 6
    _stepTimes.removeWhere((t) => now.difference(t).inSeconds >= 10);
    final cadence = _stepTimes.length * 6.0;

    _addHistory(magnitudeHistory, _peakSinceEmit);
    _addHistory(rmsHistory, rms);

    _last = AccelerometerReading(
      x: x,
      y: y,
      z: z,
      linearMagnitude: _peakSinceEmit,
      rms: rms,
      intensity: intensity,
      isActive: rms >= AppConstants.restThreshold,
      detectedSteps: _steps,
      cadenceSpm: cadence,
      available: _available,
      error: _error,
    );
    _peakSinceEmit = 0;
    _controller.add(_last);
  }

  void _addHistory(List<double> list, double value) {
    list.add(value);
    if (list.length > AppConstants.chartPoints) list.removeAt(0);
  }

  void _onError(Object error) {
    // RNF-04: sin acelerómetro la app NO se cierra.
    _sub = null;
    _available = false;
    _error = 'Acelerómetro no disponible en este dispositivo';
    if (_controller.isClosed) return;
    _last = AccelerometerReading(available: false, error: _error);
    _controller.add(_last);
  }

  /// Libera el listener del sensor (ahorro de batería).
  void stop() {
    _sub?.cancel();
    _sub = null;
    _window.clear();
    _aboveThreshold = false;
    _gravityReady = false;
  }

  /// Reinicia contadores de la sesión.
  void reset() {
    _steps = 0;
    _stepTimes.clear();
    magnitudeHistory.clear();
    rmsHistory.clear();
  }

  void dispose() {
    stop();
    _controller.close();
  }
}
