import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/theme.dart';
import '../../services/app_logger_ui.dart';
import '../../widgets/perfil_tab.dart';
import '../../widgets/volver_al_menu.dart';
import '../providers/auth_provider.dart';
import '../providers/sync_provider.dart';
import '../widgets/base.dart';

/// Perfil dentro de RIDA, con el mismo layout que EDAN.
class PerfilScreen extends StatelessWidget {
  const PerfilScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PaletteScope.of(context).background,
      appBar: AppBar(
        // En escritorio no hay botón físico de "atrás": se muestra el botón de
        // volver (a EDAN si RIDA se abrió desde él; si no, al menú). En móvil
        // la barra queda limpia: el gesto/tecla de atrás ya hace lo mismo.
        leading: menuLeadingEnEscritorio(),
        automaticallyImplyLeading: false,
        title: const Text('Perfil'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PaletteScope(
                palette: Palettes.rida,
                child: Theme(
                  data: AppTheme.buildTheme(Palettes.rida),
                  child: PerfilTab(
                    mostrarBotonRida: false,
                    mostrarBotonEdan: true,
                    onLogout: () => _salir(context),
                  ),
                ),
              ),
            ),
            _RidaSyncBar(),
          ],
        ),
      ),
    );
  }

  Future<void> _salir(BuildContext context) async {
    final auth = context.read<RidaAuthProvider>();
    final sync = context.read<RidaSyncProvider>();
    final pendientes = sync.pendientes;
    final ok = await confirmarAccion(
      context,
      titulo: 'Cerrar sesión',
      mensaje: pendientes > 0
          ? 'Tienes $pendientes cambios pendientes sin subir. Si sales ahora, se borrará la información guardada en este equipo.'
          : 'Se cerrará la sesión y se borrará la información guardada en este equipo.',
      textoConfirmar: 'Cerrar sesión',
      destructivo: true,
      icono: Icons.logout,
    );
    if (!ok || !context.mounted) return;
    await auth.logout();
  }
}

class _RidaSyncBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final sync = context.watch<RidaSyncProvider>();
    final pendientes = sync.pendientes;
    if (pendientes <= 0) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      color: PaletteScope.of(context).background,
      child: ElevatedButton.icon(
        onPressed: sync.sincronizando
            ? null
            : () async {
                final r = await context.read<RidaSyncProvider>().sincronizar();
                if (!context.mounted) return;
                showAppSnackBar(context, SnackBar(content: Text(r.mensaje)));
              },
        icon: sync.sincronizando
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.cloud_upload_outlined),
        label: Text(
          sync.sincronizando
              ? 'Sincronizando...'
              : 'Sincronizar $pendientes pendiente${pendientes == 1 ? '' : 's'}',
        ),
      ),
    );
  }
}
