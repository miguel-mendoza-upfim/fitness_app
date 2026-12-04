import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/lifecycle/sensor_lifecycle_mixin.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/calorie_calculator.dart';
import '../../core/utils/formatters.dart';
import '../../data/repositories/workout_repository.dart';
import '../../providers/session_provider.dart';
import '../../providers/workout_provider.dart';
import '../../services/permission_service.dart';
import '../../widgets/app_snackbar.dart';
import '../../widgets/permission_dialog.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/hero_route.dart';
import '../../app.dart';
import '../history/workout_detail_screen.dart';
import 'widgets/live_map.dart';
import 'widgets/sensor_panel.dart';

/// Flujo completo: abre el entrenamiento y, si se guardó, muestra la alerta
/// y el detalle. Se guardan NavigatorState y ScaffoldMessengerState ANTES de
/// navegar para no usar un `context` de una pantalla que ya se cerró.
Future<void> startWorkoutFlow(BuildContext context) async {
  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final repository = context.read<WorkoutRepository>();

  final result = await navigator.pushNamed(AppRoutes.workout);
  if (result is! int) return; // se descartó o se salió sin guardar

  showAppSnackBarOn(messenger, 'Entrenamiento guardado en tu historial');
  // Espera a que termine la transición de regreso antes de abrir el detalle.
  await Future.delayed(const Duration(milliseconds: 400));
  final saved = await repository.getWorkoutWithRoute(result);
  if (saved == null) return;
  await navigator.push(HeroDetailRoute<bool>(
    builder: (_) => WorkoutDetailScreen(workoutId: result, preview: saved),
  ));
}

/// Pantalla de entrenamiento (dashboard en tiempo real).
/// Crea su propio WorkoutProvider: al salir, todo se libera.
class WorkoutScreen extends StatelessWidget {
  const WorkoutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.read<SessionProvider>().user!;
    return ChangeNotifierProvider(
      create: (ctx) => WorkoutProvider(
        userEmail: user.email,
        strideMeters: user.strideMeters,
        weightKg: user.weightKg,
        repository: ctx.read<WorkoutRepository>(),
      ),
      child: const _WorkoutView(),
    );
  }
}

class _WorkoutView extends StatefulWidget {
  const _WorkoutView();

  @override
  State<_WorkoutView> createState() => _WorkoutViewState();
}

class _WorkoutViewState extends State<_WorkoutView>
    with SensorLifecycleMixin<_WorkoutView> {
  late final WorkoutProvider _workout;
  bool _disposing = false;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _workout = context.read<WorkoutProvider>();
    // Cada cambio de estado (iniciar/pausar/reanudar) re-evalúa los sensores.
    _workout.addListener(updateSensorState);
  }

  // ---------------- SensorLifecycleMixin (RNF-01) ----------------
  /// Los sensores solo escuchan mientras se entrena
  /// (o si el sistema pausó y estamos regresando).
  @override
  bool get wantsSensors =>
      _workout.isRunning || (_workout.isPaused && _workout.autoPaused);

  @override
  void onStartSensors() {
    _workout.attachSensors();
    if (_workout.autoPaused) {
      _workout.resume();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          showAppSnackBar(context,
              'Entrenamiento reanudado. El tiempo en segundo plano no se contó.');
        }
      });
    }
  }

  @override
  void onStopSensors() {
    _workout.detachSensors();
    // App a segundo plano con el entrenamiento corriendo → pausa automática.
    if (!_disposing && _workout.isRunning) _workout.pause(auto: true);
  }

  @override
  void dispose() {
    _disposing = true;
    _workout.removeListener(updateSensorState);
    super.dispose();
  }

  // ---------------- Acciones ----------------
  Future<void> _start() async {
    if (_starting) return;
    setState(() => _starting = true);

    // RNF-02: permisos con diálogos informativos ANTES de activar sensores.
    final activity = await ensurePermission(context, AppPermission.activity);
    if (!mounted) return;
    var gps = await ensurePermission(context, AppPermission.location);
    if (!mounted) return;
    if (gps) gps = await ensureGpsEnabled(context);
    if (!mounted) return;

    if (!gps) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.location_off, size: 40),
          title: const Text('Entrenar sin GPS'),
          content: const Text(
              'Sin GPS no se dibujará la ruta en el mapa. La distancia se '
              'estimará con tus pasos. ¿Deseas iniciar de todos modos?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Iniciar'),
            ),
          ],
        ),
      );
      if (go != true || !mounted) {
        setState(() => _starting = false);
        return;
      }
    }

    _workout.start(useGps: gps, usePedometer: activity);
    setState(() => _starting = false);
  }

  Future<void> _finish() async {
    final wasRunning = _workout.isRunning;
    if (wasRunning) _workout.pause();

    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.flag, size: 40),
        title: const Text('Terminar entrenamiento'),
        content: Text(
          'Duración: ${Formatters.duration(_workout.elapsed)}\n'
          'Pasos: ${_workout.steps}\n'
          'Distancia: ${Formatters.distance(_workout.bestDistanceMeters)}\n'
          'Calorías: ${CalorieCalculator.format(_workout.calories)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'discard'),
            style: TextButton.styleFrom(
                foregroundColor: Theme.of(ctx).colorScheme.error),
            child: const Text('Descartar'),
          ),
          TextButton(
              onPressed: () => Navigator.pop(ctx, 'continue'),
              child: const Text('Seguir')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(ctx, 'save'),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (!mounted) return;

    switch (choice) {
      case 'save':
        try {
          final id = await _workout.finishAndSave();
          if (!mounted) return;
          // Solo se cierra y devuelve el id. Quien abrió el entrenamiento
          // (startWorkoutFlow) muestra la alerta y el detalle con calma.
          Navigator.of(context).pop(id);
        } catch (_) {
          if (!mounted) return;
          showAppSnackBar(context, 'No se pudo guardar. Inténtalo de nuevo.',
              success: false);
        }
      case 'discard':
        _workout.discard();
        Navigator.of(context).pop(false);
      default:
        if (wasRunning) _workout.resume();
    }
  }

  // ---------------- UI ----------------
  @override
  Widget build(BuildContext context) {
    final w = context.watch<WorkoutProvider>();
    final canLeave = w.status == WorkoutStatus.idle ||
        w.status == WorkoutStatus.finished;

    return PopScope(
      canPop: canLeave,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish(); // botón atrás con entrenamiento activo
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Entrenamiento'),
          actions: [
            _StatusChip(status: w.status),
            const SizedBox(width: 12),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            _TimerHeader(workout: w),
            const SizedBox(height: 12),
            _LiveStats(workout: w),
            const SizedBox(height: 12),
            if (!w.hasStarted)
              const _IdleHint()
            else ...[
              _MapSection(workout: w),
              const SizedBox(height: 12),
              _IntensityBreakdown(times: w.intensityTime),
              const SizedBox(height: 12),
              AccelerometerPanel(
                reading: w.accelerometer.last,
                magnitudeHistory: w.accelerometer.magnitudeHistory,
                rmsHistory: w.accelerometer.rmsHistory,
              ),
              const SizedBox(height: 12),
              GyroscopePanel(
                reading: w.gyroscope.last,
                speedHistory: w.gyroscope.speedHistory,
              ),
            ],
          ],
        ),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: AppTheme.outline)),
          ),
          child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: _Controls(
              status: w.status,
              starting: _starting,
              onStart: _start,
              onPause: () => w.pause(),
              onResume: () => w.resume(),
              onFinish: _finish,
            ),
          ),
        ),
        ),
      ),
    );
  }
}

// ============================================================================
//  Widgets de la pantalla
// ============================================================================

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final WorkoutStatus status;

  @override
  Widget build(BuildContext context) {
    final (text, color) = switch (status) {
      WorkoutStatus.idle => ('Listo', AppTheme.textSecondary),
      WorkoutStatus.running => ('En curso', AppTheme.success),
      WorkoutStatus.paused => ('En pausa', AppTheme.warning),
      WorkoutStatus.saving => ('Guardando…', AppTheme.neonCyan),
      WorkoutStatus.finished => ('Terminado', AppTheme.textSecondary),
    };
    return Chip(
      visualDensity: VisualDensity.compact,
      avatar: Icon(Icons.circle, size: 12, color: color),
      label: Text(text),
    );
  }
}

class _TimerHeader extends StatelessWidget {
  const _TimerHeader({required this.workout});
  final WorkoutProvider workout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reading = workout.accelerometer.last;
    final running = workout.isRunning;
    final color = running
        ? AppTheme.intensityColor(reading.intensity)
        : AppTheme.textSecondary;
    // El anillo da una vuelta por minuto.
    final secondsFraction = (workout.elapsed.inSeconds % 60) / 60;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppTheme.outline),
        gradient: RadialGradient(
          colors: [color.withValues(alpha: 0.18), AppTheme.surface],
          radius: 1.1,
        ),
      ),
      child: Column(
        children: [
          SizedBox(
            width: 220,
            height: 220,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: secondsFraction),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, __) => CircularProgressIndicator(
                      value: workout.hasStarted ? v : 0,
                      strokeWidth: 10,
                      strokeCap: StrokeCap.round,
                      color: color,
                      backgroundColor: AppTheme.surfaceHigh,
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _LiveDot(active: running),
                    const SizedBox(height: 6),
                    Text(
                      Formatters.duration(workout.elapsed),
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      workout.isPaused
                          ? 'EN PAUSA'
                          : running
                              ? 'TIEMPO ACTIVO'
                              : 'LISTO',
                      style: theme.textTheme.labelMedium?.copyWith(
                          color: AppTheme.textSecondary, letterSpacing: 2),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: running
                ? Container(
                    key: ValueKey(reading.intensity),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: color.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(AppTheme.intensityIcon(reading.intensity),
                            color: color, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          '${reading.intensity.label.toUpperCase()} · '
                          '${reading.isActive ? 'ACTIVO' : 'INACTIVO'}',
                          style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1),
                        ),
                      ],
                    ),
                  )
                : const SizedBox(height: 38),
          ),
        ],
      ),
    );
  }
}

/// Punto "EN VIVO" que late mientras se entrena.
class _LiveDot extends StatefulWidget {
  const _LiveDot({required this.active});
  final bool active;

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return const SizedBox(height: 18);
    return FadeTransition(
      opacity: Tween(begin: 0.35, end: 1.0).animate(_c),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: AppTheme.neonPink,
              shape: BoxShape.circle,
              boxShadow: AppTheme.glow(AppTheme.neonPink, strength: 0.8),
            ),
          ),
          const SizedBox(width: 6),
          const Text('EN VIVO',
              style: TextStyle(
                  color: AppTheme.neonPink,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2)),
        ],
      ),
    );
  }
}

class _LiveStats extends StatelessWidget {
  const _LiveStats({required this.workout});
  final WorkoutProvider workout;

  @override
  Widget build(BuildContext context) {
    final w = workout;
    return GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 150,
      ),
      children: [
        StatCard(
          icon: Icons.directions_walk,
          label: w.usingStepFallback && w.hasStarted
              ? 'Pasos (acelerómetro)'
              : 'Pasos',
          value: '${w.steps}',
        ),
        StatCard(
          icon: Icons.route,
          label: w.useGps && w.location.route.length >= 2
              ? 'Distancia (GPS)'
              : 'Distancia (pasos)',
          value: Formatters.distance(w.bestDistanceMeters),
          color: AppTheme.neonCyan,
        ),
        StatCard(
          icon: Icons.speed,
          label: 'Velocidad',
          value: w.useGps
              ? Formatters.speed(w.location.last.speedMps)
              : '—',
          color: AppTheme.neonOrange,
        ),
        StatCard(
          icon: Icons.directions_run,
          label: 'Ritmo (pasos/min)',
          value: w.cadenceSpm.toStringAsFixed(0),
          color: AppTheme.neonPurple,
        ),
        StatCard(
          icon: Icons.local_fire_department_rounded,
          label: w.weightKg > 0 ? 'Calorías' : 'Calorías (falta peso)',
          value: w.weightKg > 0 ? '${w.calories.round()} kcal' : '—',
          color: AppTheme.neonPink,
        ),
        StatCard(
          icon: Icons.av_timer_rounded,
          label: 'Ritmo (min/km)',
          value: w.useGps ? Formatters.pace(w.location.last.avgSpeedMps) : '—',
          color: AppTheme.neonLime,
        ),
      ],
    );
  }
}

class _IdleHint extends StatelessWidget {
  const _IdleHint();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(Icons.directions_run, size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: 12),
            Text('¿Listo para empezar?',
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
              'Al iniciar se activarán el podómetro, el acelerómetro, el '
              'giroscopio y el GPS. Se pausan solos si sales de la app '
              'para ahorrar batería.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapSection extends StatelessWidget {
  const _MapSection({required this.workout});
  final WorkoutProvider workout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loc = workout.location.last;

    if (!workout.useGps) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.location_off),
          title: const Text('Entrenamiento sin GPS'),
          subtitle: const Text('La distancia se estima con tus pasos.'),
          textColor: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LiveMap(
              route: workout.location.route,
              currentLat: loc.latitude,
              currentLng: loc.longitude,
              accuracyMeters: loc.accuracyMeters,
              height: 300,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  loc.waitingFix ? Icons.gps_not_fixed : Icons.gps_fixed,
                  size: 18,
                  color: loc.waitingFix ? AppTheme.warning : AppTheme.success,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    !loc.available
                        ? (loc.error ?? 'GPS no disponible')
                        : loc.waitingFix
                            ? 'Buscando buena señal… (±${loc.accuracyMeters.toStringAsFixed(0)} m)'
                            : 'Precisión ±${loc.accuracyMeters.toStringAsFixed(0)} m · '
                                'Ritmo ${Formatters.pace(loc.avgSpeedMps)} /km',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Gráfico de distribución de intensidad (RNF-03: gráficos de actividad).
class _IntensityBreakdown extends StatelessWidget {
  const _IntensityBreakdown({required this.times});
  final Map<Intensity, Duration> times;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = times.values.fold<int>(0, (a, d) => a + d.inMilliseconds);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tiempo por intensidad',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 18,
                child: total == 0
                    ? Container(color: theme.colorScheme.outlineVariant)
                    : Row(
                        children: [
                          for (final i in Intensity.values)
                            if (times[i]!.inMilliseconds > 0)
                              Expanded(
                                flex: times[i]!.inMilliseconds,
                                child: Container(
                                    color: AppTheme.intensityColor(i)),
                              ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                for (final i in Intensity.values)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.circle, size: 10, color: AppTheme.intensityColor(i)),
                      const SizedBox(width: 4),
                      Text(
                        '${i.label}: ${Formatters.duration(times[i]!)}'
                        '${total > 0 ? ' (${(times[i]!.inMilliseconds * 100 / total).toStringAsFixed(0)} %)' : ''}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.status,
    required this.starting,
    required this.onStart,
    required this.onPause,
    required this.onResume,
    required this.onFinish,
  });

  final WorkoutStatus status;
  final bool starting;
  final VoidCallback onStart;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final Widget child;
    switch (status) {
      case WorkoutStatus.idle:
        child = Container(
          key: const ValueKey('idle'),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: AppTheme.glow(AppTheme.neonLime, strength: 0.4),
          ),
          child: FilledButton.icon(
            onPressed: starting ? null : onStart,
            icon: const Icon(Icons.play_arrow_rounded, size: 30),
            label: const Text('INICIAR ENTRENAMIENTO'),
          ),
        );
      case WorkoutStatus.running:
      case WorkoutStatus.paused:
        final running = status == WorkoutStatus.running;
        child = Row(
          key: const ValueKey('active'),
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _RoundButton(
              icon: Icons.stop_rounded,
              label: 'Terminar',
              color: AppTheme.error,
              size: 64,
              onTap: onFinish,
            ),
            _RoundButton(
              icon: running ? Icons.pause_rounded : Icons.play_arrow_rounded,
              label: running ? 'Pausar' : 'Reanudar',
              color: AppTheme.neonLime,
              size: 84,
              filled: true,
              onTap: running ? onPause : onResume,
            ),
            const SizedBox(width: 64), // equilibrio visual
          ],
        );
      case WorkoutStatus.saving:
        child = const SizedBox(
          key: ValueKey('saving'),
          height: 84,
          child: Center(child: CircularProgressIndicator()),
        );
      case WorkoutStatus.finished:
        child = const SizedBox.shrink(key: ValueKey('finished'));
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (c, a) => ScaleTransition(
        scale: Tween(begin: 0.9, end: 1.0).animate(a),
        child: FadeTransition(opacity: a, child: c),
      ),
      child: child,
    );
  }
}

/// Botón circular con resplandor (pausar / reanudar / terminar).
class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.size,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final double size;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: AppTheme.glow(color, strength: filled ? 0.55 : 0.3),
          ),
          child: Material(
            color: filled ? color : color.withValues(alpha: 0.15),
            shape: CircleBorder(
                side: BorderSide(color: color.withValues(alpha: 0.7), width: 1.5)),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(
                width: size,
                height: size,
                child: Icon(icon,
                    size: size * 0.48,
                    color: filled ? Colors.black : color),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
      ],
    );
  }
}
