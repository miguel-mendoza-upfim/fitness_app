import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/constants/app_constants.dart';

/// Abre (o crea) la base de datos SQLite del historial.
/// Patrón Singleton: una sola conexión para toda la app.
class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  Database? _db;

  Future<Database> get database async {
    return _db ??= await _open();
  }

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), AppConstants.dbName);
    return openDatabase(
      path,
      version: AppConstants.dbVersion,
      // Activa las llaves foráneas (para borrar en cascada los puntos GPS).
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE ${AppConstants.tableWorkouts} (
        id               INTEGER PRIMARY KEY AUTOINCREMENT,
        user_email       TEXT    NOT NULL,
        start_time       INTEGER NOT NULL,
        end_time         INTEGER NOT NULL,
        duration_seconds INTEGER NOT NULL,
        steps            INTEGER NOT NULL,
        step_distance_m  REAL    NOT NULL,
        gps_distance_m   REAL    NOT NULL,
        intensity        TEXT    NOT NULL,
        calories         REAL    NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE ${AppConstants.tableRoutePoints} (
        id         INTEGER PRIMARY KEY AUTOINCREMENT,
        workout_id INTEGER NOT NULL,
        latitude   REAL    NOT NULL,
        longitude  REAL    NOT NULL,
        timestamp  INTEGER NOT NULL,
        FOREIGN KEY (workout_id)
          REFERENCES ${AppConstants.tableWorkouts}(id)
          ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_route_workout ON ${AppConstants.tableRoutePoints}(workout_id)',
    );
  }

  /// Migraciones: actualiza la BD de quien ya tenía la app instalada
  /// SIN borrar sus entrenamientos.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute(
        'ALTER TABLE ${AppConstants.tableWorkouts} '
        'ADD COLUMN calories REAL NOT NULL DEFAULT 0',
      );
    }
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
