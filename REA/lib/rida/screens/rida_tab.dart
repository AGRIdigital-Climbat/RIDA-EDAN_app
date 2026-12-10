import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/volver_al_menu.dart';
import '../config/theme.dart';
import '../models/rida_evento.dart';
import '../providers/connectivity_provider.dart';
import '../providers/rida_provider.dart';
import '../services/api_service.dart';
import '../widgets/base.dart';
import '../widgets/tarjetas.dart';
import 'evento_detail_screen.dart';

/// Tab RIDA: lista de EDAN aprobados.
///
/// Filtro por defecto **Por habilitar**: es la cola de trabajo real del rol 6.
/// Cada tarjeta es un solo destino, y el destino depende del estado del EDAN.
class RidaTab extends StatelessWidget {
  const RidaTab({super.key});

  @override
  Widget build(BuildContext context) {
    final rida = context.watch<RidaProvider>();
    final enLinea = context.select<RidaConnectivityProvider, bool>(
      (c) => c.enLinea,
    );
    final items = rida.edanFiltrados;

    return Scaffold(
      backgroundColor: PaletteScope.of(context).background,
      appBar: AppBar(
        leading: menuLeadingEnEscritorio(),
        title: const Text('RIDA'),
        actions: [
          IconButton(
            onPressed: rida.refrescando ? null : () => rida.refrescar(),
            icon: rida.refrescando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation(Colors.white),
                    ),
                  )
                : const Icon(Icons.refresh),
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: Column(
        children: [
          FiltrosSegmentados<FiltroEdan>(
            seleccionado: rida.filtro,
            onChanged: context.read<RidaProvider>().setFiltro,
            opciones: FiltroEdan.values
                .map((f) => SegmentoRida(f, f.etiqueta))
                .toList(),
          ),
          Expanded(child: _cuerpo(context, rida, items, enLinea)),
        ],
      ),
    );
  }

  Widget _cuerpo(
    BuildContext context,
    RidaProvider rida,
    List<EdanAprobado> items,
    bool enLinea,
  ) {
    if (rida.cargando && rida.edan.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (rida.error != null && rida.edan.isEmpty) {
      return EstadoVacio(
        icono: Icons.cloud_off,
        titulo: 'No se pudo cargar la lista',
        mensaje: rida.error!,
        accionTexto: 'Reintentar',
        accionIcono: Icons.refresh,
        onAccion: () => context.read<RidaProvider>().cargar(forzarRed: true),
      );
    }

    if (items.isEmpty) {
      // El mensaje cambia con el filtro: vaciarse "Por habilitar" es una buena
      // noticia y debe leerse como tal.
      return RefreshIndicator(
        onRefresh: () => context.read<RidaProvider>().refrescar(),
        child: ListView(
          children: [
            SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.45,
              child: switch (rida.filtro) {
                FiltroEdan.porHabilitar => const EstadoVacio(
                  icono: Icons.task_alt,
                  titulo: 'Todo al día',
                  mensaje:
                      'No hay EDAN aprobados pendientes de habilitar en tu '
                      'municipio.',
                ),
                FiltroEdan.habilitados => const EstadoVacio(
                  icono: Icons.fact_check_outlined,
                  titulo: 'Sin RIDA habilitados',
                  mensaje:
                      'Cuando habilites un EDAN aparecerá aquí para '
                      'empadronar.',
                ),
                FiltroEdan.todos => const EstadoVacio(
                  icono: Icons.inbox_outlined,
                  titulo: 'Sin EDAN aprobados',
                  mensaje: 'Tu municipio no tiene EDAN aprobados asignados.',
                ),
              },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: rida.refrescando
                      ? null
                      : () => context.read<RidaProvider>().refrescar(),
                  icon: rida.refrescando
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh),
                  label: Text(
                    rida.refrescando ? 'Actualizando...' : 'Actualizar lista',
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => context.read<RidaProvider>().refrescar(),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        itemCount: items.length,
        itemBuilder: (context, i) {
          final edan = items[i];
          return TarjetaEdan(
            edan: edan,
            ocupado: rida.habilitandoEdan == edan.idEdan,
            onTap: () => _avanzar(context, edan, enLinea),
          );
        },
      ),
    );
  }

  /// Decide el siguiente paso según el estado del EDAN.
  ///
  /// Un RIDA ya habilitado se abre en su detalle (empadronamiento); uno sin
  /// habilitar ofrece el alta, que requiere red y confirmación.
  Future<void> _avanzar(
    BuildContext context,
    EdanAprobado edan,
    bool enLinea,
  ) async {
    final id = edan.idEventoRida;
    if (edan.ridaHabilitado && id != null) {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _HojaDetalleEvento(idEventoRida: id),
      );
      return;
    }
    if (edan.puedeHabilitar) {
      await _confirmarHabilitar(context, edan, enLinea);
      return;
    }
    if (id == null) {
      mostrarAviso(
        context,
        'Este EDAN aún no tiene un RIDA asociado y no puedes habilitarlo.',
        esError: true,
      );
      return;
    }
    mostrarAviso(
      context,
      'Este RIDA ya está habilitado. Entra por su detalle para gestionarlo.',
    );
  }

  /// Habilitación: confirmación explícita con las consecuencias sobre el
  /// proceso. Habilitar no se puede deshacer, así que se pide confirmación.
  Future<void> _confirmarHabilitar(
    BuildContext context,
    EdanAprobado edan,
    bool enLinea,
  ) async {
    if (!enLinea) {
      mostrarAviso(
        context,
        'Necesitas conexión para habilitar un RIDA. '
        'Puedes seguir empadronando en los que ya están habilitados.',
        esError: true,
      );
      return;
    }

    final ok = await confirmarAccion(
      context,
      titulo: 'Habilitar RIDA',
      mensaje:
          'Se habilitará el RIDA del EDAN ${edan.codigoEdan}. '
          'Podrás registrar familias en sus localidades. Esta acción no se '
          'puede deshacer.',
      textoConfirmar: 'Habilitar',
      icono: Icons.play_circle_outline,
    );
    if (!ok || !context.mounted) return;

    final rida = context.read<RidaProvider>();
    try {
      final evento = await rida.habilitar(edan.idEdan);
      if (!context.mounted) return;

      mostrarAviso(context, 'RIDA habilitado correctamente.');
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _HojaDetalleEvento(idEventoRida: evento.idEventoRida),
      );
    } on RidaApiException catch (e) {
      if (!context.mounted) return;
      mostrarAviso(context, e.message, esError: true);
    }
  }
}

/// Muestra el detalle del evento RIDA en una hoja emergente.
Future<void> mostrarDetalleEvento(BuildContext context, int idEventoRida) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _HojaDetalleEvento(idEventoRida: idEventoRida),
  );
}

/// Hoja emergente con el detalle del evento RIDA.
class _HojaDetalleEvento extends StatelessWidget {
  const _HojaDetalleEvento({required this.idEventoRida});

  final int idEventoRida;

  @override
  Widget build(BuildContext context) {
    final alto = MediaQuery.sizeOf(context).height * 0.9;
    return Container(
      height: alto,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      clipBehavior: Clip.antiAlias,
      child: EventoDetailScreen(idEventoRida: idEventoRida),
    );
  }
}
