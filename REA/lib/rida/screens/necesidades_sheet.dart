import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/theme.dart';
import '../models/catalogos.dart';
import '../models/rida_registro.dart';
import '../providers/auth_provider.dart';
import '../providers/connectivity_provider.dart';
import '../providers/empadronamiento_provider.dart';
import '../utils/rida_validacion.dart';
import '../widgets/base.dart';

/// Modal de necesidades de una familia (espejo del `RidaNecesidadModal` web).
///
/// Dos modos en la misma hoja:
/// 1. **Lista**: necesidades registradas de la familia (categoría + editar/
///    eliminar) con "+ Agregar necesidad" y "Finalizar".
/// 2. **Formulario**: UN solo campo, la **categoría**. Regla central: una
///    necesidad por categoría por familia — las usadas salen bloqueadas con
///    "(ya registrada)" y el provider revalida al guardar.
///
/// Offline-first como el resto del RIDA: los guardados escriben en SQLite y
/// viajan por `POST /rida/necesidades/sync` (idempotente por `uuid_necesidad`,
/// generado una sola vez), nunca contra el endpoint REST directo.
///
/// Al abrir, si el catálogo de categorías está vacío (instalaciones que
/// entraron con la ruta antigua) se auto-descarga en segundo plano.
Future<void> mostrarNecesidadesSheet(
  BuildContext context, {
  required String idFamiliaOff,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: PaletteScope.of(context).background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => envolverRida(_SheetNecesidades(idFamiliaOff: idFamiliaOff)),
  );
}

class _SheetNecesidades extends StatefulWidget {
  const _SheetNecesidades({required this.idFamiliaOff});

  final String idFamiliaOff;

  @override
  State<_SheetNecesidades> createState() => _SheetNecesidadesState();
}

class _SheetNecesidadesState extends State<_SheetNecesidades> {
  bool _modoForm = false;

  /// Necesidad en edición (lápiz); `null` = alta nueva.
  Necesidad? _editando;

  /// Categorías elegidas. En alta puede haber varias; en edición siempre una.
  final Set<int> _seleccionadas = <int>{};
  String? _errorForm;
  bool _descargandoCatalogo = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _asegurarCatalogo());
  }

  /// Auto-recuperación: catálogo vacío + red → bajarlo sin cerrar la hoja.
  Future<void> _asegurarCatalogo() async {
    final catalogos = RidaAuthProvider.instance.catalogos;
    if (catalogos.categoriasAyuda.isNotEmpty) return;
    if (!RidaConnectivityProvider.instance.enLinea) return;
    if (!mounted) return;
    setState(() => _descargandoCatalogo = true);
    final ok = await RidaAuthProvider.instance.refrescarCatalogosNecesidades();
    if (!mounted) return;
    setState(() => _descargandoCatalogo = false);
    if (!ok) {
      setState(
        () => _errorForm =
            'No se pudo descargar el catálogo. Revisa la conexión.',
      );
    }
  }

  /// Categorías activas (espejo de `categoriasActivas` del store web).
  List<ItemCatalogo> _categoriasActivas(Catalogos catalogos) =>
      catalogos.categoriasAyuda.where((c) => c.activo).toList();

  /// Categorías ya usadas por la familia, excluyendo la fila en edición
  /// (por eso al editar puedes dejar la misma categoría).
  Set<int> _categoriasUsadas(List<Necesidad> necesidades) => necesidades
      .where((n) => n.idCategoriaAyuda != null)
      .where((n) => n.idNecesidadOff != _editando?.idNecesidadOff)
      .map((n) => n.idCategoriaAyuda!)
      .toSet();

  void _nuevaNecesidad() {
    setState(() {
      _editando = null;
      _seleccionadas.clear();
      _errorForm = null;
      _modoForm = true;
    });
  }

  void _editar(Necesidad n) {
    setState(() {
      _editando = n;
      _seleccionadas
        ..clear()
        ..addAll([if (n.idCategoriaAyuda != null) n.idCategoriaAyuda!]);
      _errorForm = null;
      _modoForm = true;
    });
  }

  void _salirForm() {
    setState(() {
      _modoForm = false;
      _editando = null;
      _seleccionadas.clear();
      _errorForm = null;
    });
  }

  Future<void> _guardar() async {
    if (_seleccionadas.isEmpty) return;

    final catalogos = RidaAuthProvider.instance.catalogos;

    // Respeta el orden del catálogo y descarta ids que ya no existan.
    final elegidas = <ItemCatalogo>[
      for (final c in catalogos.categoriasAyuda)
        if (_seleccionadas.contains(c.id)) c,
    ];
    if (elegidas.isEmpty) return;

    for (final categoria in elegidas) {
      final errores = ValidadorNecesidad.validar(
        idCategoriaAyuda: categoria.id,
      );
      if (errores.isNotEmpty) {
        setState(() => _errorForm = errores.values.first);
        return;
      }
    }

    final editando = _editando;
    final detalle = elegidas.map((c) => c.nombre).join(', ');
    final confirmado = await confirmarAccion(
      context,
      titulo: editando != null
          ? 'Guardar cambios'
          : elegidas.length == 1
          ? 'Guardar necesidad'
          : 'Guardar necesidades',
      mensaje: editando == null && elegidas.length > 1
          ? 'Se agregarán ${elegidas.length} necesidades:\n$detalle'
          : 'Categoría: $detalle',
      textoConfirmar: 'Guardar',
      icono: Icons.save_outlined,
    );
    if (!confirmado || !mounted) return;

    final emp = context.read<EmpadronamientoProvider>();

    if (editando != null) {
      final categoria = elegidas.first;
      final ok = await emp.editarNecesidadCategoria(
        editando,
        idCategoriaAyuda: categoria.id,
        categoriaNombre: categoria.nombre,
      );
      if (!mounted) return;
      if (!ok) {
        setState(
          () => _errorForm =
              emp.error ??
              'Esa categoría ya está registrada para esta familia.',
        );
        return;
      }
      _salirForm();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Necesidad "${categoria.nombre}" guardada.'),
          backgroundColor: AppColors.aprobado,
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    final guardadas = await emp.agregarNecesidadesLote(
      idFamiliaOff: widget.idFamiliaOff,
      categorias: elegidas,
    );
    if (!mounted) return;
    if (guardadas == 0) {
      setState(
        () => _errorForm =
            emp.error ?? 'No se pudo guardar la necesidad seleccionada.',
      );
      return;
    }
    _salirForm();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          guardadas == 1
              ? 'Necesidad guardada.'
              : '$guardadas necesidades guardadas.',
        ),
        backgroundColor: AppColors.aprobado,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _eliminar(Necesidad n) async {
    final emp = context.read<EmpadronamientoProvider>();
    final ok = await confirmarAccion(
      context,
      titulo: 'Eliminar necesidad',
      mensaje:
          'Se eliminará "${n.categoriaNombre}" de esta familia. '
          'Esta acción no se puede deshacer.',
      textoConfirmar: 'Eliminar',
      destructivo: true,
      icono: Icons.delete_outline,
    );
    if (!ok || !mounted) return;
    await emp.eliminarNecesidad(n);
    // Refresca la lista local (provider notifica al watcher).
    await emp.abrirFamilia(widget.idFamiliaOff);
  }

  @override
  Widget build(BuildContext context) {
    final emp = context.watch<EmpadronamientoProvider>();
    final necesidades = emp.necesidades;
    final catalogos = context.watch<RidaAuthProvider>().catalogos;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                const SizedBox(height: 14),
                Text(
                  _modoForm
                      ? (_editando == null
                            ? 'Nueva necesidad'
                            : 'Editar necesidad')
                      : 'Necesidades de la familia',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _modoForm
                      ? (_editando == null
                            ? 'Selecciona una o varias categorías de ayuda '
                                  'que requiere el hogar.'
                            : 'Indica la categoría de la ayuda que requiere '
                                  'el hogar.')
                      : 'Una necesidad por categoría. Registra las que '
                            'requiere esta familia.',
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: _modoForm
                ? _formulario(catalogos, necesidades)
                : _lista(necesidades, emp),
          ),
          _pie(emp),
        ],
      ),
    );
  }

  // --- modo lista -------------------------------------------------------------

  Widget _lista(List<Necesidad> necesidades, EmpadronamientoProvider emp) {
    if (necesidades.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: EstadoVacio(
          icono: Icons.add_shopping_cart,
          titulo: 'Sin necesidades registradas',
          mensaje:
              'Toca "Agregar necesidad" para indicar qué tipo de ayuda '
              'requiere esta familia.',
        ),
      );
    }
    return ListView.builder(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      itemCount: necesidades.length,
      itemBuilder: (context, i) {
        final n = necesidades[i];
        final titulo = n.categoriaNombre.isNotEmpty
            ? n.categoriaNombre
            : 'Necesidad';
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          elevation: 1,
          child: ListTile(
            leading: const Icon(Icons.local_fire_department_outlined),
            title: Text(
              titulo,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!n.sincronizada)
                  const Text(
                    'Pendiente de sincronizar',
                    style: TextStyle(fontSize: 12),
                  ),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: () => _editar(n),
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: 'Editar',
                  color: PaletteScope.of(context).primary,
                ),
                IconButton(
                  onPressed: () => _eliminar(n),
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Eliminar',
                  color: AppColors.error,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // --- modo formulario ---------------------------------------------------------

  Widget _formulario(Catalogos catalogos, List<Necesidad> necesidades) {
    final categorias = _categoriasActivas(catalogos);
    final usadas = _categoriasUsadas(necesidades);

    if (_descargandoCatalogo && categorias.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (categorias.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: EstadoVacio(
          icono: Icons.inventory_2_outlined,
          titulo: 'Catálogo no disponible',
          mensaje:
              _errorForm ??
              'No se pudo descargar el catálogo de categorías. Toca reintentar.',
          accionTexto: 'Reintentar',
          onAccion: _asegurarCatalogo,
        ),
      );
    }

    final esEdicion = _editando != null;

    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      children: [
        Text(
          esEdicion ? 'Categoría' : 'Categorías',
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: categorias.map((c) {
            final bloqueada = usadas.contains(c.id);
            final seleccionada = _seleccionadas.contains(c.id);
            return FilterChip(
              label: Text(bloqueada ? '${c.nombre} (ya registrada)' : c.nombre),
              selected: seleccionada,
              onSelected: bloqueada
                  ? null
                  : (_) => setState(() {
                      // En edición solo se puede dejar una categoría; en alta
                      // se acumulan para guardarlas de una vez.
                      if (esEdicion) {
                        _seleccionadas
                          ..clear()
                          ..add(c.id);
                      } else if (seleccionada) {
                        _seleccionadas.remove(c.id);
                      } else {
                        _seleccionadas.add(c.id);
                      }
                      _errorForm = null;
                    }),
              showCheckmark: true,
              checkmarkColor: Colors.white,
              disabledColor: AppColors.surface,
              backgroundColor: Colors.white,
              selectedColor: PaletteScope.of(context).primary,
              labelStyle: TextStyle(
                fontSize: 13,
                color: bloqueada
                    ? AppColors.textSecondary.withValues(alpha: 0.6)
                    : seleccionada
                    ? Colors.white
                    : AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            );
          }).toList(),
        ),
        if (_errorForm != null) ...[
          const SizedBox(height: 10),
          Text(
            _errorForm!,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.error,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }

  // --- pie ---------------------------------------------------------------------

  Widget _pie(EmpadronamientoProvider emp) {
    final esEdicion = _editando != null;
    final cantidad = _seleccionadas.length;
    final textoGuardar = esEdicion
        ? 'Guardar cambios'
        : cantidad > 1
        ? 'Guardar $cantidad necesidades'
        : 'Guardar necesidad';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: _modoForm
          ? Row(
              children: [
                Expanded(
                  child: AccionSecundaria(
                    texto: 'Cancelar',
                    onPressed: _salirForm,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: AccionPrincipal(
                    texto: textoGuardar,
                    icono: esEdicion ? Icons.edit : Icons.add,
                    cargando: emp.guardando,
                    // Deshabilitado hasta elegir al menos una categoría.
                    onPressed: cantidad == 0 || emp.guardando ? null : _guardar,
                  ),
                ),
              ],
            )
          : Row(
              children: [
                Expanded(
                  // "Cerrar" (antes "Finalizar"): cierra la hoja; los cambios
                  // ya quedaron guardados en SQLite y encolados para el sync.
                  child: AccionSecundaria(
                    texto: 'Cerrar',
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: AccionPrincipal(
                    texto: 'Agregar necesidad',
                    icono: Icons.add,
                    onPressed: _nuevaNecesidad,
                  ),
                ),
              ],
            ),
    );
  }
}
