import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/asistente_ia.dart';
import '../config/theme.dart';
import '../models/familia.dart';
import '../models/rida_evento.dart';
import '../providers/connectivity_provider.dart';
import '../providers/empadronamiento_provider.dart';
import '../widgets/base.dart';
import '../widgets/tarjetas.dart';
import 'familia_screen.dart';
import 'nueva_familia_sheet.dart';

/// Formulario de empadronamiento de una localidad.
///
/// Es la pantalla de trabajo continuo: aquí se registran y revisan las familias.
/// La acción principal es **Registrar familia** y está fija al pie, no en un
/// FAB, para que nunca tape la última tarjeta de la lista.
class FormularioScreen extends StatefulWidget {
  const FormularioScreen({super.key, required this.localidad});

  final LocalidadFormulario localidad;

  @override
  State<FormularioScreen> createState() => _FormularioScreenState();
}

class _FormularioScreenState extends State<FormularioScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<EmpadronamientoProvider>().abrirFormulario(widget.localidad);
    });
  }

  @override
  Widget build(BuildContext context) {
    final emp = context.watch<EmpadronamientoProvider>();
    final familias = emp.familias;

    return Scaffold(
      backgroundColor: PaletteScope.of(context).background,
      floatingActionButton: AsistenteIaFab(
        fabColor: PaletteScope.of(context).primary,
        heroTag: 'asistente_ia_rida_formulario',
      ),
      appBar: AppBar(
        title: Text(
          widget.localidad.localidad.isEmpty
              ? 'Formulario #${widget.localidad.idFormulario}'
              : widget.localidad.localidad,
          style: const TextStyle(fontSize: 17),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => _recargar(context),
        child: _cuerpo(context, emp, familias),
      ),
      bottomNavigationBar: PieDeAccion(
        child: AccionPrincipal(
          texto: 'Registrar familia',
          icono: Icons.group_add,
          cargando: emp.guardando,
          onPressed: () => _registrar(context),
        ),
      ),
    );
  }

  Widget _cuerpo(
    BuildContext context,
    EmpadronamientoProvider emp,
    List<Familia> familias,
  ) {
    if (emp.cargando && familias.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (emp.error != null && familias.isEmpty) {
      return EstadoVacio(
        icono: Icons.cloud_off,
        titulo: 'No se pudo abrir el formulario',
        mensaje: emp.error!,
        accionTexto: 'Reintentar',
        accionIcono: Icons.refresh,
        onAccion: () => _recargar(context),
      );
    }

    if (familias.isEmpty) {
      return ListView(
        children: [
          SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.55,
            child: const EstadoVacio(
              icono: Icons.groups_outlined,
              titulo: 'Aún no hay familias',
              mensaje:
                  'Registra la primera familia de esta localidad. Puedes '
                  'agregar sus integrantes, ubicación y necesidades aunque '
                  'no tengas conexión.',
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      itemCount: familias.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return _ResumenFormulario(emp: emp, familias: familias);
        }
        final familia = familias[i - 1];
        return TarjetaFamilia(
          familia: familia,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  FamiliaScreen(idFamiliaOff: familia.idFamiliaOff!),
            ),
          ),
          // Solo queda eliminable cuando no queda nadie más que el/la jefe/a
          // (o la familia está recién creada): la papelera ni se muestra.
          onEliminar: familia.puedeEliminar
              ? () => _eliminar(context, familia)
              : null,
        );
      },
    );
  }

  /// Pull-to-refresh: con internet baja lo más reciente del servidor; sin
  /// conexión solo relee lo local, sin romper nada.
  Future<void> _recargar(BuildContext context) {
    final enLinea = context.read<RidaConnectivityProvider>().enLinea;
    return context.read<EmpadronamientoProvider>().abrirFormulario(
      widget.localidad,
      forzarRed: enLinea,
    );
  }

  Future<void> _registrar(BuildContext context) async {
    final emp = context.read<EmpadronamientoProvider>();
    final resultado = await mostrarNuevaFamilia(
      context,
      idEdanLocalidad: widget.localidad.idEdanLocalidad,
    );
    if (resultado == null || !context.mounted) return;

    final idOff = await emp.agregarFamilia(
      idEdanLocalidad: resultado.idEdanLocalidad,
      observacion: resultado.observacion,
      ubicacion: resultado.ubicacion,
    );

    if (!context.mounted || idOff == null) return;

    // Se abre la familia recién creada: el flujo natural es seguir con sus
    // integrantes, sin volver atrás.
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FamiliaScreen(idFamiliaOff: idOff, recienCreada: true),
      ),
    );

    // Al volver, se recarga la lista para que la familia recién creada (y
    // cualquier cambio hecho en su detalle) se refleje de inmediato.
    if (!context.mounted) return;
    await context.read<EmpadronamientoProvider>().abrirFormulario(
      widget.localidad,
      forzarRed: false,
    );
  }

  Future<void> _eliminar(BuildContext context, Familia familia) async {
    final ok = await confirmarAccion(
      context,
      titulo: 'Eliminar familia',
      mensaje:
          'Se eliminará la familia junto con sus integrantes, ubicación '
          'y necesidades. Esta acción no se puede deshacer.',
      textoConfirmar: 'Eliminar',
      destructivo: true,
      icono: Icons.delete_outline,
    );
    if (!ok || !context.mounted) return;

    final eliminada = await context
        .read<EmpadronamientoProvider>()
        .eliminarFamilia(familia.idFamiliaOff!);
    if (!context.mounted) return;
    if (!eliminada) {
      mostrarAviso(
        context,
        'No se puede eliminar: la familia tiene integrantes. '
        'Primero borra a todos menos al/la jefe/a.',
        esError: true,
      );
      // La lista pudo haber cambiado: releer para ocultar la papelera.
      await _recargar(context);
      return;
    }
    mostrarAviso(context, 'Familia eliminada.');
  }
}

/// Resumen del formulario: totales y el estado del trabajo local.
class _ResumenFormulario extends StatelessWidget {
  const _ResumenFormulario({required this.emp, required this.familias});

  final EmpadronamientoProvider emp;
  final List<Familia> familias;

  @override
  Widget build(BuildContext context) {
    final pendientes = familias.where((f) => !f.sincronizada).length;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              emp.localidad?.municipioNombre ?? '',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _Mini(
                    valor: '${familias.length}',
                    texto: 'familias',
                    color: AppColors.inProgress,
                  ),
                ),
                Expanded(
                  child: _Mini(
                    valor: '${emp.totalIntegrantes}',
                    texto: 'personas',
                    color: AppColors.aprobado,
                  ),
                ),
                Expanded(
                  child: _Mini(
                    valor: '$pendientes',
                    texto: 'por subir',
                    color: pendientes > 0
                        ? AppColors.pending
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            if (pendientes > 0) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(
                    Icons.cloud_upload_outlined,
                    size: 15,
                    color: AppColors.pending,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      '$pendientes ${pendientes == 1 ? "familia está" : "familias están"} '
                      'guardadas solo en este equipo.',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini({required this.valor, required this.texto, required this.color});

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
            fontSize: 20,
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
