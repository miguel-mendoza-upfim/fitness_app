import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// La contraseña NUNCA se guarda en texto plano.
/// Se guarda: salt aleatorio + SHA-256(salt:contraseña).
class PasswordHasher {
  PasswordHasher._();

  /// Genera un "salt" aleatorio y seguro (distinto para cada cuenta).
  static String generateSalt([int length = 16]) {
    final random = Random.secure();
    final bytes = List<int>.generate(length, (_) => random.nextInt(256));
    return base64UrlEncode(bytes);
  }

  static String hash(String password, String salt) {
    final bytes = utf8.encode('$salt:$password');
    return sha256.convert(bytes).toString();
  }

  static bool verify({
    required String password,
    required String salt,
    required String expectedHash,
  }) {
    return hash(password, salt) == expectedHash;
  }
}
