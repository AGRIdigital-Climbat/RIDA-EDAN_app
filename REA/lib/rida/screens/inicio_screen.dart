import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/volver_al_menu.dart';
import '../config/theme.dart';
import '../models/rida_evento.dart';
import '../providers/auth_provider.dart';
import '../providers/connectivity_provider.dart';
import '../providers/rida_provider.dart';
import '../providers/shell_provider.dart';
import '../providers/sync_provider.dart';
import '../services/rida_service.dart';
import '../widgets/base.dart';
import '../widgets/tarjetas.dart';
import 'evento_detail_screen.dart';
import 'rida_tab.dart';

/// Pantalla de Inicio: responde "¿qué hago ahora?".
///
/// Tres bloques y nada más:
/// 1. Qué falta hacer (habilitar y empadronar).
/// 2. En qué estoy trabajando (eventos abiertos).
/// 3. Estado del equipo (pendientes de subir).
class InicioScreen extends StatelessWidget {
  const InicioScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final rida = context.watch<RidaProvider>();
    final sync = context.watch<RidaSyncProvider>();
    final auth = context.watch<RidaAuthProvider>();
    final enLinea = context.select<RidaConnectivityProvider, bool>(
      (c) => c.enLinea,
    );

    final abiertos = rida.eventosAbiertos;

    return Scaffold(
      backgroundColor: PaletteScope.of(context).background,
      appBar: AppBar(
        leading: menuLeadingEnEscritorio(),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Hola, ${_primerNombre(auth.nombreUsuario)}',
              style: const TextStyle(fontSize: 17),
            ),
            Text(
              auth.ambitoNombre.isEmpty
                  ? 'Unión de Gestión Rural'
                  : auth.ambitoNombre,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w400,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => context.read<RidaProvider>().refrescar(),
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => context.read<RidaProvider>().refrescar(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            // --- 1. Métricas ---
            Row(
              children: [
                Expanded(
                  child: TarjetaResumen(
                    icono: Icons.play_circle_outline,
                    valor: '${rida.totalPorHabilitar}',
                    etiqueta: 'EDAN por habilitar',
                    color: AppColors.pending,
                    onTap: () {
                      rida.setFiltro(FiltroEdan.porHabilitar);
                      _irARida(context);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TarjetaResumen(
                    icono: Icons.fact_check,
                    valor: '${abiertos.length}',
                    etiqueta: 'RIDA abiertos',
                    color: AppColors.aprobado,
                    onTap: () {
                      rida.setFiltro(FiltroEdan.habilitados);
                      _irARida(context);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TarjetaResumen(
                    icono: Icons.cloud_upload_outlined,
                    valor: '${sync.pendientes}',
                    etiqueta: sync.pendientes == 1
                        ? 'Cambio por subir'
                        : 'Cambios por subir',
                    color: sync.hayPendientes
                        ? AppColors.enRevision
                        : AppColors.textSecondary,
                    onTap: () => _irAProfile(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // --- 2. Tarea pendiente: habilitar ---
            if (rida.totalPorHabilitar > 0) ...[
              const _TituloSeccion(
                texto: 'Pendiente de habilitar',
                icono: Icons.play_circle_outline,
              ),
              const SizedBox(height: 8),
              Card(
                margin: EdgeInsets.zero,
                elevation: 1,
                color: AppColors.pending.withValues(alpha: 0.07),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline,
                        color: AppColors.pending,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Hay ${rida.totalPorHabilitar} EDAN aprobado'
                          '${rida.totalPorHabilitar == 1 ? "" : "s"} sin RIDA. '
                          'Habilítalos para empezar a empadronar.',
                          style: const TextStyle(fontSize: 13.5, height: 1.35),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],

            // --- 3. Eventos abiertos ---
            const _TituloSeccion(
              texto: 'Mis RIDA abiertos',
              icono: Icons.folder_open,
            ),
            const SizedBox(height: 8),
            if (abiertos.isEmpty)
              Card(
                margin: EdgeInsets.zero,
                elevation: 1,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.inbox_outlined,
                        size: 40,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'No tienes RIDA habilitados',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Ve a la pestaña RIDA y habilita un EDAN aprobado '
                        'para empezar a empadronar.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      AccionSecundaria(
                        texto: 'Ir a RIDA',
                        icono: Icons.arrow_forward,
                        onPressed: () => _irARida(context),
                      ),
                    ],
                  ),
                ),
              )
            else
              for (final edan in abiertos)
                _TarjetaRidaAbierto(
                  edan: edan,
                  onTap: () => _abrirEvento(context, edan),
                ),

            // --- 4. Aviso de pendientes ---
            if (sync.hayPendientes && enLinea) ...[
              const SizedBox(height: 16),
              _AvisoSincronizacion(
                pendientes: sync.pendientes,
                onSincronizar: () => _irAProfile(context),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _primerNombre(String nombre) {
    if (nombre.isEmpty) return '';
    return nombre.split(' ').first;
  }

  static void _irARida(BuildContext context) =>
      context.read<ShellProvider>().irA(ShellProvider.rida);

  static void _irAProfile(BuildContext context) =>
      context.read<ShellProvider>().irA(ShellProvider.perfil);

  static void _abrirEvento(BuildContext context, EdanAprobado edan) {
    final id = edan.idEventoRida;
    if (id == null) return;
    mostrarDetalleEvento(context, id);
  }
}

class _TituloSeccion extends StatelessWidget {
  const _TituloSeccion({required this.texto, required this.icono});

  final String texto;
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icono, size: 17, color: PaletteScope.of(context).primary),
        const SizedBox(width: 8),
        Text(
          texto,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _AvisoSincronizacion extends StatelessWidget {
  const _AvisoSincronizacion({
    required this.pendientes,
    required this.onSincronizar,
  });

  final int pendientes;
  final VoidCallback onSincronizar;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      color: AppColors.inProgress.withValues(alpha: 0.07),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(
              Icons.cloud_upload_outlined,
              color: AppColors.inProgress,
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$pendientes ${pendientes == 1 ? "cambio guardado" : "cambios guardados"}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Se subirán a la plataforma cuando sincronices.',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ],
              ),
            ),
            ElevatedButton.icon(
              onPressed: onSincronizar,
              icon: const Icon(Icons.cloud_upload, size: 18),
               label: const Text('Subir cambios'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta de un RIDA abierto en Inicio, con sus m�tricas reales de
/// empadronamiento (familias, personas, necesidades) cargadas del backend.
class _TarjetaRidaAbierto extends StatelessWidget {
  const _TarjetaRidaAbierto({required this.edan, required this.onTap});

  final EdanAprobado edan;
  final VoidCallback onTap;

  Future<EventoRida?> _cargar() async {
    final id = edan.idEventoRida;
    if (id == null) return null;
    try {
      return await RidaService.instance.obtenerEvento(id);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<EventoRida?>(
      future: _cargar(),
      builder: (context, snap) {
        final ev = snap.data;
        return TarjetaEdan(
          edan: edan,
          onTap: onTap,
          nFamiliasRida: ev?.nFamilias,
          nIntegrantesRida: ev?.nIntegrantes,
          nNecesidadesRida: ev?.nNecesidades,
        );
      },
    );
  }
}
