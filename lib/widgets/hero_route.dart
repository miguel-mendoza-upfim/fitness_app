import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

/// Ruta con la animación "hero" del video (matchedGeometryEffect de SwiftUI):
/// la tarjeta crece hasta ocupar la parte de arriba y el resto aparece con fade.
class HeroDetailRoute<T> extends PageRouteBuilder<T> {
  HeroDetailRoute({required WidgetBuilder builder})
      : super(
          transitionDuration: const Duration(milliseconds: 650),
          reverseTransitionDuration: const Duration(milliseconds: 500),
          pageBuilder: (context, _, __) => builder(context),
          transitionsBuilder: (context, animation, _, child) => FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: const Interval(0, 0.5, curve: Curves.easeOut),
            ),
            child: child,
          ),
        );
}

/// Movimiento tipo RESORTE: se pasa un poquito y regresa (como el video).
class SpringRectTween extends RectTween {
  SpringRectTween({super.begin, super.end});

  static const Curve _spring = Cubic(0.2, 1.15, 0.35, 1.0);

  @override
  Rect? lerp(double t) => Rect.lerp(begin, end, _spring.transform(t));
}

/// Durante el vuelo se muestra [shuttle] y las esquinas pasan de
/// [fromRadius] (tarjeta) a [toRadius] (pantalla completa).
HeroFlightShuttleBuilder roundedShuttle({
  required Widget shuttle,
  double fromRadius = 28,
  double toRadius = 0,
}) {
  return (context, animation, direction, fromContext, toContext) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final r = lerpDouble(fromRadius, toRadius, animation.value)!;
        return ClipRRect(
          borderRadius: BorderRadius.circular(r),
          child: shuttle,
        );
      },
    );
  };
}

/// Tarjeta que se "hunde" un poco al tocarla.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, required this.onTap});
  final Widget child;
  final VoidCallback onTap;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.96 : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
