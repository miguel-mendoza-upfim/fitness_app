import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/theme/app_theme.dart';
import '../account/account_screen.dart';
import '../history/history_screen.dart';
import '../home/home_screen.dart';
import '../workout/sensors_screen.dart';
import '../workout/workout_screen.dart';
import '../../data/repositories/workout_repository.dart';
import '../../widgets/weight_dialog.dart';

/// Estructura principal: barra inferior con 4 pestañas + botón central "Entrenar".
///
/// Importante para la batería (RNF-01): solo se construye la pestaña visible.
/// Al cambiar de pestaña, la anterior se destruye (dispose) y, si era el
/// Monitor de sensores, sus listeners se liberan.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  int _refreshToken = 0; // fuerza recargar la pestaña al volver de entrenar

  @override
  void initState() {
    super.initState();
    WorkoutRepository.changes.addListener(_onWorkoutsChanged);
    // Cuentas creadas antes de las calorías: pedir el peso una vez.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final saved = await askWeightIfMissing(context);
      if (saved && mounted) setState(() => _refreshToken++);
    });
  }

  void _goTo(int index) {
    if (index == _index) return;
    setState(() => _index = index);
  }

  Future<void> _startWorkout() => startWorkoutFlow(context);

  /// Se guardó un entrenamiento → recargar la pestaña visible.
  void _onWorkoutsChanged() {
    if (mounted) setState(() => _refreshToken++);
  }

  @override
  void dispose() {
    WorkoutRepository.changes.removeListener(_onWorkoutsChanged);
    super.dispose();
  }

  Widget _tab(int index) => switch (index) {
        0 => HomeScreen(
            onStartWorkout: _startWorkout,
            onOpenHistory: () => _goTo(1),
            onOpenAccount: () => _goTo(3),
          ),
        1 => const HistoryScreen(),
        2 => const SensorsScreen(),
        _ => const AccountScreen(),
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 320),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.03), end: Offset.zero)
                .animate(animation),
            child: child,
          ),
        ),
        child: KeyedSubtree(
          key: ValueKey('$_index-$_refreshToken'),
          child: _tab(_index),
        ),
      ),
      // Barra flotante tipo "píldora" con el botón de entrenar al centro.
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Container(
            height: 74,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(37),
              border: Border.all(color: AppTheme.outline),
              boxShadow: const [
                BoxShadow(
                    color: Colors.black54, blurRadius: 24, offset: Offset(0, 8)),
              ],
            ),
            child: Row(
              children: [
                _NavItem(
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  label: 'Inicio',
                  selected: _index == 0,
                  onTap: () => _goTo(0),
                ),
                _NavItem(
                  icon: Icons.bar_chart_outlined,
                  activeIcon: Icons.bar_chart_rounded,
                  label: 'Historial',
                  selected: _index == 1,
                  onTap: () => _goTo(1),
                ),
                _StartButton(onPressed: _startWorkout),
                _NavItem(
                  icon: Icons.sensors_outlined,
                  activeIcon: Icons.sensors_rounded,
                  label: 'Sensores',
                  selected: _index == 2,
                  onTap: () => _goTo(2),
                ),
                _NavItem(
                  icon: Icons.person_outline_rounded,
                  activeIcon: Icons.person_rounded,
                  label: 'Cuenta',
                  selected: _index == 3,
                  onTap: () => _goTo(3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón redondo central con resplandor neón.
class _StartButton extends StatelessWidget {
  const _StartButton({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Tooltip(
        message: 'Iniciar entrenamiento',
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: AppTheme.glow(AppTheme.neonLime, strength: 0.6),
          ),
          child: Material(
            color: AppTheme.neonLime,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: const SizedBox(
                width: 58,
                height: 58,
                child: Icon(Icons.play_arrow_rounded,
                    size: 34, color: Colors.black),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pestaña de la barra: al seleccionarse se ilumina con una "píldora" neón.
class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppTheme.neonLime : AppTheme.textSecondary;
    return Expanded(
      child: InkResponse(
        onTap: onTap,
        radius: 36,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.symmetric(horizontal: selected ? 16 : 8, vertical: 4),
              decoration: BoxDecoration(
                color: selected
                    ? AppTheme.neonLime.withValues(alpha: 0.15)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(selected ? activeIcon : icon, color: color, size: 24),
            ),
            const SizedBox(height: 4),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 250),
              style: TextStyle(
                fontSize: 11,
                color: color,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              ),
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }
}
