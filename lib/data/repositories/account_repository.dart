import '../../core/constants/app_constants.dart';
import '../../core/utils/password_hasher.dart';
import '../../core/utils/password_validator.dart';
import '../local/prefs_storage.dart';
import '../models/user_account.dart';

/// Error con mensaje listo para mostrarse al usuario.
class AccountException implements Exception {
  final String message;
  const AccountException(this.message);

  @override
  String toString() => message;
}

/// Reglas de negocio de la cuenta ÚNICA del dispositivo.
class AccountRepository {
  AccountRepository(this._storage);

  final PrefsStorage _storage;

  bool get hasAccount => _storage.hasAccount;
  UserAccount? get currentAccount => _storage.readAccount();

  // ------------------------- Registro -------------------------
  Future<UserAccount> register({
    required String name,
    required String email,
    required String password,
    required double heightCm,
    required double weightKg,
  }) async {
    if (_storage.hasAccount) {
      throw const AccountException(
          'Ya existe una cuenta registrada en este dispositivo.');
    }
    final cleanName = name.trim();
    final cleanEmail = _normalize(email);

    if (cleanName.isEmpty) {
      throw const AccountException('Escribe tu nombre.');
    }
    if (!isValidEmail(cleanEmail)) {
      throw const AccountException('El correo no es válido.');
    }
    final unmet = PasswordValidator.unmetRules(password);
    if (unmet.isNotEmpty) {
      throw AccountException(
          'La contraseña no cumple: ${unmet.join(', ').toLowerCase()}.');
    }
    if (heightCm < 100 || heightCm > 250) {
      throw const AccountException('La estatura debe estar entre 100 y 250 cm.');
    }
    if (!isValidWeight(weightKg)) {
      throw const AccountException('El peso debe estar entre 30 y 300 kg.');
    }

    final salt = PasswordHasher.generateSalt();
    await _storage.saveAccount(
      name: cleanName,
      email: cleanEmail,
      passwordHash: PasswordHasher.hash(password, salt),
      salt: salt,
      heightCm: heightCm,
      weightKg: weightKg,
      createdAt: DateTime.now(),
    );
    return _storage.readAccount()!;
  }

  // ------------------------- Login -------------------------
  /// Valida correo + contraseña. Lanza AccountException si algo falla.
  UserAccount validateCredentials(String email, String password) {
    final account = _storage.readAccount();
    final hash = _storage.passwordHash;
    final salt = _storage.salt;

    if (account == null || hash == null || salt == null) {
      throw const AccountException('No hay ninguna cuenta registrada.');
    }
    final ok = account.email == _normalize(email) &&
        PasswordHasher.verify(
          password: password,
          salt: salt,
          expectedHash: hash,
        );
    if (!ok) {
      throw const AccountException('Correo o contraseña incorrectos.');
    }
    return account;
  }

  // ------------------------- Sesión -------------------------
  bool get isSessionActive => _storage.sessionActive;
  Future<void> startSession() => _storage.setSessionActive(true);
  Future<void> endSession() => _storage.setSessionActive(false);

  // ------------------------- Biometría -------------------------
  bool isMethodEnabled(BiometricMethod method) =>
      _storage.isMethodEnabled(method);

  /// ¿Hay al menos un método biométrico activado?
  bool get isBiometricEnabled =>
      BiometricMethod.values.any(_storage.isMethodEnabled);

  List<BiometricMethod> get enabledMethods =>
      BiometricMethod.values.where(_storage.isMethodEnabled).toList();

  /// Solo se llama DESPUÉS de validar la biometría en "Mi cuenta".
  Future<void> setMethodEnabled(BiometricMethod method, bool value) =>
      _storage.setMethodEnabled(method, value);

  // ------------------------- Perfil -------------------------
  Future<UserAccount> updateProfile({
    String? name,
    double? heightCm,
    double? weightKg,
  }) async {
    if (weightKg != null && !isValidWeight(weightKg)) {
      throw const AccountException('El peso debe estar entre 30 y 300 kg.');
    }
    await _storage.updateProfile(
        name: name?.trim(), heightCm: heightCm, weightKg: weightKg);
    return _storage.readAccount()!;
  }

  /// Borra la cuenta (el historial se borra desde WorkoutRepository).
  Future<void> deleteAccount() => _storage.clearAccount();

  // ------------------------- Utilidades -------------------------
  static bool isValidWeight(double kg) =>
      kg >= AppConstants.minWeightKg && kg <= AppConstants.maxWeightKg;

  static bool isValidEmail(String email) =>
      RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$').hasMatch(email.trim());

  static String _normalize(String email) => email.trim().toLowerCase();
}
