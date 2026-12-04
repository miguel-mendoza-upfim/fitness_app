import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Fondo oscuro con dos "manchas" de luz neón difuminadas.
class GlowBackground extends StatelessWidget {
  const GlowBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: AppTheme.background)),
        Positioned(
          top: -140,
          left: -100,
          child: _Blob(color: AppTheme.neonLime.withValues(alpha: 0.16), size: 360),
        ),
        Positioned(
          bottom: -160,
          right: -120,
          child: _Blob(color: AppTheme.neonCyan.withValues(alpha: 0.12), size: 380),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
        ),
      ),
    );
  }
}
