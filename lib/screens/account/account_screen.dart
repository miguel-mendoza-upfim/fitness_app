import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/utils/formatters.dart';
import '../../data/repositories/account_repository.dart';
import '../../providers/session_provider.dart';
import '../../services/biometric_service.dart';
import '../../widgets/app_snackbar.dart';
import '../../widgets/permissions_card.dart';

/// "Mi cuenta": perfil, activar/desactivar huella, cerrar sesión y borrar cuenta.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  BiometricCapabilities? _caps;
  BiometricMethod? _busyMethod; // método que se está activando

  @override
  void initState() {
    super.initState();
    _checkCapabilities();
  }

  Future<void> _checkCapabilities() async {
    final caps =
        await context.read<SessionProvider>().biometric.getCapabilities();
    if (mounted) setState(() => _caps = caps);
  }

  // ---------------- Activar / desactivar huella o rostro ----------------
  Future<void> _onMethodChanged(BiometricMethod method, bool enable) async {
    final session = context.read<SessionProvider>();
    final isFace = method == BiometricMethod.face;

    if (!enable) {
      final ok = await _confirm(
        title: 'Desactivar ${method.label.toLowerCase()}',
        message: 'Ya no podrás entrar con ${isFace ? 'tu rostro' : 'tu huella'}. '
            '¿Deseas continuar?',
        confirmText: 'Desactivar',
      );
      if (ok != true) return;
      await session.disableMethod(method);
      if (mounted) showAppSnackBar(context, '${method.label} desactivado');
      return;
    }

    // Diálogo informativo ANTES de usar el sensor (RNF-02 / Criterio 6).
    final accepted = await _confirm(
      title: isFace ? 'Usar reconocimiento facial' : 'Usar huella dactilar',
      icon: isFace ? Icons.face_retouching_natural : Icons.fingerprint,
      message:
          'La app usará ${isFace ? 'el rostro' : 'la huella'} que ya tienes registrado '
          'en este teléfono para que entres a tu perfil sin escribir tu contraseña.\n\n'
          '• Tus datos biométricos NUNCA salen del teléfono ni se guardan en la app.\n'
          '• No se aceptará el PIN ni el patrón del teléfono.\n\n'
          'Para confirmar, valida tu identidad a continuación.',
      confirmText: 'Continuar',
    );
    if (accepted != true) return;

    setState(() => _busyMethod = method);
    final result = await session.enableMethod(method);
    if (!mounted) return;
    setState(() => _busyMethod = null);

    if (result.success) {
      showAppSnackBar(context, result.message);
    } else if (!result.cancelled) {
      showAppSnackBar(context, result.message, success: false);
    }
  }

  Widget _methodTile(SessionProvider session, BiometricMethod method) {
    final theme = Theme.of(context);
    final status = _caps?.of(method);
    final enabled = session.isMethodEnabled(method);
    final busy = _busyMethod == method;
    final usable = status?.usable ?? false;

    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      secondary: busy
          ? const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 2.5))
          : Icon(
              method == BiometricMethod.fingerprint
                  ? Icons.fingerprint
                  : Icons.face_retouching_natural,
              size: 32,
              color: usable || enabled
                  ? theme.colorScheme.primary
                  : theme.disabledColor,
            ),
      title: Text(method.label),
      subtitle: Text(status == null ? 'Comprobando...' : status.message),
      value: enabled,
      // Si el teléfono no lo permite, el switch se deshabilita
      // (pero si ya estaba activado, se permite apagarlo).
      onChanged: _busyMethod != null || (!usable && !enabled)
          ? null
          : (v) => _onMethodChanged(method, v),
    );
  }

  // ---------------- Editar perfil ----------------
  Future<void> _editProfile() async {
    final session = context.read<SessionProvider>();
    final user = session.user!;
    final nameCtrl = TextEditingController(text: user.name);
    final heightCtrl =
        TextEditingController(text: user.heightCm.toStringAsFixed(0));
    final weightCtrl = TextEditingController(
        text: user.hasWeight ? user.weightKg.toStringAsFixed(1) : '');
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Editar perfil'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Nombre'),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Escribe tu nombre' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: heightCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Estatura (cm)'),
                validator: (v) {
                  final h = double.tryParse((v ?? '').replaceAll(',', '.'));
                  if (h == null || h < 100 || h > 250) {
                    return 'Entre 100 y 250 cm';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: weightCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Peso (kg)',
                  helperText: 'Se usa para calcular tus calorías',
                ),
                validator: (v) {
                  final w = double.tryParse((v ?? '').replaceAll(',', '.'));
                  if (w == null || !AccountRepository.isValidWeight(w)) {
                    return 'Entre 30 y 300 kg';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );

    if (saved == true) {
      await session.updateProfile(
        name: nameCtrl.text,
        heightCm: double.parse(heightCtrl.text.replaceAll(',', '.')),
        weightKg: double.parse(weightCtrl.text.replaceAll(',', '.')),
      );
      if (mounted) showAppSnackBar(context, 'Perfil actualizado');
    }
    nameCtrl.dispose();
    heightCtrl.dispose();
    weightCtrl.dispose();
  }

  // ---------------- Sesión / cuenta ----------------
  Future<void> _logout() async {
    await context.read<SessionProvider>().logout();
    if (!mounted) return;
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  Future<void> _deleteAccount() async {
    final ok = await _confirm(
      title: 'Eliminar cuenta',
      icon: Icons.warning_amber_rounded,
      message:
          'Se borrará tu cuenta y TODO tu historial de entrenamientos. Esta acción no se puede deshacer.',
      confirmText: 'Eliminar',
      destructive: true,
    );
    if (ok != true || !mounted) return;
    await context.read<SessionProvider>().deleteAccount();
    if (!mounted) return;
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.register, (_) => false);
  }

  Future<bool?> _confirm({
    required String title,
    required String message,
    required String confirmText,
    IconData? icon,
    bool destructive = false,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: icon != null ? Icon(icon, size: 40) : null,
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: Theme.of(ctx).colorScheme.error,
                    minimumSize: const Size(0, 44))
                : FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmText),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = context.watch<SessionProvider>();
    final user = session.user;

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Mi cuenta')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // ---------- Perfil ----------
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 36,
                    backgroundColor: theme.colorScheme.primaryContainer,
                    child: Text(
                      user.name.isNotEmpty ? user.name[0].toUpperCase() : '?',
                      style: theme.textTheme.headlineMedium?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(user.name,
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  Text(user.email,
                      style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _InfoChip(
                          label: 'Estatura',
                          value: '${user.heightCm.toStringAsFixed(0)} cm'),
                      _InfoChip(
                          label: 'Peso',
                          value: user.hasWeight
                              ? '${user.weightKg.toStringAsFixed(1)} kg'
                              : '—'),
                      _InfoChip(
                          label: 'Zancada',
                          value: '${(user.strideMeters * 100).toStringAsFixed(0)} cm'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text('Miembro desde ${Formatters.date(user.createdAt)}',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: _editProfile,
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Editar perfil'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // ---------- Seguridad ----------
          Text('Seguridad',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                _methodTile(session, BiometricMethod.fingerprint),
                const Divider(height: 1, indent: 16, endIndent: 16),
                _methodTile(session, BiometricMethod.face),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              'Solo se muestran como disponibles los métodos que tu teléfono '
              'permite usar en apps. Nunca se acepta el PIN ni el patrón.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          const SizedBox(height: 24),

          // ---------- Permisos (Fase 5) ----------
          Text('Permisos de la app',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          const PermissionsCard(),
          const SizedBox(height: 24),

          // ---------- Sesión ----------
          OutlinedButton.icon(
            onPressed: _logout,
            icon: const Icon(Icons.logout),
            label: const Text('Cerrar sesión'),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: _deleteAccount,
            style: TextButton.styleFrom(
                foregroundColor: theme.colorScheme.error),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Eliminar cuenta'),
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(value,
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold)),
        Text(label,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ],
    );
  }
}
