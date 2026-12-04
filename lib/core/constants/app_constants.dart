/// Constantes globales de la app.
class AppConstants {
  AppConstants._();

  // ---------------- SharedPreferences (cuenta y sesión) ----------------
  static const String kUserName = 'user_name';
  static const String kUserEmail = 'user_email';
  static const String kUserPasswordHash = 'user_password_hash';
  static const String kUserSalt = 'user_salt';
  static const String kUserHeightCm = 'user_height_cm';
  static const String kUserWeightKg = 'user_weight_kg';
  static const String kUserCreatedAt = 'user_created_at';
  static const String kFingerprintEnabled = 'fingerprint_enabled';
  static const String kFaceEnabled = 'face_enabled';
  static const String kSessionActive = 'session_active';

  // ---------------- SQLite (historial) ----------------
  static const String dbName = 'fitness_app.db';
  /// v2: se agregó la columna `calories` (migración en database_helper.dart).
  static const int dbVersion = 2;
  static const String tableWorkouts = 'workouts';
  static const String tableRoutePoints = 'route_points';

  // ---------------- Distancia estimada por pasos ----------------
  /// Longitud de paso ≈ estatura × 0.415
  static const double strideFactor = 0.415;

  /// Si no hay estatura, se usa un paso promedio de 70 cm.
  static const double defaultStrideMeters = 0.70;

  // ---------------- Sensores (valores calibrables) ----------------
  /// Gravedad estándar (m/s²).
  static const double gravity = 9.81;

  /// Filtro paso-bajo para separar la gravedad de la aceleración del cuerpo.
  static const double gravityFilterAlpha = 0.9;

  /// Ventana de análisis del acelerómetro: 100 muestras ≈ 2 s a 50 Hz.
  static const int accelWindowSamples = 100;

  /// RMS de aceleración lineal (m/s²) por debajo → DESCANSO / inactivo.
  static const double restThreshold = 0.6;

  /// RMS de aceleración lineal (m/s²) desde aquí → TROTE.
  static const double jogThreshold = 4.0;

  /// Pico de aceleración que cuenta como una zancada.
  static const double stepPeakThreshold = 1.8;

  /// Tiempo mínimo entre zancadas (evita contar dos veces el mismo pico).
  static const int minStepIntervalMs = 280;

  /// Cada cuánto se refresca la UI con datos de sensores (10 veces/seg).
  /// Los sensores leen a 50 Hz, pero la pantalla no necesita más de 10 Hz.
  static const int uiUpdateMs = 100;

  /// Puntos visibles en las gráficas en vivo (100 × 100 ms = 10 s).
  static const int chartPoints = 100;

  /// Filtro complementario giroscopio + acelerómetro (98 % giroscopio).
  static const double complementaryAlpha = 0.98;

  /// Grados acumulados alrededor del eje vertical para contar un "giro".
  static const double turnDetectDeg = 75;

  /// Velocidad angular mínima (°/s) para considerar que se está girando.
  static const double turnRateMinDeg = 25;

  // ---------------- GPS ----------------
  /// Metros mínimos de movimiento para recibir una nueva posición.
  static const int gpsDistanceFilterM = 3;

  /// Intervalo de actualización del GPS (Android).
  static const int gpsIntervalSeconds = 2;

  /// Se descartan lecturas con precisión peor a esto (señal mala).
  static const double gpsMaxAccuracyM = 25;

  /// Se descartan "saltos" imposibles (> 12 m/s ≈ 43 km/h corriendo).
  static const double gpsMaxSpeedMps = 12;

  /// Identificador para el servidor de mapas (OpenStreetMap).
  /// ⚠️ Pon aquí el applicationId/namespace de TU proyecto.
  static const String mapUserAgent = 'com.fitnes.fitness_app';

  /// Mapa de OpenStreetMap (se oscurece con darkModeTileBuilder en live_map.dart).
  static const String mapTileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const List<String> mapSubdomains = [];
  static const String mapAttribution = 'OpenStreetMap contributors';

  // ---------------- Meta diaria ----------------
  /// Meta de pasos por día (anillo de progreso del Inicio).
  static const int dailyStepGoal = 6000;

  // ---------------- Calorías (fórmula MET) ----------------
  /// kcal = MET × peso (kg) × horas. Valores del Compendium of Physical Activities.
  static const double metDescanso = 1.3; // de pie / movimiento mínimo
  static const double metCaminata = 3.5; // caminata ~5 km/h
  static const double metTrote = 7.0; // trote ~8 km/h

  static const double minWeightKg = 30;
  static const double maxWeightKg = 300;

}

/// Intensidad del movimiento (la calcula el acelerómetro en la Fase 6).
enum Intensity {
  descanso,
  caminata,
  trote;

  String get label => switch (this) {
        Intensity.descanso => 'Descanso',
        Intensity.caminata => 'Caminata',
        Intensity.trote => 'Trote',
      };

  /// Equivalente metabólico (MET) de cada intensidad.
  double get met => switch (this) {
        Intensity.descanso => AppConstants.metDescanso,
        Intensity.caminata => AppConstants.metCaminata,
        Intensity.trote => AppConstants.metTrote,
      };

  static Intensity fromName(String? name) => Intensity.values.firstWhere(
        (e) => e.name == name,
        orElse: () => Intensity.descanso,
      );
}

/// Métodos biométricos que el usuario puede activar POR SEPARADO.
enum BiometricMethod {
  fingerprint,
  face;

  String get label => switch (this) {
        BiometricMethod.fingerprint => 'Huella dactilar',
        BiometricMethod.face => 'Reconocimiento facial',
      };

  /// Clave de SharedPreferences donde se guarda si está activado.
  String get prefsKey => switch (this) {
        BiometricMethod.fingerprint => AppConstants.kFingerprintEnabled,
        BiometricMethod.face => AppConstants.kFaceEnabled,
      };
}
