import 'dart:async';

import 'package:pedometer/pedometer.dart';

/// Lectura del podómetro para la sesión actual.
class PedometerReading {
  final int steps; // pasos de ESTA sesión
  final double distanceMeters; // pasos × zancada
  final double cadenceSpm; // ritmo: pasos por minuto
  final bool available;
  final String? error;

  const PedometerReading({
    this.steps = 0,
    this.distanceMeters = 0,
    this.cadenceSpm = 0,
    this.available = true,
    this.error,
  });
}

/// RF-02: Podómetro (sensor STEP_COUNTER del sistema).
///
/// El sensor entrega los pasos acumulados DESDE QUE SE ENCENDIÓ EL TELÉFONO,
/// así que guardamos una "línea base" al iniciar y restamos.
/// Al pausar (stop) se acumulan los pasos y al reanudar se toma una nueva base,
/// así los pasos dados con la app en pausa NO se cuentan.
class PedometerService {
  PedometerService({required this.strideMeters});

  final double strideMeters;

  final _controller = StreamController<PedometerReading>.broadcast();
  StreamSubscription<StepCount>? _sub;
  Timer? _cadenceTimer;

  int? _baseline; // valor del sensor al iniciar/reanudar
  int _accumulated = 0; // pasos de tramos anteriores (antes de pausas)
  int _sinceResume = 0; // pasos desde el último inicio/reanudación
  bool _available = true;
  String? _error;

  /// Muestras (hora, pasos) de los últimos segundos para calcular el ritmo.
  final List<(DateTime, int)> _samples = [];
  static const _cadenceWindow = Duration(seconds: 15);

  PedometerReading _last = const PedometerReading();

  Stream<PedometerReading> get stream => _controller.stream;
  PedometerReading get last => _last;
  bool get isListening => _sub != null;
  int get steps => _accumulated + _sinceResume;

  void start() {
    if (_sub != null) return;
    _baseline = null;
    _sinceResume = 0;
    try {
      _sub = Pedometer.stepCountStream.listen(
        _onStep,
        onError: _onError,
        cancelOnError: false,
      );
      // Recalcula el ritmo cada segundo (para que baje a 0 al detenerse).
      _cadenceTimer =
          Timer.periodic(const Duration(seconds: 1), (_) => _emit());
    } catch (e) {
      _onError(e);
    }
  }

  void _onStep(StepCount event) {
    final raw = event.steps;
    if (_baseline == null) {
      _baseline = raw;
    } else if (raw < _baseline!) {
      // El teléfono se reinició: el contador volvió a 0.
      _accumulated += _sinceResume;
      _baseline = raw;
    }
    _sinceResume = raw - _baseline!;
    _available = true;
    _error = null;
    _samples.add((DateTime.now(), steps));
    _emit();
  }

  void _onError(Object error) {
    // RNF-04: sin podómetro la app NO se cierra; solo se marca como no disponible.
    _available = false;
    _error = 'Podómetro no disponible en este dispositivo';
    _emit();
  }

  double _cadence() {
    final now = DateTime.now();
    _samples.removeWhere((s) => now.difference(s.$1) > _cadenceWindow);
    if (_samples.length < 2) return 0;
    final seconds = now.difference(_samples.first.$1).inMilliseconds / 1000;
    if (seconds < 3) return 0;
    final delta = _samples.last.$2 - _samples.first.$2;
    return delta / seconds * 60;
  }

  void _emit() {
    if (_controller.isClosed) return;
    _last = PedometerReading(
      steps: steps,
      distanceMeters: steps * strideMeters,
      cadenceSpm: _cadence(),
      available: _available,
      error: _error,
    );
    _controller.add(_last);
  }

  /// Pausa: libera el listener del sensor (ahorro de batería).
  void stop() {
    _sub?.cancel();
    _sub = null;
    _cadenceTimer?.cancel();
    _cadenceTimer = null;
    _accumulated += _sinceResume;
    _sinceResume = 0;
    _baseline = null;
    _samples.clear();
    _emit();
  }

  /// Pone el conteo de la sesión en 0.
  void reset() {
    _accumulated = 0;
    _sinceResume = 0;
    _baseline = null;
    _samples.clear();
    _emit();
  }

  void dispose() {
    stop();
    _controller.close();
  }
}
