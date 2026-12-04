import '../../core/constants/app_constants.dart';
import 'route_point.dart';

/// Un entrenamiento guardado en el historial.
class Workout {
  final int? id;
  final String userEmail;
  final DateTime startTime;
  final DateTime endTime;
  final Duration duration; // tiempo activo (sin pausas)
  final int steps;
  final double stepDistanceMeters; // estimada con podómetro (pasos × zancada)
  final double gpsDistanceMeters; // medida con la ruta GPS
  final Intensity predominantIntensity;
  final double calories; // kcal (0 = entrenamiento anterior, sin dato)
  final List<RoutePoint> route; // vacía cuando se lista el historial

  const Workout({
    this.id,
    required this.userEmail,
    required this.startTime,
    required this.endTime,
    required this.duration,
    required this.steps,
    required this.stepDistanceMeters,
    required this.gpsDistanceMeters,
    required this.predominantIntensity,
    this.calories = 0,
    this.route = const [],
  });

  /// Distancia a mostrar: GPS si hay ruta suficiente; si no, la del podómetro.
  double get bestDistanceMeters =>
      gpsDistanceMeters > 0 ? gpsDistanceMeters : stepDistanceMeters;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'user_email': userEmail,
        'start_time': startTime.millisecondsSinceEpoch,
        'end_time': endTime.millisecondsSinceEpoch,
        'duration_seconds': duration.inSeconds,
        'steps': steps,
        'step_distance_m': stepDistanceMeters,
        'gps_distance_m': gpsDistanceMeters,
        'intensity': predominantIntensity.name,
        'calories': calories,
      };

  factory Workout.fromMap(
    Map<String, Object?> map, {
    List<RoutePoint> route = const [],
  }) {
    return Workout(
      id: map['id'] as int?,
      userEmail: map['user_email'] as String,
      startTime: DateTime.fromMillisecondsSinceEpoch(map['start_time'] as int),
      endTime: DateTime.fromMillisecondsSinceEpoch(map['end_time'] as int),
      duration: Duration(seconds: map['duration_seconds'] as int),
      steps: map['steps'] as int,
      stepDistanceMeters: (map['step_distance_m'] as num).toDouble(),
      gpsDistanceMeters: (map['gps_distance_m'] as num).toDouble(),
      predominantIntensity: Intensity.fromName(map['intensity'] as String?),
      calories: (map['calories'] as num?)?.toDouble() ?? 0,
      route: route,
    );
  }

  Workout copyWith({int? id, List<RoutePoint>? route}) => Workout(
        id: id ?? this.id,
        userEmail: userEmail,
        startTime: startTime,
        endTime: endTime,
        duration: duration,
        steps: steps,
        stepDistanceMeters: stepDistanceMeters,
        gpsDistanceMeters: gpsDistanceMeters,
        predominantIntensity: predominantIntensity,
        calories: calories,
        route: route ?? this.route,
      );
}
