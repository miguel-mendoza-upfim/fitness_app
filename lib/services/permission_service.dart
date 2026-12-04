import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

/// Permisos del sistema que usa la app (RNF-02 / Criterio 6).
enum AppPermission {
  location,
  activity;

  String get title => switch (this) {
        AppPermission.location => 'Ubicación',
        AppPermission.activity => 'Actividad física',
      };

  /// Texto del diálogo informativo que se muestra ANTES del diálogo del sistema.
  String get rationale => switch (this) {
        AppPermission.location =>
          'Usamos tu ubicación (GPS) únicamente mientras entrenas para:\n\n'
              '• Dibujar tu recorrido en el mapa en tiempo real.\n'
              '• Calcular la distancia y la velocidad.\n\n'
              'Tu ubicación se guarda solo en este teléfono. Te recomendamos '
              'elegir "Ubicación precisa" y "Mientras la app está en uso".',
        AppPermission.activity =>
          'Necesitamos acceso a tu actividad física para usar el podómetro '
              'del teléfono y contar tus pasos durante el entrenamiento.\n\n'
              'Con tus pasos y tu estatura estimamos la distancia recorrida.',
      };

  Permission get _permission => switch (this) {
        AppPermission.location => Permission.locationWhenInUse,
        AppPermission.activity => Permission.activityRecognition,
      };
}

/// Envoltura de permission_handler + geolocator.
/// No usa BuildContext: los diálogos viven en widgets/permission_dialog.dart.
class PermissionService {
  Future<PermissionStatus> status(AppPermission p) async {
    try {
      return await p._permission.status;
    } catch (_) {
      return PermissionStatus.denied;
    }
  }

  /// Muestra el diálogo del SISTEMA.
  Future<PermissionStatus> request(AppPermission p) async {
    try {
      return await p._permission.request();
    } catch (_) {
      return PermissionStatus.denied;
    }
  }

  Future<bool> isGranted(AppPermission p) async {
    final s = await status(p);
    return s.isGranted || s.isLimited;
  }

  /// ¿El GPS del teléfono está encendido? (es distinto al permiso)
  Future<bool> isGpsEnabled() async {
    try {
      return await Geolocator.isLocationServiceEnabled();
    } catch (_) {
      return false;
    }
  }

  /// Android 12+: el usuario puede dar ubicación "aproximada" en vez de precisa.
  Future<bool> isLocationPrecise() async {
    try {
      final accuracy = await Geolocator.getLocationAccuracy();
      return accuracy == LocationAccuracyStatus.precise;
    } catch (_) {
      return true; // si no se puede saber, no molestamos al usuario
    }
  }

  Future<bool> openSettings() => openAppSettings();

  Future<bool> openGpsSettings() => Geolocator.openLocationSettings();
}
