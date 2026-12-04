import 'dart:math';

import 'package:flutter/material.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';
import '../data/models/route_point.dart';

/// Dibujo de la ruta GPS sobre un fondo degradado (sin internet ni mapa).
/// Es la "foto" de las tarjetas, igual que las casas del video.
class RouteSketch extends StatelessWidget {
  const RouteSketch({
    super.key,
    required this.route,
    required this.intensity,
    this.strokeWidth = 4,
    this.iconSize = 64,
  });

  final List<RoutePoint> route;
  final Intensity intensity;
  final double strokeWidth;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.intensityColor(intensity);
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(
          painter: _RouteSketchPainter(
            route: route,
            accent: color,
            strokeWidth: strokeWidth,
          ),
        ),
        // Sin ruta GPS: ícono grande de la intensidad como "marca de agua".
        if (route.length < 2)
          Center(
            child: Icon(
              AppTheme.intensityIcon(intensity),
              size: iconSize,
              color: color.withValues(alpha: 0.55),
            ),
          ),
      ],
    );
  }
}

class _RouteSketchPainter extends CustomPainter {
  _RouteSketchPainter({
    required this.route,
    required this.accent,
    required this.strokeWidth,
  });

  final List<RoutePoint> route;
  final Color accent;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // ----- Fondo degradado -----
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppTheme.surfaceHigh,
            Color.lerp(AppTheme.surface, accent, 0.28)!,
          ],
        ).createShader(rect),
    );

    // ----- Cuadrícula de puntos (estilo mapa) -----
    final dot = Paint()..color = Colors.white.withValues(alpha: 0.06);
    const gap = 18.0;
    for (double x = gap / 2; x < size.width; x += gap) {
      for (double y = gap / 2; y < size.height; y += gap) {
        canvas.drawCircle(Offset(x, y), 1, dot);
      }
    }

    if (route.length < 2) return;

    // ----- Ajustar la ruta al rectángulo conservando proporciones -----
    double minLat = route.first.latitude, maxLat = minLat;
    double minLng = route.first.longitude, maxLng = minLng;
    for (final p in route) {
      minLat = min(minLat, p.latitude);
      maxLat = max(maxLat, p.latitude);
      minLng = min(minLng, p.longitude);
      maxLng = max(maxLng, p.longitude);
    }
    final midLat = (minLat + maxLat) / 2 * pi / 180;
    final spanX = max((maxLng - minLng) * cos(midLat), 1e-9);
    final spanY = max(maxLat - minLat, 1e-9);

    final area = rect.deflate(max(28.0, size.shortestSide * 0.16));
    final scale = min(area.width / spanX, area.height / spanY);
    final offsetX = area.left + (area.width - spanX * scale) / 2;
    final offsetY = area.top + (area.height - spanY * scale) / 2;

    Offset toPx(RoutePoint p) => Offset(
          offsetX + (p.longitude - minLng) * cos(midLat) * scale,
          offsetY + (maxLat - p.latitude) * scale,
        );

    final path = Path()..moveTo(toPx(route.first).dx, toPx(route.first).dy);
    for (final p in route.skip(1)) {
      final o = toPx(p);
      path.lineTo(o.dx, o.dy);
    }

    // Resplandor + línea neón
    canvas.drawPath(
      path,
      Paint()
        ..color = AppTheme.neonLime.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth + 4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = AppTheme.neonLime
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Inicio (cian) y fin (rosa)
    void marker(Offset o, Color c) {
      canvas.drawCircle(o, strokeWidth + 3, Paint()..color = Colors.white);
      canvas.drawCircle(o, strokeWidth + 1, Paint()..color = c);
    }

    marker(toPx(route.first), AppTheme.neonCyan);
    marker(toPx(route.last), AppTheme.neonPink);
  }

  @override
  bool shouldRepaint(covariant _RouteSketchPainter old) =>
      old.route != route || old.accent != accent;
}
