import 'dart:convert';

/// Integrante de una familia.
///
/// Respuesta real de `GET /empadronamiento/familias/{id}/integrantes`.
class Integrante {
  const Integrante({
    this.idIntegrante,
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
    this.telefono,
    this.idParentesco,
    this.parentescoNombre = '',
    this.esJefe = false,
    this.gestanteSemanas,
    this.lactanteMeses,
    this.idDiscapacidad,
    this.discapacidadNombre = '',
    this.idEnfermedad,
    this.enfermedadNombre = '',
    this.fechaCreacion,
    this.fechaModificacion,
  });

  /// `null` mientras el registro es solo local (todavía no sincronizado).
  final int? idIntegrante;
  final int? idFamilia;

  /// Identidad offline. Se genera en el alta y **nunca cambia**.
  final String? idIntegranteOff;

  /// UUID técnico estable para sync.
  final String? uuidIntegrante;

  /// UUID de la familia a la que pertenece (vínculo offline).
  final String? uuidFamilia;

  final String nombre;
  final String apellido;
  final String? fechaNacimiento;
  final String? sexo;
  final String? numeroDocumento;
  final String tipoDocumento;
  final String? telefono;
  final int? idParentesco;
  final String parentescoNombre;
  final bool esJefe;
  final int? gestanteSemanas;
  final int? lactanteMeses;
  final int? idDiscapacidad;
  final String discapacidadNombre;
  final int? idEnfermedad;
  final String enfermedadNombre;
  final String? fechaCreacion;
  final String? fechaModificacion;

  bool get esFemenino => sexo?.toUpperCase() == 'F';

  /// Ya existe en el servidor.
  bool get sincronizado => idIntegrante != null;

  /// Edad en años a partir de `fechaNacimiento`.
  ///
  /// `null` si no hay fecha o si el valor no es una fecha válida.
  int? get edad {
    final fecha = DateTime.tryParse((fechaNacimiento ?? '').trim());
    if (fecha == null) return null;
    final hoy = DateTime.now();
    var anios = hoy.year - fecha.year;
    if (fecha.month > hoy.month ||
        (fecha.month == hoy.month && fecha.day > hoy.day)) {
      anios--;
    }
    return anios < 0 ? null : anios;
  }

  /// Menor de edad según la fecha de nacimiento.
  bool get esMenorDeEdad => edad != null && edad! < 18;

  /// Adulto mayor (60 años o más, criterio usado en el RIDA).
  bool get esAdultoMayor => edad != null && edad! >= 60;

  bool get tieneDiscapacidad => idDiscapacidad != null;
  bool get esGestante => (gestanteSemanas ?? 0) > 0;
  bool get esLactante => (lactanteMeses ?? 0) > 0;

  /// Discapacidad, gestación o lactancia registradas.
  bool get tieneCondicionEspecial =>
      tieneDiscapacidad || esGestante || esLactante;

  factory Integrante.desdeJson(Map<String, dynamic> j) => Integrante(
    idIntegrante: _int(j['id_integrante']),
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
    telefono: _str(j['telefono']),
    idParentesco: _idCat(j['id_parentesco']),
    parentescoNombre: _str(j['parentesco_nombre']) ?? '',
    esJefe: j['es_jefe'] == true,
    gestanteSemanas: _int(j['gestante_semanas']),
    lactanteMeses: _int(j['lactante_meses']),
    idDiscapacidad: _idCat(j['id_discapacidad']),
    discapacidadNombre: _str(j['discapacidad_nombre']) ?? '',
    idEnfermedad: _idCat(j['id_enfermedad']),
    enfermedadNombre: _str(j['enfermedad_nombre']) ?? '',
    fechaCreacion: _str(j['fecha_creacion']),
    fechaModificacion: _str(j['fecha_modificacion']),
  );

  Map<String, dynamic> toJson() => {
    'id_integrante': idIntegrante,
    'id_familia': idFamilia,
    'id_integrante_off': idIntegranteOff,
    'uuid_integrante': uuidIntegrante,
    'uuid_familia': uuidFamilia,
    'nombre': nombre,
    'apellido': apellido,
    'fecha_nacimiento': fechaNacimiento,
    'sexo': sexo,
    'numero_documento': numeroDocumento,
    'tipo_documento': tipoDocumento,
    'telefono': telefono,
    'id_parentesco': idParentesco,
    'parentesco_nombre': parentescoNombre,
    'es_jefe': esJefe,
    'gestante_semanas': gestanteSemanas,
    'lactante_meses': lactanteMeses,
    'id_discapacidad': idDiscapacidad,
    'discapacidad_nombre': discapacidadNombre,
    'id_enfermedad': idEnfermedad,
    'enfermedad_nombre': enfermedadNombre,
    'fecha_creacion': fechaCreacion,
    'fecha_modificacion': fechaModificacion,
  };

  /// Payload de alta/edición online (`POST`/`PUT` de integrantes).
  ///
  /// `id_integrante_off` **no** se envía en una edición: es la identidad del
  /// alta y el backend la usa para deduplicar.
  Map<String, dynamic> toPayload({bool incluirIdFamilia = true}) => {
    if (incluirIdFamilia && idFamilia != null) 'id_familia': idFamilia,
    if (idIntegranteOff != null) 'id_integrante_off': idIntegranteOff,
    if (uuidIntegrante != null) 'uuid_integrante': uuidIntegrante,
    if (uuidFamilia != null) 'uuid_familia': uuidFamilia,
    'nombre': nombre,
    'apellido': apellido,
    if (fechaNacimiento != null && fechaNacimiento!.isNotEmpty)
      'fecha_nacimiento': fechaNacimiento,
    if (sexo != null && sexo!.isNotEmpty) 'sexo': sexo,
    if (numeroDocumento != null && numeroDocumento!.isNotEmpty)
      'numero_documento': numeroDocumento,
    'tipo_documento': tipoDocumento,
    if (telefono != null && telefono!.isNotEmpty) 'telefono': telefono,
    if (idParentesco != null) 'id_parentesco': idParentesco,
    'es_jefe': esJefe,
    if (gestanteSemanas != null && gestanteSemanas! > 0)
      'gestante_semanas': gestanteSemanas,
    if (lactanteMeses != null && lactanteMeses! > 0)
      'lactante_meses': lactanteMeses,
    if (idDiscapacidad != null) 'id_discapacidad': idDiscapacidad,
  };

  /// Payload del sync: `IntegranteNested`, que **no** lleva `id_familia` sino
  /// `id_familia_off`.
  Map<String, dynamic> toPayloadSync({
    required String idFamiliaOff,
    String? uuidFamilia,
  }) => {
    'id_integrante_off': idIntegranteOff,
    if (uuidIntegrante != null) 'uuid_integrante': uuidIntegrante,
    'id_familia_off': idFamiliaOff,
    if ((uuidFamilia ?? this.uuidFamilia) != null)
      'uuid_familia': uuidFamilia ?? this.uuidFamilia,
    'nombre': nombre,
    'apellido': apellido,
    if (fechaNacimiento != null && fechaNacimiento!.isNotEmpty)
      'fecha_nacimiento': fechaNacimiento,
    if (sexo != null && sexo!.isNotEmpty) 'sexo': sexo,
    if (numeroDocumento != null && numeroDocumento!.isNotEmpty)
      'numero_documento': numeroDocumento,
    'tipo_documento': tipoDocumento,
    if (telefono != null && telefono!.isNotEmpty) 'telefono': telefono,
    if (idParentesco != null) 'id_parentesco': idParentesco,
    'es_jefe': esJefe,
    if (gestanteSemanas != null && gestanteSemanas! > 0)
      'gestante_semanas': gestanteSemanas,
    if (lactanteMeses != null && lactanteMeses! > 0)
      'lactante_meses': lactanteMeses,
    if (idDiscapacidad != null) 'id_discapacidad': idDiscapacidad,
  };

  Integrante copyWith({
    int? idIntegrante,
    int? idFamilia,
    String? idIntegranteOff,
    String? uuidIntegrante,
    String? uuidFamilia,
    String? nombre,
    String? apellido,
    String? fechaNacimiento,
    String? sexo,
    String? numeroDocumento,
    String? tipoDocumento,
    String? telefono,
    int? idParentesco,
    String? parentescoNombre,
    bool? esJefe,
    int? gestanteSemanas,
    int? lactanteMeses,
    int? idDiscapacidad,
    String? discapacidadNombre,
    int? idEnfermedad,
    String? enfermedadNombre,
    String? fechaCreacion,
    String? fechaModificacion,
    bool limpiarGestacion = false,
    bool limpiarDiscapacidad = false,
  }) => Integrante(
    idIntegrante: idIntegrante ?? this.idIntegrante,
    idFamilia: idFamilia ?? this.idFamilia,
    idIntegranteOff: idIntegranteOff ?? this.idIntegranteOff,
    uuidIntegrante: uuidIntegrante ?? this.uuidIntegrante,
    uuidFamilia: uuidFamilia ?? this.uuidFamilia,
    nombre: nombre ?? this.nombre,
    apellido: apellido ?? this.apellido,
    fechaNacimiento: fechaNacimiento ?? this.fechaNacimiento,
    sexo: sexo ?? this.sexo,
    numeroDocumento: numeroDocumento ?? this.numeroDocumento,
    tipoDocumento: tipoDocumento ?? this.tipoDocumento,
    telefono: telefono ?? this.telefono,
    idParentesco: idParentesco ?? this.idParentesco,
    parentescoNombre: parentescoNombre ?? this.parentescoNombre,
    esJefe: esJefe ?? this.esJefe,
    gestanteSemanas: limpiarGestacion
        ? null
        : gestanteSemanas ?? this.gestanteSemanas,
    lactanteMeses: limpiarGestacion
        ? null
        : lactanteMeses ?? this.lactanteMeses,
    idDiscapacidad: limpiarDiscapacidad
        ? null
        : idDiscapacidad ?? this.idDiscapacidad,
    discapacidadNombre: limpiarDiscapacidad
        ? ''
        : discapacidadNombre ?? this.discapacidadNombre,
    idEnfermedad: idEnfermedad ?? this.idEnfermedad,
    enfermedadNombre: enfermedadNombre ?? this.enfermedadNombre,
    fechaCreacion: fechaCreacion ?? this.fechaCreacion,
    fechaModificacion: fechaModificacion ?? this.fechaModificacion,
  );

  String toJsonString() => jsonEncode(toJson());
}

int? _int(dynamic v) {
  if (v is int) return v;
  if (v is double) return v.toInt();
  if (v == null) return null;
  return int.tryParse(v.toString());
}

/// Clave foránea de catálogo: los ids reales arrancan en 1 y el backend
/// devuelve 0 como centinela (p. ej. `cat-tipo-albergue` en pruebas). Un 0
/// guardado reventaba los `DropdownButton` ("exactly one item with value: 0")
/// y ensuciaba el payload del sync; se normaliza a null (= sin especificar).
int? _idCat(dynamic v) {
  final n = _int(v);
  return (n == null || n == 0) ? null : n;
}

String? _str(dynamic v) {
  if (v == null) return null;
  if (v is String) return v.isEmpty ? null : v;
  return v.toString();
}
