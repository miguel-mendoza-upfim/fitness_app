import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../services/permission_service.dart';
import 'app_snackbar.dart';

/// Flujo completo para pedir UN permiso:
///  1. Si ya está concedido → true.
///  2. Si está bloqueado ("No volver a preguntar") → ofrece abrir Ajustes.
///  3. Si no → diálogo informativo propio → diálogo del sistema.
Future<bool> ensurePermission(BuildContext context, AppPermission p) async {
  final service = context.read<PermissionService>();

  var status = await service.status(p);
  if (status.isGranted || status.isLimited) return true;
  if (!context.mounted) return false;

  if (status.isPermanentlyDenied || status.isRestricted) {
    await _showGoToSettingsDialog(context, p, service);
    return false;
  }

  // Diálogo informativo propio (explica POR QUÉ antes de pedirlo).
  final accepted = await _showRationaleDialog(context, p);
  if (accepted != true || !context.mounted) return false;

  status = await service.request(p);
  if (!context.mounted) return false;

  if (status.isGranted || status.isLimited) {
    showAppSnackBar(context, 'Permiso de ${p.title.toLowerCase()} concedido');
    return true;
  }
  if (status.isPermanentlyDenied) {
    await _showGoToSettingsDialog(context, p, service);
  } else {
    showAppSnackBar(
      context,
      'Sin el permiso de ${p.title.toLowerCase()} no podemos registrar tu entrenamiento.',
      success: false,
    );
  }
  return false;
}

/// Revisa que el GPS esté encendido; si no, ofrece abrir los ajustes.
Future<bool> ensureGpsEnabled(BuildContext context) async {
  final service = context.read<PermissionService>();
  if (await service.isGpsEnabled()) return true;
  if (!context.mounted) return false;

  final open = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.location_off, size: 40),
      title: const Text('GPS desactivado'),
      content: const Text(
          'Para trazar tu ruta necesitas encender la ubicación del teléfono.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ahora no')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Activar GPS'),
        ),
      ],
    ),
  );
  if (open == true) await service.openGpsSettings();
  return false;
}

/// Todo lo necesario antes de iniciar un entrenamiento (se usa en la Fase 8).
Future<bool> ensureWorkoutPermissions(BuildContext context) async {
  if (!await ensurePermission(context, AppPermission.activity)) return false;
  if (!context.mounted) return false;
  if (!await ensurePermission(context, AppPermission.location)) return false;
  if (!context.mounted) return false;
  return ensureGpsEnabled(context);
}

// ---------------------------------------------------------------------------

Future<bool?> _showRationaleDialog(BuildContext context, AppPermission p) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      icon: Icon(
        p == AppPermission.location ? Icons.location_on : Icons.directions_walk,
        size: 40,
      ),
      title: Text('Permiso de ${p.title.toLowerCase()}'),
      content: Text(p.rationale),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ahora no')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Continuar'),
        ),
      ],
    ),
  );
}

Future<void> _showGoToSettingsDialog(
  BuildContext context,
  AppPermission p,
  PermissionService service,
) async {
  final open = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.block, size: 40),
      title: Text('Permiso de ${p.title.toLowerCase()} bloqueado'),
      content: Text(
        'Rechazaste este permiso y Android ya no permite volver a pedirlo '
        'desde la app.\n\nPara activarlo ve a Ajustes > Permisos > '
        '${p.title} y elige "Permitir".',
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Abrir ajustes'),
        ),
      ],
    ),
  );
  if (open == true) await service.openSettings();
}
