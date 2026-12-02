import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/theme.dart';
import '../models/rida_evento.dart';
import '../providers/connectivity_provider.dart';
import '../providers/rida_provider.dart';
import '../services/api_service.dart';
import '../utils/rida_texto.dart';
import '../widgets/base.dart';
import '../widgets/tarjetas.dart';
import 'formulario_screen.dart';

/// Detalle del evento RIDA.
///
/// Muestra el resumen del evento y sus localidades, y es el único lugar donde
/// se cierra el RIDA.
///
/// ⚠️ Las localidades vienen del array embebido de `GET /rida/evento/{id}` y se
/// filtran por `id_evento_rida`, porque la API devuelve también las de otros
/// eventos del municipio. El endpoint dedicado de localidades devuelve 500.
class EventoDetailScreen extends StatefulWidget {
  const EventoDetailScreen({super.key, required this.idEventoRida});

  final int idEventoRida;

  @override
  State<EventoDetailScreen> createState() => _EventoDetailScreenState();
}

class _EventoDetailScreenState extends State<EventoDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargar());
  }

  Future<void> _cargar({bool forzarRed = false}) async {
    if (!mounted) return;
    await context.read<RidaProvider>().abrirEvento(
      widget.idEventoRida,
      forzarRed: forzarRed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final rida = context.watch<RidaProvider>();
    final evento = rida.evento;
    final localidades = rida.localidades;
    final enLinea = context.select<RidaConnectivityProvider, bool>(
      (c) => c.enLinea,
    );

    return Scaffold(
      backgroundColor: PaletteScope.of(context).background,
      appBar: AppBar(
        title: Text(
          evento == null ? 'RIDA' : evento.codigoEdan,
          style: const TextStyle(fontSize: 17),
        ),
        actions: [
          IconButton(
            onPressed: rida.cargandoEvento
                ? null
                : () => _cargar(forzarRed: true),
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _cargar(forzarRed: true),
        child: _cuerpo(context, rida, evento, localidades),
      ),
      bottomNavigationBar: evento == null
          ? null
          : _PieEvento(evento: evento, enLinea: enLinea),
    );
  }

  Widget _cuerpo(
    BuildContext context,
    RidaProvider rida,
    EventoRida? evento,
    List<LocalidadFormulario> localidades,
  ) {
    if (evento == null && rida.cargandoEvento) {
      return const Center(child: CircularProgressIndicator());
    }

    if (evento == null) {
      return EstadoVacio(
        icono: Icons.cloud_off,
        titulo: 'No se pudo abrir el RIDA',
        mensaje:
            rida.error ?? 'No hay datos guardados de este evento en el equipo.',
        accionTexto: 'Reintentar',
        accionIcono: Icons.refresh,
        onAccion: () => _cargar(forzarRed: true),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _CabeceraEvento(evento: evento),
        const SizedBox(height: 20),
        Row(
          children: [
            Icon(
              Icons.location_city,
              size: 18,
              color: PaletteScope.of(context).primary,
            ),
            const SizedBox(width: 8),
            Text(
              'Localidades (${localidades.length})',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Toca una localidad para registrar o revisar sus familias.',
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        if (localidades.isEmpty)
          Card(
            margin: EdgeInsets.zero,
            elevation: 1,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Icon(
                    Icons.location_off_outlined,
                    size: 40,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Este RIDA no tiene localidades',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Comunícate con la UGR provincial para habilitar las '
                    'localidades de este evento.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          for (final l in localidades)
            TarjetaLocalidad(
              localidad: l,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => FormularioScreen(localidad: l),
                ),
              ),
            ),
      ],
    );
  }
}

class _CabeceraEvento extends StatelessWidget {
  const _CabeceraEvento({required this.evento});

  final EventoRida evento;

  @override
  Widget build(BuildContext context) {
    final cerrado = normalizar(evento.estado.codigo) == 'cerrado';

    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    evento.tipoEventoNombre.isEmpty
                        ? 'Evento RIDA'
                        : evento.tipoEventoNombre,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                ChipEstado(
                  texto: evento.estado.etiqueta.isEmpty
                      ? (cerrado ? 'Cerrado' : 'Habilitado')
                      : evento.estado.etiqueta,
                  color: cerrado ? AppColors.cerrado : AppColors.aprobado,
                  icono: cerrado ? Icons.lock : Icons.check_circle,
                  compacto: false,
                ),
              ],
            ),
            const SizedBox(height: 14),
            DatoFila(
              etiqueta: 'Municipio',
              valor: evento.municipioNombre.isEmpty
                  ? '—'
                  : evento.municipioNombre,
              icono: Icons.place,
              destacado: true,
            ),
            if (evento.provinciaNombre.isNotEmpty)
              DatoFila(
                etiqueta: 'Provincia',
                valor: evento.provinciaNombre,
                icono: Icons.map,
              ),
            DatoFila(
              etiqueta: 'Evento',
              valor: evento.fechaEvento ?? '—',
              icono: Icons.event,
            ),
            DatoFila(
              etiqueta: 'Habilitado',
              valor: evento.fechaHabilitacion ?? '—',
              icono: Icons.check_circle_outline,
            ),
            if (evento.fechaCierre != null)
              DatoFila(
                etiqueta: 'Cerrado',
                valor: evento.fechaCierre!,
                icono: Icons.lock_outline,
              ),
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: _Metrica(
                    valor: '${evento.nFamilias}',
                    texto: 'familias',
                    color: AppColors.inProgress,
                  ),
                ),
                Expanded(
                  child: _Metrica(
                    valor: '${evento.nIntegrantes}',
                    texto: 'personas',
                    color: AppColors.aprobado,
                  ),
                ),
                Expanded(
                  child: _Metrica(
                    valor: '${evento.nNecesidades}',
                    texto: 'necesidades',
                    color: AppColors.pending,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Metrica extends StatelessWidget {
  const _Metrica({
    required this.valor,
    required this.texto,
    required this.color,
  });

  final String valor;
  final String texto;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          valor,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          texto,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

/// Pie con la acción de cierre. Solo aparece si el evento está abierto.
class _PieEvento extends StatelessWidget {
  const _PieEvento({required this.evento, required this.enLinea});

  final EventoRida evento;
  final bool enLinea;

  @override
  Widget build(BuildContext context) {
    final cerrado = normalizar(evento.estado.codigo) == 'cerrado';
    if (cerrado || evento.anulado) return const SizedBox.shrink();

    return PieDeAccion(
      child: OutlinedButton.icon(
        onPressed: enLinea ? () => _confirmarCierre(context) : null,
        icon: const Icon(Icons.lock_outline),
        label: const Text('Cerrar RIDA'),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.error,
          side: const BorderSide(color: AppColors.error),
          minimumSize: const Size.fromHeight(kAlturaBoton),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmarCierre(BuildContext context) async {
    final motivo = await _pedirMotivo(context);
    if (motivo == null || !context.mounted) return;

    final rida = context.read<RidaProvider>();
    try {
      await rida.cerrarEvento(evento.idEventoRida, motivo: motivo);
      if (!context.mounted) return;
      mostrarAviso(context, 'RIDA cerrado.');
    } on RidaApiException catch (e) {
      if (!context.mounted) return;
      mostrarAviso(context, e.message, esError: true);
    }
  }

  /// Motivo opcional: se puede cerrar sin escribir nada.
  Future<String?> _pedirMotivo(BuildContext context) async {
    final controlador = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Cerrar RIDA'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Al cerrar el RIDA no se podrán registrar familias nuevas en sus '
              'localidades. Los registros que ya hiciste se conservan.',
              style: TextStyle(fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controlador,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Motivo (opcional)',
                hintText: 'Ej: culminó la atención en campo',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controlador.text.trim()),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Cerrar RIDA'),
          ),
        ],
      ),
    );
  }
}
