import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/theme/app_theme.dart';
import '../../data/repositories/account_repository.dart';
import '../../providers/session_provider.dart';
import '../../services/biometric_service.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/app_snackbar.dart';
import '../../widgets/fade_slide_in.dart';
import '../../widgets/glow_background.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  bool _obscure = true;
  bool _loading = false;
  bool _biometricInProgress = false;

  @override
  void initState() {
    super.initState();
    final session = context.read<SessionProvider>();
    // Una sola cuenta: el correo ya aparece escrito.
    _emailCtrl.text = session.storedAccount?.email ?? '';

    // Si activó UN solo método, su diálogo se abre automáticamente.
    // Si activó los dos, el usuario elige con qué entrar.
    final methods = session.enabledMethods;
    if (methods.length == 1) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _loginWithBiometrics(methods.first));
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  void _goHome() {
    Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
  }

  Future<void> _loginWithPassword() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    try {
      await context
          .read<SessionProvider>()
          .loginWithPassword(_emailCtrl.text, _passCtrl.text);
      if (!mounted) return;
      showAppSnackBar(context, 'Sesión iniciada');
      _goHome();
    } on AccountException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message, success: false);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loginWithBiometrics(BiometricMethod method) async {
    if (_biometricInProgress) return;
    setState(() => _biometricInProgress = true);

    final result =
        await context.read<SessionProvider>().loginWithBiometrics(method);

    if (!mounted) return;
    setState(() => _biometricInProgress = false);

    if (result.success) {
      showAppSnackBar(context, result.message); // alerta de ÉXITO
      _goHome();
    } else if (!result.cancelled) {
      showAppSnackBar(context, result.message, success: false); // alerta de FALLO
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = context.watch<SessionProvider>();
    final account = session.storedAccount;
    final methods = session.enabledMethods;

    return GlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: AppLogo(size: 92)),
                      const SizedBox(height: 28),
                      FadeSlideIn(
                        child: Text('Bienvenido de vuelta,',
                            style: theme.textTheme.bodyLarge
                                ?.copyWith(color: AppTheme.textSecondary)),
                      ),
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 60),
                        child: Text('${account?.name ?? ''} 👋',
                            style: theme.textTheme.headlineMedium),
                      ),
                      const SizedBox(height: 28),

                      // ---------- Biometría: SOLO si el usuario la activó ----------
                      if (methods.isNotEmpty) ...[
                        FadeSlideIn(
                          delay: const Duration(milliseconds: 120),
                          child: Row(
                            children: [
                              for (var i = 0; i < methods.length; i++) ...[
                                if (i > 0) const SizedBox(width: 12),
                                Expanded(
                                  child: _BiometricTile(
                                    method: methods[i],
                                    busy: _biometricInProgress,
                                    onTap: () => _loginWithBiometrics(methods[i]),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        const _OrDivider(text: 'o usa tu contraseña'),
                        const SizedBox(height: 24),
                      ],

                      FadeSlideIn(
                        delay: const Duration(milliseconds: 180),
                        child: TextFormField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Correo electrónico',
                            prefixIcon: Icon(Icons.alternate_email_rounded),
                          ),
                          validator: (v) =>
                              (v ?? '').trim().isEmpty ? 'Escribe tu correo' : null,
                        ),
                      ),
                      const SizedBox(height: 14),
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 220),
                        child: TextFormField(
                          controller: _passCtrl,
                          obscureText: _obscure,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _loginWithPassword(),
                          decoration: InputDecoration(
                            labelText: 'Contraseña',
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                            suffixIcon: IconButton(
                              icon: Icon(_obscure
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined),
                              onPressed: () => setState(() => _obscure = !_obscure),
                            ),
                          ),
                          validator: (v) =>
                              (v ?? '').isEmpty ? 'Escribe tu contraseña' : null,
                        ),
                      ),
                      const SizedBox(height: 28),
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 260),
                        child: FilledButton(
                          onPressed: _loading ? null : _loginWithPassword,
                          child: _loading
                              ? const SizedBox(
                                  height: 22,
                                  width: 22,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2.5, color: Colors.black),
                                )
                              : const Text('INICIAR SESIÓN'),
                        ),
                      ),
                      if (methods.isEmpty) ...[
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.fingerprint_rounded,
                                size: 18, color: AppTheme.textSecondary),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Activa la huella o el rostro desde tu Cuenta.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall
                                    ?.copyWith(color: AppTheme.textSecondary),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón grande para entrar con huella o rostro.
class _BiometricTile extends StatelessWidget {
  const _BiometricTile({
    required this.method,
    required this.busy,
    required this.onTap,
  });

  final BiometricMethod method;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isFace = method == BiometricMethod.face;
    return Material(
      color: AppTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: AppTheme.neonLime.withValues(alpha: 0.5)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: busy ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.neonLime.withValues(alpha: 0.12),
                  boxShadow: AppTheme.glow(AppTheme.neonLime, strength: 0.35),
                ),
                child: Icon(
                  isFace ? Icons.face_retouching_natural : Icons.fingerprint_rounded,
                  size: 40,
                  color: AppTheme.neonLime,
                ),
              ),
              const SizedBox(height: 12),
              Text(isFace ? 'Rostro' : 'Huella',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(text,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppTheme.textSecondary)),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}
