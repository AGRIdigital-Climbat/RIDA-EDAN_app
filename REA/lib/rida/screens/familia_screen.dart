import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/asistente_ia.dart';
import '../config/theme.dart';
import '../models/familia.dart';
import '../models/integrante.dart';
import '../models/rida_registro.dart';
import '../providers/auth_provider.dart';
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
  const FamiliaScreen({super.key, required this.idFamiliaOff});

  final String idFamiliaOff;

  @override
  State<FamiliaScreen> createState() => _FamiliaScreenState();
}

class _FamiliaScreenState extends State<FamiliaScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<EmpadronamientoProvider>().abrirFamilia(widget.idFamiliaOff);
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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              jefe == null
                  ? 'Familia ${OfflineId.corto(widget.idFamiliaOff)}'
                  : '${jefe.nombre} ${jefe.apellido}'.trim(),
              style: const TextStyle(fontSize: 17),
            ),
            Text(
              (familia?.localidadNombre ?? '').isEmpty
                  ? 'Empadronamiento'
                  : familia!.localidadNombre,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w400,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
        actions: [
          if (familia != null && !familia.sincronizada)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: ChipEstado(
                  texto: 'Por subir',
                  color: PaletteScope.of(context).accent,
                  icono: Icons.cloud_upload_outlined,
                ),
              ),
            ),
        ],
      ),
      body: _cuerpo(context, emp, familia, emp.formulario),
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
    FormularioRida? formulario,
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
        _FichaContexto(familia: familia, formulario: formulario),
        const SizedBox(height: 12),
        _ResumenFamilia(familia: familia),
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
    await showIntegranteSheet(context, idFamiliaOff: widget.idFamiliaOff);
  }

  Future<void> _editarIntegrante(Integrante i) async {
    await showIntegranteSheet(
      context,
      idFamiliaOff: widget.idFamiliaOff,
      existente: i,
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
        : 'Necesidad';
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

/// Contexto de la familia en solo lectura.
///
/// El código, el albergue, la geografía y la fecha los genera la app; el
/// usuario no los captura, solo los verifica antes de registrar integrantes.
class _FichaContexto extends StatelessWidget {
  const _FichaContexto({required this.familia, this.formulario});

  final Familia familia;
  final FormularioRida? formulario;

  @override
  Widget build(BuildContext context) {
    final auth = RidaAuthProvider.instance;
    final provincia = auth.provinciaNombre;
    final departamento = (formulario?.departamentoNombre ?? '').isNotEmpty
        ? formulario!.departamentoNombre
        : auth.departamentoNombre;
    final municipio = (formulario?.municipioNombre ?? '').isNotEmpty
        ? formulario!.municipioNombre
        : auth.municipioNombre;
    final albergue = familia.ubicaciones.isEmpty
        ? ''
        : familia.ubicaciones.first.tipoAlbergueNombre;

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
                Icon(
                  Icons.folder_shared_outlined,
                  size: 18,
                  color: PaletteScope.of(context).primary,
                ),
                const SizedBox(width: 8),
                const Text(
                  'Contexto de la familia',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            DatoFila(
              etiqueta: 'Código de familia',
              valor: OfflineId.corto(familia.idFamiliaOff),
              icono: Icons.tag,
              destacado: true,
            ),
            DatoFila(
              etiqueta: 'Tipo de albergue',
              valor: albergue.isEmpty ? 'Sin especificar' : albergue,
              icono: Icons.home_work_outlined,
            ),
            DatoFila(
              etiqueta: 'Departamento',
              valor: departamento.isEmpty ? '—' : departamento,
              icono: Icons.map_outlined,
            ),
            DatoFila(
              etiqueta: 'Provincia',
              valor: provincia.isEmpty ? '—' : provincia,
              icono: Icons.account_balance_outlined,
            ),
            DatoFila(
              etiqueta: 'Municipio',
              valor: municipio.isEmpty ? '—' : municipio,
              icono: Icons.location_city,
            ),
            DatoFila(
              etiqueta: 'Comunidad / localidad',
              valor: familia.localidadNombre.isEmpty
                  ? '—'
                  : familia.localidadNombre,
              icono: Icons.holiday_village_outlined,
            ),
            DatoFila(
              etiqueta: 'Fecha de registro',
              valor: _fechaCorta(familia.fechaCreacion),
              icono: Icons.event_available_outlined,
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
                  : 'Guardada en este equipo (borrador local)',
              icono: familia.sincronizada ? Icons.cloud_done : Icons.cloud_off,
            ),
          ],
        ),
      ),
    );
  }

  /// `dd/mm/aaaa` a partir de una fecha ISO; `—` si no hay fecha válida.
  String _fechaCorta(String? iso) {
    final fecha = DateTime.tryParse((iso ?? '').trim());
    if (fecha == null) return '—';
    final d = fecha.day.toString().padLeft(2, '0');
    final m = fecha.month.toString().padLeft(2, '0');
    return '$d/$m/${fecha.year}';
  }
}

/// Resumen de composición de la familia: total, menores, adultos mayores y
/// personas con condiciones especiales.
class _ResumenFamilia extends StatelessWidget {
  const _ResumenFamilia({required this.familia});

  final Familia familia;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Wrap(
          spacing: 18,
          runSpacing: 12,
          children: [
            _MetricaFamilia(
              icono: Icons.groups,
              valor: '${familia.totalIntegrantes}',
              etiqueta: 'Personas',
            ),
            _MetricaFamilia(
              icono: Icons.child_care,
              valor: '${familia.totalMenores}',
              etiqueta: 'Menores',
            ),
            _MetricaFamilia(
              icono: Icons.elderly,
              valor: '${familia.totalAdultosMayores}',
              etiqueta: 'Adultos mayores',
            ),
            _MetricaFamilia(
              icono: Icons.health_and_safety_outlined,
              valor: '${familia.totalConCondicionEspecial}',
              etiqueta: 'Cond. especiales',
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricaFamilia extends StatelessWidget {
  const _MetricaFamilia({
    required this.icono,
    required this.valor,
    required this.etiqueta,
  });

  final IconData icono;
  final String valor;
  final String etiqueta;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, size: 19, color: PaletteScope.of(context).primary),
        const SizedBox(width: 7),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              valor,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              etiqueta,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ],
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
