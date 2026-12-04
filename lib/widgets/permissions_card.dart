import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../services/permission_service.dart';
import 'permission_dialog.dart';

/// Tarjeta de "Permisos de la app" para Mi cuenta.
/// Se actualiza sola al volver de Ajustes (observa el ciclo de vida).
class PermissionsCard extends StatefulWidget {
  const PermissionsCard({super.key});

  @override
  State<PermissionsCard> createState() => _PermissionsCardState();
}

class _PermissionsCardState extends State<PermissionsCard>
    with WidgetsBindingObserver {
  final Map<AppPermission, PermissionStatus> _status = {};
  bool _gpsOn = false;
  bool _precise = true;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Al regresar de Ajustes, volvemos a leer los permisos.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final service = context.read<PermissionService>();
    final results = <AppPermission, PermissionStatus>{};
    for (final p in AppPermission.values) {
      results[p] = await service.status(p);
    }
    final gps = await service.isGpsEnabled();
    final precise = await service.isLocationPrecise();
    if (!mounted) return;
    setState(() {
      _status
        ..clear()
        ..addAll(results);
      _gpsOn = gps;
      _precise = precise;
      _loading = false;
    });
  }

  Future<void> _onTap(AppPermission p) async {
    final status = _status[p];
    final service = context.read<PermissionService>();
    // Concedida pero aproximada → hay que cambiarla en Ajustes.
    if (p == AppPermission.location && (status?.isGranted ?? false) && !_precise) {
      await service.openSettings();
      return;
    }
    await ensurePermission(context, p);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    return Card(
      child: Column(
        children: [
          _tile(
            icon: Icons.location_on_outlined,
            title: AppPermission.location.title,
            status: _locationLabel(),
            onTap: () => _onTap(AppPermission.location),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          _tile(
            icon: Icons.gps_fixed,
            title: 'GPS del teléfono',
            status: _gpsOn
                ? const _Label('Encendido', AppTheme.success)
                : const _Label('Apagado · toca para encender', AppTheme.warning),
            onTap: () async {
              if (!_gpsOn) await ensureGpsEnabled(context);
              await _refresh();
            },
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          _tile(
            icon: Icons.directions_walk,
            title: AppPermission.activity.title,
            status: _labelFor(_status[AppPermission.activity]),
            onTap: () => _onTap(AppPermission.activity),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          // USE_BIOMETRIC es un permiso "normal": Android lo concede al instalar.
          _tile(
            icon: Icons.fingerprint,
            title: 'Biometría',
            status: const _Label(
                'Concedido al instalar (permiso normal)', AppTheme.success),
            onTap: null,
          ),
        ],
      ),
    );
  }

  _Label _locationLabel() {
    final s = _status[AppPermission.location];
    if ((s?.isGranted ?? false) && !_precise) {
      return const _Label(
          'Solo aproximada · toca para activar la precisa', AppTheme.warning);
    }
    return _labelFor(s);
  }

  _Label _labelFor(PermissionStatus? s) {
    if (s == null) return const _Label('Desconocido', Colors.grey);
    if (s.isGranted || s.isLimited) {
      return const _Label('Concedido', AppTheme.success);
    }
    if (s.isPermanentlyDenied) {
      return const _Label('Bloqueado · toca para abrir Ajustes', AppTheme.error);
    }
    if (s.isRestricted) {
      return const _Label('Restringido por el sistema', AppTheme.error);
    }
    return const _Label('Pendiente · toca para conceder', AppTheme.warning);
  }

  Widget _tile({
    required IconData icon,
    required String title,
    required _Label status,
    required VoidCallback? onTap,
  }) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Icon(icon, color: theme.colorScheme.primary, size: 28),
      title: Text(title),
      subtitle: Row(
        children: [
          Icon(Icons.circle, size: 10, color: status.color),
          const SizedBox(width: 6),
          Expanded(child: Text(status.text)),
        ],
      ),
      trailing: onTap == null ? null : const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

class _Label {
  final String text;
  final Color color;
  const _Label(this.text, this.color);
}
