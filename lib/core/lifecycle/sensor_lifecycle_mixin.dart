import 'package:flutter/widgets.dart';

/// Observador de rutas: avisa cuando otra pantalla tapa a la actual.
/// Se registra en MaterialApp.navigatorObservers (app.dart).
final RouteObserver<ModalRoute<void>> appRouteObserver =
    RouteObserver<ModalRoute<void>>();

/// RNF-01 / Criterio 9: Optimización de batería.
///
/// Cualquier pantalla que use sensores agrega este mixin y SOLO implementa
/// [onStartSensors] y [onStopSensors]. El mixin se encarga de:
///   • Detener los sensores cuando la app pasa a segundo plano (equivale a onPause).
///   • Detener los sensores cuando se abre otra pantalla encima.
///   • Reanudarlos al regresar.
///   • Detenerlos SIEMPRE en dispose (al salir de la pantalla).
mixin SensorLifecycleMixin<T extends StatefulWidget> on State<T>
    implements RouteAware {
  AppLifecycleListener? _appListener;
  ModalRoute<void>? _route;

  bool _appInForeground = true;
  bool _routeOnTop = true;
  bool _sensorsRunning = false;

  /// ¿Los sensores están escuchando en este momento?
  bool get sensorsRunning => _sensorsRunning;

  /// Condición extra opcional (p. ej. el entrenamiento está en pausa).
  bool get wantsSensors => true;

  /// Suscribir listeners / streams.
  void onStartSensors();

  /// Cancelar listeners / streams.
  void onStopSensors();

  /// Se llama cada vez que los sensores se encienden o apagan.
  void onSensorStateChanged(bool running) {}

  @override
  void initState() {
    super.initState();
    _appListener = AppLifecycleListener(onStateChange: (state) {
      // paused / hidden / detached = segundo plano → apagar sensores.
      // inactive (p. ej. un diálogo del sistema encima) no cuenta.
      _appInForeground = state == AppLifecycleState.resumed ||
          state == AppLifecycleState.inactive;
      updateSensorState();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => updateSensorState());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null && route != _route) {
      if (_route != null) appRouteObserver.unsubscribe(this);
      _route = route;
      appRouteObserver.subscribe(this, route);
    }
  }

  /// Enciende o apaga los sensores según el estado actual.
  void updateSensorState() {
    if (!mounted) return;
    final shouldRun = _appInForeground && _routeOnTop && wantsSensors;
    if (shouldRun && !_sensorsRunning) {
      _sensorsRunning = true;
      onStartSensors();
      onSensorStateChanged(true);
    } else if (!shouldRun && _sensorsRunning) {
      _sensorsRunning = false;
      onStopSensors();
      onSensorStateChanged(false);
    }
  }

  // ---------------- RouteAware ----------------
  @override
  void didPushNext() {
    _routeOnTop = false; // otra pantalla se abrió encima
    updateSensorState();
  }

  @override
  void didPopNext() {
    _routeOnTop = true; // regresamos a esta pantalla
    updateSensorState();
  }

  @override
  void didPush() {}

  @override
  void didPop() {}

  @override
  void dispose() {
    _appListener?.dispose();
    appRouteObserver.unsubscribe(this);
    if (_sensorsRunning) {
      _sensorsRunning = false;
      onStopSensors();
    }
    super.dispose();
  }
}
