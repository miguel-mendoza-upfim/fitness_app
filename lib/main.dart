import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'data/local/prefs_storage.dart';
import 'data/repositories/account_repository.dart';
import 'data/repositories/workout_repository.dart';
import 'providers/session_provider.dart';
import 'services/biometric_service.dart';
import 'services/permission_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Solo vertical: así el giroscopio/acelerómetro no se confunden al rotar la UI.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  // ---- Capa de datos ----
  final storage = await PrefsStorage.create();
  final accountRepository = AccountRepository(storage);
  final workoutRepository = WorkoutRepository();

  // Por seguridad, cada vez que se abre la app se pide iniciar sesión
  // (con contraseña o con huella si el usuario la activó).
  await accountRepository.endSession();

  runApp(
    MultiProvider(
      providers: [
        Provider<WorkoutRepository>.value(value: workoutRepository),
        Provider<PermissionService>(create: (_) => PermissionService()),
        ChangeNotifierProvider(
          create: (_) => SessionProvider(
            accounts: accountRepository,
            workouts: workoutRepository,
            biometric: BiometricService(),
          ),
        ),
      ],
      child: const FitnessApp(),
    ),
  );
}
