import 'package:flutter/material.dart';

import 'core/lifecycle/sensor_lifecycle_mixin.dart';
import 'core/theme/app_theme.dart';
import 'screens/account/account_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/history/history_screen.dart';
import 'screens/shell/main_shell.dart';
import 'screens/splash/splash_screen.dart';
import 'screens/workout/sensors_screen.dart';
import 'screens/workout/workout_screen.dart';

/// Nombres de las rutas de navegación.
class AppRoutes {
  AppRoutes._();
  static const splash = '/';
  static const register = '/register';
  static const login = '/login';
  static const home = '/home'; // ahora abre la app con barra inferior
  static const account = '/account';
  static const sensors = '/sensors';
  static const workout = '/workout';
  static const history = '/history';
}

class FitnessApp extends StatelessWidget {
  const FitnessApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fitness App',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.dark, // diseño neón: siempre oscuro
      // Avisa a las pantallas con sensores cuando otra pantalla las tapa.
      navigatorObservers: [appRouteObserver],
      initialRoute: AppRoutes.splash,
      routes: {
        AppRoutes.splash: (_) => const SplashScreen(),
        AppRoutes.register: (_) => const RegisterScreen(),
        AppRoutes.login: (_) => const LoginScreen(),
        AppRoutes.home: (_) => const MainShell(),
        AppRoutes.account: (_) => const AccountScreen(),
        AppRoutes.sensors: (_) => const SensorsScreen(),
        AppRoutes.workout: (_) => const WorkoutScreen(),
        AppRoutes.history: (_) => const HistoryScreen(),
      },
    );
  }
}
