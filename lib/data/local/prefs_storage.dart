import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../models/user_account.dart';

/// Envoltura de SharedPreferences: aquí vive la cuenta única y la sesión.
class PrefsStorage {
  PrefsStorage._(this._prefs);

  final SharedPreferences _prefs;

  /// Se crea una sola vez en main.dart.
  static Future<PrefsStorage> create() async {
    final prefs = await SharedPreferences.getInstance();
    return PrefsStorage._(prefs);
  }

  // ------------------------- Cuenta -------------------------
  bool get hasAccount => _prefs.containsKey(AppConstants.kUserEmail);

  Future<void> saveAccount({
    required String name,
    required String email,
    required String passwordHash,
    required String salt,
    required double heightCm,
    required double weightKg,
    required DateTime createdAt,
  }) async {
    await _prefs.setString(AppConstants.kUserName, name);
    await _prefs.setString(AppConstants.kUserEmail, email);
    await _prefs.setString(AppConstants.kUserPasswordHash, passwordHash);
    await _prefs.setString(AppConstants.kUserSalt, salt);
    await _prefs.setDouble(AppConstants.kUserHeightCm, heightCm);
    await _prefs.setDouble(AppConstants.kUserWeightKg, weightKg);
    await _prefs.setInt(
        AppConstants.kUserCreatedAt, createdAt.millisecondsSinceEpoch);
    // Por regla de negocio, huella y rostro inician DESACTIVADOS.
    for (final m in BiometricMethod.values) {
      await _prefs.setBool(m.prefsKey, false);
    }
  }

  UserAccount? readAccount() {
    final email = _prefs.getString(AppConstants.kUserEmail);
    if (email == null) return null;
    return UserAccount(
      name: _prefs.getString(AppConstants.kUserName) ?? '',
      email: email,
      heightCm: _prefs.getDouble(AppConstants.kUserHeightCm) ?? 0,
      weightKg: _prefs.getDouble(AppConstants.kUserWeightKg) ?? 0,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        _prefs.getInt(AppConstants.kUserCreatedAt) ?? 0,
      ),
      fingerprintEnabled: isMethodEnabled(BiometricMethod.fingerprint),
      faceEnabled: isMethodEnabled(BiometricMethod.face),
    );
  }

  Future<void> updateProfile({
    String? name,
    double? heightCm,
    double? weightKg,
  }) async {
    if (name != null) await _prefs.setString(AppConstants.kUserName, name);
    if (heightCm != null) {
      await _prefs.setDouble(AppConstants.kUserHeightCm, heightCm);
    }
    if (weightKg != null) {
      await _prefs.setDouble(AppConstants.kUserWeightKg, weightKg);
    }
  }

  String? get passwordHash => _prefs.getString(AppConstants.kUserPasswordHash);
  String? get salt => _prefs.getString(AppConstants.kUserSalt);

  // ------------------------- Biometría (por método) -------------------------
  bool isMethodEnabled(BiometricMethod method) =>
      _prefs.getBool(method.prefsKey) ?? false;

  Future<void> setMethodEnabled(BiometricMethod method, bool value) =>
      _prefs.setBool(method.prefsKey, value);

  // ------------------------- Sesión -------------------------
  bool get sessionActive =>
      _prefs.getBool(AppConstants.kSessionActive) ?? false;

  Future<void> setSessionActive(bool value) =>
      _prefs.setBool(AppConstants.kSessionActive, value);

  // ------------------------- Borrar todo -------------------------
  Future<void> clearAccount() async {
    for (final key in [
      AppConstants.kUserName,
      AppConstants.kUserEmail,
      AppConstants.kUserPasswordHash,
      AppConstants.kUserSalt,
      AppConstants.kUserHeightCm,
      AppConstants.kUserWeightKg,
      AppConstants.kUserCreatedAt,
      AppConstants.kFingerprintEnabled,
      AppConstants.kFaceEnabled,
      AppConstants.kSessionActive,
      'biometric_enabled', // clave vieja de la versión anterior
    ]) {
      await _prefs.remove(key);
    }
  }
}
