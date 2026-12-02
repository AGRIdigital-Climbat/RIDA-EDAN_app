import 'dart:convert';

import '../utils/rida_texto.dart';
import 'catalogos.dart';

/// EDAN aprobado, punto de entrada del módulo.
///
/// Respuesta real de `GET /rida/edan-aprobados` (verificada con rol 6).
class EdanAprobado {
  const EdanAprobado({
    required this.idEdan,
    required this.codigoEdan,
    this.idDepartamento,
    this.idProvincia,
    this.idMunicipio,
    this.idTipoEvento,
    this.idEstado,
    this.fechaEvento,
    this.horaEvento,
    this.totalPoblacionAfectada,
    this.totalFamiliasAfectadas,
    this.departamentoNombre = '',
    this.provinciaNombre = '',
    this.municipioNombre = '',
    this.tipoEventoNombre = '',
    this.idEventoRida,
    this.ridaHabilitado = false,
    this.puedeHabilitar = false,
    this.eventoEstadoCodigo = '',
    this.eventoEstadoNombre = '',
    this.fechaHabilitacion,
    this.fechaCierre,
  });

  final int idEdan;
  final String codigoEdan;
  final int? idDepartamento;
  final int? idProvincia;
  final int? idMunicipio;
  final int? idTipoEvento;
  final int? idEstado;
  final String? fechaEvento;
  final String? horaEvento;
  final int? totalPoblacionAfectada;
  final int? totalFamiliasAfectadas;
  final String departamentoNombre;
  final String provinciaNombre;
  final String municipioNombre;
  final String tipoEventoNombre;
  final int? idEventoRida;

  /// `true` si ya tiene un evento RIDA activo.
  final bool ridaHabilitado;

  /// `true` si aún no tiene RIDA, o su evento fue anulado.
  ///
  /// **Este flag manda sobre cualquier regla local por rol.** Si el backend dice
  /// que se puede habilitar, se muestra el botón.
  final bool puedeHabilitar;

  final String eventoEstadoCodigo;
  final String eventoEstadoNombre;
  final String? fechaHabilitacion;
  final String? fechaCierre;

  /// Un RIDA está "abierto" mientras no se haya cerrado.
  ///
  /// El backend usa `EN PROCESO` para los RIDA activos (no `HABILITADO`),
  /// por eso se compara contra el estado de cierre y no contra uno específico.
  bool get abierto =>
      eventoEstadoCodigo.toUpperCase() != 'CERRADO' &&
      eventoEstadoCodigo.trim().isNotEmpty;

  factory EdanAprobado.desdeJson(Map<String, dynamic> j) => EdanAprobado(
    idEdan: _int(j['id_edan']) ?? 0,
    codigoEdan: (j['codigo_edan'] ?? '').toString(),
    idDepartamento: _int(j['id_departamento']),
    idProvincia: _int(j['id_provincia']),
    idMunicipio: _int(j['id_municipio']),
    idTipoEvento: _int(j['id_tipo_evento']),
    idEstado: _int(j['id_estado']),
    fechaEvento: _str(j['fecha_evento']),
    horaEvento: _str(j['hora_evento']),
    totalPoblacionAfectada: _int(j['total_poblacion_afectada']),
    totalFamiliasAfectadas: _int(j['total_familias_afectadas']),
    departamentoNombre: _str(j['departamento_nombre']) ?? '',
    provinciaNombre: _str(j['provincia_nombre']) ?? '',
    municipioNombre: _str(j['municipio_nombre']) ?? '',
    tipoEventoNombre: _str(j['tipo_evento_nombre']) ?? '',
    idEventoRida: _int(j['id_evento_rida']),
    ridaHabilitado: j['rida_habilitado'] == true,
    puedeHabilitar: j['puede_habilitar'] == true,
    eventoEstadoCodigo: _str(j['evento_estado_codigo']) ?? '',
    eventoEstadoNombre: _str(j['evento_estado_nombre']) ?? '',
    fechaHabilitacion: _str(j['fecha_habilitacion']),
    fechaCierre: _str(j['fecha_cierre']),
  );

  Map<String, dynamic> toJson() => {
    'id_edan': idEdan,
    'codigo_edan': codigoEdan,
    'id_departamento': idDepartamento,
    'id_provincia': idProvincia,
    'id_municipio': idMunicipio,
    'id_tipo_evento': idTipoEvento,
    'id_estado': idEstado,
    'fecha_evento': fechaEvento,
    'hora_evento': horaEvento,
    'total_poblacion_afectada': totalPoblacionAfectada,
    'total_familias_afectadas': totalFamiliasAfectadas,
    'departamento_nombre': departamentoNombre,
    'provincia_nombre': provinciaNombre,
    'municipio_nombre': municipioNombre,
    'tipo_evento_nombre': tipoEventoNombre,
    'id_evento_rida': idEventoRida,
    'rida_habilitado': ridaHabilitado,
    'puede_habilitar': puedeHabilitar,
    'evento_estado_codigo': eventoEstadoCodigo,
    'evento_estado_nombre': eventoEstadoNombre,
    'fecha_habilitacion': fechaHabilitacion,
    'fecha_cierre': fechaCierre,
  };

  String toJsonString() => jsonEncode(toJson());
}

/// Evento RIDA (padre).
///
/// Respuesta real de `GET /rida/evento/{id}` verificada.
class EventoRida {
  const EventoRida({
    required this.idEventoRida,
    this.idEdan,
    this.estado = EstadoRef.vacio,
    this.anulado = false,
    this.motivoAnulacion,
    this.codigoEdan = '',
    this.fechaEvento,
    this.horaEvento,
    this.tipoEventoNombre = '',
    this.departamentoNombre = '',
    this.provinciaNombre = '',
    this.municipioNombre = '',
    this.usuarioAlcalde = '',
    this.usuarioUgr = '',
    this.nFamilias = 0,
    this.nIntegrantes = 0,
    this.nNecesidades = 0,
    this.numLocalidades = 0,
    this.localidades = const [],
    this.fechaHabilitacion,
    this.fechaCierre,
  });

  final int idEventoRida;
  final int? idEdan;
  final EstadoRef estado;
  final bool anulado;
  final String? motivoAnulacion;
  final String codigoEdan;
  final String? fechaEvento;
  final String? horaEvento;
  final String tipoEventoNombre;
  final String departamentoNombre;
  final String provinciaNombre;
  final String municipioNombre;
  final String usuarioAlcalde;
  final String usuarioUgr;
  final int nFamilias;
  final int nIntegrantes;
  final int nNecesidades;
  final int numLocalidades;

  /// Localidades embebidas en la respuesta del evento.
  ///
  /// ⚠️ Este endpoint las trae **sin filtrar por `id_evento_rida`**: devuelve
  /// también localidades de otros eventos del mismo municipio (bug verificado).
  /// Usar siempre [localidadesDelEvento].
  final List<LocalidadFormulario> localidades;

  final String? fechaHabilitacion;
  final String? fechaCierre;

  /// Localidades que **sí** pertenecen a este evento, en orden alfabético.
  ///
  /// El backend las entrega en su propio orden; el selector las muestra
  /// ordenadas por nombre (sin distinguir acentos ni mayúsculas).
  List<LocalidadFormulario> localidadesDelEvento() => ordenarAlfabetico(
    localidades.where((l) => l.idEventoRida == idEventoRida).toList(),
    (l) => l.localidad,
  );

  factory EventoRida.desdeJson(Map<String, dynamic> j) => EventoRida(
    idEventoRida: _int(j['id_evento_rida']) ?? 0,
    idEdan: _int(j['id_edan']),
    estado: EstadoRef.desdeObjeto(j['estado']),
    anulado: j['anulado'] == true,
    motivoAnulacion: _str(j['motivo_anulacion']),
    codigoEdan: _str(j['codigo_edan']) ?? '',
    fechaEvento: _str(j['fecha_evento']),
    horaEvento: _str(j['hora_evento']),
    tipoEventoNombre: nombreDe(j['tipo_evento']),
    departamentoNombre: nombreDe(j['departamento']),
    provinciaNombre: nombreDe(j['provincia']),
    municipioNombre: nombreDe(j['municipio']),
    usuarioAlcalde: nombreDe(j['usuario_alcalde']),
    usuarioUgr: nombreDe(j['usuario_ugr']),
    nFamilias: _int(j['n_familias']) ?? 0,
    nIntegrantes: _int(j['n_integrantes']) ?? 0,
    nNecesidades: _int(j['n_necesidades']) ?? 0,
    numLocalidades: _int(j['num_localidades']) ?? 0,
    localidades: _lista(
      j['localidades'],
    ).map((e) => LocalidadFormulario.desdeJson(e)).toList(),
    fechaHabilitacion: _str(j['fecha_habilitacion']),
    fechaCierre: _str(j['fecha_cierre']),
  );

  Map<String, dynamic> toJson() => {
    'id_evento_rida': idEventoRida,
    'id_edan': idEdan,
    'estado': {'codigo': estado.codigo, 'nombre': estado.nombre},
    'anulado': anulado,
    'motivo_anulacion': motivoAnulacion,
    'codigo_edan': codigoEdan,
    'fecha_evento': fechaEvento,
    'hora_evento': horaEvento,
    'tipo_evento_nombre': tipoEventoNombre,
    'departamento_nombre': departamentoNombre,
    'provincia_nombre': provinciaNombre,
    'municipio_nombre': municipioNombre,
    'usuario_alcalde': usuarioAlcalde,
    'usuario_ugr': usuarioUgr,
    'n_familias': nFamilias,
    'n_integrantes': nIntegrantes,
    'n_necesidades': nNecesidades,
    'num_localidades': numLocalidades,
    'fecha_habilitacion': fechaHabilitacion,
    'fecha_cierre': fechaCierre,
  };

  /// Caché local: sin las localidades, que se guardan como formularios.
  String toJsonString() => jsonEncode(toJson());
}

/// Localidad = formulario de empadronamiento (hijo del evento).
///
/// Aparece con dos formas en la API:
/// - embebida en `evento.localidades`: campo `localidad`
/// - en `GET /empadronamiento/formularios/{id}`: campo `localidad_nombre`
class LocalidadFormulario {
  const LocalidadFormulario({
    required this.idFormulario,
    this.idEdanLocalidad,
    this.idEdan,
    this.idEventoRida,
    this.localidad = '',
    this.idDepartamento,
    this.idMunicipio,
    this.departamentoNombre = '',
    this.municipioNombre = '',
    this.estado = EstadoRef.vacio,
    this.codigoEdan = '',
    this.nFamilias = 0,
    this.nIntegrantes = 0,
    this.nNecesidades = 0,
  });

  final int idFormulario;
  final int? idEdanLocalidad;
  final int? idEdan;
  final int? idEventoRida;

  /// Nombre de la localidad.
  ///
  /// En la API el campo se llama `localidad` dentro de `evento.localidades` y
  /// `localidad_nombre` en el detalle del formulario. El spec sólo menciona el
  /// segundo, que es incorrecto.
  final String localidad;

  final int? idDepartamento;
  final int? idMunicipio;
  final String departamentoNombre;
  final String municipioNombre;
  final EstadoRef estado;
  final String codigoEdan;
  final int nFamilias;
  final int nIntegrantes;
  final int nNecesidades;

  factory LocalidadFormulario.desdeJson(Map<String, dynamic> j) =>
      LocalidadFormulario(
        idFormulario: _int(j['id_formulario']) ?? 0,
        idEdanLocalidad: _int(j['id_edan_localidad']),
        idEdan: _int(j['id_edan']),
        idEventoRida: _int(j['id_evento_rida']),
        localidad: _str(j['localidad']) ?? _str(j['localidad_nombre']) ?? '',
        idDepartamento: _int(j['id_departamento']),
        idMunicipio: _int(j['id_municipio']),
        departamentoNombre: _str(j['departamento_nombre']) ?? '',
        municipioNombre: _str(j['municipio_nombre']) ?? '',
        estado:
            _str(j['estado_codigo']) != null || _str(j['estado_nombre']) != null
            ? EstadoRef.desdeCampos(j['estado_codigo'], j['estado_nombre'])
            : EstadoRef.desdeObjeto(j['estado']),
        codigoEdan: _str(j['codigo_edan']) ?? '',
        nFamilias: _int(j['n_familias']) ?? 0,
        nIntegrantes: _int(j['n_integrantes']) ?? 0,
        nNecesidades: _int(j['n_necesidades']) ?? 0,
      );
}

// --- helpers de parseo tolerante -------------------------------------------

int? _int(dynamic v) {
  if (v is int) return v;
  if (v is double) return v.toInt();
  if (v == null) return null;
  return int.tryParse(v.toString());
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
