import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/calorie_calculator.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/geo_utils.dart';
import '../../data/models/workout.dart';
import '../../data/repositories/workout_repository.dart';
import '../../widgets/app_snackbar.dart';
import '../../widgets/fade_slide_in.dart';
import '../../widgets/hero_route.dart';
import '../../widgets/route_sketch.dart';
import '../../widgets/stat_card.dart';
import '../workout/widgets/live_map.dart';
import '../workout/workout_screen.dart' show startWorkoutFlow;

/// Abre el detalle con la animación hero (desde una tarjeta con [preview]).
Future<bool?> openWorkoutDetail(BuildContext context, Workout preview) {
  return Navigator.of(context).push<bool>(HeroDetailRoute(
    builder: (_) => WorkoutDetailScreen(workoutId: preview.id!, preview: preview),
  ));
}

/// Tag compartido entre la tarjeta y el detalle.
String workoutHeroTag(int id) => 'workout-cover-$id';

/// Detalle de un entrenamiento (diseño tipo video):
///   • Arriba: la ruta (crece desde la tarjeta) y se vuelve el mapa real.
///   • Abajo: una hoja que sube con métricas, calorías y gráfica.
/// Devuelve `true` al cerrarse si el entrenamiento se eliminó.
class WorkoutDetailScreen extends StatefulWidget {
  const WorkoutDetailScreen({super.key, required this.workoutId, this.preview});

  final int workoutId;

  /// Datos que ya traía la tarjeta: permiten animar desde el primer cuadro.
  final Workout? preview;

  @override
  State<WorkoutDetailScreen> createState() => _WorkoutDetailScreenState();
}

class _WorkoutDetailScreenState extends State<WorkoutDetailScreen> {
  Workout? _workout; // con la ruta COMPLETA
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final w = await context
        .read<WorkoutRepository>()
        .getWorkoutWithRoute(widget.workoutId);
    if (!mounted) return;
    setState(() {
      _workout = w;
      _loading = false;
    });
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.delete_outline_rounded, size: 40),
        title: const Text('Eliminar entrenamiento'),
        content: const Text('Se borrará el entrenamiento y su ruta. ¿Continuar?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.error,
              minimumSize: const Size(0, 44),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await context.read<WorkoutRepository>().deleteWorkout(widget.workoutId);
    if (!mounted) return;
    showAppSnackBar(context, 'Entrenamiento eliminado');
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final w = _workout ?? widget.preview;

    if (w == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: _loading
              ? const CircularProgressIndicator()
              : const Text('No se encontró el entrenamiento.'),
        ),
      );
    }

    final heroHeight = MediaQuery.sizeOf(context).height * 0.42;

    final shuttle = RouteSketch(
      route: (widget.preview ?? w).route,
      intensity: w.predominantIntensity,
    );

    // Distribución SIMPLE y segura:
    //   Column
    //   ├── Portada con altura fija (mapa + título + botones)
    //   └── Expanded → hoja con los datos (siempre visible)
    // Las animaciones de entrada usan su propio controlador (FadeSlideIn),
    // así que nunca dejan la hoja oculta.
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ================= Portada =================
          SizedBox(
            height: heroHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // La ruta (crece desde la tarjeta con la animación hero)
                Positioned.fill(
                  child: Hero(
                    tag: workoutHeroTag(widget.workoutId),
                    createRectTween: (b, e) => SpringRectTween(begin: b, end: e),
                    flightShuttleBuilder: roundedShuttle(shuttle: shuttle),
                    child: _Cover(
                      workout: w,
                      // Cuando llega la ruta completa se muestra el mapa real.
                      showMap: _workout != null && _workout!.route.isNotEmpty,
                    ),
                  ),
                ),

                // Degradado para leer el título
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 150,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Color(0xEE0A0C10)],
                        ),
                      ),
                    ),
                  ),
                ),

                // Título
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 34,
                  child: FadeSlideIn(
                    delay: const Duration(milliseconds: 280),
                    child: IgnorePointer(child: _CoverTitle(workout: w)),
                  ),
                ),

                // Botones (atrás / eliminar)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: Row(
                        children: [
                          _GlassButton(
                            icon: Icons.arrow_back_rounded,
                            onTap: () => Navigator.of(context).maybePop(),
                          ),
                          const Spacer(),
                          _GlassButton(
                            icon: Icons.delete_outline_rounded,
                            color: AppTheme.error,
                            onTap: _delete,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ================= Hoja con los datos =================
          Expanded(
            child: Transform.translate(
              // Sube 24 px para encimarse sobre la portada (como el video).
              offset: const Offset(0, -24),
              child: FadeSlideIn(
                delay: const Duration(milliseconds: 180),
                offsetY: 0.08,
                child: _Sheet(workout: w, loadingRoute: _workout == null),
              ),
            ),
          ),
        ],
      ),

      // ================= Barra inferior (calorías + botón) =================
      bottomNavigationBar: FadeSlideIn(
        delay: const Duration(milliseconds: 250),
        offsetY: 0.5,
        child: _BottomBar(workout: w),
      ),
    );
  }
}

// ============================================================================

class _Cover extends StatelessWidget {
  const _Cover({required this.workout, required this.showMap});
  final Workout workout;
  final bool showMap;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      // Ambos hijos ocupan TODO el espacio de la portada.
      layoutBuilder: (current, previous) => Stack(
        fit: StackFit.expand,
        children: [...previous, if (current != null) current],
      ),
      child: showMap
          ? RouteMap(
              key: const ValueKey('map'),
              route: workout.route,
              height: double.infinity,
              rounded: false,
            )
          : RouteSketch(
              key: const ValueKey('sketch'),
              route: workout.route,
              intensity: workout.predominantIntensity,
              iconSize: 96,
            ),
    );
  }
}

class _CoverTitle extends StatelessWidget {
  const _CoverTitle({required this.workout});
  final Workout workout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = AppTheme.intensityColor(workout.predominantIntensity);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: 0.6)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(AppTheme.intensityIcon(workout.predominantIntensity),
                  size: 16, color: color),
              const SizedBox(width: 4),
              Text(workout.predominantIntensity.label,
                  style: TextStyle(color: color, fontWeight: FontWeight.w800)),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          Formatters.date(workout.startTime),
          style: theme.textTheme.headlineMedium,
        ),
        Row(
          children: [
            const Icon(Icons.schedule_rounded,
                size: 16, color: AppTheme.textSecondary),
            const SizedBox(width: 4),
            Text(
              '${TimeOfDay.fromDateTime(workout.startTime).format(context)} – '
              '${TimeOfDay.fromDateTime(workout.endTime).format(context)}',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: AppTheme.textSecondary),
            ),
          ],
        ),
      ],
    );
  }
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.icon, required this.onTap, this.color});
  final IconData icon;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.45),
      shape: CircleBorder(
          side: BorderSide(color: Colors.white.withValues(alpha: 0.15))),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, color: color ?? Colors.white),
        ),
      ),
    );
  }
}

/// Hoja con la información (sube desde abajo).
class _Sheet extends StatelessWidget {
  const _Sheet({required this.workout, required this.loadingRoute});
  final Workout workout;
  final bool loadingRoute;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final w = workout;
    final seconds = w.duration.inSeconds;
    final avgSpeed = seconds > 0 ? w.bestDistanceMeters / seconds : 0.0;
    final cadence = seconds > 0 ? w.steps / (seconds / 60) : 0.0;

    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        border: Border(top: BorderSide(color: AppTheme.outline)),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.outline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),
          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              mainAxisExtent: 130,
            ),
            children: [
              StatCard(
                  icon: Icons.timer_outlined,
                  label: 'Duración activa',
                  value: Formatters.duration(w.duration),
                  color: AppTheme.neonOrange),
              StatCard(
                  icon: Icons.directions_walk_rounded,
                  label: 'Pasos',
                  value: '${w.steps}'),
              StatCard(
                  icon: Icons.route_rounded,
                  label: 'Distancia',
                  value: Formatters.distance(w.bestDistanceMeters),
                  color: AppTheme.neonCyan),
              StatCard(
                  icon: Icons.speed_rounded,
                  label: 'Velocidad promedio',
                  value: Formatters.speed(avgSpeed),
                  color: AppTheme.neonPurple),
              StatCard(
                  icon: Icons.av_timer_rounded,
                  label: 'Ritmo (min/km)',
                  value: Formatters.pace(avgSpeed),
                  color: AppTheme.neonPink),
              StatCard(
                  icon: Icons.directions_run_rounded,
                  label: 'Ritmo (pasos/min)',
                  value: cadence.toStringAsFixed(0),
                  color: AppTheme.neonLime),
            ],
          ),
          const SizedBox(height: 16),

          // ----- Distancia por sensor -----
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Distancia por sensor',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  _row(Icons.gps_fixed_rounded, 'GPS',
                      w.gpsDistanceMeters > 0
                          ? Formatters.distance(w.gpsDistanceMeters)
                          : 'Sin ruta'),
                  _row(Icons.directions_walk_rounded,
                      'Podómetro (pasos × zancada)',
                      Formatters.distance(w.stepDistanceMeters)),
                  _row(Icons.place_outlined, 'Puntos GPS guardados',
                      loadingRoute ? '…' : '${w.route.length}'),
                ],
              ),
            ),
          ),

          // ----- Gráfica de velocidad -----
          if (!loadingRoute && w.route.length >= 3) ...[
            const SizedBox(height: 16),
            _SpeedChart(workout: w),
          ],
        ],
      ),
    );
  }

  Widget _row(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppTheme.neonLime),
          const SizedBox(width: 10),
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

/// Barra inferior: calorías grandes + botón (como "precio + Consult" del video).
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.workout});
  final Workout workout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final kcal = workout.calories;
    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(top: BorderSide(color: AppTheme.outline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: Row(
            children: [
              const Icon(Icons.local_fire_department_rounded,
                  color: AppTheme.neonPink, size: 30),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      kcal > 0 ? '${kcal.round()}' : '—',
                      style: theme.textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w900),
                    ),
                    Text(
                      kcal > 0 ? 'kcal quemadas' : 'sin dato de calorías',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppTheme.textSecondary),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 52,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                  ),
                  onPressed: () {
                    // Cierra el detalle y abre un entrenamiento nuevo desde
                    // la pantalla de abajo (que sigue viva).
                    final below = Navigator.of(context);
                    final belowContext = below.context;
                    below.pop();
                    startWorkoutFlow(belowContext);
                  },
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('ENTRENAR DE NUEVO'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Velocidad (km/h) a lo largo del recorrido, calculada con los puntos GPS.
class _SpeedChart extends StatelessWidget {
  const _SpeedChart({required this.workout});
  final Workout workout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final route = workout.route;
    final start = route.first.timestamp;

    final spots = <FlSpot>[];
    double smooth = 0;
    double maxKmh = 0;
    for (var i = 1; i < route.length; i++) {
      final a = route[i - 1];
      final b = route[i];
      final dt = b.timestamp.difference(a.timestamp).inMilliseconds / 1000;
      if (dt <= 0 || dt > 60) continue; // pausas o datos raros
      final d = GeoUtils.distanceBetween(
          a.latitude, a.longitude, b.latitude, b.longitude);
      final kmh = d / dt * 3.6;
      smooth = spots.isEmpty ? kmh : 0.7 * smooth + 0.3 * kmh;
      maxKmh = max(maxKmh, smooth);
      final minutes = b.timestamp.difference(start).inMilliseconds / 60000;
      spots.add(FlSpot(minutes, smooth));
    }
    if (spots.length < 2) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Velocidad',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800)),
                const Spacer(),
                Text('máx ${maxKmh.toStringAsFixed(1)} km/h',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppTheme.neonLime)),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 160,
              child: LineChart(
                LineChartData(
                  minY: 0,
                  maxY: max(5.0, maxKmh * 1.2),
                  gridData: FlGridData(
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) =>
                        FlLine(color: AppTheme.outline, strokeWidth: 1),
                  ),
                  borderData: FlBorderData(show: false),
                  lineTouchData: const LineTouchData(enabled: false),
                  titlesData: FlTitlesData(
                    rightTitles: const AxisTitles(),
                    topTitles: const AxisTitles(),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 32,
                        getTitlesWidget: (v, meta) => Text(
                          v.toStringAsFixed(0),
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      axisNameWidget:
                          Text('minutos', style: theme.textTheme.bodySmall),
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 22,
                        getTitlesWidget: (v, meta) => Text(
                          v.toStringAsFixed(0),
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      curveSmoothness: 0.2,
                      color: AppTheme.neonLime,
                      barWidth: 3,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            AppTheme.neonLime.withValues(alpha: 0.3),
                            AppTheme.neonLime.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Texto corto de calorías para listas.
String kcalLabel(Workout w) => CalorieCalculator.format(w.calories);
