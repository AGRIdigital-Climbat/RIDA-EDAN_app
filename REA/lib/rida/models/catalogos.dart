import 'dart:convert';

/// Referencia a un estado. La API la devuelve con dos formas distintas:
/// - Evento: objeto `{id_estado_evento, codigo, nombre}`
/// - Localidad: dos campos planos `estado_codigo` / `estado_nombre`
class EstadoRef {
  const EstadoRef({this.codigo = '', this.nombre = ''});

  final String codigo;
  final String nombre;

  static const EstadoRef vacio = EstadoRef();

  /// Lee un estado desde un objeto plano del JSON.
  factory EstadoRef.desdeObjeto(dynamic raw) {
    if (raw is Map) {
      // La API real usa `id_estado_evento`; el spec decía `id_estado`.
      final codigo = (raw['codigo'] ?? raw['estado_codigo'])?.toString() ?? '';
      final nombre = (raw['nombre'] ?? raw['estado_nombre'])?.toString() ?? '';
      return EstadoRef(codigo: codigo, nombre: nombre);
    }
    if (raw is String && raw.isNotEmpty) {
      return EstadoRef(codigo: raw, nombre: raw);
    }
    return vacio;
  }

  /// Lee desde dos campos planos (localidades).
  factory EstadoRef.desdeCampos(dynamic codigo, dynamic nombre) => EstadoRef(
    codigo: codigo?.toString() ?? '',
    nombre: nombre?.toString() ?? '',
  );

  /// Elige el mejor texto disponible.
  String get etiqueta => nombre.isNotEmpty ? nombre : codigo;
}

/// Catálogo simple `{id, nombre}` usado por parentesco, discapacidad, albergue,
/// estado de formulario, categoría de ayuda y artículo.
class ItemCatalogo {
  const ItemCatalogo({
    required this.id,
    required this.nombre,
    this.codigo = '',
    this.descripcion = '',
    this.activo = true,
    this.extras = const {},
  });

  final int id;
  final String nombre;
  final String codigo;
  final String descripcion;
  final bool activo;
  final Map<String, dynamic> extras;

  /// Tipo de artículo de ayuda (personas /_prioridad/ categoria 1).
  String? get unidadMedida =>
      extras['unidad_de_medida']?.toString() ??
      extras['unidadMedida']?.toString();

  int? get idCategoriaAyuda {
    final v = extras['id_categoria_ayuda'] ?? extras['idCategoriaAyuda'];
    if (v is int) return v;
    return int.tryParse(v?.toString() ?? '');
  }

  bool? get requiereMovilidad {
    final v = extras['requiere_movilidad'] ?? extras['requiereMovilidad'];
    if (v is bool) return v;
    if (v == null) return null;
    return v.toString() == 'true';
  }

  factory ItemCatalogo.desdeJson(Map<String, dynamic> j) => ItemCatalogo(
    id:
        _entero(j['id_parentesco']) ??
        _entero(j['id_discapacidad']) ??
        _entero(j['id_cat_tipo_albergue']) ??
        _entero(j['id_tipo_documento_identidad']) ??
        _entero(j['id_estado_formulario']) ??
        _entero(j['id_estado_evento']) ??
        _entero(j['id_categoria_ayuda']) ??
        _entero(j['id_articulo']) ??
        // `toJson` escribe la clave genérica `id`: sin leerla aquí, toda fila
        // cacheada (o provisional) volvía de SQLite con id=0, lo que vaciaba
        // los dropdowns y violaba su aserción de "un item por value".
        _entero(j['id']) ??
        0,
    nombre: (j['nombre'] ?? '').toString(),
    codigo: (j['codigo'] ?? '').toString(),
    descripcion: (j['descripcion'] ?? '').toString(),
    activo: j['activo'] is bool ? j['activo'] as bool : true,
    extras: j,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'nombre': nombre,
    'codigo': codigo,
    'descripcion': descripcion,
    'activo': activo,
    ...extras,
  };

  String toJsonString() => jsonEncode(toJson());

  @override
  String toString() => nombre;
}

int? _entero(dynamic v) {
  if (v is int) return v;
  if (v == null) return null;
  return int.tryParse(v.toString());
}

// ---------------------------------------------------------------------------
// Catálogos provisionales
//
// Se usan cuando el endpoint devuelve `total: 0` o falla. Verificado:
// `cat-tipo-albergue` devuelve 0 en el ambiente de pruebas.
// ---------------------------------------------------------------------------

const List<ItemCatalogo> parentescosProvisional = [
  ItemCatalogo(id: 1, nombre: 'Jefe/a de hogar', codigo: 'JEFE_HOGAR'),
  ItemCatalogo(id: 2, nombre: 'Cónyuge', codigo: 'CONYUGE'),
  ItemCatalogo(id: 3, nombre: 'Hijo/a', codigo: 'HIJO'),
  ItemCatalogo(id: 4, nombre: 'Padre o madre', codigo: 'PADRE_MADRE'),
  ItemCatalogo(id: 5, nombre: 'Hermano/a', codigo: 'HERMANO'),
  ItemCatalogo(id: 6, nombre: 'Abuelo/a', codigo: 'ABUELO'),
  ItemCatalogo(id: 7, nombre: 'Nieto/a', codigo: 'NIETO'),
  ItemCatalogo(id: 8, nombre: 'Tío/a', codigo: 'TIO'),
  ItemCatalogo(id: 9, nombre: 'Sobrino/a', codigo: 'SOBRINO'),
  ItemCatalogo(id: 10, nombre: 'Cuñado/a', codigo: 'CUNADO'),
  ItemCatalogo(id: 11, nombre: 'Otros parientes', codigo: 'OTRO_PARIENTE'),
  ItemCatalogo(id: 12, nombre: 'Compañero/a', codigo: 'COMPANERO'),
  ItemCatalogo(id: 99, nombre: 'No familiar', codigo: 'NO_FAMILIAR'),
];

const List<ItemCatalogo> discapacidadesProvisional = [
  ItemCatalogo(id: 1, nombre: 'Discapacidad física', codigo: 'FISICA'),
  ItemCatalogo(id: 2, nombre: 'Discapacidad sensorial', codigo: 'SENSORIAL'),
  ItemCatalogo(
    id: 3,
    nombre: 'Discapacidad intelectual',
    codigo: 'INTELECTUAL',
  ),
  ItemCatalogo(
    id: 4,
    nombre: 'Discapacidad psicosocial',
    codigo: 'PSICOSOCIAL',
  ),
  ItemCatalogo(id: 5, nombre: 'Discapacidad múltiple', codigo: 'MULTIPLE'),
];

/// Fallback de `cat-tipo-albergue`, que la API devuelve vacío.
const List<ItemCatalogo> alberguesProvisional = [
  ItemCatalogo(id: 1, nombre: 'Vivienda propia', codigo: 'VIVIENDA_PROPIA'),
  ItemCatalogo(
    id: 2,
    nombre: 'Vivienda alquilada',
    codigo: 'VIVIENDA_ALQUILADA',
  ),
  ItemCatalogo(id: 3, nombre: 'Albergue temporal', codigo: 'ALBERGUE_TEMPORAL'),
  ItemCatalogo(id: 4, nombre: 'Refugio', codigo: 'REFUGIO'),
  ItemCatalogo(id: 5, nombre: 'Familia de acogida', codigo: 'FAMILIA_ACOGIDA'),
  ItemCatalogo(id: 6, nombre: 'Intemperie', codigo: 'INTEMPERIE'),
  ItemCatalogo(id: 7, nombre: 'Otro', codigo: 'OTRO'),
];

/// Fallback de `cat-tipo-documento-identidad`.
///
/// El API (openapi) siembra CARNET y CERTIFICADO; se incluyen también los
/// códigos que la app aceptaba históricamente para no invalidar registros
/// existentes cuando no hay red o el catálogo no está cacheado.
const List<ItemCatalogo> tiposDocumentoIdentidadProvisional = [
  ItemCatalogo(id: 1, nombre: 'Carnet de identidad', codigo: 'CARNET'),
  ItemCatalogo(
    id: 2,
    nombre: 'Certificado de nacimiento',
    codigo: 'CERTIFICADO',
  ),
  ItemCatalogo(id: 3, nombre: 'Cédula de identidad', codigo: 'CI'),
  ItemCatalogo(id: 4, nombre: 'DNI', codigo: 'DNI'),
  ItemCatalogo(id: 5, nombre: 'Pasaporte', codigo: 'PASAPORTE'),
  ItemCatalogo(id: 6, nombre: 'Libro familiar', codigo: 'LIBRO'),
  ItemCatalogo(id: 7, nombre: 'Partida de nacimiento', codigo: 'PARTIDA'),
];

/// Conjunto de catálogos descargados de la API.
class Catalogos {
  const Catalogos({
    this.parentescos = const [],
    this.discapacidades = const [],
    this.albergues = const [],
    this.tiposDocumentoIdentidad = const [],
    this.estadosFormulario = const [],
    this.estadosEvento = const [],
    this.categoriasAyuda = const [],
    this.articulosAyuda = const [],
    this.provisionales = const <String>{},
  });

  final List<ItemCatalogo> parentescos;
  final List<ItemCatalogo> discapacidades;
  final List<ItemCatalogo> albergues;
  final List<ItemCatalogo> tiposDocumentoIdentidad;
  final List<ItemCatalogo> estadosFormulario;
  final List<ItemCatalogo> estadosEvento;
  final List<ItemCatalogo> categoriasAyuda;
  final List<ItemCatalogo> articulosAyuda;

  /// Nombres de los catálogos que se rellenaron con fallback.
  final Set<String> provisionales;

  bool get hayArticulos => articulosAyuda.isNotEmpty;
  bool get hayCategorias => categoriasAyuda.isNotEmpty;

  /// Artículos de una categoría, en orden.
  List<ItemCatalogo> articulosDeCategoria(int idCategoria) => articulosAyuda
      .where((a) => a.idCategoriaAyuda == idCategoria)
      .toList(growable: false);

  String nombreCategoria(int? id) {
    if (id == null) return '—';
    for (final c in categoriasAyuda) {
      if (c.id == id) return c.nombre;
    }
    return 'Categoría $id';
  }

  /// Vacío: se usa como estado inicial antes de la descarga.
  static const Catalogos vacio = Catalogos();
}
