import 'package:flutter/foundation.dart';

import '../../core/constants/app_constants.dart';
import '../local/database_helper.dart';
import '../models/route_point.dart';
import '../models/workout.dart';

/// Guardar y consultar el historial de entrenamientos (SQLite).
class WorkoutRepository {
  WorkoutRepository([DatabaseHelper? helper])
      : _helper = helper ?? DatabaseHelper.instance;

  final DatabaseHelper _helper;

  /// Cambia cada vez que se guarda un entrenamiento nuevo.
  /// La barra principal lo escucha para recargar Inicio/Historial.
  static final ValueNotifier<int> changes = ValueNotifier(0);

  /// Guarda el entrenamiento y TODOS sus puntos GPS en una sola transacción
  /// (o se guarda todo, o no se guarda nada). Devuelve el id generado.
  Future<int> insertWorkout(Workout workout) async {
    final db = await _helper.database;
    final id = await db.transaction((txn) async {
      final id = await txn.insert(AppConstants.tableWorkouts, workout.toMap());

      if (workout.route.isNotEmpty) {
        final batch = txn.batch();
        for (final p in workout.route) {
          batch.insert(AppConstants.tableRoutePoints, p.toMap(id));
        }
        await batch.commit(noResult: true);
      }
      return id;
    });
    changes.value++;
    return id;
  }

  /// Lista del historial (más reciente primero). NO carga las rutas
  /// para que la lista sea ligera.
  Future<List<Workout>> getWorkouts(String userEmail) async {
    final db = await _helper.database;
    final rows = await db.query(
      AppConstants.tableWorkouts,
      where: 'user_email = ?',
      whereArgs: [userEmail],
      orderBy: 'start_time DESC',
    );
    return rows.map(Workout.fromMap).toList();
  }

  /// Los entrenamientos más recientes CON su ruta (para las tarjetas del Inicio).
  /// Las rutas se reducen a [maxPoints] puntos: solo se usan para dibujarlas.
  Future<List<Workout>> getRecentWithRoutes(
    String userEmail, {
    int limit = 10,
    int maxPoints = 80,
  }) async {
    final db = await _helper.database;
    final rows = await db.query(
      AppConstants.tableWorkouts,
      where: 'user_email = ?',
      whereArgs: [userEmail],
      orderBy: 'start_time DESC',
      limit: limit,
    );
    final result = <Workout>[];
    for (final row in rows) {
      final points = await db.query(
        AppConstants.tableRoutePoints,
        columns: ['latitude', 'longitude', 'timestamp'],
        where: 'workout_id = ?',
        whereArgs: [row['id']],
        orderBy: 'timestamp ASC',
      );
      final step = points.length <= maxPoints ? 1 : (points.length / maxPoints).ceil();
      final route = <RoutePoint>[
        for (var i = 0; i < points.length; i += step) RoutePoint.fromMap(points[i]),
        if (points.isNotEmpty && (points.length - 1) % step != 0)
          RoutePoint.fromMap(points.last),
      ];
      result.add(Workout.fromMap(row, route: route));
    }
    return result;
  }

  /// Un entrenamiento con su ruta completa (para la pantalla de detalle).
  Future<Workout?> getWorkoutWithRoute(int id) async {
    final db = await _helper.database;
    final rows = await db.query(
      AppConstants.tableWorkouts,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final points = await db.query(
      AppConstants.tableRoutePoints,
      where: 'workout_id = ?',
      whereArgs: [id],
      orderBy: 'timestamp ASC',
    );
    return Workout.fromMap(
      rows.first,
      route: points.map(RoutePoint.fromMap).toList(),
    );
  }

  Future<void> deleteWorkout(int id) async {
    final db = await _helper.database;
    // Los puntos se borran solos por ON DELETE CASCADE.
    await db.delete(AppConstants.tableWorkouts,
        where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteAllForUser(String userEmail) async {
    final db = await _helper.database;
    await db.delete(AppConstants.tableWorkouts,
        where: 'user_email = ?', whereArgs: [userEmail]);
  }

  /// Estadísticas acumuladas (RF-06): para el dashboard e historial.
  Future<WorkoutTotals> getTotals(String userEmail) async {
    final db = await _helper.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) AS total, '
      'COALESCE(SUM(steps), 0) AS steps, '
      'COALESCE(SUM(duration_seconds), 0) AS seconds, '
      'COALESCE(SUM(CASE WHEN gps_distance_m > 0 '
      'THEN gps_distance_m ELSE step_distance_m END), 0) AS meters, '
      'COALESCE(SUM(calories), 0) AS kcal '
      'FROM ${AppConstants.tableWorkouts} WHERE user_email = ?',
      [userEmail],
    );
    final row = result.first;
    return WorkoutTotals(
      workouts: (row['total'] as num?)?.toInt() ?? 0,
      steps: (row['steps'] as num?)?.toInt() ?? 0,
      duration: Duration(seconds: (row['seconds'] as num?)?.toInt() ?? 0),
      distanceMeters: (row['meters'] as num?)?.toDouble() ?? 0,
      calories: (row['kcal'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// Totales acumulados de todos los entrenamientos.
class WorkoutTotals {
  final int workouts;
  final int steps;
  final Duration duration;
  final double distanceMeters;
  final double calories;

  const WorkoutTotals({
    required this.workouts,
    required this.steps,
    required this.duration,
    required this.distanceMeters,
    this.calories = 0,
  });
}
