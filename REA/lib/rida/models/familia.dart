import 'dart:convert';

import 'integrante.dart';

/// Familia dentro de un formulario de empadronamiento.
///
/// Incluye sus [integrantes] y [ubicaciones] cuando viene del árbol completo
/// (`GET /empadronamiento/formularios/{id}`).
class Familia {
  const Familia({
    this.idFamilia,
    this.idFamiliaOff,
    this.uuidFamilia,
    this.idFormulario,
    this.idEdanLocalidad,
    this.observacion,
    this.localidadNombre = '',
    this.idMunicipio,
    this.idDepartamento,
    this.integrantes = const [],
    this.ubicaciones = const [],
    this.fechaCreacion,
    this.fechaModificacion,
  });

  /// `null` mientras la familia es solo local.
  final int? idFamilia;

  /// Identidad offline. Generada en el alta, **nunca cambia**.
  final String? idFamiliaOff;

  /// UUID técnico estable para sync (preferido sobre `id_familia_off`).
  final String? uuidFamilia;

  final int? idFormulario;
  final int? idEdanLocalidad;
  final String? observacion;
  final String localidadNombre;
  final int? idMunicipio;
  final int? idDepartamento;
  final List<Integrante> integrantes;
  final List<UbicacionFamilia> ubicaciones;
  final String? fechaCreacion;
  final String? fechaModificacion;

  bool get sincronizada => idFamilia != null;

  /// El jefe/a de hogar, si ya fue registrado.
  Integrante? get jefe => integrantes.where((i) => i.esJefe).firstOrNull;

  bool get hayJefe => jefe != null;

  /// Regla de borrado: la familia solo puede eliminarse cuando NO queda ningún
  /// integrante además del jefe/a (recién creada —sin nadie— o cuando ya se
  /// borraron todos menos el/la jefe/a). Evita borrar de un golpe una familia
  /// con registros hechos.
  bool get puedeEliminar => integrantes.where((i) => !i.esJefe).isEmpty;

  int get totalIntegrantes => integrantes.length;

  int get totalMenores => integrantes.where((i) => i.esMenorDeEdad).length;

  int get totalAdultosMayores =>
      integrantes.where((i) => i.esAdultoMayor).length;

  int get totalConDiscapacidad =>
      integrantes.where((i) => i.tieneDiscapacidad).length;

  int get totalGestantes => integrantes.where((i) => i.esGestante).length;

  int get totalLactantes => integrantes.where((i) => i.esLactante).length;

  int get totalConCondicionEspecial =>
      integrantes.where((i) => i.tieneCondicionEspecial).length;

  bool get tieneCondicionesEspeciales => totalConCondicionEspecial > 0;

  factory Familia.desdeJson(Map<String, dynamic> j) => Familia(
    idFamilia: _int(j['id_familia']),
    idFamiliaOff: _str(j['id_familia_off']),
    uuidFamilia: _str(j['uuid_familia']),
    idFormulario: _int(j['id_formulario']),
    idEdanLocalidad: _int(j['id_edan_localidad']),
    observacion: _str(j['observacion']),
    localidadNombre: _str(j['localidad_nombre']) ?? '',
    idMunicipio: _int(j['id_municipio']),
    idDepartamento: _int(j['id_departamento']),
    integrantes: _lista(j['integrantes'])
        .map((e) => Integrante.desdeJson(e))
        .toList(),
    ubicaciones: _lista(j['ubicaciones'])
        .map((e) => UbicacionFamilia.desdeJson(e))
        .toList(),
    fechaCreacion: _str(j['fecha_creacion']),
    fechaModificacion: _str(j['fecha_modificacion']),
  );

  Map<String, dynamic> toJson() => {
    'id_familia': idFamilia,
    'id_familia_off': idFamiliaOff,
    'uuid_familia': uuidFamilia,
    'id_formulario': idFormulario,
    'id_edan_localidad': idEdanLocalidad,
    'observacion': observacion,
    'localidad_nombre': localidadNombre,
    'id_municipio': idMunicipio,
    'id_departamento': idDepartamento,
    'fecha_creacion': fechaCreacion,
    'fecha_modificacion': fechaModificacion,
  };

  Map<String, dynamic> toPayload({bool incluirIdFormulario = true}) => {
    if (incluirIdFormulario && idFormulario != null)
      'id_formulario': idFormulario,
    if (idFamiliaOff != null) 'id_familia_off': idFamiliaOff,
    if (uuidFamilia != null) 'uuid_familia': uuidFamilia,
    if (idEdanLocalidad != null) 'id_edan_localidad': idEdanLocalidad,
    if (observacion != null && observacion!.isNotEmpty)
      'observacion': observacion,
  };

  /// Payload del sync: sin `id_formulario`, se resuelve por `id_edan_localidad`.
  Map<String, dynamic> toPayloadSync() => {
    'id_familia_off': idFamiliaOff,
    if (uuidFamilia != null) 'uuid_familia': uuidFamilia,
    if (idEdanLocalidad != null) 'id_edan_localidad': idEdanLocalidad,
    if (observacion != null && observacion!.isNotEmpty)
      'observacion': observacion,
  };

  Familia copyWith({
    int? idFamilia,
    int? idFormulario,
    String? observacion,
    String? uuidFamilia,
    List<Integrante>? integrantes,
    List<UbicacionFamilia>? ubicaciones,
    String? fechaModificacion,
  }) => Familia(
    idFamilia: idFamilia ?? this.idFamilia,
    idFamiliaOff: idFamiliaOff,
    uuidFamilia: uuidFamilia ?? this.uuidFamilia,
    idFormulario: idFormulario ?? this.idFormulario,
    idEdanLocalidad: idEdanLocalidad,
    observacion: observacion ?? this.observacion,
    localidadNombre: localidadNombre,
    idMunicipio: idMunicipio,
    idDepartamento: idDepartamento,
    integrantes: integrantes ?? this.integrantes,
    ubicaciones: ubicaciones ?? this.ubicaciones,
    fechaCreacion: fechaCreacion,
    fechaModificacion: fechaModificacion ?? this.fechaModificacion,
  );

  String toJsonString() => jsonEncode(toJson());
}

/// Ubicación de una familia.
///
/// Solo tiene sentido en Android/iOS: `geolocator` no soporta Windows, y ahí el
/// bloque se completa solo con tipo de albergue y observación.
class UbicacionFamilia {
  const UbicacionFamilia({
    this.idUbicacionFamilia,
    this.idFamilia,
    this.idUbicacionOff,
    this.uuidUbicacion,
    this.coordenadaLat,
    this.coordenadaLon,
    this.idCatTipoAlbergue,
    this.tipoAlbergueNombre = '',
    this.fechaCreacion,
    this.fechaModificacion,
  });

  final int? idUbicacionFamilia;
  final int? idFamilia;

  /// Identidad offline.
  final String? idUbicacionOff;

  /// UUID técnico estable para sync.
  final String? uuidUbicacion;

  final double? coordenadaLat;
  final double? coordenadaLon;
  final int? idCatTipoAlbergue;
  final String tipoAlbergueNombre;
  final String? fechaCreacion;
  final String? fechaModificacion;

  bool get tieneCoordenadas => coordenadaLat != null && coordenadaLon != null;

  factory UbicacionFamilia.desdeJson(Map<String, dynamic> j) =>
      UbicacionFamilia(
        idUbicacionFamilia: _int(j['id_ubicacion_familia']),
        idFamilia: _int(j['id_familia']),
        idUbicacionOff: _str(j['id_ubicacion_off']),
        uuidUbicacion: _str(j['uuid_ubicacion']),
        coordenadaLat: _double(j['coordenada_lat']),
        coordenadaLon: _double(j['coordenada_lon']),
        idCatTipoAlbergue: _idCat(j['id_cat_tipo_albergue']),
        tipoAlbergueNombre: _str(j['tipo_albergue_nombre']) ?? '',
        fechaCreacion: _str(j['fecha_creacion']),
        fechaModificacion: _str(j['fecha_modificacion']),
      );

  Map<String, dynamic> toPayload({int? idFamiliaServidor}) => {
    'id_familia': ?idFamiliaServidor,
    'id_ubicacion_off': ?idUbicacionOff,
    if (uuidUbicacion != null) 'uuid_ubicacion': uuidUbicacion,
    if (coordenadaLat != null) 'coordenada_lat': coordenadaLat,
    if (coordenadaLon != null) 'coordenada_lon': coordenadaLon,
    if (idCatTipoAlbergue != null) 'id_cat_tipo_albergue': idCatTipoAlbergue,
  };

  Map<String, dynamic> toPayloadSync({required String idFamiliaOff}) => {
    'id_ubicacion_off': idUbicacionOff,
    if (uuidUbicacion != null) 'uuid_ubicacion': uuidUbicacion,
    'id_familia_off': idFamiliaOff,
    if (coordenadaLat != null) 'coordenada_lat': coordenadaLat,
    if (coordenadaLon != null) 'coordenada_lon': coordenadaLon,
    if (idCatTipoAlbergue != null) 'id_cat_tipo_albergue': idCatTipoAlbergue,
  };

  Map<String, dynamic> toJson() => {
    'id_ubicacion_familia': idUbicacionFamilia,
    'id_familia': idFamilia,
    'id_ubicacion_off': idUbicacionOff,
    'uuid_ubicacion': uuidUbicacion,
    'coordenada_lat': coordenadaLat,
    'coordenada_lon': coordenadaLon,
    'id_cat_tipo_albergue': idCatTipoAlbergue,
    'tipo_albergue_nombre': tipoAlbergueNombre,
  };

  String toJsonString() => jsonEncode(toJson());
}

int? _int(dynamic v) {
  if (v is int) return v;
  if (v is double) return v.toInt();
  if (v == null) return null;
  return int.tryParse(v.toString());
}

/// Clave foránea de catálogo: ids reales arrancan en 1; el backend manda 0
/// como centinela (p. ej. `cat-tipo-albergue` en pruebas). 0 se normaliza a
/// null para no romper los `DropdownButton` ni ensuciar el payload del sync.
int? _idCat(dynamic v) {
  final n = _int(v);
  return (n == null || n == 0) ? null : n;
}

double? _double(dynamic v) {
  if (v is num) return v.toDouble();
  if (v == null) return null;
  return double.tryParse(v.toString());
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
