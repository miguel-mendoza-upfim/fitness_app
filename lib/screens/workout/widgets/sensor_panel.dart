import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../services/sensors/accelerometer_service.dart';
import '../../../data/models/route_point.dart';
import '../../../services/sensors/gyroscope_service.dart';
import '../../../services/sensors/location_service.dart';
import '../../../services/sensors/pedometer_service.dart';
import 'live_map.dart';

// ============================================================================
//  Paneles reutilizables (Monitor de sensores y pantalla de entrenamiento)
// ============================================================================

/// Tarjeta base con título, ícono y aviso de "no disponible".
class _PanelCard extends StatelessWidget {
  const _PanelCard({
    required this.icon,
    required this.title,
    required this.child,
    this.trailing,
    this.unavailableMessage,
  });

  final IconData icon;
  final String title;
  final Widget child;
  final Widget? trailing;
  final String? unavailableMessage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600)),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: 12),
            if (unavailableMessage != null)
              _Unavailable(message: unavailableMessage!)
            else
              child,
          ],
        ),
      ),
    );
  }
}

/// RNF-04: aviso cuando falta un sensor (en vez de cerrar la app).
class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.sensors_off, color: AppTheme.warning),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}

/// Valor grande + etiqueta.
class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label, this.big = false});
  final String value;
  final String label;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: (big ? theme.textTheme.displaySmall : theme.textTheme.titleLarge)
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        Text(label,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

/// Barra horizontal centrada para un eje (X, Y o Z).
class _AxisBar extends StatelessWidget {
  const _AxisBar({
    required this.axis,
    required this.value,
    required this.maxAbs,
    required this.unit,
    required this.color,
  });

  final String axis;
  final double value;
  final double maxAbs;
  final String unit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratio = (value / maxAbs).clamp(-1.0, 1.0).toDouble();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 18,
            child: Text(axis,
                style: TextStyle(fontWeight: FontWeight.bold, color: color)),
          ),
          Expanded(
            child: LayoutBuilder(builder: (context, c) {
              final half = c.maxWidth / 2;
              final w = half * ratio.abs();
              return SizedBox(
                height: 10,
                child: Stack(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.outlineVariant
                            .withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                    Positioned(
                      left: ratio >= 0 ? half : half - w,
                      width: w,
                      top: 0,
                      bottom: 0,
                      child: Container(
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                    Positioned(
                      left: half - 0.5,
                      width: 1,
                      top: 0,
                      bottom: 0,
                      child: Container(color: theme.colorScheme.outline),
                    ),
                  ],
                ),
              );
            }),
          ),
          SizedBox(
            width: 92,
            child: Text(
              '${value.toStringAsFixed(2)} $unit',
              textAlign: TextAlign.right,
              style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
            ),
          ),
        ],
      ),
    );
  }
}

/// Gráfica de línea en vivo (RNF-03: gráficos de actividad).
class LiveLineChart extends StatelessWidget {
  const LiveLineChart({
    super.key,
    required this.series,
    required this.colors,
    this.maxY,
    this.thresholds = const [],
    this.height = 120,
  });

  final List<List<double>> series;
  final List<Color> colors;
  final double? maxY;
  final List<(double, Color)> thresholds;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    double top = maxY ?? 1;
    if (maxY == null) {
      for (final s in series) {
        for (final v in s) {
          top = max(top, v);
        }
      }
      top *= 1.15;
    }

    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: (AppConstants.chartPoints - 1).toDouble(),
          minY: 0,
          maxY: top,
          clipData: const FlClipData.all(),
          lineTouchData: const LineTouchData(enabled: false),
          titlesData: const FlTitlesData(show: false),
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
              strokeWidth: 1,
            ),
          ),
          extraLinesData: ExtraLinesData(
            horizontalLines: [
              for (final t in thresholds)
                HorizontalLine(
                  y: t.$1,
                  color: t.$2.withValues(alpha: 0.7),
                  strokeWidth: 1,
                  dashArray: [6, 4],
                ),
            ],
          ),
          lineBarsData: [
            for (var i = 0; i < series.length; i++)
              LineChartBarData(
                // Alineado a la derecha: lo más nuevo siempre al final.
                spots: [
                  for (var j = 0; j < series[i].length; j++)
                    FlSpot(
                      (AppConstants.chartPoints - series[i].length + j)
                          .toDouble(),
                      series[i][j],
                    ),
                ],
                isCurved: true,
                curveSmoothness: 0.2,
                color: colors[i],
                barWidth: i == 0 ? 1.5 : 3,
                dotData: const FlDotData(show: false),
              ),
          ],
        ),
        duration: Duration.zero, // sin animación: se redibuja 10 veces/seg
      ),
    );
  }
}

// ============================================================================
//  PODÓMETRO
// ============================================================================
class PedometerPanel extends StatelessWidget {
  const PedometerPanel({
    super.key,
    required this.reading,
    required this.fallbackSteps,
    required this.strideMeters,
    this.permissionGranted = true,
  });

  final PedometerReading reading;

  /// Pasos detectados por el acelerómetro (se usan si no hay podómetro).
  final int fallbackSteps;
  final double strideMeters;
  final bool permissionGranted;

  @override
  Widget build(BuildContext context) {
    final usingFallback = !permissionGranted || !reading.available;
    final steps = usingFallback ? fallbackSteps : reading.steps;
    final distance = usingFallback ? steps * strideMeters : reading.distanceMeters;

    return _PanelCard(
      icon: Icons.directions_walk,
      title: 'Podómetro',
      trailing: usingFallback
          ? const Tooltip(
              message: 'Pasos estimados con el acelerómetro',
              child: Chip(
                label: Text('Respaldo'),
                visualDensity: VisualDensity.compact,
              ),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                flex: 3,
                child: _Metric(value: '$steps', label: 'pasos', big: true),
              ),
              Expanded(
                flex: 2,
                child: _Metric(
                    value: Formatters.distance(distance), label: 'distancia'),
              ),
              Expanded(
                flex: 2,
                child: _Metric(
                  value: usingFallback ? '—' : reading.cadenceSpm.toStringAsFixed(0),
                  label: 'pasos/min',
                ),
              ),
            ],
          ),
          if (usingFallback) ...[
            const SizedBox(height: 10),
            _Unavailable(
              message: !permissionGranted
                  ? 'Sin permiso de actividad física: los pasos se estiman con el acelerómetro.'
                  : '${reading.error ?? 'Podómetro no disponible'}: los pasos se estiman con el acelerómetro.',
            ),
          ] else ...[
            const SizedBox(height: 8),
            Text(
              'El sensor del sistema puede tardar unos segundos en reportar.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }
}

// ============================================================================
//  ACELERÓMETRO
// ============================================================================
class AccelerometerPanel extends StatelessWidget {
  const AccelerometerPanel({
    super.key,
    required this.reading,
    required this.magnitudeHistory,
    required this.rmsHistory,
  });

  final AccelerometerReading reading;
  final List<double> magnitudeHistory;
  final List<double> rmsHistory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = AppTheme.intensityColor(reading.intensity);

    return _PanelCard(
      icon: Icons.speed,
      title: 'Acelerómetro',
      unavailableMessage: reading.available ? null : reading.error,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ----- Intensidad + estado activo/inactivo -----
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(AppTheme.intensityIcon(reading.intensity),
                    color: color, size: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(reading.intensity.label,
                          style: theme.textTheme.titleLarge?.copyWith(
                              color: color, fontWeight: FontWeight.bold)),
                      Text(reading.isActive ? 'Estado: ACTIVO' : 'Estado: INACTIVO',
                          style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                _Metric(
                    value: reading.rms.toStringAsFixed(2), label: 'RMS m/s²'),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ----- Ejes X, Y, Z -----
          Text('Aceleración triaxial (m/s², incluye gravedad)',
              style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          _AxisBar(axis: 'X', value: reading.x, maxAbs: 20, unit: 'm/s²', color: Colors.red),
          _AxisBar(axis: 'Y', value: reading.y, maxAbs: 20, unit: 'm/s²', color: Colors.green),
          _AxisBar(axis: 'Z', value: reading.z, maxAbs: 20, unit: 'm/s²', color: Colors.blue),
          const SizedBox(height: 14),

          // ----- Gráfica -----
          Row(
            children: [
              Text('Movimiento (últimos 10 s)', style: theme.textTheme.bodySmall),
              const Spacer(),
              _Legend(color: Colors.teal.shade200, text: 'Pico'),
              const SizedBox(width: 10),
              _Legend(color: color, text: 'RMS'),
            ],
          ),
          const SizedBox(height: 6),
          LiveLineChart(
            series: [magnitudeHistory, rmsHistory],
            colors: [Colors.teal.shade200, color],
            thresholds: [
              (AppConstants.restThreshold, AppTheme.intensityColor(Intensity.caminata)),
              (AppConstants.jogThreshold, AppTheme.intensityColor(Intensity.trote)),
            ],
          ),
          const SizedBox(height: 14),

          // ----- Zancadas -----
          Row(
            children: [
              Expanded(
                child: _Metric(
                    value: '${reading.detectedSteps}', label: 'zancadas detectadas'),
              ),
              Expanded(
                child: _Metric(
                    value: reading.cadenceSpm.toStringAsFixed(0),
                    label: 'ritmo de zancada (pasos/min)'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.text});
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 12, height: 4, color: color),
        const SizedBox(width: 4),
        Text(text, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

// ============================================================================
//  GIROSCOPIO
// ============================================================================
class GyroscopePanel extends StatelessWidget {
  const GyroscopePanel({
    super.key,
    required this.reading,
    required this.speedHistory,
  });

  final GyroscopeReading reading;
  final List<double> speedHistory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lateral = reading.lateralTiltDeg;
    final frontal = reading.frontalTiltDeg;

    return _PanelCard(
      icon: Icons.threesixty,
      title: 'Giroscopio',
      unavailableMessage: reading.available ? null : reading.error,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ----- Orientación visual -----
          Row(
            children: [
              // El teléfono dibujado gira igual que el real (inclinación lateral)
              // y se "aplana" según la inclinación frontal.
              SizedBox(
                width: 90,
                height: 110,
                child: Center(
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.002)
                      ..rotateX(frontal.clamp(-90.0, 90.0).toDouble() * pi / 180)
                      ..rotateZ(-lateral * pi / 180),
                    child: Container(
                      width: 46,
                      height: 86,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(alpha: 0.2),
                        border: Border.all(
                            color: theme.colorScheme.primary, width: 3),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.arrow_upward,
                          color: theme.colorScheme.primary),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(reading.posture,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text('Inclinación frontal: ${frontal.toStringAsFixed(0)}°'),
                    Text(
                      'Inclinación lateral: ${lateral.abs().toStringAsFixed(0)}° '
                      '${lateral.abs() < 3 ? '' : (lateral > 0 ? '(izquierda)' : '(derecha)')}',
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          reading.turnRateDeg.abs() < AppConstants.turnRateMinDeg
                              ? Icons.pause_circle_outline
                              : (reading.turnRateDeg > 0
                                  ? Icons.rotate_left
                                  : Icons.rotate_right),
                          size: 20,
                        ),
                        const SizedBox(width: 4),
                        Flexible(child: Text(reading.turnLabel)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // ----- Velocidad angular por eje -----
          Text('Velocidad angular (rad/s)', style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          _AxisBar(axis: 'X', value: reading.x, maxAbs: 6, unit: 'rad/s', color: Colors.red),
          _AxisBar(axis: 'Y', value: reading.y, maxAbs: 6, unit: 'rad/s', color: Colors.green),
          _AxisBar(axis: 'Z', value: reading.z, maxAbs: 6, unit: 'rad/s', color: Colors.blue),
          const SizedBox(height: 14),

          Text('Velocidad de giro (°/s, últimos 10 s)',
              style: theme.textTheme.bodySmall),
          const SizedBox(height: 6),
          LiveLineChart(
            series: [speedHistory],
            colors: [theme.colorScheme.primary],
            height: 90,
          ),
          const SizedBox(height: 14),

          Row(
            children: [
              Expanded(
                child: _Metric(
                    value: '${reading.angularSpeedDeg.toStringAsFixed(0)}°/s',
                    label: 'velocidad angular'),
              ),
              Expanded(
                child: _Metric(value: '${reading.turns}', label: 'giros detectados'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================================
//  GPS Y MAPA
// ============================================================================
class GpsPanel extends StatelessWidget {
  const GpsPanel({
    super.key,
    required this.reading,
    required this.route,
    required this.enabled,
    required this.onEnable,
    this.mapHeight = 280,
  });

  final LocationReading reading;
  final List<RoutePoint> route;

  /// ¿El usuario ya activó el GPS en esta pantalla (permiso + GPS encendido)?
  final bool enabled;
  final VoidCallback onEnable;
  final double mapHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (!enabled || !reading.available) {
      return _PanelCard(
        icon: Icons.map_outlined,
        title: 'GPS y ruta',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (reading.error != null) ...[
              _Unavailable(message: reading.error!),
              const SizedBox(height: 12),
            ] else
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'Activa el GPS para ver tu ubicación y trazar la ruta en el mapa.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            FilledButton.icon(
              onPressed: onEnable,
              icon: const Icon(Icons.location_on),
              label: const Text('Activar GPS'),
            ),
          ],
        ),
      );
    }

    final signalOk = !reading.waitingFix;
    return _PanelCard(
      icon: Icons.map_outlined,
      title: 'GPS y ruta',
      trailing: Chip(
        visualDensity: VisualDensity.compact,
        avatar: Icon(
          signalOk ? Icons.gps_fixed : Icons.gps_not_fixed,
          size: 18,
          color: signalOk ? AppTheme.success : AppTheme.warning,
        ),
        label: Text(reading.accuracyMeters > 0
            ? '±${reading.accuracyMeters.toStringAsFixed(0)} m'
            : 'Sin señal'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LiveMap(
            route: route,
            currentLat: reading.latitude,
            currentLng: reading.longitude,
            accuracyMeters: reading.accuracyMeters,
            height: mapHeight,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _Metric(
                    value: Formatters.distance(reading.distanceMeters),
                    label: 'distancia GPS'),
              ),
              Expanded(
                child: _Metric(
                    value: Formatters.speed(reading.speedMps),
                    label: 'velocidad'),
              ),
              Expanded(
                child: _Metric(
                    value: Formatters.pace(reading.avgSpeedMps),
                    label: 'ritmo /km'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (reading.hasPosition)
            Text(
              'Lat ${reading.latitude!.toStringAsFixed(6)}, '
              'Lng ${reading.longitude!.toStringAsFixed(6)}  ·  '
              '${reading.points} puntos',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          if (reading.waitingFix && reading.hasPosition)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Señal débil: los puntos se agregan cuando la precisión sea ≤ '
                '${AppConstants.gpsMaxAccuracyM.toStringAsFixed(0)} m. '
                'Sal a un lugar abierto.',
                style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.warning),
              ),
            ),
        ],
      ),
    );
  }
}
