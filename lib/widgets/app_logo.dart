import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Logotipo de la app con resplandor neón.
/// Usa un Hero: al pasar del Splash al Login el logo "vuela" de una pantalla a otra.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 96, this.glow = true});

  final double size;
  final bool glow;

  static const String asset = 'assets/images/logo.png';

  @override
  Widget build(BuildContext context) {
    return Hero(
      tag: 'app-logo',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: glow ? AppTheme.glow(AppTheme.neonLime, strength: 0.35) : null,
        ),
        child: Image.asset(
          asset,
          width: size,
          height: size,
          fit: BoxFit.contain,
          // Si el logo no se encuentra, se muestra un ícono (nunca truena).
          errorBuilder: (_, __, ___) => Container(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppTheme.brandGradient,
            ),
            child: Icon(Icons.directions_run_rounded,
                size: size * 0.55, color: Colors.black),
          ),
        ),
      ),
    );
  }
}
