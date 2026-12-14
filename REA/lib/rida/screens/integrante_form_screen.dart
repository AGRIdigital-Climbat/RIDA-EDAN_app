import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/theme.dart';
import '../models/catalogos.dart';
import '../models/integrante.dart';
import '../providers/auth_provider.dart';
import '../providers/empadronamiento_provider.dart';
import '../utils/rida_validacion.dart';
import '../widgets/base.dart';

/// Abre el alta o edición de un integrante como hoja emergente.
///
/// La hoja conserva el formulario completo de la pantalla anterior, pero ya no
/// agrega una ruta al stack: al guardar o cerrar se vuelve directo a la familia
/// o a la lista de familias.
Future<void> showIntegranteSheet(
  BuildContext context, {
  required String idFamiliaOff,
  Integrante? existente,
}) {
  final paleta = PaletteScope.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: paleta.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => envolverRida(
      _SheetIntegrante(idFamiliaOff: idFamiliaOff, existente: existente),
    ),
  );
}

/// Contenedor de la hoja: encabezado, cierre explícito y altura cómoda.
class _SheetIntegrante extends StatelessWidget {
  const _SheetIntegrante({required this.idFamiliaOff, this.existente});

  final String idFamiliaOff;
  final Integrante? existente;

  bool get _esEdicion => existente != null;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final insets = media.viewInsets.bottom;
    // La hoja ocupa casi toda la pantalla, pero se encoge cuando aparece el
    // teclado para que el pie de acciones quede siempre visible.
    final alto = (media.size.height * 0.92 - insets)
        .clamp(320.0, media.size.height * 0.92)
        .toDouble();

    return Padding(
      padding: EdgeInsets.only(bottom: insets),
      child: SizedBox(
        height: alto,
        child: MediaQuery.removeViewInsets(
          context: context,
          removeBottom: true,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.divider,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _esEdicion ? 'Editar integrante' : 'Nuevo integrante',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                      tooltip: 'Cerrar',
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _esEdicion
                        ? 'Actualiza los datos y guarda los cambios.'
                        : 'Completa los datos del integrante de la familia.',
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: IntegranteFormulario(
                  idFamiliaOff: idFamiliaOff,
                  existente: existente,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Formulario reutilizable de alta o edición de un integrante.
///
/// No tiene `Scaffold` propio: se muestra dentro de una hoja. El parentesco se
/// autocompleta con "Jefe/a de hogar" cuando la familia aún no tiene jefe.
class IntegranteFormulario extends StatefulWidget {
  const IntegranteFormulario({
    super.key,
    required this.idFamiliaOff,
    this.existente,
  });

  final String idFamiliaOff;
  final Integrante? existente;

  @override
  State<IntegranteFormulario> createState() => _IntegranteFormularioState();
}

class _IntegranteFormularioState extends State<IntegranteFormulario> {
  late final TextEditingController _nombre;
  late final TextEditingController _apellido;
  late final TextEditingController _documento;
  late final TextEditingController _telefono;

  int? _idParentesco;
  int? _idDiscapacidad;
  String? _fechaNacimiento;
  String _sexo = '';
  String _tipoDocumento = 'CARNET';
  bool _esJefe = false;
  bool _esGestante = false;
  int _semanas = 0;
  bool _esLactante = false;
  int _meses = 0;

  Map<String, String> _errores = const {};
  bool _guardando = false;

  bool get _esEdicion => widget.existente != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existente;
    _nombre = TextEditingController(text: e?.nombre ?? '');
    _apellido = TextEditingController(text: e?.apellido ?? '');
    _documento = TextEditingController(text: e?.numeroDocumento ?? '');
    _telefono = TextEditingController(text: e?.telefono ?? '');
    _idParentesco = e?.idParentesco;
    _idDiscapacidad = e?.idDiscapacidad;
    _fechaNacimiento = e?.fechaNacimiento;
    _sexo = e?.sexo ?? '';
    _tipoDocumento = e?.tipoDocumento ?? 'CARNET';
    _esJefe = e?.esJefe ?? false;
    _esGestante = (e?.gestanteSemanas ?? 0) > 0;
    _semanas = e?.gestanteSemanas ?? 0;
    _esLactante = (e?.lactanteMeses ?? 0) > 0;
    _meses = e?.lactanteMeses ?? 0;

    // Alta en una familia sin jefe: se propone "Jefe/a de hogar" (id 1).
    if (e == null) {
      final familia = EmpadronamientoProvider.instance.familias
          .where((f) => f.idFamiliaOff == widget.idFamiliaOff)
          .firstOrNull;
      if (familia != null && !familia.hayJefe) {
        _idParentesco = 1;
        _esJefe = true;
      }
    }
  }

  @override
  void dispose() {
    _nombre.dispose();
    _apellido.dispose();
    _documento.dispose();
    _telefono.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalogos = RidaAuthProvider.instance.catalogos;
    final familias = EmpadronamientoProvider.instance.familias;
    final familiaActual = familias
        .where((f) => f.idFamiliaOff == widget.idFamiliaOff)
        .firstOrNull;
    final yaHayJefe = (familiaActual?.hayJefe ?? false) && !_esEdicion;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              // --- Datos personales ---
              CampoRida(
                controller: _nombre,
                etiqueta: 'Nombres',
                pista: 'Ej: Juan Carlos',
                error: _errores['nombre'],
                teclado: TextInputType.text,
                accion: TextInputAction.next,
                enabled: !_guardando,
              ),
              CampoRida(
                controller: _apellido,
                etiqueta: 'Apellidos',
                pista: 'Ej: Chávez Rojas',
                error: _errores['apellido'],
                teclado: TextInputType.text,
                accion: TextInputAction.next,
                enabled: !_guardando,
              ),
              SelectorRida<String>(
                etiqueta: 'Sexo',
                valor: _sexo.isEmpty ? null : _sexo,
                icono: Icons.wc,
                pista: 'Selecciona',
                error: _errores['sexo'],
                items: const [
                  DropdownMenuItem(value: 'M', child: Text('Masculino')),
                  DropdownMenuItem(value: 'F', child: Text('Femenino')),
                ],
                onChanged: (v) => setState(() => _sexo = v ?? ''),
              ),
              CampoRida(
                controller: _documento,
                etiqueta: 'Número de documento de identidad',
                pista: 'Opcional. Ej: 1234567 LP',
                error: _errores['numeroDocumento'],
                teclado: TextInputType.text,
                accion: TextInputAction.next,
                enabled: !_guardando,
                onChanged: (v) => setState(
                  () =>
                      _documento.text = ValidadorIntegrante.sanearDocumento(v),
                ),
              ),
              SelectorRida<String>(
                etiqueta: 'Tipo de documento de identidad',
                valor: _tipoDocumento,
                icono: Icons.badge,
                items: _tiposDocumentoItems(catalogos.tiposDocumentoIdentidad),
                onChanged: (v) =>
                    setState(() => _tipoDocumento = v ?? 'CARNET'),
              ),
              _CampoFecha(
                etiqueta: 'Fecha de nacimiento',
                valor: _fechaNacimiento,
                error: _errores['fechaNacimiento'],
                onChanged: (v) => setState(() => _fechaNacimiento = v),
              ),
              if (_fechaNacimiento != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    children: [
                      Icon(
                        Icons.cake_outlined,
                        size: 17,
                        color: PaletteScope.of(context).primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _textoEdad(),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: PaletteScope.of(context).primary,
                        ),
                      ),
                    ],
                  ),
                ),
              CampoRida(
                controller: _telefono,
                etiqueta: 'Teléfono',
                pista: 'Opcional',
                teclado: TextInputType.phone,
                accion: TextInputAction.next,
                enabled: !_guardando,
              ),

              const Divider(height: 32),

              // --- Relación con la familia ---
              const _Subtitulo('En la familia'),
              if (yaHayJefe)
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.enRevision.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_amber,
                        size: 17,
                        color: AppColors.enRevision,
                      ),
                      const SizedBox(width: 9),
                      const Expanded(
                        child: Text(
                          'Esta familia ya tiene jefe/a de hogar registrado.',
                          style: TextStyle(fontSize: 12.5, height: 1.3),
                        ),
                      ),
                    ],
                  ),
                ),
              SelectorRida<int>(
                etiqueta: 'Parentesco',
                valor: _idParentesco,
                icono: Icons.account_tree,
                pista: 'Selecciona el parentesco',
                error: _errores['idParentesco'],
                items: catalogos.parentescos
                    .map(
                      (p) => DropdownMenuItem(
                        value: p.id,
                        child: Text(p.nombre, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() {
                  _idParentesco = v;
                  _esJefe = _esJefe || v == 1;
                }),
              ),
              _Interruptor(
                etiqueta: 'Es jefe/a de hogar',
                valor: _esJefe,
                error: _errores['esJefe'],
                onChanged: (v) => setState(() => _esJefe = v),
              ),
              SelectorRida<int>(
                etiqueta: 'Discapacidad',
                valor: _idDiscapacidad,
                icono: Icons.accessible,
                pista: 'Sin discapacidad',
                items: [
                  const DropdownMenuItem(value: null, child: Text('Ninguna')),
                  for (final d in catalogos.discapacidades)
                    DropdownMenuItem(
                      value: d.id,
                      child: Text(d.nombre, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _idDiscapacidad = v),
              ),

              // --- Solo femenino ---
              if (_sexo == 'F') ...[
                const Divider(height: 32),
                const _Subtitulo('Condiciones'),
                _Interruptor(
                  etiqueta: 'Gestante',
                  valor: _esGestante,
                  onChanged: (v) => setState(() {
                    _esGestante = v;
                    if (!v) _semanas = 0;
                  }),
                ),
                if (_esGestante)
                  _Contador(
                    etiqueta: 'Semanas de gestación',
                    valor: _semanas,
                    max: 42,
                    onChanged: (v) => setState(() => _semanas = v),
                  ),
                _Interruptor(
                  etiqueta: 'Lactante',
                  valor: _esLactante,
                  onChanged: (v) => setState(() {
                    _esLactante = v;
                    if (!v) _meses = 0;
                  }),
                ),
                if (_esLactante)
                  _Contador(
                    etiqueta: 'Meses de lactancia',
                    valor: _meses,
                    max: 60,
                    onChanged: (v) => setState(() => _meses = v),
                  ),
              ],
              if (_sexo.isNotEmpty &&
                  _idDiscapacidad == null &&
                  !_esGestante &&
                  !_esLactante)
                const Padding(
                  padding: EdgeInsets.only(top: 4, bottom: 8),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        size: 17,
                        color: AppColors.aprobado,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Sin condiciones especiales registradas.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        PieDeAccion(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!_esEdicion) ...[
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _guardando
                        ? null
                        : () => _guardar(volver: false),
                    icon: const Icon(Icons.person_add_alt_1),
                    label: const Text('Guardar y agregar otro'),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              AccionPrincipal(
                texto: _esEdicion ? 'Guardar cambios' : 'Agregar integrante',
                icono: Icons.check,
                cargando: _guardando,
                onPressed: () => _guardar(volver: true),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Edad calculada en vivo a partir de la fecha elegida.
  String _textoEdad() {
    final fecha = DateTime.tryParse(_fechaNacimiento ?? '');
    if (fecha == null) return 'Edad no válida';
    final hoy = DateTime.now();
    if (fecha.isAfter(hoy)) return 'La fecha no puede ser futura';
    var anios = hoy.year - fecha.year;
    if (fecha.month > hoy.month ||
        (fecha.month == hoy.month && fecha.day > hoy.day)) {
      anios--;
    }
    return anios == 1 ? 'Edad calculada: 1 año' : 'Edad calculada: $anios años';
  }

  List<DropdownMenuItem<String>> _tiposDocumentoItems(
    List<ItemCatalogo> catalogo,
  ) {
    // Fuente principal: catálogo del API; fallback: lista provisional/local.
    final fuente = catalogo.isNotEmpty
        ? catalogo
        : tiposDocumentoIdentidadProvisional;
    final items = <DropdownMenuItem<String>>[];
    final vistos = <String>{};
    for (final it in fuente) {
      final codigo = it.codigo.trim();
      if (codigo.isEmpty || !vistos.add(codigo)) continue;
      final nombre = it.nombre.trim();
      items.add(
        DropdownMenuItem<String>(
          value: codigo,
          child: Text(nombre.isEmpty ? codigo : nombre),
        ),
      );
    }
    // Si el registro trae un código que ya no está en el catálogo, lo mostramos
    // para no romper la edición.
    if (_tipoDocumento.isNotEmpty && !vistos.contains(_tipoDocumento)) {
      items.add(
        DropdownMenuItem<String>(
          value: _tipoDocumento,
          child: Text(_tipoDocumento),
        ),
      );
    }
    return items;
  }

  Future<void> _guardar({bool volver = true}) async {
    final emp = context.read<EmpadronamientoProvider>();
    final familiaActual = emp.familias
        .where((f) => f.idFamiliaOff == widget.idFamiliaOff)
        .firstOrNull;

    _errores = ValidadorIntegrante.validar(
      nombre: _nombre.text,
      apellido: _apellido.text,
      idParentesco: _idParentesco,
      numeroDocumento: _documento.text,
      tipoDocumento: _tipoDocumento,
      fechaNacimiento: _fechaNacimiento,
      sexo: _sexo.isEmpty ? null : _sexo,
      gestanteSemanas: _esGestante ? _semanas : null,
      lactanteMeses: _esLactante ? _meses : null,
      esJefeYaRegistrado:
          _esJefe && (familiaActual?.hayJefe ?? false) && !_esEdicion,
    );

    if (_errores.isNotEmpty) {
      setState(() {});
      mostrarAviso(
        context,
        'Revisa los campos marcados en rojo.',
        esError: true,
      );
      return;
    }

    final duplicado = await emp.documentoDuplicadoEnFamilia(
      widget.idFamiliaOff,
      _documento.text,
      excluirIdIntegranteOff: widget.existente?.idIntegranteOff,
    );
    if (!mounted) return;
    if (duplicado) {
      setState(() {
        _errores = {
          'numeroDocumento':
              'Ese documento ya está registrado en esta familia.',
        };
      });
      mostrarAviso(
        context,
        'Ese documento ya está registrado en esta familia.',
        esError: true,
      );
      return;
    }

    setState(() => _guardando = true);
    try {
      if (_esEdicion) {
        await emp.actualizarIntegrante(
          widget.existente!.idIntegranteOff!,
          widget.idFamiliaOff,
          nombre: _nombre.text.trim(),
          apellido: _apellido.text.trim(),
          numeroDocumento: _documento.text.trim(),
          tipoDocumento: _tipoDocumento.isEmpty ? null : _tipoDocumento,
          fechaNacimiento: _fechaNacimiento,
          sexo: _sexo.isEmpty ? null : _sexo,
          idParentesco: _idParentesco,
          esJefe: _esJefe,
          idDiscapacidad: _idDiscapacidad,
          gestanteSemanas: _esGestante ? _semanas : null,
          lactanteMeses: _esLactante ? _meses : null,
          telefono: _telefono.text.trim(),
        );
      } else {
        await emp.agregarIntegrante(
          idFamiliaOff: widget.idFamiliaOff,
          nombre: _nombre.text.trim(),
          apellido: _apellido.text.trim(),
          numeroDocumento: _documento.text.trim(),
          tipoDocumento: _tipoDocumento,
          fechaNacimiento: _fechaNacimiento,
          sexo: _sexo.isEmpty ? null : _sexo,
          idParentesco: _idParentesco,
          esJefe: _esJefe,
          idDiscapacidad: _idDiscapacidad,
          gestanteSemanas: _esGestante ? _semanas : null,
          lactanteMeses: _esLactante ? _meses : null,
          telefono: _telefono.text.trim(),
        );
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }

    if (!mounted) return;
    if (volver) {
      Navigator.of(context).pop();
    } else {
      _limpiarFormulario();
    }
    mostrarAviso(
      context,
      _esEdicion ? 'Integrante actualizado.' : 'Integrante agregado.',
    );
  }

  void _limpiarFormulario() {
    _nombre.clear();
    _apellido.clear();
    _documento.clear();
    _telefono.clear();
    setState(() {
      _idParentesco = null;
      _idDiscapacidad = null;
      _fechaNacimiento = null;
      _sexo = '';
      _tipoDocumento = 'CARNET';
      _esJefe = false;
      _esGestante = false;
      _semanas = 0;
      _esLactante = false;
      _meses = 0;
      _errores = const {};
    });
  }
}

class _Subtitulo extends StatelessWidget {
  const _Subtitulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: PaletteScope.of(context).primary,
        ),
      ),
    );
  }
}

class _Interruptor extends StatelessWidget {
  const _Interruptor({
    required this.etiqueta,
    required this.valor,
    required this.onChanged,
    this.error,
  });

  final String etiqueta;
  final bool valor;
  final ValueChanged<bool> onChanged;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            value: valor,
            onChanged: onChanged,
            title: Text(etiqueta, style: const TextStyle(fontSize: 14.5)),
            contentPadding: EdgeInsets.zero,
            dense: true,
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(left: 12, bottom: 4),
              child: Text(
                error!,
                style: const TextStyle(fontSize: 12, color: AppColors.error),
              ),
            ),
        ],
      ),
    );
  }
}

class _CampoFecha extends StatelessWidget {
  const _CampoFecha({
    required this.etiqueta,
    required this.valor,
    required this.onChanged,
    this.error,
  });

  final String etiqueta;
  final String? valor;
  final ValueChanged<String?> onChanged;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final paleta = PaletteScope.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            etiqueta,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: paleta.primary,
            ),
          ),
          const SizedBox(height: 6),
          InkWell(
            onTap: () async {
              final ahora = DateTime.now();
              final fecha = await showDatePicker(
                context: context,
                initialDate: valor != null
                    ? (DateTime.tryParse(valor!) ?? ahora)
                    : DateTime(ahora.year - 30),
                firstDate: DateTime(1900),
                lastDate: ahora,
              );
              if (fecha != null) {
                onChanged(fecha.toIso8601String().split('T').first);
              }
            },
            borderRadius: BorderRadius.circular(12),
            child: InputDecorator(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.event),
                errorText: error,
                hintText: 'dd/mm/aaaa',
              ),
              child: Text(
                valor ?? 'Selecciona la fecha',
                style: TextStyle(
                  fontSize: 16,
                  color: valor == null
                      ? AppColors.textSecondary
                      : AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Contador extends StatelessWidget {
  const _Contador({
    required this.etiqueta,
    required this.valor,
    required this.max,
    required this.onChanged,
  });

  final String etiqueta;
  final int valor;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Expanded(
            child: Text(etiqueta, style: const TextStyle(fontSize: 14.5)),
          ),
          IconButton(
            onPressed: valor > 0 ? () => onChanged(valor - 1) : null,
            icon: const Icon(Icons.remove_circle_outline),
          ),
          SizedBox(
            width: 46,
            child: Text(
              '$valor',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            onPressed: valor < max ? () => onChanged(valor + 1) : null,
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
    );
  }
}
