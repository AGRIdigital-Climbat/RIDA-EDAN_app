import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/volver_al_menu.dart';
import '../config/theme.dart';
import '../models/rida_evento.dart';
import '../providers/auth_provider.dart';
import '../providers/connectivity_provider.dart';
import '../providers/rida_provider.dart';
import '../services/api_service.dart';
import '../widgets/base.dart';
import '../widgets/tarjetas.dart';
import 'empadronamiento_screen.dart';

/// Tab **Por habilitar**: cola de EDAN aprobados pendientes de habilitación.
///
/// Muestra solo los EDAN que aún no han sido habilitados como RIDA.
class RidaTab extends StatelessWidget {
  const RidaTab({super.key});

  @override
  Widget build(BuildContext context) {
    final rida = context.watch<RidaProvider>();
    final auth = context.watch<RidaAuthProvider>();
    final enLinea = context.select<RidaConnectivityProvider, bool>(
      (c) => c.enLinea,
    );
    final paleta = PaletteScope.of(context);
    final items = rida.edan.where((e) => e.puedeHabilitar).toList();

    return Scaffold(
      backgroundColor: paleta.background,
      body: RefreshIndicator(
        onRefresh: () => context.read<RidaProvider>().refrescar(),
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            _Cabecera(
              ambito: auth.ambitoNombre,
              porHabilitar: items.length,
              onRefrescar: () => context.read<RidaProvider>().refrescar(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _TituloSeccion(
                    texto: 'EDAN por habilitar',
                    icono: Icons.playlist_add_check,
                    contador: items.length,
                  ),
                  const SizedBox(height: 12),
                  _cuerpo(context, rida, items, enLinea),
                ],
              ),
            ),
          ],
        ),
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
      return const Padding(
        padding: EdgeInsets.only(top: 48),
        child: Center(child: CircularProgressIndicator()),
      );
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
      return Column(
        children: [
          const SizedBox(height: 24),
          const EstadoVacio(
            icono: Icons.task_alt,
            titulo: 'Todo al día',
            mensaje:
                'No hay EDAN aprobados pendientes de habilitar en tu municipio.',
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
      );
    }

    return Column(
      children: [
        for (final edan in items)
          TarjetaEdan(
            edan: edan,
            ocupado: rida.habilitandoEdan == edan.idEdan,
            onTap: () => _avanzar(context, edan, enLinea),
          ),
      ],
    );
  }

  /// Decide el siguiente paso según el estado del EDAN.
  Future<void> _avanzar(
    BuildContext context,
    EdanAprobado edan,
    bool enLinea,
  ) async {
    final id = edan.idEventoRida;
    if (edan.ridaHabilitado && id != null) {
      await abrirEmpadronamiento(context, id);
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

  /// Habilitación: confirmación explícita.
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
      await abrirEmpadronamiento(context, evento.idEventoRida);
    } on RidaApiException catch (e) {
      if (!context.mounted) return;
      mostrarAviso(context, e.message, esError: true);
    }
  }
}

/// Cabecera con degradado azul de RIDA.
class _Cabecera extends StatelessWidget {
  const _Cabecera({
    required this.ambito,
    required this.porHabilitar,
    required this.onRefrescar,
  });

  final String ambito;
  final int porHabilitar;
  final VoidCallback onRefrescar;

  @override
  Widget build(BuildContext context) {
    final paleta = PaletteScope.of(context);
    final leading = menuLeadingEnEscritorio();

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [paleta.footer, paleta.primary, paleta.accent],
          ),
        ),
        child: Stack(
          children: [
            const Positioned(
              top: -80,
              right: -60,
              child: _Burbuja(tamano: 220, opacidad: 0.08),
            ),
            const Positioned(
              bottom: -70,
              left: -50,
              child: _Burbuja(tamano: 170, opacidad: 0.06),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (leading != null)
                          IconTheme(
                            data: const IconThemeData(color: Colors.white),
                            child: leading,
                          ),
                        const _MarcaRida(),
                        const Spacer(),
                        IconButton(
                          onPressed: onRefrescar,
                          icon: const Icon(Icons.refresh),
                          color: Colors.white,
                          tooltip: 'Actualizar',
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Cola de habilitación',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.white.withValues(alpha: 0.82),
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Por habilitar',
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        height: 1.15,
                        letterSpacing: -0.4,
                      ),
                    ),
                    if (ambito.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        ambito,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.white.withValues(alpha: 0.78),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: _DatoCabecera(
                            valor: '$porHabilitar',
                            etiqueta: 'por habilitar',
                            icono: Icons.playlist_add_check,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Burbuja extends StatelessWidget {
  const _Burbuja({required this.tamano, required this.opacidad});
  final double tamano;
  final double opacidad;
  @override
  Widget build(BuildContext context) {
    return Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: opacidad),
      ),
    );
  }
}

class _MarcaRida extends StatelessWidget {
  const _MarcaRida();
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.assignment_turned_in_outlined,
            size: 16,
            color: Colors.white,
          ),
          const SizedBox(width: 7),
          Text(
            'RIDA',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
              color: Colors.white.withValues(alpha: 0.95),
            ),
          ),
        ],
      ),
    );
  }
}

class _DatoCabecera extends StatelessWidget {
  const _DatoCabecera({
    required this.valor,
    required this.etiqueta,
    required this.icono,
  });
  final String valor;
  final String etiqueta;
  final IconData icono;
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icono,
                  size: 14,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    etiqueta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Colors.white.withValues(alpha: 0.82),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              valor,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                height: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TituloSeccion extends StatelessWidget {
  const _TituloSeccion({
    required this.texto,
    required this.icono,
    required this.contador,
  });
  final String texto;
  final IconData icono;
  final int contador;
  @override
  Widget build(BuildContext context) {
    final paleta = PaletteScope.of(context);
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: paleta.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icono, size: 17, color: paleta.primary),
        ),
        const SizedBox(width: 10),
        Text(
          texto,
          style: const TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: paleta.primary,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '$contador',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}
