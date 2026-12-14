import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/theme.dart';
import '../screens/sistema_selector_screen.dart';
import '../widgets/volver_al_menu.dart';
import 'providers/auth_provider.dart';
import 'providers/connectivity_provider.dart';
import 'providers/empadronamiento_provider.dart';
import 'providers/rida_provider.dart';
import 'providers/shell_provider.dart';
import 'providers/sync_provider.dart';
import 'screens/descarga_screen.dart';
import 'screens/shell_screen.dart';

/// Punto de entrada al módulo RIDA integrado en AppREA.
/// Usa la sesión compartida de AppREA.
class RidaEntry extends StatefulWidget {
  const RidaEntry({super.key});

  @override
  State<RidaEntry> createState() => _RidaEntryState();
}

class _RidaEntryState extends State<RidaEntry> {
  final ShellProvider _shell = ShellProvider();

  /// Refresca el listado RIDA cuando termina una sincronización manual.
  Future<void> _refrescarTrasSincronizar() =>
      RidaProvider.instance.autoRefrescar(force: true);

  /// Evita disparar más de una redirección al selector de sistema.
  bool _redirigido = false;

  @override
  void initState() {
    super.initState();
    // Limpia el estado de una entrada anterior ANTES del primer build: un
    // `sinSesion` viejo (logout/sesión expirada) no debe rebotar al selector
    // cuando la sesión compartida de AppREA sigue activa.
    RidaAuthProvider.instance.prepararEntrada();
    RidaAuthProvider.instance.addListener(_alCambiarEstadoSesion);
    RidaSyncProvider.instance.alTerminar = _refrescarTrasSincronizar;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await RidaConnectivityProvider.instance.inicializar();
      await RidaSyncProvider.instance.inicializar();
      await RidaAuthProvider.instance.inicializar();
      RidaSyncProvider.instance.autoHabilitado =
          RidaAuthProvider.instance.estado == EstadoSesion.autenticado;
    });
  }

  /// Ajusta la subida automática al ciclo de sesión y redirige al selector
  /// únicamente cuando el estado `sinSesion` es real (la inicialización ya
  /// terminó sin sesión, hubo logout o expiró el token).
  void _alCambiarEstadoSesion() {
    // Solo se sube automáticamente con la sesión lista: ni durante la
    // descarga inicial ni después del logout.
    RidaSyncProvider.instance.autoHabilitado =
        RidaAuthProvider.instance.estado == EstadoSesion.autenticado;
    if (!mounted || _redirigido) return;
    if (RidaAuthProvider.instance.estado != EstadoSesion.sinSesion) return;
    _redirigido = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const SistemaSelectorScreen()),
        (_) => false,
      );
    });
  }

  @override
  void dispose() {
    // Al salir de RIDA no quedan subidas automáticas activas; se retoman al
    // volver a entrar (el contador y la cola persisten en SQLite).
    RidaSyncProvider.instance.autoHabilitado = false;
    if (RidaSyncProvider.instance.alTerminar == _refrescarTrasSincronizar) {
      RidaSyncProvider.instance.alTerminar = null;
    }
    RidaAuthProvider.instance.removeListener(_alCambiarEstadoSesion);
    _shell.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // [VolverAlMenu] intercepta el "atrás" en la raíz del sistema: si RIDA se
    // abrió desde EDAN, regresa a EDAN; si se entró directo desde el menú,
    // devuelve al selector. No cierra la sesión (singletons intactos).
    return VolverAlMenu(
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider<RidaAuthProvider>.value(
            value: RidaAuthProvider.instance,
          ),
          ChangeNotifierProvider<RidaConnectivityProvider>.value(
            value: RidaConnectivityProvider.instance,
          ),
          ChangeNotifierProvider<RidaSyncProvider>.value(
            value: RidaSyncProvider.instance,
          ),
          ChangeNotifierProvider<RidaProvider>.value(
            value: RidaProvider.instance,
          ),
          ChangeNotifierProvider<EmpadronamientoProvider>.value(
            value: EmpadronamientoProvider.instance,
          ),
          ChangeNotifierProvider<ShellProvider>.value(value: _shell),
        ],
        child: PaletteScope(
          palette: Palettes.rida,
          child: Theme(
            data: AppTheme.buildTheme(Palettes.rida),
            child: const _RidaRouter(),
          ),
        ),
      ),
    );
  }
}

class _RidaRouter extends StatelessWidget {
  const _RidaRouter();

  @override
  Widget build(BuildContext context) {
    final estado = context.select<RidaAuthProvider, EstadoSesion>(
      (a) => a.estado,
    );

    switch (estado) {
      case EstadoSesion.inicializando:
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      case EstadoSesion.sinSesion:
        // La navegación al selector la decide `_RidaEntryState` escuchando al
        // provider (estado real, no el de un build anterior).
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      case EstadoSesion.descargando:
        return const DescargaScreen();
      case EstadoSesion.autenticado:
        return const ShellScreen();
    }
  }
}
