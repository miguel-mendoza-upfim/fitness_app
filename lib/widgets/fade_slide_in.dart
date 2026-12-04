import 'package:flutter/material.dart';

/// Animación de entrada: aparece con fade y sube un poco.
/// Úsalo con distintos [delay] para un efecto "en cascada".
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 480),
    this.offsetY = 0.12,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offsetY;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: widget.duration);
  late final Animation<double> _curve =
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _curve,
      child: SlideTransition(
        position: Tween(begin: Offset(0, widget.offsetY), end: Offset.zero)
            .animate(_curve),
        child: widget.child,
      ),
    );
  }
}

/// Retraso escalonado para listas: 0 ms, 60 ms, 120 ms… (máx. 480 ms).
Duration stagger(int index, {int stepMs = 60}) =>
    Duration(milliseconds: (index * stepMs).clamp(0, 480).toInt());
