import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/lifecycle/sensor_lifecycle_mixin.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/session_provider.dart';
import '../../services/permission_service.dart';
import '../../services/sensors/accelerometer_service.dart';
import '../../services/sensors/gyroscope_service.dart';
import '../../services/sensors/location_service.dart';
import '../../services/sensors/pedometer_service.dart';
import '../../widgets/permission_dialog.dart';
import 'widgets/sensor_panel.dart';

/// Monitor de sensores en tiempo real (podómetro, acelerómetro, giroscopio).
/// Los sensores se pausan solos en segundo plano o al salir (SensorLifecycleMixin).
class SensorsScreen extends StatefulWidget {
  const SensorsScreen({super.key});

  @override
  State<SensorsScreen> createState() => _SensorsScreenState();
}

class _SensorsScreenState extends State<SensorsScreen>
    with SensorLifecycleMixin<SensorsScreen> {
  late final PedometerService _pedometer;
  late final AccelerometerService _accelerometer;
  late final GyroscopeService _gyroscope;
  late final LocationService _location;
  late final double _stride;

  final List<StreamSubscription<dynamic>> _subs = [];
  bool _activityGranted = false;
  bool _gpsEnabled = false;

  @override
  void initState() {
    super.initState();
    _stride = context.read<SessionProvider>().user?.strideMeters ?? 0.7;
    _pedometer = PedometerService(strideMeters: _stride);
    _accelerometer = AccelerometerService();
    _gyroscope = GyroscopeService(accelerometer: _accelerometer);
    _location = LocationService();

    // Cada lectura (ya limitada a 10 por segundo) redibuja la pantalla.
    _subs
      ..add(_pedometer.stream.listen((_) => _redraw()))
      ..add(_accelerometer.stream.listen((_) => _redraw()))
      ..add(_gyroscope.stream.listen((_) => _redraw()))
      ..add(_location.stream.listen((_) => _redraw()));

    WidgetsBinding.instance.addPostFrameCallback((_) => _askActivityPermission());
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  Future<void> _askActivityPermission() async {
    final granted = await ensurePermission(context, AppPermission.activity);
    if (!mounted) return;
    setState(() => _activityGranted = granted);
    if (granted && sensorsRunning) _pedometer.start();

    // Si la ubicación YA estaba concedida y el GPS encendido, se activa sin
    // preguntar. Si no, el usuario lo activa con el botón del panel.
    final permissions = context.read<PermissionService>();
    if (await permissions.isGranted(AppPermission.location) &&
        await permissions.isGpsEnabled()) {
      _enableGps(alreadyGranted: true);
    }
  }

  /// Pide permiso de ubicación (con diálogo informativo) y revisa el GPS.
  Future<void> _enableGps({bool alreadyGranted = false}) async {
    if (!alreadyGranted) {
      if (!await ensurePermission(context, AppPermission.location)) return;
      if (!mounted) return;
      if (!await ensureGpsEnabled(context)) return;
    }
    if (!mounted) return;
    setState(() => _gpsEnabled = true);
    if (sensorsRunning) _location.start();
  }

  // ---------------- SensorLifecycleMixin ----------------
  @override
  void onStartSensors() {
    _accelerometer.start();
    _gyroscope.start();
    if (_activityGranted) _pedometer.start();
    if (_gpsEnabled) _location.start();
  }

  @override
  void onStopSensors() {
    _pedometer.stop();
    _accelerometer.stop();
    _gyroscope.stop();
    _location.stop();
  }

  @override
  void onSensorStateChanged(bool running) => _redraw();

  void _reset() {
    _pedometer.reset();
    _accelerometer.reset();
    _gyroscope.reset();
    _location.reset();
    _redraw();
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose(); // el mixin detiene los sensores aquí
    _pedometer.dispose();
    _accelerometer.dispose();
    _gyroscope.dispose();
    _location.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Monitor de sensores'),
        actions: [
          IconButton(
            tooltip: 'Reiniciar contadores',
            onPressed: _reset,
            icon: const Icon(Icons.restart_alt),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          _StatusBanner(running: sensorsRunning),
          const SizedBox(height: 12),
          GpsPanel(
            reading: _location.last,
            route: _location.route,
            enabled: _gpsEnabled,
            onEnable: () => _enableGps(),
          ),
          const SizedBox(height: 12),
          PedometerPanel(
            reading: _pedometer.last,
            fallbackSteps: _accelerometer.last.detectedSteps,
            strideMeters: _stride,
            permissionGranted: _activityGranted,
          ),
          const SizedBox(height: 12),
          AccelerometerPanel(
            reading: _accelerometer.last,
            magnitudeHistory: _accelerometer.magnitudeHistory,
            rmsHistory: _accelerometer.rmsHistory,
          ),
          const SizedBox(height: 12),
          GyroscopePanel(
            reading: _gyroscope.last,
            speedHistory: _gyroscope.speedHistory,
          ),
        ],
      ),
    );
  }
}

/// Indica si los sensores están escuchando (útil para demostrar el RNF-01).
class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.running});
  final bool running;

  @override
  Widget build(BuildContext context) {
    final color = running ? AppTheme.success : AppTheme.warning;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(running ? Icons.sensors : Icons.pause_circle, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              running
                  ? 'Sensores activos (50 Hz, pantalla a 10 Hz)'
                  : 'Sensores en pausa para ahorrar batería',
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
