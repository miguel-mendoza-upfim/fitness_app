import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/repositories/account_repository.dart';
import '../providers/session_provider.dart';
import 'app_snackbar.dart';

/// Pide el peso a las cuentas creadas ANTES de que existieran las calorías.
/// Devuelve true si el usuario lo guardó.
Future<bool> askWeightIfMissing(BuildContext context) async {
  final session = context.read<SessionProvider>();
  final user = session.user;
  if (user == null || user.hasWeight) return true;

  final ctrl = TextEditingController();
  final formKey = GlobalKey<FormState>();

  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.local_fire_department_rounded, size: 40),
      title: const Text('¡Nuevo! Calorías quemadas'),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Ahora calculamos las calorías de cada entrenamiento. '
              'Para eso necesitamos tu peso.',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: ctrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Peso (kg)',
                hintText: 'Ej. 68',
                prefixIcon: Icon(Icons.monitor_weight_outlined),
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
          child: const Text('Después'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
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
        weightKg: double.parse(ctrl.text.replaceAll(',', '.')));
    if (context.mounted) showAppSnackBar(context, 'Peso guardado');
  }
  ctrl.dispose();
  return saved == true;
}
