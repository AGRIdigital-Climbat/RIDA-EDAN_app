import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/asistente_ia.dart';
import '../config/theme.dart';
import '../models/familia.dart';
import '../models/integrante.dart';
import '../models/rida_registro.dart';
import '../providers/empadronamiento_provider.dart';
import '../utils/offline_id.dart';
import '../widgets/base.dart';
import '../widgets/tarjetas.dart';
import 'integrante_form_screen.dart';
import 'necesidades_sheet.dart';

/// Detalle de una familia.
///
/// Tres bloques en el orden en que se registran: **jefe e integrantes**,
/// **ubicación** y **necesidades**. Las dos acciones que más se usan
/// (agregar integrante, agregar necesidad) están siempre visibles al pie.
class FamiliaScreen extends StatefulWidget {
  const FamiliaScreen({
    super.key,
    required this.idFamiliaOff,
    this.recienCreada = false,
  });

  final String idFamiliaOff;

  /// Venido de un alta recién hecha: se enfoca directo en agregar integrantes.
  final bool recienCreada;

  @override
  State<FamiliaScreen> createState() => _FamiliaScreenState();
}

class _FamiliaScreenState extends State<FamiliaScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<EmpadronamientoProvider>().abrirFamilia(widget.idFamiliaOff);
      if (widget.recienCreada) _agregarIntegrante();
    });
  }

  @override
  Widget build(BuildContext context) {
    final emp = context.watch<EmpadronamientoProvider>();
    final familia = emp.familiaAbierta;
    final jefe = familia?.jefe;

    return Scaffold(
      backgroundColor: PaletteScope.of(context).background,
      floatingActionButton: AsistenteIaFab(
        fabColor: PaletteScope.of(context).primary,
        heroTag: 'asistente_ia_rida_familia',
      ),
      appBar: AppBar(
        title: Text(
          jefe == null
              ? 'Familia ${OfflineId.corto(widget.idFamiliaOff)}'
              : '${jefe.nombre} ${jefe.apellido}'.trim(),
          style: const TextStyle(fontSize: 17),
        ),
        actions: [
          if (familia != null && !familia.sincronizada)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: Center(
                child: ChipEstado(
                  texto: 'Por subir',
                  color: AppColors.pending,
                  icono: Icons.cloud_upload_outlined,
                ),
              ),
            ),
        ],
      ),
      body: _cuerpo(context, emp, familia),
      bottomNavigationBar: familia == null
          ? null
          : _PiesFamilia(
              onAgregarIntegrante: _agregarIntegrante,
              onAgregarNecesidad: _agregarNecesidad,
            ),
    );
  }

  Widget _cuerpo(
    BuildContext context,
    EmpadronamientoProvider emp,
    Familia? familia,
  ) {
    if (emp.cargando && familia == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (familia == null) {
      return EstadoVacio(
        icono: Icons.search_off,
        titulo: 'Familia no encontrada',
        mensaje: emp.error ?? 'La familia ya no está en este equipo.',
        accionTexto: 'Volver',
        accionIcono: Icons.arrow_back,
        onAccion: () => Navigator.pop(context),
      );
    }

    final integrantes = familia.integrantes;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _FichaJefe(familia: familia),
        const SizedBox(height: 20),

        // --- Integrantes ---
        Row(
          children: [
            Icon(
              Icons.people,
              size: 18,
              color: PaletteScope.of(context).primary,
            ),
            const SizedBox(width: 8),
            Text(
              'Integrantes (${integrantes.length})',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const Spacer(),
            if (!familia.hayJefe)
              const ChipEstado(
                texto: 'Falta jefe/a',
                color: AppColors.error,
                icono: Icons.warning_amber,
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (integrantes.isEmpty)
          _AvisoInterno(
            icono: Icons.person_add_alt,
            texto:
                'Agrega al jefe/a de hogar. Es el único dato obligatorio '
                'de la familia.',
          )
        else
          for (final i in integrantes)
            TarjetaIntegrante(
              integrante: i,
              onTap: () => _editarIntegrante(i),
              onEliminar: () => _eliminarIntegrante(i),
            ),

        const SizedBox(height: 20),

        // --- Ubicación ---
        Row(
          children: [
            Icon(
              Icons.place,
              size: 18,
              color: PaletteScope.of(context).primary,
            ),
            const SizedBox(width: 8),
            const Text(
              'Ubicación',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _FichaUbicacion(
          ubicacion: familia.ubicaciones.isEmpty
              ? null
              : familia.ubicaciones.first,
        ),

        const SizedBox(height: 20),

        // --- Necesidades ---
        Row(
          children: [
            Icon(
              Icons.inventory_2,
              size: 18,
              color: PaletteScope.of(context).primary,
            ),
            const SizedBox(width: 8),
            Text(
              'Necesidades (${emp.necesidades.length})',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (emp.necesidades.isEmpty)
          _AvisoInterno(
            icono: Icons.add_shopping_cart,
            texto: 'Registra las necesidades que tiene esta familia.',
          )
        else
          for (final n in emp.necesidades)
            TarjetaNecesidad(
              necesidad: n,
              onEliminar: () => _eliminarNecesidad(n),
            ),
      ],
    );
  }

  Future<void> _agregarIntegrante() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => IntegranteFormScreen(idFamiliaOff: widget.idFamiliaOff),
      ),
    );
  }

  Future<void> _editarIntegrante(Integrante i) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => IntegranteFormScreen(
          idFamiliaOff: widget.idFamiliaOff,
          existente: i,
        ),
      ),
    );
  }

  Future<void> _eliminarIntegrante(Integrante i) async {
    final ok = await confirmarAccion(
      context,
      titulo: 'Eliminar integrante',
      mensaje: 'Se eliminará a ${i.nombre} ${i.apellido} de la familia.',
      textoConfirmar: 'Eliminar',
      destructivo: true,
      icono: Icons.person_remove_outlined,
    );
    if (!ok || !mounted) return;

    await context.read<EmpadronamientoProvider>().eliminarIntegrante(
      i.idIntegranteOff!,
      widget.idFamiliaOff,
    );
    if (!mounted) return;
    mostrarAviso(context, 'Integrante eliminado.');
  }

  Future<void> _agregarNecesidad() async {
    await mostrarNecesidadesSheet(context, idFamiliaOff: widget.idFamiliaOff);
  }

  Future<void> _eliminarNecesidad(Necesidad n) async {
    final etiqueta = n.categoriaNombre.isNotEmpty
        ? n.categoriaNombre
        : n.articuloNombre;
    final ok = await confirmarAccion(
      context,
      titulo: 'Quitar necesidad',
      mensaje: 'Se quitará "$etiqueta" de esta familia.',
      textoConfirmar: 'Quitar',
      destructivo: true,
      icono: Icons.delete_outline,
    );
    if (!ok || !mounted) return;

    await context.read<EmpadronamientoProvider>().eliminarNecesidad(n);
    if (!mounted) return;
    mostrarAviso(context, 'Necesidad quitada.');
  }
}

/// Pie con las dos acciones de la familia, siempre visibles.
class _PiesFamilia extends StatelessWidget {
  const _PiesFamilia({
    required this.onAgregarIntegrante,
    required this.onAgregarNecesidad,
  });

  final VoidCallback onAgregarIntegrante;
  final VoidCallback onAgregarNecesidad;

  @override
  Widget build(BuildContext context) {
    return PieDeAccion(
      child: Row(
        children: [
          Expanded(
            child: AccionSecundaria(
              texto: 'Necesidad',
              icono: Icons.add_shopping_cart,
              onPressed: onAgregarNecesidad,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: AccionPrincipal(
              texto: 'Integrante',
              icono: Icons.person_add_alt,
              onPressed: onAgregarIntegrante,
            ),
          ),
        ],
      ),
    );
  }
}

class _FichaJefe extends StatelessWidget {
  const _FichaJefe({required this.familia});

  final Familia familia;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DatoFila(
              etiqueta: 'Familia',
              valor: OfflineId.corto(familia.idFamiliaOff),
              icono: Icons.tag,
            ),
            DatoFila(
              etiqueta: 'Localidad',
              valor: familia.localidadNombre.isEmpty
                  ? '—'
                  : familia.localidadNombre,
              icono: Icons.location_city,
            ),
            if ((familia.observacion ?? '').isNotEmpty)
              DatoFila(
                etiqueta: 'Observación',
                valor: familia.observacion!,
                icono: Icons.notes,
              ),
            DatoFila(
              etiqueta: 'Estado',
              valor: familia.sincronizada
                  ? 'Registrada en la plataforma'
                  : 'Guardada en este equipo',
              icono: familia.sincronizada ? Icons.cloud_done : Icons.cloud_off,
            ),
          ],
        ),
      ),
    );
  }
}

class _FichaUbicacion extends StatelessWidget {
  const _FichaUbicacion({required this.ubicacion});

  final UbicacionFamilia? ubicacion;

  @override
  Widget build(BuildContext context) {
    if (ubicacion == null) {
      return const _AvisoInterno(
        icono: Icons.location_off_outlined,
        texto: 'Sin ubicación registrada.',
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            DatoFila(
              etiqueta: 'Albergue',
              valor: ubicacion!.tipoAlbergueNombre.isEmpty
                  ? 'Sin especificar'
                  : ubicacion!.tipoAlbergueNombre,
              icono: Icons.home_work_outlined,
              destacado: true,
            ),
            DatoFila(
              etiqueta: 'Coordenadas',
              valor: ubicacion!.tieneCoordenadas
                  ? '${ubicacion!.coordenadaLat!.toStringAsFixed(5)}, '
                        '${ubicacion!.coordenadaLon!.toStringAsFixed(5)}'
                  : 'No capturadas',
              icono: Icons.my_location,
            ),
          ],
        ),
      ),
    );
  }
}

class _AvisoInterno extends StatelessWidget {
  const _AvisoInterno({required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.divider.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icono, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: const TextStyle(
                fontSize: 13,
                height: 1.35,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
