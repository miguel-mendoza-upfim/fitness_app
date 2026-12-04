import '../../core/constants/app_constants.dart';

/// Datos públicos de la cuenta (la contraseña NO viaja en este modelo).
class UserAccount {
  final String name;
  final String email;
  final double heightCm;
  final double weightKg; // 0 = aún no registrado
  final DateTime createdAt;
  final bool fingerprintEnabled;
  final bool faceEnabled;

  const UserAccount({
    required this.name,
    required this.email,
    required this.heightCm,
    this.weightKg = 0,
    required this.createdAt,
    this.fingerprintEnabled = false,
    this.faceEnabled = false,
  });

  /// ¿Ya registró su peso? (necesario para calcular calorías)
  bool get hasWeight => weightKg > 0;

  /// ¿Tiene activado al menos un método biométrico?
  bool get biometricEnabled => fingerprintEnabled || faceEnabled;

  bool isEnabled(BiometricMethod method) => switch (method) {
        BiometricMethod.fingerprint => fingerprintEnabled,
        BiometricMethod.face => faceEnabled,
      };

  /// Longitud de paso estimada en metros (para calcular distancia con pasos).
  double get strideMeters => heightCm > 0
      ? (heightCm / 100) * AppConstants.strideFactor
      : AppConstants.defaultStrideMeters;

  @override
  String toString() =>
      'UserAccount(name: $name, email: $email, height: $heightCm, weight: $weightKg, '
      'huella: $fingerprintEnabled, rostro: $faceEnabled)';
}
