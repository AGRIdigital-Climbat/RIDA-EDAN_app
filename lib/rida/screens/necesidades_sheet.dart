import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/theme.dart';
import '../models/catalogos.dart';
import '../providers/auth_provider.dart';
import '../providers/empadronamiento_provider.dart';
import '../utils/rida_texto.dart';
import '../widgets/base.dart';

/// Artículo acumulado en el carrito, antes de guardarlo.
class _ItemCarrito {
  _ItemCarrito(this.articulo);

  final ItemCatalogo articulo;
  String cantidad = '1';
  int prioridad = 3;

  int get cantidadNumerica =>
      int.tryParse(cantidad) ?? double.tryParse(cantidad)?.round() ?? 0;
}

/// Alta de necesidades con patrón de carrito.
///
/// Elegir varios artículos es la tarea más repetitiva del empadronamiento: se
/// recorre por **categoría**, se suma el artículo con un toque y se ajusta la
/// cantidad. Al guardar se crean todas las necesidades de una vez.
Future<void> mostrarNecesidadesSheet(
  BuildContext context, {
  required String idFamiliaOff,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _SheetNecesidades(idFamiliaOff: idFamiliaOff),
  );
}

class _SheetNecesidades extends StatefulWidget {
  const _SheetNecesidades({required this.idFamiliaOff});

  final String idFamiliaOff;

  @override
  State<_SheetNecesidades> createState() => _SheetNecesidadesState();
}

class _SheetNecesidadesState extends State<_SheetNecesidades> {
  final Map<int, _ItemCarrito> _carrito = {};
  int? _categoria;

  @override
  Widget build(BuildContext context) {
    final catalogos = RidaAuthProvider.instance.catalogos;
    final categorias = catalogos.categoriasAyuda;
    final articulos = _categoria == null
        ? const <ItemCatalogo>[]
        : catalogos.articulosDeCategoria(_categoria!);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // --- cabecera ---
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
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
                const SizedBox(height: 16),
                const Text(
                  'Agregar necesidades',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Elige una categoría y suma los artículos que necesita la '
                  'familia.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),

          if (categorias.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: EstadoVacio(
                icono: Icons.inventory_2_outlined,
                titulo: 'Catálogo no disponible',
                mensaje:
                    'No se descargó el catálogo de artículos. Sincroniza desde '
                    'Perfil e inténtalo de nuevo.',
                accionTexto: 'Cerrar',
                onAccion: () => Navigator.pop(context),
              ),
            )
          else ...[
            // --- categorías ---
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: categorias
                    .map(
                      (c) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(c.nombre),
                          selected: _categoria == c.id,
                          onSelected: (_) => setState(() => _categoria = c.id),
                          showCheckmark: false,
                          backgroundColor: AppColors.surface,
                          selectedColor: PaletteScope.of(context).primary,
                          labelStyle: TextStyle(
                            color: _categoria == c.id
                                ? Colors.white
                                : AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 8),

            // --- artículos ---
            Flexible(
              child: articulos.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 28,
                      ),
                      child: EstadoVacio(
                        icono: Icons.category_outlined,
                        titulo: 'Sin artículos',
                        mensaje: 'Esta categoría no tiene artículos cargados.',
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      itemCount: articulos.length,
                      itemBuilder: (context, i) {
                        final a = articulos[i];
                        final enCarrito = _carrito.containsKey(a.id);
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          elevation: 1,
                          color: enCarrito
                              ? PaletteScope.of(
                                  context,
                                ).primary.withValues(alpha: 0.05)
                              : null,
                          child: ListTile(
                            title: Text(
                              a.nombre,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: a.unidadMedida == null
                                ? null
                                : Text(
                                    'Medida: ${a.unidadMedida}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                            trailing: enCarrito
                                ? ChipEstado(
                                    texto:
                                        '${_carrito[a.id]!.cantidad} ${a.unidadMedida ?? ""}',
                                    color: AppColors.aprobado,
                                    icono: Icons.check,
                                  )
                                : IconButton(
                                    onPressed: () => _agregar(a),
                                    icon: const Icon(Icons.add_circle),
                                    color: PaletteScope.of(context).primary,
                                    tooltip: 'Agregar',
                                  ),
                          ),
                        );
                      },
                    ),
            ),

            // --- carrito ---
            if (_carrito.isNotEmpty) ...[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'En el carrito (${_carrito.length})',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final item in _carrito.values)
                      _FilaCarrito(
                        item: item,
                        onMenos: () => _restar(item),
                        onMas: () => _sumar(item),
                        onPrioridad: (p) => setState(() => item.prioridad = p),
                        onQuitar: () => _quitarDelCarrito(item),
                      ),
                  ],
                ),
              ),
            ],

            // --- acciones ---
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Row(
                children: [
                  Expanded(
                    child: AccionSecundaria(
                      texto: 'Cancelar',
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: AccionPrincipal(
                      texto: _carrito.isEmpty
                          ? 'Guardar'
                          : 'Guardar ${_carrito.length}',
                      icono: Icons.check,
                      onPressed: _carrito.isEmpty ? null : _guardar,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _agregar(ItemCatalogo a) {
    setState(() {
      final existente = _carrito[a.id];
      if (existente == null) {
        _carrito[a.id] = _ItemCarrito(a);
      } else {
        existente.cantidad = '${existente.cantidadNumerica + 1}';
      }
    });
  }

  /// Quitar un artículo del carrito pide confirmación: es un dato que se está
  /// escribiendo para esta familia y perderlo obliga a volver a buscarlo.
  Future<void> _quitarDelCarrito(_ItemCarrito item) async {
    final ok = await confirmarAccion(
      context,
      titulo: 'Quitar del carrito',
      mensaje: 'Se quitará "${item.articulo.nombre}" (${item.cantidad}) de esta '
          'necesidad. Todavía no se ha guardado nada.',
      textoConfirmar: 'Quitar',
      destructivo: true,
      icono: Icons.delete_outline,
    );
    if (!ok || !mounted) return;
    setState(() => _carrito.remove(item.articulo.id));
  }

  void _sumar(_ItemCarrito item) {
    setState(() => item.cantidad = '${item.cantidadNumerica + 1}');
  }

  void _restar(_ItemCarrito item) {
    setState(() {
      final nuevo = item.cantidadNumerica - 1;
      if (nuevo <= 0) {
        _carrito.remove(item.articulo.id);
      } else {
        item.cantidad = '$nuevo';
      }
    });
  }

  Future<void> _guardar() async {
    final emp = context.read<EmpadronamientoProvider>();
    final items = _carrito.values.toList();

    for (final item in items) {
      await emp.agregarNecesidad(
        idFamiliaOff: widget.idFamiliaOff,
        idArticulo: item.articulo.id,
        idCategoriaAyuda: item.articulo.idCategoriaAyuda ?? _categoria ?? 0,
        cantidad: formatCantidad(item.cantidad),
        prioridad: item.prioridad,
        articuloNombre: item.articulo.nombre,
        articuloCodigo: item.articulo.codigo,
        categoriaNombre: RidaAuthProvider.instance.catalogos.nombreCategoria(
          item.articulo.idCategoriaAyuda ?? _categoria,
        ),
        unidadMedida: item.articulo.unidadMedida,
      );
    }

    if (!mounted) return;
    Navigator.pop(context);
    mostrarAviso(
      context,
      items.length == 1
          ? 'Necesidad agregada.'
          : '${items.length} necesidades agregadas.',
    );
  }
}

class _FilaCarrito extends StatelessWidget {
  const _FilaCarrito({
    required this.item,
    required this.onMenos,
    required this.onMas,
    required this.onPrioridad,
    required this.onQuitar,
  });

  final _ItemCarrito item;
  final VoidCallback onMenos;
  final VoidCallback onMas;
  final ValueChanged<int> onPrioridad;
  final VoidCallback onQuitar;

  @override
  Widget build(BuildContext context) {
    final color = switch (item.prioridad) {
      1 => AppColors.error,
      2 => AppColors.enRevision,
      _ => AppColors.aprobado,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.articulo.nombre,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                onPressed: onMenos,
                icon: const Icon(Icons.remove_circle_outline, size: 22),
                visualDensity: VisualDensity.compact,
              ),
              SizedBox(
                width: 38,
                child: Text(
                  item.cantidad,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                onPressed: onMas,
                icon: const Icon(Icons.add_circle_outline, size: 22),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                onPressed: onQuitar,
                icon: const Icon(Icons.delete_outline, size: 20),
                color: AppColors.error,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          // Prioridad: selector de un toque, no un desplegable.
          Row(
            children: [
              const Text(
                'Prioridad',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 10),
              for (final p in const [(1, 'Alta'), (2, 'Media'), (3, 'Baja')])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(p.$2),
                    selected: item.prioridad == p.$1,
                    onSelected: (_) => onPrioridad(p.$1),
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    labelStyle: TextStyle(
                      fontSize: 11.5,
                      color: item.prioridad == p.$1
                          ? Colors.white
                          : AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                    backgroundColor: AppColors.surface,
                    selectedColor: p.$1 == 1 ? AppColors.error : color,
                    side: BorderSide(color: AppColors.divider),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
