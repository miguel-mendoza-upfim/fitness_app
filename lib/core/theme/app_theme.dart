import 'package:flutter/material.dart';

import '../constants/app_constants.dart';

/// Tema OSCURO NEÓN.
/// Todos los colores de la app salen de aquí: cambiar uno lo cambia en todas partes.
class AppTheme {
  AppTheme._();

  // ---------------- Paleta base ----------------
  static const Color background = Color(0xFF0A0C10); // casi negro
  static const Color surface = Color(0xFF14171D); // tarjetas
  static const Color surfaceHigh = Color(0xFF1C2028); // campos, chips, diálogos
  static const Color outline = Color(0xFF2A303A); // bordes sutiles
  static const Color textSecondary = Color(0xFF9AA3B2);

  // ---------------- Neón ----------------
  static const Color neonLime = Color(0xFFC6FF00); // color de marca
  static const Color neonCyan = Color(0xFF00E5FF);
  static const Color neonPink = Color(0xFFFF3D8B);
  static const Color neonOrange = Color(0xFFFF9100);
  static const Color neonPurple = Color(0xFFB388FF);

  /// Compatibilidad con el código anterior.
  static const Color seed = neonLime;

  // ---------------- Semánticos ----------------
  static const Color success = Color(0xFF00E676);
  static const Color error = Color(0xFFFF5252);
  static const Color warning = Color(0xFFFFB300);

  /// Degradado de marca (botones principales, anillos).
  static const LinearGradient brandGradient = LinearGradient(
    colors: [neonLime, Color(0xFF64FFDA)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Resplandor neón reutilizable.
  static List<BoxShadow> glow(Color color, {double strength = 0.45}) => [
        BoxShadow(
          color: color.withValues(alpha: strength),
          blurRadius: 24,
          spreadRadius: -4,
        ),
      ];

  // ---------------- Intensidad ----------------
  static Color intensityColor(Intensity i) => switch (i) {
        Intensity.descanso => const Color(0xFF8A94A6),
        Intensity.caminata => neonCyan,
        Intensity.trote => neonOrange,
      };

  static IconData intensityIcon(Intensity i) => switch (i) {
        Intensity.descanso => Icons.self_improvement_rounded,
        Intensity.caminata => Icons.directions_walk_rounded,
        Intensity.trote => Icons.directions_run_rounded,
      };

  // ---------------- ThemeData ----------------
  /// La app es solo oscura; `light` se deja por compatibilidad.
  static ThemeData get light => dark;
  static ThemeData get dark => _build();

  static ThemeData _build() {
    const scheme = ColorScheme.dark(
      primary: neonLime,
      onPrimary: Colors.black,
      primaryContainer: Color(0xFF2B3A00),
      onPrimaryContainer: neonLime,
      secondary: neonCyan,
      onSecondary: Colors.black,
      tertiary: neonPink,
      onTertiary: Colors.black,
      error: error,
      onError: Colors.black,
      surface: surface,
      onSurface: Colors.white,
      onSurfaceVariant: textSecondary,
      surfaceContainerHighest: surfaceHigh,
      outline: outline,
      outlineVariant: Color(0xFF232830),
    );

    final radius = BorderRadius.circular(18);
    final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
    final text = base.textTheme.apply(
      bodyColor: Colors.white,
      displayColor: Colors.white,
    );

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      canvasColor: background,
      splashFactory: InkSparkle.splashFactory,

      // Transiciones entre pantallas (fade + deslizamiento + escala).
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: NeonPageTransitionsBuilder(),
        TargetPlatform.iOS: NeonPageTransitionsBuilder(),
      }),

      textTheme: text.copyWith(
        displayMedium: text.displayMedium
            ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -1),
        displaySmall: text.displaySmall
            ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
        headlineMedium: text.headlineMedium
            ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      ),

      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(
            fontWeight: FontWeight.w800, letterSpacing: -0.3, fontSize: 24),
      ),

      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: outline),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceHigh,
        prefixIconColor: textSecondary,
        suffixIconColor: textSecondary,
        labelStyle: const TextStyle(color: textSecondary),
        floatingLabelStyle: const TextStyle(color: neonLime),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
            borderRadius: radius, borderSide: const BorderSide(color: outline)),
        focusedBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: const BorderSide(color: neonLime, width: 1.6)),
        errorBorder: OutlineInputBorder(
            borderRadius: radius, borderSide: const BorderSide(color: error)),
        focusedErrorBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: const BorderSide(color: error, width: 1.6)),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: neonLime,
          foregroundColor: Colors.black,
          disabledBackgroundColor: surfaceHigh,
          minimumSize: const Size.fromHeight(58),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(
              fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 0.4),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(58),
          side: const BorderSide(color: outline, width: 1.4),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: neonLime,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: Colors.white),
      ),

      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: neonLime,
        foregroundColor: Colors.black,
        elevation: 0,
        shape: CircleBorder(),
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? Colors.black : textSecondary),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? neonLime : surfaceHigh),
        trackOutlineColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? neonLime : outline),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceHigh,
        side: const BorderSide(color: outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        labelStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceHigh,
        surfaceTintColor: Colors.transparent,
        iconColor: neonLime,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: surfaceHigh,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      listTileTheme: const ListTileThemeData(iconColor: neonLime),
      dividerTheme: const DividerThemeData(color: outline, thickness: 1),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: neonLime,
        linearTrackColor: surfaceHigh,
        circularTrackColor: surfaceHigh,
      ),
    );
  }
}

/// Transición entre pantallas: la nueva entra con fade + sube un poco,
/// la anterior se aleja (escala 96 %) y se oscurece.
class NeonPageTransitionsBuilder extends PageTransitionsBuilder {
  const NeonPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final inCurve = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final outCurve =
        CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeOutCubic);

    return FadeTransition(
      opacity: inCurve,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.05), end: Offset.zero)
            .animate(inCurve),
        child: ScaleTransition(
          scale: Tween(begin: 1.0, end: 0.96).animate(outCurve),
          child: FadeTransition(
            opacity: Tween(begin: 1.0, end: 0.5).animate(outCurve),
            child: child,
          ),
        ),
      ),
    );
  }
}
