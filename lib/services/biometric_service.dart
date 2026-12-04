import 'dart:io' show Platform;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';

import '../core/constants/app_constants.dart';

export '../core/constants/app_constants.dart' show BiometricMethod;

/// Resultado de un intento de autenticación (para mostrar alertas de éxito/fallo).
class BiometricResult {
  final bool success;
  final bool cancelled; // el usuario cerró el diálogo (no es un error grave)
  final String message;

  const BiometricResult._(this.success, this.cancelled, this.message);

  const BiometricResult.success([String message = 'Identidad verificada'])
      : this._(true, false, message);
  const BiometricResult.failure(String message) : this._(false, false, message);
  const BiometricResult.cancelled([String message = 'Autenticación cancelada'])
      : this._(false, true, message);
}

/// Estado de UN método (huella o rostro) en este teléfono.
class MethodStatus {
  final bool hasHardware; // el teléfono tiene el sensor y lo expone a las apps
  final bool usable; // además hay biometría registrada → se puede activar
  final String message;
  const MethodStatus(this.hasHardware, this.usable, this.message);
}

/// Estado de los dos métodos.
class BiometricCapabilities {
  final MethodStatus fingerprint;
  final MethodStatus face;
  const BiometricCapabilities(this.fingerprint, this.face);

  MethodStatus of(BiometricMethod m) =>
      m == BiometricMethod.fingerprint ? fingerprint : face;
}

/// RF-01: Autenticación biométrica con local_auth (Biometric API de Android).
/// biometricOnly: true → SOLO biometría. NUNCA PIN, patrón ni contraseña del celular.
///
/// Huella y rostro se ofrecen como opciones separadas. Se detecta qué sensores
/// tiene el teléfono y cuáles permite usar en apps:
///   - Huella: 'android.hardware.fingerprint'
///   - Rostro: 'android.hardware.biometrics.face' (solo lo declaran los equipos
///     cuyo rostro es seguro para apps, p. ej. Samsung o Pixel). Los teléfonos con
///     desbloqueo facial "solo para pantalla" no lo declaran → opción deshabilitada.
class BiometricService {
  final LocalAuthentication _auth = LocalAuthentication();
  final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();

  static const _featureFingerprint = 'android.hardware.fingerprint';
  static const _featureFace = 'android.hardware.biometrics.face';

  /// Revisa qué métodos hay y si se pueden usar (RNF-04: nunca truena).
  Future<BiometricCapabilities> getCapabilities() async {
    try {
      final supported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      final enrolled = await _auth.getAvailableBiometrics();

      bool fpHardware;
      bool faceHardware;
      if (Platform.isAndroid) {
        final features = (await _deviceInfo.androidInfo).systemFeatures;
        fpHardware = features.contains(_featureFingerprint);
        faceHardware = features.contains(_featureFace);
      } else {
        // iOS reporta exactamente cuál tiene (Face ID o Touch ID).
        fpHardware = enrolled.contains(BiometricType.fingerprint);
        faceHardware = enrolled.contains(BiometricType.face);
      }

      // Algunos equipos dicen exactamente qué está registrado; Android casi
      // siempre solo dice "strong/weak". En ese caso, si hay biometría
      // registrada y existe el sensor, el método se considera utilizable.
      final explicit = enrolled.contains(BiometricType.fingerprint) ||
          enrolled.contains(BiometricType.face);
      final anyEnrolled = supported && canCheck && enrolled.isNotEmpty;

      bool enrolledFor(BiometricType type) =>
          explicit ? enrolled.contains(type) : anyEnrolled;

      return BiometricCapabilities(
        _status(
          hasHardware: fpHardware,
          enrolled: enrolledFor(BiometricType.fingerprint),
          noHardwareMsg: 'Este teléfono no tiene lector de huella.',
          notEnrolledMsg:
              'No tienes huellas registradas. Regístralas en Ajustes > Seguridad.',
        ),
        _status(
          hasHardware: faceHardware,
          enrolled: enrolledFor(BiometricType.face),
          noHardwareMsg:
              'Este teléfono no permite usar el reconocimiento facial en apps.',
          notEnrolledMsg:
              'No tienes un rostro registrado. Regístralo en Ajustes > Seguridad.',
        ),
      );
    } catch (_) {
      const error = MethodStatus(
          false, false, 'No se pudo consultar la biometría del dispositivo.');
      return const BiometricCapabilities(error, error);
    }
  }

  MethodStatus _status({
    required bool hasHardware,
    required bool enrolled,
    required String noHardwareMsg,
    required String notEnrolledMsg,
  }) {
    if (!hasHardware) return MethodStatus(false, false, noHardwareMsg);
    if (!enrolled) return MethodStatus(true, false, notEnrolledMsg);
    return const MethodStatus(true, true, 'Disponible');
  }

  /// Muestra el diálogo biométrico del sistema para el método elegido.
  Future<BiometricResult> authenticate({
    required BiometricMethod method,
    required String reason,
  }) async {
    final status = (await getCapabilities()).of(method);
    if (!status.usable) return BiometricResult.failure(status.message);

    final isFace = method == BiometricMethod.face;
    try {
      final ok = await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true, // ← bloquea PIN / patrón / contraseña
        persistAcrossBackgrounding: true,
        authMessages: [
          AndroidAuthMessages(
            signInTitle: isFace
                ? 'Reconocimiento facial'
                : 'Huella dactilar',
            signInHint: isFace
                ? 'Mira a la cámara frontal'
                : 'Coloca tu dedo en el lector',
            cancelButton: 'Cancelar',
          ),
        ],
      );
      return ok
          ? const BiometricResult.success()
          : const BiometricResult.failure('No se pudo verificar tu identidad.');
    } on LocalAuthException catch (e) {
      if (e.code == LocalAuthExceptionCode.userCanceled ||
          e.code == LocalAuthExceptionCode.systemCanceled) {
        return const BiometricResult.cancelled();
      }
      return BiometricResult.failure(_messageFor(e.code));
    } catch (e) {
      return BiometricResult.failure('Error inesperado: $e');
    }
  }

  String _messageFor(LocalAuthExceptionCode code) {
    switch (code) {
      case LocalAuthExceptionCode.noBiometricHardware:
        return 'Este dispositivo no tiene sensor biométrico.';
      case LocalAuthExceptionCode.noBiometricsEnrolled:
      case LocalAuthExceptionCode.noCredentialsSet:
        return 'No tienes huella ni rostro registrados en el teléfono.';
      case LocalAuthExceptionCode.temporaryLockout:
        return 'Demasiados intentos fallidos. Espera unos segundos e inténtalo de nuevo.';
      case LocalAuthExceptionCode.biometricLockout:
        return 'Biometría bloqueada por intentos fallidos. Desbloquea tu teléfono con tu PIN y vuelve a intentarlo, o entra con tu contraseña.';
      case LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable:
        return 'El sensor biométrico no está disponible en este momento.';
      case LocalAuthExceptionCode.timeout:
        return 'Se agotó el tiempo. Inténtalo de nuevo.';
      case LocalAuthExceptionCode.authInProgress:
        return 'Ya hay una autenticación en curso.';
      case LocalAuthExceptionCode.uiUnavailable:
        return 'No se pudo mostrar el diálogo biométrico.';
      case LocalAuthExceptionCode.userRequestedFallback:
        return 'Usa tu contraseña para iniciar sesión.';
      default:
        return 'No se pudo completar la autenticación.';
    }
  }
}
