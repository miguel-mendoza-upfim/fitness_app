import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/workout.dart';
import '../../data/repositories/workout_repository.dart';
import '../../providers/session_provider.dart';
import '../../widgets/app_snackbar.dart';
import '../../widgets/fade_slide_in.dart';
import '../home/home_screen.dart' show WorkoutRow;
import 'workout_detail_screen.dart';

/// RF-06: Historial de entrenamientos + estadísticas acumuladas.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<Workout> _workouts = [];
  WorkoutTotals? _totals;
  bool _loading = true;
  String? _error;

  late final WorkoutRepository _repo;
  late final String _email;

  @override
  void initState() {
    super.initState();
    _repo = context.read<WorkoutRepository>();
    _email = context.read<SessionProvider>().user?.email ?? '';
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        // Con rutas reducidas para dibujar la miniatura de cada fila.
        _repo.getRecentWithRoutes(_email, limit: 500, maxPoints: 40),
        _repo.getTotals(_email),
      ]);
      if (!mounted) return;
      setState(() {
        _workouts = results[0] as List<Workout>;
        _totals = results[1] as WorkoutTotals;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'No se pudo cargar el historial.';
      });
    }
  }

  Future<bool> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.delete_outline, size: 40),
        title: const Text('Eliminar entrenamiento'),
        content: const Text('Se borrará el entrenamiento y su ruta. ¿Continuar?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              minimumSize: const Size(0, 44),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _delete(Workout w) async {
    setState(() => _workouts.removeWhere((x) => x.id == w.id));
    await _repo.deleteWorkout(w.id!);
    if (!mounted) return;
    showAppSnackBar(context, 'Entrenamiento eliminado');
    _load();
  }

  Future<void> _openDetail(Workout w) async {
    final changed = await openWorkoutDetail(context, w);
    if (changed == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Historial')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    children: [
                      _TotalsCard(totals: _totals!),
                      const SizedBox(height: 12),
                      _WeeklyStepsChart(workouts: _workouts),
                      const SizedBox(height: 20),
                      Text('Entrenamientos (${_workouts.length})',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      if (_workouts.isEmpty)
                        const _EmptyState()
                      else
                        for (final (i, w) in _workouts.indexed)
                          FadeSlideIn(
                            key: ValueKey('anim-${w.id}'),
                            delay: stagger(i),
                            child: Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Dismissible(
                              key: ValueKey(w.id),
                              direction: DismissDirection.endToStart,
                              confirmDismiss: (_) => _confirmDelete(),
                              onDismissed: (_) => _delete(w),
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 24),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.error,
                                  borderRadius: BorderRadius.circular(22),
                                ),
                                child: const Icon(Icons.delete, color: Colors.white),
                              ),
                              child: WorkoutRow(
                                workout: w,
                                onTap: () => _openDetail(w),
                              ),
                            ),
                          ),
                          ),
                      if (_workouts.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Desliza a la izquierda para eliminar.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ),
    );
  }
}

// ============================================================================

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({required this.totals});
  final WorkoutTotals totals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget item(IconData icon, String value, String label, Color color) {
      return Expanded(
        child: Column(
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
            ),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: Column(
          children: [
            Text('Estadísticas acumuladas',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 14),
            Row(
              children: [
                item(Icons.fitness_center, '${totals.workouts}', 'sesiones', AppTheme.neonPurple),
                item(Icons.directions_walk, '${totals.steps}', 'pasos', theme.colorScheme.primary),
                item(Icons.route, Formatters.distance(totals.distanceMeters), 'distancia', AppTheme.neonCyan),
                item(Icons.local_fire_department_rounded, '${totals.calories.round()}', 'kcal', AppTheme.neonPink),
                item(Icons.timer_outlined, Formatters.duration(totals.duration), 'tiempo', AppTheme.neonOrange),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Gráfica de barras: pasos por día de los últimos 7 días (RNF-03).
class _WeeklyStepsChart extends StatelessWidget {
  const _WeeklyStepsChart({required this.workouts});
  final List<Workout> workouts;

  static const _dayLetters = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = DateUtils.dateOnly(DateTime.now());
    final days = [for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i))];

    final stepsPerDay = <DateTime, int>{for (final d in days) d: 0};
    for (final w in workouts) {
      final d = DateUtils.dateOnly(w.startTime);
      if (stepsPerDay.containsKey(d)) {
        stepsPerDay[d] = stepsPerDay[d]! + w.steps;
      }
    }
    final maxSteps =
        stepsPerDay.values.fold<int>(0, (a, b) => a > b ? a : b);
    final weekTotal = stepsPerDay.values.fold<int>(0, (a, b) => a + b);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Pasos de los últimos 7 días',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600)),
                const Spacer(),
                Text('$weekTotal',
                    style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 160,
              child: BarChart(
                BarChartData(
                  maxY: maxSteps == 0 ? 100 : maxSteps * 1.25,
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                          BarTooltipItem(
                        '${rod.toY.toInt()} pasos',
                        const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    topTitles: const AxisTitles(),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index < 0 || index >= days.length) {
                            return const SizedBox.shrink();
                          }
                          final d = days[index];
                          final isToday = d == today;
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              isToday ? 'Hoy' : _dayLetters[d.weekday - 1],
                              style: TextStyle(
                                fontWeight:
                                    isToday ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < days.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: stepsPerDay[days[i]]!.toDouble(),
                            width: 20,
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: days[i] == today
                                  ? const [AppTheme.neonCyan, AppTheme.neonLime]
                                  : [
                                      AppTheme.neonLime.withValues(alpha: 0.25),
                                      AppTheme.neonLime.withValues(alpha: 0.55),
                                    ],
                            ),
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(6)),
                          ),
                        ],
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

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Icon(Icons.history, size: 64, color: theme.colorScheme.outline),
          const SizedBox(height: 12),
          Text('Aún no tienes entrenamientos',
              style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text('Inicia uno desde la pantalla principal.',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}
