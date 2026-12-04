import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/password_validator.dart';
import '../../data/repositories/account_repository.dart';
import '../../providers/session_provider.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/app_snackbar.dart';
import '../../widgets/glow_background.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _heightCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _pass2Ctrl = TextEditingController();

  bool _obscure = true;
  bool _loading = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _passCtrl.dispose();
    _pass2Ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    try {
      await context.read<SessionProvider>().register(
            name: _nameCtrl.text,
            email: _emailCtrl.text,
            password: _passCtrl.text,
            heightCm: double.parse(_heightCtrl.text.replaceAll(',', '.')),
            weightKg: double.parse(_weightCtrl.text.replaceAll(',', '.')),
          );
      if (!mounted) return;
      showAppSnackBar(context, 'Cuenta creada correctamente');
      Navigator.of(context)
          .pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
    } on AccountException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message, success: false);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GlowBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: AppLogo(size: 84)),
                    const SizedBox(height: 12),
                    Text('Crea tu cuenta',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(
                      'Tu información se guarda solo en este teléfono.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppTheme.neonLime),
                    ),
                    const SizedBox(height: 28),
                    TextFormField(
                      controller: _nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Nombre',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Escribe tu nombre' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Correo electrónico',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                      validator: (v) => AccountRepository.isValidEmail(v ?? '')
                          ? null
                          : 'Correo no válido',
                    ),
                    const SizedBox(height: 14),
                    // Estatura y peso lado a lado
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _heightCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Estatura (cm)',
                              hintText: 'Ej. 170',
                              prefixIcon: Icon(Icons.height),
                            ),
                            validator: (v) {
                              final h = double.tryParse(
                                  (v ?? '').replaceAll(',', '.'));
                              if (h == null) return 'Escribe tu estatura';
                              if (h < 100 || h > 250) return '100 a 250 cm';
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _weightCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Peso (kg)',
                              hintText: 'Ej. 68',
                              prefixIcon: Icon(Icons.monitor_weight_outlined),
                            ),
                            validator: (v) {
                              final w = double.tryParse(
                                  (v ?? '').replaceAll(',', '.'));
                              if (w == null) return 'Escribe tu peso';
                              if (!AccountRepository.isValidWeight(w)) {
                                return '30 a 300 kg';
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                      child: Text(
                        'La estatura estima tu distancia y el peso tus calorías.',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: AppTheme.textSecondary),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _passCtrl,
                      obscureText: _obscure,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setState(() {}), // refresca la lista de reglas
                      decoration: InputDecoration(
                        labelText: 'Contraseña',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(_obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                      validator: (v) => PasswordValidator.isValid(v ?? '')
                          ? null
                          : 'La contraseña no cumple todos los requisitos',
                    ),
                    const SizedBox(height: 10),
                    _PasswordRulesChecklist(password: _passCtrl.text),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _pass2Ctrl,
                      obscureText: _obscure,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: const InputDecoration(
                        labelText: 'Confirmar contraseña',
                        prefixIcon: Icon(Icons.lock_outline),
                      ),
                      validator: (v) =>
                          v != _passCtrl.text ? 'Las contraseñas no coinciden' : null,
                    ),
                    const SizedBox(height: 28),
                    FilledButton(
                      onPressed: _loading ? null : _submit,
                      child: _loading
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.black),
                            )
                          : const Text('CREAR CUENTA'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ));
  }
}

/// Lista en vivo de requisitos de la contraseña (✔ verde / ✖ gris).
class _PasswordRulesChecklist extends StatelessWidget {
  const _PasswordRulesChecklist({required this.password});
  final String password;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final rule in PasswordValidator.rules)
            Builder(builder: (context) {
              final ok = rule.test(password);
              final color =
                  ok ? AppTheme.neonLime : AppTheme.textSecondary;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Icon(ok ? Icons.check_circle : Icons.radio_button_unchecked,
                        size: 18, color: color),
                    const SizedBox(width: 8),
                    Text(rule.label,
                        style: theme.textTheme.bodySmall?.copyWith(color: color)),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
