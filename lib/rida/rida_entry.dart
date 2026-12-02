import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/theme.dart';
import '../screens/sistema_selector_screen.dart';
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await RidaConnectivityProvider.instance.inicializar();
      await RidaSyncProvider.instance.inicializar();
      await RidaAuthProvider.instance.inicializar();
    });
  }

  @override
  void dispose() {
    _shell.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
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
        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      case EstadoSesion.sinSesion:
        // Sesión AppREA perdida/expirada: volver al login.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) {
            Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => const SistemaSelectorScreen()),
              (_) => false,
            );
          }
        });
        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      case EstadoSesion.descargando:
        return const DescargaScreen();
      case EstadoSesion.autenticado:
        return const ShellScreen();
    }
  }
}
