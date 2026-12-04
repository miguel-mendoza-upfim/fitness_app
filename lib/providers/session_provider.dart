import 'package:flutter/foundation.dart';

import '../data/models/user_account.dart';
import '../data/repositories/account_repository.dart';
import '../data/repositories/workout_repository.dart';
import '../services/biometric_service.dart';

/// Estado de la sesión: quién está dentro y cómo entra.
/// Las pantallas NO tocan SharedPreferences ni local_auth directamente: pasan por aquí.
class SessionProvider extends ChangeNotifier {
  SessionProvider({
    required AccountRepository accounts,
    required WorkoutRepository workouts,
    required BiometricService biometric,
  })  : _accounts = accounts,
        _workouts = workouts,
        _biometric = biometric;

  final AccountRepository _accounts;
  final WorkoutRepository _workouts;
  final BiometricService _biometric;

  UserAccount? _user;

  /// Usuario con sesión iniciada (null = nadie dentro).
  UserAccount? get user => _user;
  bool get isLoggedIn => _user != null;

  /// Cuenta guardada en el teléfono (aunque no haya sesión).
  bool get hasAccount => _accounts.hasAccount;
  UserAccount? get storedAccount => _accounts.currentAccount;

  // ------------------------- Biometría: consultas -------------------------
  bool get biometricEnabled => _accounts.isBiometricEnabled;
  List<BiometricMethod> get enabledMethods => _accounts.enabledMethods;
  bool isMethodEnabled(BiometricMethod m) => _accounts.isMethodEnabled(m);

  BiometricService get biometric => _biometric;

  // ------------------------- Registro -------------------------
  Future<void> register({
    required String name,
    required String email,
    required String password,
    required double heightCm,
    required double weightKg,
  }) async {
    _user = await _accounts.register(
      name: name,
      email: email,
      password: password,
      heightCm: heightCm,
      weightKg: weightKg,
    );
    await _accounts.startSession();
    notifyListeners();
  }

  // ------------------------- Login -------------------------
  /// Lanza AccountException con el mensaje de error.
  Future<void> loginWithPassword(String email, String password) async {
    _user = _accounts.validateCredentials(email, password);
    await _accounts.startSession();
    notifyListeners();
  }

  /// Entra con el método elegido (solo si el usuario lo activó en "Mi cuenta").
  /// Con una sola cuenta en el teléfono, entra directo a ella.
  Future<BiometricResult> loginWithBiometrics(BiometricMethod method) async {
    if (!_accounts.hasAccount) {
      return const BiometricResult.failure('No hay ninguna cuenta registrada.');
    }
    if (!_accounts.isMethodEnabled(method)) {
      return BiometricResult.failure(
          '${method.label} no está activado. Actívalo desde Mi cuenta.');
    }
    final result = await _biometric.authenticate(
      method: method,
      reason: 'Confirma tu identidad para entrar a tu perfil',
    );
    if (result.success) {
      _user = _accounts.currentAccount;
      await _accounts.startSession();
      notifyListeners();
      return const BiometricResult.success('¡Bienvenido! Identidad verificada');
    }
    return result;
  }

  Future<void> logout() async {
    await _accounts.endSession();
    _user = null;
    notifyListeners();
  }

  // ------------------------- Biometría (Mi cuenta) -------------------------
  /// Pide la biometría UNA vez para confirmar que el dueño es quien la activa.
  Future<BiometricResult> enableMethod(BiometricMethod method) async {
    final result = await _biometric.authenticate(
      method: method,
      reason: 'Confirma tu identidad para activar: ${method.label}',
    );
    if (result.success) {
      await _accounts.setMethodEnabled(method, true);
      _user = _accounts.currentAccount;
      notifyListeners();
      return BiometricResult.success('${method.label} activado');
    }
    return result;
  }

  Future<void> disableMethod(BiometricMethod method) async {
    await _accounts.setMethodEnabled(method, false);
    _user = _accounts.currentAccount;
    notifyListeners();
  }

  // ------------------------- Perfil -------------------------
  Future<void> updateProfile({
    String? name,
    double? heightCm,
    double? weightKg,
  }) async {
    _user = await _accounts.updateProfile(
        name: name, heightCm: heightCm, weightKg: weightKg);
    notifyListeners();
  }

  /// Borra cuenta + historial completo del teléfono.
  Future<void> deleteAccount() async {
    final email = _accounts.currentAccount?.email;
    if (email != null) await _workouts.deleteAllForUser(email);
    await _accounts.deleteAccount();
    _user = null;
    notifyListeners();
  }
}
