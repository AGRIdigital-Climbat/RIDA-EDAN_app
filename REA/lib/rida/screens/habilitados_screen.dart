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
import 'empadronamiento_screen.dart';

/// Pestaña principal: **RIDAs ya habilitados**.
///
/// Sustituye a la antigua pantalla de Inicio. Responde a "¿dónde empadrono
/// ahora?": muestra solo los RIDA habilitados, con sus totales reales de
/// familias, personas y necesidades, y un acceso directo al trabajo de campo.
/// La cola de EDAN por habilitar vive en la pestaña RIDA.
class HabilitadosScreen extends StatelessWidget {
  const HabilitadosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final rida = context.watch<RidaProvider>();
    final sync = context.watch<RidaSyncProvider>();
    final auth = context.watch<RidaAuthProvider>();
    final enLinea = context.select<RidaConnectivityProvider, bool>(
      (c) => c.enLinea,
    );
    final paleta = PaletteScope.of(context);
    final habilitados = rida.eventosHabilitados;

    return Scaffold(
      backgroundColor: paleta.background,
      body: RefreshIndicator(
        onRefresh: () => context.read<RidaProvider>().refrescar(),
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            _Cabecera(
              nombre: auth.nombreUsuario,
              ambito: auth.ambitoNombre,
              habilitados: habilitados.length,
              porHabilitar: rida.totalPorHabilitar,
              porSubir: sync.pendientes,
              onRefrescar: () => context.read<RidaProvider>().refrescar(),
              onIrAHabilitar: () => _irAHabilitar(context, rida),
              onIrAPerfil: () => _irAPerfil(context),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (rida.totalPorHabilitar > 0) ...[
                    _AvisoPorHabilitar(
                      cantidad: rida.totalPorHabilitar,
                      onTap: () => _irAHabilitar(context, rida),
                    ),
                    const SizedBox(height: 20),
                  ],
                  _TituloSeccion(
                    texto: 'RIDAs habilitados',
                    icono: Icons.fact_check,
                    contador: habilitados.length,
                  ),
                  const SizedBox(height: 12),
                  if (habilitados.isEmpty)
                    _SinRidas(
                      onIrAHabilitar: () => _irAHabilitar(context, rida),
                    )
                  else
                    for (final edan in habilitados)
                      _TarjetaRidaHabilitado(
                        edan: edan,
                        onTap: () => _abrir(context, edan),
                      ),
                  if (sync.hayPendientes && enLinea) ...[
                    const SizedBox(height: 8),
                    _AvisoPorSubir(pendientes: sync.pendientes),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _primerNombre(String nombre) {
    final limpio = nombre.trim();
    if (limpio.isEmpty) return '';
    return limpio.split(' ').first;
  }

  /// Lleva a la pestaña RIDA enfocada en la cola de habilitación.
  static void _irAHabilitar(BuildContext context, RidaProvider rida) {
    rida.setFiltro(FiltroEdan.porHabilitar);
    context.read<ShellProvider>().irA(ShellProvider.rida);
  }

  static void _irAPerfil(BuildContext context) =>
      context.read<ShellProvider>().irA(ShellProvider.perfil);

  static void _abrir(BuildContext context, EdanAprobado edan) {
    final id = edan.idEventoRida;
    if (id == null) {
      mostrarAviso(
        context,
        'Este RIDA todavía no tiene un evento asociado.',
        esError: true,
      );
      return;
    }
    abrirEmpadronamiento(context, id);
  }
}

/// Cabecera con degradado azul de RIDA, saludo y contadores.
class _Cabecera extends StatelessWidget {
  const _Cabecera({
    required this.nombre,
    required this.ambito,
    required this.habilitados,
    required this.porHabilitar,
    required this.porSubir,
    required this.onRefrescar,
    required this.onIrAHabilitar,
    required this.onIrAPerfil,
  });

  final String nombre;
  final String ambito;
  final int habilitados;
  final int porHabilitar;
  final int porSubir;
  final VoidCallback onRefrescar;
  final VoidCallback onIrAHabilitar;
  final VoidCallback onIrAPerfil;

  @override
  Widget build(BuildContext context) {
    final paleta = PaletteScope.of(context);
    final leading = menuLeadingEnEscritorio();
    final primerNombre = HabilitadosScreen._primerNombre(nombre);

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
                      primerNombre.isEmpty ? '¡Hola!' : 'Hola, $primerNombre',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.white.withValues(alpha: 0.82),
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'RIDAs habilitados',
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
                            valor: '$habilitados',
                            etiqueta: 'habilitados',
                            icono: Icons.fact_check_outlined,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _DatoCabecera(
                            valor: '$porHabilitar',
                            etiqueta: 'por habilitar',
                            icono: Icons.playlist_add_check,
                            onTap: onIrAHabilitar,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _DatoCabecera(
                            valor: '$porSubir',
                            etiqueta: 'por subir',
                            icono: Icons.cloud_upload_outlined,
                            onTap: onIrAPerfil,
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

/// Marca compacta de RIDA dentro de la cabecera.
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

/// Contador translúcido de la cabecera.
class _DatoCabecera extends StatelessWidget {
  const _DatoCabecera({
    required this.valor,
    required this.etiqueta,
    required this.icono,
    this.onTap,
  });

  final String valor;
  final String etiqueta;
  final IconData icono;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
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
      ),
    );
  }
}

/// Aviso de que hay EDAN esperando habilitación.
class _AvisoPorHabilitar extends StatelessWidget {
  const _AvisoPorHabilitar({required this.cantidad, required this.onTap});

  final int cantidad;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final paleta = PaletteScope.of(context);
    final plural = cantidad == 1 ? '' : 's';

    return Material(
      color: paleta.primary.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: paleta.primary.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: paleta.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.playlist_add_check,
                  color: paleta.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$cantidad EDAN aprobado$plural por habilitar',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Habilítalos para empezar a empadronar.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: paleta.primary),
            ],
          ),
        ),
      ),
    );
  }
}

/// Título de sección con contador.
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

/// Estado vacío cuando todavía no hay ningún RIDA habilitado.
class _SinRidas extends StatelessWidget {
  const _SinRidas({required this.onIrAHabilitar});

  final VoidCallback onIrAHabilitar;

  @override
  Widget build(BuildContext context) {
    final paleta = PaletteScope.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            paleta.primary.withValues(alpha: 0.11),
            paleta.accent.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: paleta.primary.withValues(alpha: 0.18)),
      ),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [paleta.primary, paleta.accent],
              ),
            ),
            child: const Icon(
              Icons.groups_outlined,
              size: 34,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Aún no tienes RIDAs habilitados',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Habilita un EDAN aprobado desde la pestaña RIDA para empezar a '
            'registrar familias.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 18),
          AccionPrincipal(
            texto: 'Habilitar un RIDA',
            icono: Icons.playlist_add_check,
            expandir: false,
            onPressed: onIrAHabilitar,
          ),
        ],
      ),
    );
  }
}

/// Recordatorio de cambios locales pendientes de subir.
class _AvisoPorSubir extends StatelessWidget {
  const _AvisoPorSubir({required this.pendientes});

  final int pendientes;

  @override
  Widget build(BuildContext context) {
    final paleta = PaletteScope.of(context);
    return Material(
      color: paleta.primary.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.read<ShellProvider>().irA(ShellProvider.perfil),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(
                Icons.cloud_upload_outlined,
                size: 20,
                color: paleta.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '$pendientes ${pendientes == 1 ? "cambio guardado" : "cambios guardados"} '
                  'sin subir · Se enviarán automáticamente',
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.3,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Icon(Icons.chevron_right, size: 18, color: paleta.primary),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tarjeta de un RIDA habilitado con sus métricas reales de empadronamiento.
class _TarjetaRidaHabilitado extends StatefulWidget {
  const _TarjetaRidaHabilitado({required this.edan, required this.onTap});

  final EdanAprobado edan;
  final VoidCallback onTap;

  @override
  State<_TarjetaRidaHabilitado> createState() => _TarjetaRidaHabilitadoState();
}

class _TarjetaRidaHabilitadoState extends State<_TarjetaRidaHabilitado> {
  /// Se resuelve una sola vez por tarjeta: sin esto cada `build` (por ejemplo
  /// al cambiar el contador de sincronización) volvía a pedir el evento.
  late final Future<EventoRida?> _evento = _cargar();

  Future<EventoRida?> _cargar() async {
    final id = widget.edan.idEventoRida;
    if (id == null) return null;
    try {
      return await RidaService.instance.obtenerEvento(id);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final paleta = PaletteScope.of(context);
    final edan = widget.edan;
    final abierto = edan.abierto;
    final detalle = [
      edan.tipoEventoNombre,
      _fechaCorta(edan.fechaEvento),
    ].where((e) => e.isNotEmpty).join(' · ');

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 3,
      shadowColor: paleta.primary.withValues(alpha: 0.18),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: InkWell(
        onTap: widget.onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 6,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: abierto
                        ? [paleta.primary, paleta.accent]
                        : [AppColors.cerrado, AppColors.cerrado],
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [paleta.primary, paleta.accent],
                              ),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(
                              abierto
                                  ? Icons.home_work_outlined
                                  : Icons.lock_outline,
                              color: Colors.white,
                              size: 23,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  edan.codigoEdan.isEmpty
                                      ? 'EDAN #${edan.idEdan}'
                                      : edan.codigoEdan,
                                  style: const TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                    height: 1.15,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.place,
                                      size: 13,
                                      color: AppColors.textSecondary,
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        edan.municipioNombre.isEmpty
                                            ? '—'
                                            : edan.municipioNombre,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          ChipEstado(
                            texto: abierto ? 'Abierto' : 'Cerrado',
                            color: abierto
                                ? AppColors.aprobado
                                : AppColors.cerrado,
                            icono: abierto ? Icons.check_circle : Icons.lock,
                          ),
                        ],
                      ),
                      if (detalle.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(
                              Icons.event,
                              size: 14,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                detalle,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      FutureBuilder<EventoRida?>(
                        future: _evento,
                        builder: (context, snap) {
                          final ev = snap.data;
                          return Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: paleta.primary.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _Metrica(
                                    valor: ev == null ? '—' : '${ev.nFamilias}',
                                    etiqueta: 'familias',
                                    color: paleta.primary,
                                  ),
                                ),
                                const _Separador(),
                                Expanded(
                                  child: _Metrica(
                                    valor: ev == null
                                        ? '—'
                                        : '${ev.nIntegrantes}',
                                    etiqueta: 'personas',
                                    color: paleta.accent,
                                  ),
                                ),
                                const _Separador(),
                                Expanded(
                                  child: _Metrica(
                                    valor: ev == null
                                        ? '—'
                                        : '${ev.nNecesidades}',
                                    etiqueta: 'necesidades',
                                    color: paleta.footer,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Icon(
                            abierto
                                ? Icons.edit_note
                                : Icons.visibility_outlined,
                            size: 17,
                            color: paleta.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            abierto ? 'Empadronar' : 'Ver detalle',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: paleta.primary,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: paleta.primary.withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.arrow_forward_rounded,
                              size: 16,
                              color: paleta.primary,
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
      ),
    );
  }

  static String _fechaCorta(String? iso) {
    final fecha = DateTime.tryParse((iso ?? '').trim());
    if (fecha == null) return '';
    final d = fecha.day.toString().padLeft(2, '0');
    final m = fecha.month.toString().padLeft(2, '0');
    return '$d/$m/${fecha.year}';
  }
}

class _Metrica extends StatelessWidget {
  const _Metrica({
    required this.valor,
    required this.etiqueta,
    required this.color,
  });

  final String valor;
  final String etiqueta;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          valor,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: color,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          etiqueta,
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _Separador extends StatelessWidget {
  const _Separador();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 26, color: AppColors.divider);
  }
}
