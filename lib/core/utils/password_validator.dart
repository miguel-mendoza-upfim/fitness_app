/// Reglas de contraseña segura:
/// mínimo 8 caracteres, 1 mayúscula, 1 minúscula, 1 número,
/// 1 carácter especial y SIN espacios.
class PasswordRule {
  final String label;
  final bool Function(String) test;
  const PasswordRule(this.label, this.test);
}

class PasswordValidator {
  PasswordValidator._();

  static const int minLength = 8;

  static final List<PasswordRule> rules = [
    PasswordRule('Mínimo $minLength caracteres', (p) => p.length >= minLength),
    PasswordRule('Una letra mayúscula', (p) => RegExp(r'[A-ZÑ]').hasMatch(p)),
    PasswordRule('Una letra minúscula', (p) => RegExp(r'[a-zñ]').hasMatch(p)),
    PasswordRule('Un número', (p) => RegExp(r'\d').hasMatch(p)),
    PasswordRule(
      'Un carácter especial (!@#\$%&*...)',
      (p) => RegExp(r'[^A-Za-zÑñ0-9\s]').hasMatch(p),
    ),
    PasswordRule('Sin espacios', (p) => p.isNotEmpty && !RegExp(r'\s').hasMatch(p)),
  ];

  /// Reglas que NO cumple la contraseña (vacío = contraseña válida).
  static List<String> unmetRules(String password) =>
      [for (final r in rules) if (!r.test(password)) r.label];

  static bool isValid(String password) => unmetRules(password).isEmpty;
}
