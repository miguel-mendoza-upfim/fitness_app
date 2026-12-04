import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/calorie_calculator.dart';
import '../data/models/workout.dart';
import '../data/repositories/workout_repository.dart';
import '../services/sensors/accelerometer_service.dart';
import '../services/sensors/gyroscope_service.dart';
import '../services/sensors/location_service.dart';
import '../services/sensors/pedometer_service.dart';

enum WorkoutStatus { idle, running, paused, saving, finished }

/// Estado del entrenamiento en curso: une los 4 sensores + GPS.
///
/// Separa dos cosas:
///   • ESTADO del entrenamiento (idle / running / paused …) → start, pause, resume.
///   • LISTENERS de sensores → attachSensors / detachSensors.
/// La pantalla (con SensorLifecycleMixin) decide cuándo conectar o liberar los
/// listeners: así se liberan al pausar, al ir a segundo plano o al salir.
class WorkoutProvider extends ChangeNotifier {
  WorkoutProvider({
    required this.userEmail,
    required this.strideMeters,
    required this.weightKg,
    required WorkoutRepository repository,
  }) : _repository = repository {
    pedometer = PedometerService(strideMeters: strideMeters);
    accelerometer = AccelerometerService();
    gyroscope = GyroscopeService(accelerometer: accelerometer);
    location = LocationService();

    _subs
      ..add(pedometer.stream.listen((_) => _notify()))
      ..add(accelerometer.stream.listen(_onAccelerometer))
      ..add(gyroscope.stream.listen((_) => _notify()))
      ..add(location.stream.listen((_) => _notify()));
  }

  final String userEmail;
  final double strideMeters;
  final double weightKg; // para calcular calorías
  final WorkoutRepository _repository;

  late final PedometerService pedometer;
  late final AccelerometerService accelerometer;
  late final GyroscopeService gyroscope;
  late final LocationService location;

  final List<StreamSubscription<dynamic>> _subs = [];
  Timer? _ticker;
  bool _disposed = false;

  WorkoutStatus _status = WorkoutStatus.idle;
  bool _autoPaused = false; // pausado por el sistema (segundo plano)
  bool _useGps = true;
  bool _usePedometer = true;
  bool _sensorsAttached = false;

  DateTime? _startTime;
  Duration _activeBefore = Duration.zero; // tiempo de tramos anteriores
  DateTime? _segmentStart; // inicio del tramo actual (null = en pausa)

  final Map<Intensity, Duration> _intensityTime = {
    for (final i in Intensity.values) i: Duration.zero,
  };
  DateTime? _lastAccelAt;

  // ------------------------------- Getters -------------------------------
  WorkoutStatus get status => _status;
  bool get isRunning => _status == WorkoutStatus.running;
  bool get isPaused => _status == WorkoutStatus.paused;
  bool get autoPaused => _autoPaused;
  bool get hasStarted => _startTime != null;
  bool get useGps => _useGps;
  bool get sensorsAttached => _sensorsAttached;

  /// Tiempo ACTIVO (sin pausas).
  Duration get elapsed {
    final running = _segmentStart == null
        ? Duration.zero
        : DateTime.now().difference(_segmentStart!);
    return _activeBefore + running;
  }

  /// ¿Los pasos vienen del acelerómetro porque no hay podómetro/permiso?
  bool get usingStepFallback =>
      !_usePedometer || !pedometer.last.available;

  int get steps => usingStepFallback
      ? accelerometer.last.detectedSteps
      : pedometer.steps;

  double get stepDistanceMeters => steps * strideMeters;
  double get gpsDistanceMeters => location.distanceMeters;

  /// La mejor distancia disponible: GPS si hay ruta; si no, la de los pasos.
  double get bestDistanceMeters =>
      _useGps && location.route.length >= 2 ? gpsDistanceMeters : stepDistanceMeters;

  /// Ritmo de zancada (pasos/min).
  double get cadenceSpm => usingStepFallback
      ? accelerometer.last.cadenceSpm
      : pedometer.last.cadenceSpm;

  Map<Intensity, Duration> get intensityTime => Map.unmodifiable(_intensityTime);

  /// Calorías quemadas hasta ahora (MET × peso × horas, por intensidad).
  double get calories => CalorieCalculator.fromIntensityTimes(
        weightKg: weightKg,
        times: _intensityTime,
      );

  Intensity get predominantIntensity {
    var best = Intensity.descanso;
    var bestTime = Duration.zero;
    _intensityTime.forEach((i, d) {
      if (d > bestTime) {
        best = i;
        bestTime = d;
      }
    });
    return best;
  }

  // ---------------------------- Control ----------------------------
  void start({required bool useGps, required bool usePedometer}) {
    if (_status != WorkoutStatus.idle) return;
    _useGps = useGps;
    _usePedometer = usePedometer;

    pedometer.reset();
    accelerometer.reset();
    gyroscope.reset();
    location.reset();
    _intensityTime.updateAll((_, __) => Duration.zero);

    _startTime = DateTime.now();
    _activeBefore = Duration.zero;
    _segmentStart = DateTime.now();
    _status = WorkoutStatus.running;
    _startTicker();
    _notify();
  }

  /// [auto] = true cuando la pausa la provoca el sistema (segundo plano).
  void pause({bool auto = false}) {
    if (_status != WorkoutStatus.running) return;
    _activeBefore += DateTime.now().difference(_segmentStart!);
    _segmentStart = null;
    _status = WorkoutStatus.paused;
    _autoPaused = auto;
    _lastAccelAt = null;
    _ticker?.cancel();
    _notify();
  }

  void resume() {
    if (_status != WorkoutStatus.paused) return;
    _segmentStart = DateTime.now();
    _status = WorkoutStatus.running;
    _autoPaused = false;
    _startTicker();
    _notify();
  }

  void _startTicker() {
    _ticker?.cancel();
    // Refresca el cronómetro cada segundo.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _notify());
  }

  // ------------------------- Listeners de sensores -------------------------
  void attachSensors() {
    if (_sensorsAttached) return;
    _sensorsAttached = true;
    accelerometer.start();
    gyroscope.start();
    if (_usePedometer) pedometer.start();
    if (_useGps) location.start();
  }

  void detachSensors() {
    if (!_sensorsAttached) return;
    _sensorsAttached = false;
    pedometer.stop();
    accelerometer.stop();
    gyroscope.stop();
    location.stop();
  }

  void _onAccelerometer(AccelerometerReading r) {
    // Acumula cuánto tiempo pasa en cada intensidad (solo corriendo).
    if (_status == WorkoutStatus.running) {
      final now = DateTime.now();
      if (_lastAccelAt != null) {
        var dt = now.difference(_lastAccelAt!);
        if (dt > const Duration(seconds: 1)) dt = const Duration(seconds: 1);
        _intensityTime[r.intensity] = _intensityTime[r.intensity]! + dt;
      }
      _lastAccelAt = now;
    }
    _notify();
  }

  // ---------------------------- Terminar ----------------------------
  /// Guarda en SQLite (RF-06). Devuelve el id del entrenamiento.
  Future<int> finishAndSave() async {
    if (_status == WorkoutStatus.running) pause();
    detachSensors();
    _ticker?.cancel();
    _status = WorkoutStatus.saving;
    _notify();

    final workout = Workout(
      userEmail: userEmail,
      startTime: _startTime ?? DateTime.now(),
      endTime: DateTime.now(),
      duration: _activeBefore,
      steps: steps,
      stepDistanceMeters: stepDistanceMeters,
      gpsDistanceMeters: location.route.length >= 2 ? gpsDistanceMeters : 0,
      predominantIntensity: predominantIntensity,
      calories: calories,
      route: List.of(location.route),
    );

    try {
      final id = await _repository.insertWorkout(workout);
      _cancelSubscriptions(); // ya no llegan más lecturas a la pantalla
      _status = WorkoutStatus.finished;
      _notify();
      return id;
    } catch (_) {
      _status = WorkoutStatus.paused; // permite reintentar
      _notify();
      rethrow;
    }
  }

  /// Salir sin guardar.
  void discard() {
    detachSensors();
    _cancelSubscriptions();
    _ticker?.cancel();
    _status = WorkoutStatus.finished;
    _notify();
  }

  void _cancelSubscriptions() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    pedometer.dispose();
    accelerometer.dispose();
    gyroscope.dispose();
    location.dispose();
    super.dispose();
  }
}
