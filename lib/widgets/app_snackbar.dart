import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Alerta de éxito (verde neón) o fallo (rojo). Criterio 1 de la lista de cotejo.
void showAppSnackBar(
  BuildContext context,
  String message, {
  bool success = true,
}) =>
    showAppSnackBarOn(ScaffoldMessenger.of(context), message, success: success);

/// Igual, pero con el ScaffoldMessenger ya obtenido (útil después de navegar).
void showAppSnackBarOn(
  ScaffoldMessengerState messenger,
  String message, {
  bool success = true,
}) {
  final color = success ? AppTheme.success : AppTheme.error;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      backgroundColor: AppTheme.surfaceHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color.withValues(alpha: 0.6)),
      ),
      content: Row(
        children: [
          Icon(success ? Icons.check_circle_rounded : Icons.error_rounded,
              color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(message,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    ),
  );
}
