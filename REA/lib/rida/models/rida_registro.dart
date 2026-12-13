import 'dart:convert';

import 'integrante.dart';

/// Formulario de empadronamiento de una localidad.
///
/// No tiene id offline: se ancla a `id_edan_localidad`, que es UNIQUE en el
/// servidor. La cadena offline del RIDA arranca en la familia.
class FormularioRida {
  const FormularioRida({
    required this.idFormulario,
    this.idEdanLocalidad,
    this.idEdan,
    this.idEventoRida,
    this.localidadNombre = '',
    this.idMunicipio,
    this.idDepartamento,
    this.municipioNombre = '',
    this.departamentoNombre = '',
    this.codigoEdan = '',
    this.estado = '',
    this.nFamilias = 0,
    this.nIntegrantes = 0,
    this.nNecesidades = 0,
    this.familias = const [],
    this.fechaCreacion,
    this.fechaModificacion,
  });

  final int idFormulario;
  final int? idEdanLocalidad;
  final int? idEdan;
  final int? idEventoRida;
  final String localidadNombre;
  final int? idMunicipio;
  final int? idDepartamento;
  final String municipioNombre;
  final String departamentoNombre;
  final String codigoEdan;
  final String estado;
  final int nFamilias;
  final int nIntegrantes;
  final int nNecesidades;
  final List<Map<String, dynamic>> familias;
  final String? fechaCreacion;
  final String? fechaModificacion;

  factory FormularioRida.desdeJson(Map<String, dynamic> j) => FormularioRida(
    idFormulario: _int(j['id_formulario']) ?? 0,
    idEdanLocalidad: _int(j['id_edan_localidad']),
    idEdan: _int(j['id_edan']),
    idEventoRida: _int(j['id_evento_rida']),
    localidadNombre: _str(j['localidad_nombre']) ?? '',
    idMunicipio: _int(j['id_municipio']),
    idDepartamento: _int(j['id_departamento']),
    municipioNombre: _str(j['municipio_nombre']) ?? '',
    departamentoNombre: _str(j['departamento_nombre']) ?? '',
    codigoEdan: _str(j['codigo_edan']) ?? '',
    estado: _str(j['estado_codigo']) ?? '',
    nFamilias: _int(j['n_familias']) ?? 0,
    nIntegrantes: _int(j['n_integrantes']) ?? 0,
    nNecesidades: _int(j['n_necesidades']) ?? 0,
    familias: _lista(j['familias']),
    fechaCreacion: _str(j['fecha_creacion']),
    fechaModificacion: _str(j['fecha_modificacion']),
  );

  /// Caché local: sin las familias, que viven en su propia tabla.
  Map<String, dynamic> toJson() => {
    'id_formulario': idFormulario,
    'id_edan_localidad': idEdanLocalidad,
    'id_edan': idEdan,
    'id_evento_rida': idEventoRida,
    'localidad_nombre': localidadNombre,
    'id_municipio': idMunicipio,
    'id_departamento': idDepartamento,
    'municipio_nombre': municipioNombre,
    'departamento_nombre': departamentoNombre,
    'codigo_edan': codigoEdan,
    'estado_codigo': estado,
    'n_familias': nFamilias,
    'n_integrantes': nIntegrantes,
    'n_necesidades': nNecesidades,
    'fecha_creacion': fechaCreacion,
    'fecha_modificacion': fechaModificacion,
  };

  String toJsonString() => jsonEncode(toJson());
}

/// Necesidad de ayuda vinculada a una familia.
///
/// `estado` es **booleano** en la API: `false` = pendiente, `true` = completada.
class Necesidad {
  const Necesidad({
    this.idNecesidad,
    this.idFamilia,
    this.idFormulario,
    this.idNecesidadOff,
    this.uuidNecesidad,
    this.idFamiliaOff,
    this.uuidFamilia,
    this.idArticulo,
    this.articuloNombre = '',
    this.articuloCodigo = '',
    this.idCategoriaAyuda,
    this.categoriaNombre = '',
    this.unidadDeMedida,
    this.cantidad = '0',
    this.prioridad = 3,
    this.estado = false,
    this.fechaCreacion,
    this.fechaModificacion,
  });

  final int? idNecesidad;
  final int? idFamilia;
  final int? idFormulario;

  /// Identidad offline.
  final String? idNecesidadOff;

  /// UUID técnico estable para sync.
  final String? uuidNecesidad;

  /// Vínculo offline a la familia. Es lo que viaja en el sync.
  final String? idFamiliaOff;

  /// UUID de la familia (vínculo offline preferido).
  final String? uuidFamilia;

  final int? idArticulo;
  final String articuloNombre;
  final String articuloCodigo;
  final int? idCategoriaAyuda;
  final String categoriaNombre;
  final String? unidadDeMedida;

  /// Llega como string con patrón decimal.
  final String cantidad;

  /// 1 Alta, 2 Media, 3 Baja.
  final int prioridad;

  /// `false` pendiente, `true` completada.
  final bool estado;

  final String? fechaCreacion;
  final String? fechaModificacion;

  bool get pendiente => !estado;
  bool get entregada => estado;
  bool get sincronizada => idNecesidad != null;

  /// Cantidad numérica para validaciones y ordenamientos.
  double get cantidadNumero => double.tryParse(cantidad.trim()) ?? 0;

  factory Necesidad.desdeJson(Map<String, dynamic> j) => Necesidad(
    idNecesidad: _int(j['id_necesidad']),
    idFamilia: _int(j['id_familia']),
    idFormulario: _int(j['id_formulario']),
    idNecesidadOff: _str(j['id_necesidad_off']),
    uuidNecesidad: _str(j['uuid_necesidad']),
    idFamiliaOff: _str(j['id_familia_off']),
    uuidFamilia: _str(j['uuid_familia']),
    idArticulo: _idCat(j['id_articulo']),
    articuloNombre: _str(j['articulo_nombre']) ?? '',
    articuloCodigo: _str(j['articulo_codigo']) ?? '',
    idCategoriaAyuda: _idCat(j['id_categoria_ayuda']),
    categoriaNombre: _str(j['categoria_nombre']) ?? '',
    unidadDeMedida: _str(j['unidad_de_medida']),
    cantidad: _str(j['cantidad']) ?? '0',
    prioridad: _int(j['prioridad']) ?? 3,
    estado: j['estado'] == true,
    fechaCreacion: _str(j['fecha_creacion']),
    fechaModificacion: _str(j['fecha_modificacion']),
  );

  Map<String, dynamic> toJson() => {
    'id_necesidad': idNecesidad,
    'id_familia': idFamilia,
    'id_formulario': idFormulario,
    'id_necesidad_off': idNecesidadOff,
    'uuid_necesidad': uuidNecesidad,
    'id_familia_off': idFamiliaOff,
    'uuid_familia': uuidFamilia,
    'id_articulo': idArticulo,
    'articulo_nombre': articuloNombre,
    'articulo_codigo': articuloCodigo,
    'id_categoria_ayuda': idCategoriaAyuda,
    'categoria_nombre': categoriaNombre,
    'unidad_de_medida': unidadDeMedida,
    'cantidad': cantidad,
    'prioridad': prioridad,
    'estado': estado,
    'fecha_creacion': fechaCreacion,
    'fecha_modificacion': fechaModificacion,
  };

  /// Payload de alta/edición online.
  Map<String, dynamic> toPayload({
    int? idFamiliaServidor,
    int? idFormularioServidor,
  }) => {
    'id_familia': ?idFamiliaServidor,
    'id_formulario': ?idFormularioServidor,
    if (idNecesidadOff != null) 'id_necesidad_off': idNecesidadOff,
    if (uuidNecesidad != null) 'uuid_necesidad': uuidNecesidad,
    if (uuidFamilia != null) 'uuid_familia': uuidFamilia,
    if (idArticulo != null) 'id_articulo': idArticulo,
    if (idCategoriaAyuda != null) 'id_categoria_ayuda': idCategoriaAyuda,
    'cantidad': cantidad,
    'prioridad': prioridad,
    'estado': estado,
  };

  /// Payload del sync: `NecesidadSyncIn`, que vincula por `id_familia_off`.
  Map<String, dynamic> toPayloadSync({
    required String idFamiliaOff,
    String? uuidFamilia,
  }) => {
    'id_necesidad_off': idNecesidadOff,
    if (uuidNecesidad != null) 'uuid_necesidad': uuidNecesidad,
    'id_familia_off': idFamiliaOff,
    if ((uuidFamilia ?? this.uuidFamilia) != null)
      'uuid_familia': uuidFamilia ?? this.uuidFamilia,
    if (idArticulo != null) 'id_articulo': idArticulo,
    if (idCategoriaAyuda != null) 'id_categoria_ayuda': idCategoriaAyuda,
    'cantidad': cantidad,
    'prioridad': prioridad,
    'estado': estado,
  };

  Necesidad copyWith({
    int? idNecesidad,
    bool? estado,
    String? cantidad,
    int? prioridad,
    String? idFamiliaOff,
    String? idNecesidadOff,
    String? uuidNecesidad,
    String? uuidFamilia,
    int? idCategoriaAyuda,
    String? categoriaNombre,
    int? idArticulo,
    String? articuloNombre,
    String? articuloCodigo,
    String? unidadDeMedida,
    String? fechaModificacion,
  }) => Necesidad(
    idNecesidad: idNecesidad ?? this.idNecesidad,
    idFamilia: idFamilia,
    idFormulario: idFormulario,
    idNecesidadOff: idNecesidadOff ?? this.idNecesidadOff,
    uuidNecesidad: uuidNecesidad ?? this.uuidNecesidad,
    idFamiliaOff: idFamiliaOff ?? this.idFamiliaOff,
    uuidFamilia: uuidFamilia ?? this.uuidFamilia,
    idArticulo: idArticulo ?? this.idArticulo,
    articuloNombre: articuloNombre ?? this.articuloNombre,
    articuloCodigo: articuloCodigo ?? this.articuloCodigo,
    idCategoriaAyuda: idCategoriaAyuda ?? this.idCategoriaAyuda,
    categoriaNombre: categoriaNombre ?? this.categoriaNombre,
    unidadDeMedida: unidadDeMedida ?? this.unidadDeMedida,
    cantidad: cantidad ?? this.cantidad,
    prioridad: prioridad ?? this.prioridad,
    estado: estado ?? this.estado,
    fechaCreacion: fechaCreacion,
    fechaModificacion: fechaModificacion ?? this.fechaModificacion,
  );

  String toJsonString() => jsonEncode(toJson());
}

/// Persona encontrada por búsqueda global.
///
/// Incluye contexto de su familia y localidad, que permite avisar cuando alguien
/// ya está empadronado en **otra** familia o localidad.
class PersonaEncontrada {
  const PersonaEncontrada({
    required this.idIntegrante,
    this.idFamilia,
    this.idIntegranteOff,
    this.uuidIntegrante,
    this.uuidFamilia,
    this.nombre = '',
    this.apellido = '',
    this.fechaNacimiento,
    this.sexo,
    this.numeroDocumento,
    this.tipoDocumento = 'CARNET',
    this.idParentesco,
    this.parentescoNombre = '',
    this.esJefe = false,
    this.gestanteSemanas,
    this.lactanteMeses,
    this.idDiscapacidad,
    this.discapacidadNombre = '',
    this.telefono,
    this.idEdanLocalidad,
    this.localidadNombre = '',
    this.idMunicipio,
    this.municipioNombre = '',
    this.idDepartamento,
    this.departamentoNombre = '',
    this.familiaObservacion,
  });

  final int idIntegrante;
  final int? idFamilia;
  final String? idIntegranteOff;
  final String? uuidIntegrante;
  final String? uuidFamilia;
  final String nombre;
  final String apellido;
  final String? fechaNacimiento;
  final String? sexo;
  final String? numeroDocumento;
  final String tipoDocumento;
  final int? idParentesco;
  final String parentescoNombre;
  final bool esJefe;
  final int? gestanteSemanas;
  final int? lactanteMeses;
  final int? idDiscapacidad;
  final String discapacidadNombre;
  final String? telefono;
  final int? idEdanLocalidad;
  final String localidadNombre;
  final int? idMunicipio;
  final String municipioNombre;
  final int? idDepartamento;
  final String departamentoNombre;
  final String? familiaObservacion;

  factory PersonaEncontrada.desdeJson(Map<String, dynamic> j) =>
      PersonaEncontrada(
        idIntegrante: _int(j['id_integrante']) ?? 0,
        idFamilia: _int(j['id_familia']),
        idIntegranteOff: _str(j['id_integrante_off']),
        uuidIntegrante: _str(j['uuid_integrante']),
        uuidFamilia: _str(j['uuid_familia']),
        nombre: _str(j['nombre']) ?? '',
        apellido: _str(j['apellido']) ?? '',
        fechaNacimiento: _str(j['fecha_nacimiento']),
        sexo: _str(j['sexo']),
        numeroDocumento: _str(j['numero_documento']),
        tipoDocumento: _str(j['tipo_documento']) ?? 'CARNET',
        idParentesco: _idCat(j['id_parentesco']),
        parentescoNombre: _str(j['parentesco_nombre']) ?? '',
        esJefe: j['es_jefe'] == true,
        gestanteSemanas: _int(j['gestante_semanas']),
        lactanteMeses: _int(j['lactante_meses']),
        idDiscapacidad: _idCat(j['id_discapacidad']),
        discapacidadNombre: _str(j['discapacidad_nombre']) ?? '',
        telefono: _str(j['telefono']),
        idEdanLocalidad: _int(j['id_edan_localidad']),
        localidadNombre: _str(j['localidad_nombre']) ?? '',
        idMunicipio: _int(j['id_municipio']),
        municipioNombre: _str(j['municipio_nombre']) ?? '',
        idDepartamento: _int(j['id_departamento']),
        departamentoNombre: _str(j['departamento_nombre']) ?? '',
        familiaObservacion: _str(j['familia_observacion']),
      );

  /// Convierte a [Integrante] para precargar el formulario de alta.
  Integrante aIntegrante({required int idFamiliaServidor}) => Integrante(
    idIntegrante: idIntegrante,
    idFamilia: idFamiliaServidor,
    idIntegranteOff: idIntegranteOff,
    uuidIntegrante: uuidIntegrante,
    uuidFamilia: uuidFamilia,
    nombre: nombre,
    apellido: apellido,
    fechaNacimiento: fechaNacimiento,
    sexo: sexo,
    numeroDocumento: numeroDocumento,
    tipoDocumento: tipoDocumento,
    idParentesco: idParentesco,
    parentescoNombre: parentescoNombre,
    esJefe: esJefe,
    gestanteSemanas: gestanteSemanas,
    lactanteMeses: lactanteMeses,
    idDiscapacidad: idDiscapacidad,
    discapacidadNombre: discapacidadNombre,
    telefono: telefono,
  );
}

/// Persona encontrada en la **caché local**, con el contexto necesario para
/// abrir el formulario donde ya está empadronada.
///
/// Es el resultado de la búsqueda sin conexión: no viene del servidor, pero sí
/// permite verificar y corregir sin red.
class ResultadoLocal {
  const ResultadoLocal({
    required this.persona,
    this.idFamiliaOff,
    this.idFormulario,
    this.idEdanLocalidad,
    this.localidadNombre = '',
    this.sincronizado = false,
  });

  final PersonaEncontrada persona;

  /// Familia local donde vive la persona.
  final String? idFamiliaOff;

  /// Formulario (localidad) que contiene la familia.
  final int? idFormulario;

  final int? idEdanLocalidad;
  final String localidadNombre;

  /// `true` si esa persona ya llegó al servidor.
  final bool sincronizado;
}

int? _int(dynamic v) {
  if (v is int) return v;
  if (v is double) return v.toInt();
  if (v == null) return null;
  return int.tryParse(v.toString());
}

/// Clave foránea de catálogo: los ids reales arrancan en 1 y el backend usa
/// 0 como centinela (p. ej. `cat-tipo-albergue` en pruebas). Un 0 guardado
/// reventaba los `DropdownButton` ("exactly one item with value: 0") y
/// ensuciaba el payload del sync; se normaliza a null (= sin especificar).
int? _idCat(dynamic v) {
  final n = _int(v);
  return (n == null || n == 0) ? null : n;
}

String? _str(dynamic v) {
  if (v == null) return null;
  if (v is String) return v.isEmpty ? null : v;
  return v.toString();
}

List<Map<String, dynamic>> _lista(dynamic v) {
  if (v is List) {
    return v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
  }
  return const [];
}
