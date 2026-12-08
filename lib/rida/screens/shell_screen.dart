import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/asistente_ia.dart';
import '../config/theme.dart';
import '../providers/connectivity_provider.dart';
import '../providers/shell_provider.dart';
import '../providers/sync_provider.dart';
import '../widgets/base.dart';
import 'buscar_screen.dart';
import 'inicio_screen.dart';
import 'perfil_screen.dart';
import 'rida_tab.dart';

/// Contenedor principal con navegación inferior.
///
/// Cuatro pestañas, en el orden en que se usan en el día a día:
/// **Inicio** (qué hago ahora) → **RIDA** (la tarea) → **Buscar** (control de
/// duplicados) → **Perfil** (sincronización y salida).
class ShellScreen extends StatelessWidget {
  const ShellScreen({super.key});

  static const _pestanas = [
    _Pestana('Inicio', Icons.dashboard_outlined, Icons.dashboard),
    _Pestana('RIDA', Icons.fact_check_outlined, Icons.fact_check),
    _Pestana('Buscar', Icons.search_outlined, Icons.search),
    _Pestana('Perfil', Icons.person_outline, Icons.person),
  ];

  @override
  Widget build(BuildContext context) {
    final enLinea = context.select<RidaConnectivityProvider, bool>(
      (c) => c.enLinea,
    );
    final pendientes = context.select<RidaSyncProvider, int>((s) => s.pendientes);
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
                InicioScreen(),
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
          for (final p in _pestanas)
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
