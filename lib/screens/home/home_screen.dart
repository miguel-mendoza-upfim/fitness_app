import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/workout.dart';
import '../../data/repositories/workout_repository.dart';
import '../../providers/session_provider.dart';
import '../../widgets/fade_slide_in.dart';
import '../../widgets/hero_route.dart';
import '../../widgets/route_sketch.dart';
import '../../widgets/stat_card.dart';
import '../history/workout_detail_screen.dart';

/// Inicio (dashboard principal) con el estilo del video:
///   título grande → barra "GO" → chips de hoy → carrusel de tarjetas
///   → progreso total → lista de más entrenamientos.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.onStartWorkout,
    this.onOpenHistory,
    this.onOpenAccount,
  });

  final VoidCallback? onStartWorkout;
  final VoidCallback? onOpenHistory;
  final VoidCallback? onOpenAccount;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _carouselCount = 5;

  List<Workout> _recent = []; // con rutas (tarjetas y lista)
  List<Workout> _all = []; // sin rutas (para calcular "hoy")
  WorkoutTotals _totals = const WorkoutTotals(
      workouts: 0, steps: 0, duration: Duration.zero, distanceMeters: 0);
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final email = context.read<SessionProvider>().user?.email ?? '';
    final repo = context.read<WorkoutRepository>();
    final results = await Future.wait([
      repo.getRecentWithRoutes(email, limit: 10),
      repo.getWorkouts(email),
      repo.getTotals(email),
    ]);
    if (!mounted) return;
    setState(() {
      _recent = results[0] as List<Workout>;
      _all = results[1] as List<Workout>;
      _totals = results[2] as WorkoutTotals;
      _loading = false;
    });
  }

  void _startWorkout() {
    if (widget.onStartWorkout != null) {
      widget.onStartWorkout!();
    } else {
      Navigator.of(context).pushNamed(AppRoutes.workout).then((_) => _load());
    }
  }

  Future<void> _openDetail(Workout w) async {
    await openWorkoutDetail(context, w);
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = context.watch<SessionProvider>().user;
    final firstName = user?.name.split(' ').first ?? '';

    // ---- Datos de HOY ----
    final today = DateUtils.dateOnly(DateTime.now());
    final todays =
        _all.where((w) => DateUtils.dateOnly(w.startTime) == today).toList();
    final stepsToday = todays.fold<int>(0, (a, w) => a + w.steps);
    final metersToday =
        todays.fold<double>(0, (a, w) => a + w.bestDistanceMeters);
    final kcalToday = todays.fold<double>(0, (a, w) => a + w.calories);
    final timeToday =
        todays.fold<Duration>(Duration.zero, (a, w) => a + w.duration);

    final carousel = _recent.take(_carouselCount).toList();
    final more = _recent.skip(_carouselCount).toList();

    const pad = EdgeInsets.symmetric(horizontal: 20);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.only(top: 12, bottom: 24),
            children: [
              // ---------- Encabezado ----------
              FadeSlideIn(
                child: Padding(
                  padding: pad,
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: widget.onOpenAccount ??
                            () => Navigator.of(context)
                                .pushNamed(AppRoutes.account),
                        child: Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: AppTheme.brandGradient,
                          ),
                          child: Text(
                            firstName.isNotEmpty
                                ? firstName[0].toUpperCase()
                                : '?',
                            style: const TextStyle(
                                color: Colors.black,
                                fontSize: 18,
                                fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Hola, $firstName',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 16)),
                            Text(Formatters.date(DateTime.now()),
                                style: theme.textTheme.bodySmall
                                    ?.copyWith(color: AppTheme.textSecondary)),
                          ],
                        ),
                      ),
                      _CircleIcon(
                        icon: Icons.insights_rounded,
                        onTap: widget.onOpenHistory ??
                            () => Navigator.of(context)
                                .pushNamed(AppRoutes.history),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),

              // ---------- Título grande ----------
              FadeSlideIn(
                delay: const Duration(milliseconds: 60),
                child: Padding(
                  padding: pad,
                  child: Text('¿Listo para\nmoverte?',
                      style: theme.textTheme.displaySmall
                          ?.copyWith(height: 1.05)),
                ),
              ),
              const SizedBox(height: 18),

              // ---------- Barra "GO" ----------
              FadeSlideIn(
                delay: const Duration(milliseconds: 120),
                child: Padding(
                  padding: pad,
                  child: _GoBar(onTap: _startWorkout),
                ),
              ),
              const SizedBox(height: 26),

              // ---------- Chips de HOY ----------
              FadeSlideIn(
                delay: const Duration(milliseconds: 180),
                child: const Padding(
                  padding: pad,
                  child: _SectionTitle(title: 'Hoy'),
                ),
              ),
              const SizedBox(height: 12),
              FadeSlideIn(
                delay: const Duration(milliseconds: 220),
                offsetY: 0,
                child: SizedBox(
                  height: 72,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: pad,
                    children: [
                      _GoalChip(steps: stepsToday),
                      _TodayChip(
                          icon: Icons.route_rounded,
                          color: AppTheme.neonCyan,
                          value: Formatters.distance(metersToday),
                          label: 'distancia'),
                      _TodayChip(
                          icon: Icons.local_fire_department_rounded,
                          color: AppTheme.neonPink,
                          value: kcalToday > 0 ? '${kcalToday.round()}' : '0',
                          label: 'kcal'),
                      _TodayChip(
                          icon: Icons.timer_outlined,
                          color: AppTheme.neonOrange,
                          value: Formatters.duration(timeToday),
                          label: 'tiempo'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),

              // ---------- Carrusel ----------
              FadeSlideIn(
                delay: const Duration(milliseconds: 260),
                child: Padding(
                  padding: pad,
                  child: _SectionTitle(
                    title: 'Entrenamientos recientes',
                    action: 'Ver todo',
                    onAction: widget.onOpenHistory ??
                        () => Navigator.of(context).pushNamed(AppRoutes.history),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FadeSlideIn(
                delay: const Duration(milliseconds: 300),
                child: SizedBox(
                  height: 330,
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : carousel.isEmpty
                          ? Padding(
                              padding: pad,
                              child: _EmptyCard(onStart: _startWorkout),
                            )
                          : ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding: pad,
                              physics: const BouncingScrollPhysics(),
                              itemCount: carousel.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 14),
                              itemBuilder: (context, i) => _WorkoutCard(
                                workout: carousel[i],
                                onTap: () => _openDetail(carousel[i]),
                              ),
                            ),
                ),
              ),
              const SizedBox(height: 28),

              // ---------- Progreso total ----------
              FadeSlideIn(
                delay: const Duration(milliseconds: 340),
                child: Padding(
                  padding: pad,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SectionTitle(
                        title: 'Tu progreso total',
                        subtitle: '${_totals.workouts} entrenamientos',
                      ),
                      const SizedBox(height: 12),
                      GridView(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          mainAxisExtent: 130,
                        ),
                        children: [
                          StatCard(
                            icon: Icons.directions_walk_rounded,
                            label: 'Pasos totales',
                            value: '${_totals.steps}',
                          ),
                          StatCard(
                            icon: Icons.route_rounded,
                            label: 'Distancia',
                            value: Formatters.distance(_totals.distanceMeters),
                            color: AppTheme.neonCyan,
                          ),
                          StatCard(
                            icon: Icons.local_fire_department_rounded,
                            label: 'Calorías',
                            value: '${_totals.calories.round()} kcal',
                            color: AppTheme.neonPink,
                          ),
                          StatCard(
                            icon: Icons.timer_outlined,
                            label: 'Tiempo activo',
                            value: Formatters.duration(_totals.duration),
                            color: AppTheme.neonOrange,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // ---------- Más entrenamientos (lista) ----------
              if (more.isNotEmpty) ...[
                const SizedBox(height: 28),
                const Padding(
                  padding: pad,
                  child: _SectionTitle(title: 'Más entrenamientos'),
                ),
                const SizedBox(height: 8),
                for (final (i, w) in more.indexed)
                  FadeSlideIn(
                    delay: stagger(i + 6),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
                      child: WorkoutRow(
                        workout: w,
                        onTap: () => _openDetail(w),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
//  Piezas de la pantalla
// ============================================================================

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    this.subtitle,
    this.action,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
              if (subtitle != null)
                Text(subtitle!,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppTheme.textSecondary)),
            ],
          ),
        ),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!)),
      ],
    );
  }
}

class _CircleIcon extends StatelessWidget {
  const _CircleIcon({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surface,
      shape: const CircleBorder(side: BorderSide(color: AppTheme.outline)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Icon(icon, size: 22),
        ),
      ),
    );
  }
}

/// Barra tipo "buscador + GO" del video → inicia un entrenamiento.
class _GoBar extends StatelessWidget {
  const _GoBar({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 62,
        padding: const EdgeInsets.only(left: 18, right: 7),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppTheme.outline),
        ),
        child: Row(
          children: [
            const Icon(Icons.bolt_rounded, color: AppTheme.neonLime),
            const SizedBox(width: 10),
            const Expanded(
              child: Text('Inicia tu entrenamiento',
                  style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w600)),
            ),
            Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 22),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppTheme.neonLime,
                borderRadius: BorderRadius.circular(16),
                boxShadow: AppTheme.glow(AppTheme.neonLime, strength: 0.4),
              ),
              child: const Text('GO',
                  style: TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                      letterSpacing: 1)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chip de "Hoy" (como los "Top Broker" del video).
class _TodayChip extends StatelessWidget {
  const _TodayChip({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 10),
      padding: const EdgeInsets.fromLTRB(8, 8, 18, 8),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.outline),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 10),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value,
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 16)),
              Text(label,
                  style: const TextStyle(
                      color: AppTheme.textSecondary, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Primer chip: pasos de hoy con mini-anillo de la meta diaria.
class _GoalChip extends StatelessWidget {
  const _GoalChip({required this.steps});
  final int steps;

  @override
  Widget build(BuildContext context) {
    const goal = AppConstants.dailyStepGoal;
    final progress = (steps / goal).clamp(0.0, 1.0).toDouble();
    return Container(
      margin: const EdgeInsets.only(right: 10),
      padding: const EdgeInsets.fromLTRB(8, 8, 18, 8),
      decoration: BoxDecoration(
        color: AppTheme.neonLime.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.neonLime.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 46,
            height: 46,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress),
              duration: const Duration(milliseconds: 1200),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: v,
                    strokeWidth: 5,
                    strokeCap: StrokeCap.round,
                    backgroundColor: AppTheme.surfaceHigh,
                  ),
                  Text('${(v * 100).round()}%',
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$steps',
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 16)),
              const Text('pasos de $goal',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Tarjeta grande del carrusel (como "Top Property" del video).
class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard({required this.workout, required this.onTap});
  final Workout workout;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final w = workout;
    final width = MediaQuery.sizeOf(context).width * 0.72;
    final color = AppTheme.intensityColor(w.predominantIntensity);
    final sketch = RouteSketch(route: w.route, intensity: w.predominantIntensity);

    return Pressable(
      onTap: onTap,
      child: SizedBox(
        width: width,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // La "foto": se convierte en la portada del detalle (hero).
              Hero(
                tag: workoutHeroTag(w.id!),
                createRectTween: (b, e) => SpringRectTween(begin: b, end: e),
                flightShuttleBuilder: roundedShuttle(shuttle: sketch),
                child: sketch,
              ),
              // Degradado para leer el texto
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.45, 1],
                    colors: [Colors.transparent, Color(0xF00A0C10)],
                  ),
                ),
              ),
              // Chip de intensidad
              Positioned(
                top: 14,
                left: 14,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: color.withValues(alpha: 0.6)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(AppTheme.intensityIcon(w.predominantIntensity),
                          size: 15, color: color),
                      const SizedBox(width: 4),
                      Text(w.predominantIntensity.label,
                          style: TextStyle(
                              color: color,
                              fontSize: 12,
                              fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
              ),
              // Botón circular (como el corazón del video)
              Positioned(
                bottom: 16,
                right: 14,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border:
                        Border.all(color: Colors.white.withValues(alpha: 0.2)),
                  ),
                  child: const Icon(Icons.north_east_rounded,
                      size: 20, color: Colors.white),
                ),
              ),
              // Texto inferior
              Positioned(
                left: 18,
                right: 70,
                bottom: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(Formatters.dateTime(w.startTime),
                        style: const TextStyle(
                            color: AppTheme.textSecondary, fontSize: 12)),
                    const SizedBox(height: 2),
                    Text(Formatters.distance(w.bestDistanceMeters),
                        style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5)),
                    const SizedBox(height: 2),
                    Text(
                      '${Formatters.duration(w.duration)} · '
                      '${w.calories > 0 ? '${w.calories.round()} kcal' : '${w.steps} pasos'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppTheme.neonLime,
                          fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.onStart});
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppTheme.outline),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppTheme.neonLime.withValues(alpha: 0.12),
            AppTheme.surface,
          ],
        ),
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.route_rounded, size: 56, color: AppTheme.neonLime),
          const SizedBox(height: 12),
          const Text('Aún no hay entrenamientos',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text('Tus rutas aparecerán aquí como tarjetas.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textSecondary)),
          const SizedBox(height: 18),
          SizedBox(
            width: 200,
            child: FilledButton(
              onPressed: onStart,
              child: const Text('EMPEZAR'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Fila de lista (como "More real estate" del video). También la usa Historial.
class WorkoutRow extends StatelessWidget {
  const WorkoutRow({super.key, required this.workout, required this.onTap});
  final Workout workout;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final w = workout;
    final sketch = RouteSketch(
      route: w.route,
      intensity: w.predominantIntensity,
      strokeWidth: 2.5,
      iconSize: 28,
    );

    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppTheme.outline),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 76,
              height: 76,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Hero(
                  tag: workoutHeroTag(w.id!),
                  createRectTween: (b, e) => SpringRectTween(begin: b, end: e),
                  flightShuttleBuilder:
                      roundedShuttle(shuttle: sketch, fromRadius: 16),
                  child: sketch,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(w.predominantIntensity.label,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 2),
                  Text(Formatters.dateTime(w.startTime),
                      style: const TextStyle(
                          color: AppTheme.textSecondary, fontSize: 12)),
                  const SizedBox(height: 6),
                  Text(
                    '${w.steps} pasos · ${Formatters.duration(w.duration)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(Formatters.distance(w.bestDistanceMeters),
                    style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: AppTheme.neonCyan)),
                const SizedBox(height: 4),
                Text(
                  w.calories > 0 ? '${w.calories.round()} kcal' : '— kcal',
                  style: const TextStyle(
                      color: AppTheme.neonPink, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}
