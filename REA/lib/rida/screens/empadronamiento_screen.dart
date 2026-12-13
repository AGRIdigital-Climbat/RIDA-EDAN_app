import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/asistente_ia.dart';
import '../config/theme.dart';
import '../models/familia.dart';
import '../models/rida_evento.dart';
import '../providers/connectivity_provider.dart';
import '../providers/empadronamiento_provider.dart';
import '../providers/rida_provider.dart';
import '../utils/rida_texto.dart';
import '../widgets/base.dart';
import '../widgets/tarjetas.dart';
import 'familia_screen.dart';
import 'integrante_form_screen.dart';
import 'nueva_familia_sheet.dart';

/// Abre el empadronamiento de un evento en una pantalla normal.
///
/// Es el único punto de entrada al trabajo de campo: la pestaña principal, la
/// pestaña RIDA y Buscar terminan aquí. Si [localidadInicial] viene de una
/// búsqueda, esa localidad queda seleccionada desde el primer frame.
Future<void> abrirEmpadronamiento(
  BuildContext context,
  int? idEventoRida, {
  LocalidadFormulario? localidadInicial,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute(
      // La ruta se inserta sobre el Navigator raíz: hay que reponerle la
      // paleta y el tema de RIDA para que no herede el naranja de EDAN.
      builder: (_) => envolverRida(
        EmpadronamientoScreen(
          idEventoRida: idEventoRida,
          localidadInicial: localidadInicial,
        ),
      ),
    ),
  );
}

/// Pantalla única de empadronamiento: evento + localidad + familias.
///
/// Reemplaza la antigua hoja de detalle del evento y la pantalla intermedia de
/// la localidad. El selector de localidad vive aquí; si el evento solo tiene
/// una, se selecciona automáticamente para no agregar un paso.
class EmpadronamientoScreen extends StatefulWidget {
  const EmpadronamientoScreen({
    super.key,
    this.idEventoRida,
    this.localidadInicial,
  });

  final int? idEventoRida;
  final LocalidadFormulario? localidadInicial;

  @override
  State<EmpadronamientoScreen> createState() => _EmpadronamientoScreenState();
}

class _EmpadronamientoScreenState extends State<EmpadronamientoScreen> {
  LocalidadFormulario? _localidadSeleccionada;
  int _solicitudLocalidad = 0;

  @override
  void initState() {
    super.initState();
    _localidadSeleccionada = widget.localidadInicial;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final inicial = widget.localidadInicial;
      if (inicial != null) {
        unawaited(_seleccionar(inicial));
      }
      unawaited(_cargarEvento());
    });
  }

  Future<void> _cargarEvento({bool forzarRed = false}) async {
    final id = widget.idEventoRida;
    if (id == null) return;

    await context.read<RidaProvider>().abrirEvento(id, forzarRed: forzarRed);
    if (!mounted) return;
    _autoseleccionarLocalidadUnica();
  }

  /// Si el evento solo tiene una localidad, no tiene sentido pedir un toque
  /// extra: se abre directamente.
  void _autoseleccionarLocalidadUnica() {
    if (_localidadSeleccionada != null) return;
    final localidades = context.read<RidaProvider>().localidades;
    if (localidades.length == 1) {
      unawaited(_seleccionar(localidades.first));
    }
  }

  Future<void> _seleccionar(LocalidadFormulario localidad) async {
    final token = ++_solicitudLocalidad;
    setState(() => _localidadSeleccionada = localidad);

    await context.read<EmpadronamientoProvider>().abrirFormulario(localidad);
    if (!mounted || token != _solicitudLocalidad) return;
  }

  Future<void> _refrescar() async {
    final enLinea = context.read<RidaConnectivityProvider>().enLinea;

    final id = widget.idEventoRida;
    if (id != null) {
      await context.read<RidaProvider>().abrirEvento(id, forzarRed: enLinea);
      if (!mounted) return;
    }

    final rida = context.read<RidaProvider>();
    final localidad = _localidadActual(
      _eventoActual(rida),
      _eventoActual(rida)?.localidadesDelEvento() ?? const [],
    );
    if (localidad == null) return;
    await context.read<EmpadronamientoProvider>().abrirFormulario(
      localidad,
      forzarRed: enLinea,
    );
  }

  EventoRida? _eventoActual(RidaProvider rida) {
    final evento = rida.evento;
    if (evento == null) return null;
    final esperado =
        widget.idEventoRida ?? widget.localidadInicial?.idEventoRida;
    if (esperado == null) return null;
    return evento.idEventoRida == esperado ? evento : null;
  }

  LocalidadFormulario? _localidadActual(
    EventoRida? evento,
    List<LocalidadFormulario> localidades,
  ) {
    final seleccionada = _localidadSeleccionada;
    if (seleccionada == null) return null;
    if (evento == null) return seleccionada;

    return localidades
            .where((l) => l.idFormulario == seleccionada.idFormulario)
            .firstOrNull ??
        seleccionada;
  }

  @override
  Widget build(BuildContext context) {
    final rida = context.watch<RidaProvider>();
    final emp = context.watch<EmpadronamientoProvider>();
    final evento = _eventoActual(rida);
    final localidades = evento?.localidadesDelEvento() ?? const [];
    final localidad = _localidadActual(evento, localidades);
    final paleta = PaletteScope.of(context);
    final cargandoEvento =
        widget.idEventoRida != null && rida.cargandoEvento && evento == null;

    return Scaffold(
      backgroundColor: paleta.background,
      floatingActionButton: AsistenteIaFab(
        fabColor: paleta.primary,
        heroTag: 'asistente_ia_rida_empadronamiento',
      ),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              evento?.codigoEdan.isNotEmpty == true
                  ? evento!.codigoEdan
                  : localidad?.localidad.isNotEmpty == true
                  ? localidad!.localidad
                  : 'Empadronamiento',
              style: const TextStyle(fontSize: 17),
            ),
            Text(
              localidad == null
                  ? 'Evento y localidad'
                  : localidad.localidad.isEmpty
                  ? 'Localidad #${localidad.idFormulario}'
                  : localidad.localidad,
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
            onPressed: rida.cargandoEvento || emp.cargando
                ? null
                : () => _refrescar(),
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refrescar,
        child: _cuerpo(
          context,
          rida,
          emp,
          evento,
          localidades,
          localidad,
          cargandoEvento,
        ),
      ),
      bottomNavigationBar: PieDeAccion(
        child: AccionPrincipal(
          texto: localidad == null
              ? 'Elige una localidad'
              : 'Registrar familia',
          icono: Icons.group_add,
          cargando: emp.guardando,
          onPressed: localidad == null
              ? null
              : () => _registrar(context, localidad),
        ),
      ),
    );
  }

  Widget _cuerpo(
    BuildContext context,
    RidaProvider rida,
    EmpadronamientoProvider emp,
    EventoRida? evento,
    List<LocalidadFormulario> localidades,
    LocalidadFormulario? localidad,
    bool cargandoEvento,
  ) {
    if (cargandoEvento && localidad == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        if (evento != null)
          _CabeceraEvento(evento: evento)
        else if (widget.idEventoRida != null)
          _AvisoEvento(
            mensaje:
                rida.error ??
                'No hay datos guardados de este evento en el equipo.',
            onReintentar: () => _cargarEvento(forzarRed: true),
          ),
        if (evento != null || widget.idEventoRida != null)
          const SizedBox(height: 18),
        _SelectorLocalidad(
          localidades: localidades,
          seleccionada: localidad,
          onSeleccionar: _seleccionar,
        ),
        if (localidad != null) ...[
          const SizedBox(height: 16),
          _ResumenLocalidad(
            emp: emp,
            localidad: localidad,
            familias: emp.localidad?.idFormulario == localidad.idFormulario
                ? emp.familias
                : const [],
          ),
          const SizedBox(height: 12),
          ..._familias(context, emp, localidad),
        ] else if (localidades.length > 1) ...[
          const SizedBox(height: 20),
          SizedBox(
            height: 260,
            child: EstadoVacio(
              icono: Icons.location_on_outlined,
              titulo: 'Elige una localidad',
              mensaje:
                  'Selecciona arriba la localidad donde vas a registrar o '
                  'revisar familias.',
            ),
          ),
        ],
      ],
    );
  }

  List<Widget> _familias(
    BuildContext context,
    EmpadronamientoProvider emp,
    LocalidadFormulario localidad,
  ) {
    if (emp.cargando && emp.familias.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }

    if (emp.error != null && emp.familias.isEmpty) {
      return [
        _AvisoLista(
          mensaje: emp.error!,
          onReintentar: () => context
              .read<EmpadronamientoProvider>()
              .abrirFormulario(localidad),
        ),
      ];
    }

    if (emp.familias.isEmpty) {
      return const [
        SizedBox(
          height: 280,
          child: EstadoVacio(
            icono: Icons.groups_outlined,
            titulo: 'Aún no hay familias',
            mensaje:
                'Registra la primera familia de esta localidad. Puedes '
                'agregar integrantes y necesidades aunque no tengas conexión.',
          ),
        ),
      ];
    }

    return [
      for (final familia in emp.familias)
        TarjetaFamilia(
          familia: familia,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => envolverRida(
                FamiliaScreen(idFamiliaOff: familia.idFamiliaOff!),
              ),
            ),
          ),
          // Solo es eliminable cuando no queda nadie más que el/la jefe/a
          // (o la familia está recién creada): la papelera ni se muestra.
          onEliminar: familia.puedeEliminar
              ? () => _eliminar(context, familia)
              : null,
        ),
    ];
  }

  Future<void> _registrar(
    BuildContext context,
    LocalidadFormulario localidad,
  ) async {
    final emp = context.read<EmpadronamientoProvider>();
    final resultado = await mostrarNuevaFamilia(
      context,
      idEdanLocalidad: localidad.idEdanLocalidad,
    );
    if (resultado == null || !context.mounted) return;

    final idOff = await emp.agregarFamilia(
      idEdanLocalidad: resultado.idEdanLocalidad,
      observacion: resultado.observacion,
      ubicacion: resultado.ubicacion,
    );

    if (!context.mounted) return;
    if (idOff == null) {
      mostrarAviso(
        context,
        emp.error ?? 'No se pudo crear la familia.',
        esError: true,
      );
      return;
    }

    // El flujo natural es registrar de inmediato al jefe/a. Al cerrar la hoja
    // se vuelve a esta misma lista, sin encadenar otra pantalla completa.
    await showIntegranteSheet(context, idFamiliaOff: idOff);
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
      await context.read<EmpadronamientoProvider>().abrirFormulario(
        _localidadSeleccionada!,
      );
      return;
    }
    mostrarAviso(context, 'Familia eliminada.');
  }
}

/// Selector compacto de localidad. Con una sola localidad se muestra como
/// ficha informativa; con varias, como chips en una fila desplazable.
class _SelectorLocalidad extends StatelessWidget {
  const _SelectorLocalidad({
    required this.localidades,
    required this.seleccionada,
    required this.onSeleccionar,
  });

  final List<LocalidadFormulario> localidades;
  final LocalidadFormulario? seleccionada;
  final ValueChanged<LocalidadFormulario> onSeleccionar;

  @override
  Widget build(BuildContext context) {
    if (localidades.isEmpty) {
      if (seleccionada != null) return const SizedBox.shrink();
      return const _AvisoSinLocalidades();
    }

    if (localidades.length == 1) {
      final l = localidades.first;
      return Card(
        margin: EdgeInsets.zero,
        elevation: 1,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(
                Icons.location_city,
                size: 20,
                color: PaletteScope.of(context).primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.localidad.isEmpty
                          ? 'Localidad #${l.idFormulario}'
                          : l.localidad,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Localidad única del evento',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const ChipEstado(
                texto: 'Seleccionada',
                color: AppColors.aprobado,
                icono: Icons.check_circle,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.location_city,
              size: 18,
              color: PaletteScope.of(context).primary,
            ),
            const SizedBox(width: 8),
            Text(
              'Localidad (${localidades.length})',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final l in localidades)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      l.localidad.isEmpty
                          ? 'Localidad #${l.idFormulario}'
                          : l.localidad,
                    ),
                    avatar: l.nFamilias > 0
                        ? CircleAvatar(
                            radius: 9,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.22,
                            ),
                            child: Text(
                              '${l.nFamilias}',
                              style: const TextStyle(fontSize: 9),
                            ),
                          )
                        : null,
                    selected: seleccionada?.idFormulario == l.idFormulario,
                    showCheckmark: false,
                    onSelected: (_) => onSeleccionar(l),
                    selectedColor: PaletteScope.of(context).primary,
                    backgroundColor: AppColors.surface,
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: seleccionada?.idFormulario == l.idFormulario
                          ? Colors.white
                          : AppColors.textSecondary,
                    ),
                    side: BorderSide(
                      color: seleccionada?.idFormulario == l.idFormulario
                          ? PaletteScope.of(context).primary
                          : AppColors.divider,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AvisoSinLocalidades extends StatelessWidget {
  const _AvisoSinLocalidades();

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Icon(
              Icons.location_off_outlined,
              size: 38,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 10),
            const Text(
              'Este RIDA no tiene localidades',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              'Comunícate con la UGR provincial para habilitar las '
              'localidades de este evento.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.35,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cabecera compacta del evento: identificación, estado y totales.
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
            const SizedBox(height: 12),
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
            const Divider(height: 22),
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
                    color: PaletteScope.of(context).primary,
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
            fontSize: 21,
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

class _AvisoEvento extends StatelessWidget {
  const _AvisoEvento({required this.mensaje, required this.onReintentar});

  final String mensaje;
  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) {
    final paleta = PaletteScope.of(context);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      color: paleta.primary.withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.cloud_off, color: paleta.primary, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                mensaje,
                style: const TextStyle(fontSize: 13, height: 1.35),
              ),
            ),
            TextButton(
              onPressed: onReintentar,
              child: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _AvisoLista extends StatelessWidget {
  const _AvisoLista({required this.mensaje, required this.onReintentar});

  final String mensaje;
  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            const Icon(
              Icons.cloud_off,
              size: 34,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 8),
            Text(
              mensaje,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.35,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: onReintentar,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Totales de la localidad y aviso de familias que aún no se suben.
class _ResumenLocalidad extends StatelessWidget {
  const _ResumenLocalidad({
    required this.emp,
    required this.localidad,
    required this.familias,
  });

  final EmpadronamientoProvider emp;
  final LocalidadFormulario localidad;
  final List<Familia> familias;

  @override
  Widget build(BuildContext context) {
    final pendientes = familias.where((f) => !f.sincronizada).length;
    final paleta = PaletteScope.of(context);

    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              localidad.localidad.isEmpty
                  ? 'Familias en esta localidad'
                  : 'Familias en ${localidad.localidad}',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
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
                        ? paleta.accent
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            if (pendientes > 0) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    Icons.cloud_upload_outlined,
                    size: 15,
                    color: paleta.accent,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      '$pendientes '
                      '${pendientes == 1 ? "familia está" : "familias están"} '
                      'guardada${pendientes == 1 ? "" : "s"} solo en este equipo.',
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
