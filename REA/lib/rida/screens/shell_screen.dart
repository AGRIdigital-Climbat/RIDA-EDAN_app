import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/asistente_ia.dart';
import '../config/theme.dart';
import '../providers/connectivity_provider.dart';
import '../providers/rida_provider.dart';
import '../providers/shell_provider.dart';
import '../providers/sync_provider.dart';
import '../widgets/base.dart';
import 'buscar_screen.dart';
import 'habilitados_screen.dart';
import 'perfil_screen.dart';
import 'rida_tab.dart';

/// Contenedor principal con navegación inferior.
///
/// Cuatro pestañas, en el orden en que se usan en el día a día:
/// **Habilitados** (los RIDA habilitados, donde se empadrona) → **Por
/// habilitar** (la cola de EDAN pendiente) → **Buscar** (control de
/// duplicados) → **Perfil** (sincronización y salida).
///
/// El shell también es el encargado de mantener las listas al día sin que el
/// usuario recargue a mano: refresca al entrar a la pestaña Por habilitar, al
/// recuperar la conexión y al volver la app a primer plano.
class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key});

  static const _pestanas = [
    _Pestana('Habilitados', Icons.groups_outlined, Icons.groups),
    _Pestana(
      'Por habilitar',
      Icons.playlist_add_check_outlined,
      Icons.playlist_add_check,
    ),
    _Pestana('Buscar', Icons.search_outlined, Icons.search),
    _Pestana('Perfil', Icons.person_outline, Icons.person),
  ];

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> with WidgetsBindingObserver {
  ShellProvider? _shell;
  RidaConnectivityProvider? _connectivity;

  int _ultimoIndice = 0;
  bool _estabaEnLinea = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      _shell = context.read<ShellProvider>();
      _ultimoIndice = _shell!.indice;
      _shell!.addListener(_alCambiarPestana);

      _connectivity = context.read<RidaConnectivityProvider>();
      _estabaEnLinea = _connectivity!.enLinea;
      _connectivity!.addListener(_alCambiarConectividad);

      // Si el shell arranca ya en RIDA, refresca sin esperar un toque.
      if (_ultimoIndice == ShellProvider.rida) {
        RidaProvider.instance.setFiltro(FiltroEdan.porHabilitar);
        unawaited(RidaProvider.instance.autoRefrescar());
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _shell?.removeListener(_alCambiarPestana);
    _connectivity?.removeListener(_alCambiarConectividad);
    super.dispose();
  }

  /// Refresca el listado al entrar a la pestaña RIDA.
  void _alCambiarPestana() {
    final indice = _shell?.indice ?? 0;
    if (indice == _ultimoIndice) return;
    _ultimoIndice = indice;
    if (indice == ShellProvider.rida) {
      // La pestaña RIDA es la cola de habilitación: al entrar se enfoca en lo
      // pendiente, sin arrastrar el filtro que se dejó en la visita anterior.
      RidaProvider.instance.setFiltro(FiltroEdan.porHabilitar);
      unawaited(RidaProvider.instance.autoRefrescar());
    }
  }

  /// Al volver la conexión, trae los RIDA que pudieron habilitarse fuera del
  /// equipo y deja el listado actualizado sin intervención del usuario.
  void _alCambiarConectividad() {
    final enLinea = _connectivity?.enLinea ?? true;
    final volvio = enLinea && !_estabaEnLinea;
    _estabaEnLinea = enLinea;
    if (volvio) {
      unawaited(RidaProvider.instance.autoRefrescar(force: true));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(RidaProvider.instance.autoRefrescar());
      // Si quedaron cambios sin subir (por ejemplo, la app se cerró sin red),
      // al volver a primer plano se reintenta la subida automática.
      RidaSyncProvider.instance.programarAutoSync();
    }
  }

  @override
  Widget build(BuildContext context) {
    final enLinea = context.select<RidaConnectivityProvider, bool>(
      (c) => c.enLinea,
    );
    final pendientes = context.select<RidaSyncProvider, int>(
      (s) => s.pendientes,
    );
    final indice = context.select<ShellProvider, int>((s) => s.indice);

    return Scaffold(
      body: Column(
        children: [
          // El aviso de trabajo sin conexión va arriba de todo y no tapa el
          // contenido: se puede seguir empadronando con normalidad.
          if (!enLinea) BannerSinConexion(pendientes: pendientes),
          Expanded(
            child: IndexedStack(
              index: indice,
              children: const [
                HabilitadosScreen(),
                RidaTab(),
                BuscarScreen(),
                PerfilScreen(),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: AsistenteIaFab(
        // Mismo asistente global de EDAN (sin grupo) con el color de RIDA.
        // Una sola instancia en el shell: vive sobre las 4 pestañas del
        // IndexedStack sin duplicar el heroTag.
        fabColor: PaletteScope.of(context).primary,
        heroTag: 'asistente_ia_rida_shell',
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: indice,
        onDestinationSelected: context.read<ShellProvider>().irA,
        height: 68,
        backgroundColor: AppColors.surface,
        indicatorColor: PaletteScope.of(
          context,
        ).primary.withValues(alpha: 0.14),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: [
          for (final p in ShellScreen._pestanas)
            NavigationDestination(
              icon: Icon(p.icono),
              selectedIcon: Icon(
                p.iconoActivo,
                color: PaletteScope.of(context).primary,
              ),
              label: p.etiqueta,
            ),
        ],
      ),
    );
  }
}

class _Pestana {
  const _Pestana(this.etiqueta, this.icono, this.iconoActivo);
  final String etiqueta;
  final IconData icono;
  final IconData iconoActivo;
}
