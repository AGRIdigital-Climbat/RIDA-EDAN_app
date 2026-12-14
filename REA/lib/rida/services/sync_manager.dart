import 'dart:convert';

import '../config/api_config.dart';
import 'api_service.dart';
import 'connectivity_service.dart';
import 'database_helper.dart';

/// Resumen de una corrida de sincronización.
class SyncResultado {
  const SyncResultado({
    required this.exito,
    required this.mensaje,
    this.enviadas = 0,
    this.sincronizadas = 0,
    this.omitidas = 0,
    this.errores = const [],
    this.pendientes = 0,
  });

  final bool exito;
  final String mensaje;
  final int enviadas;
  final int sincronizadas;

  /// Operaciones descartadas sin llamar a la API (borrados de filas locales).
  final int omitidas;
  final List<String> errores;
  final int pendientes;

  /// Hubo conflictos o rechazos del servidor.
  bool get conErrores => errores.isNotEmpty;
}

/// Motor de sincronización de la cola RIDA.
///
/// La subida se dispara automáticamente desde `RidaSyncProvider` cuando hay
/// conexión y sesión; el botón de Perfil permite forzarla a mano.
/// Separa borrados de altas/ediciones porque el endpoint `/sync` es un upsert
/// idempotente por `*_off` y no sabe eliminar.
class RidaSyncManager {
  RidaSyncManager._();

  static final RidaSyncManager instance = RidaSyncManager._();

  RidaDatabaseHelper get _db => RidaDatabaseHelper.instance;

  bool _enCurso = false;

  bool get enCurso => _enCurso;

  /// Lanza la sincronización completa de la cola.
  Future<SyncResultado> sincronizar() async {
    if (_enCurso) {
      return const SyncResultado(
        exito: false,
        mensaje: 'Ya hay una sincronización en curso.',
      );
    }
    _enCurso = true;

    final conn = RidaConnectivityService.instance;
    final api = RidaApiService.instance;

    try {
      if (!conn.enLinea) {
        return SyncResultado(
          exito: false,
          mensaje: 'Sin conexión. Los cambios quedan guardados en el equipo.',
          pendientes: await _db.contarPendientes(),
        );
      }

      await _db.depurarCola();
      final pendientes = await _db.leerPendientes();
      if (pendientes.isEmpty) {
        return const SyncResultado(
          exito: true,
          mensaje: 'Todo está sincronizado.',
        );
      }

      final errores = <String>[];
      var omitidas = 0;

      // 1) Borrados: el endpoint /sync no elimina.
      final borrados = pendientes
          .where((o) => o.op == SyncOp.eliminar)
          .toList();
      for (final op in borrados) {
        try {
          final idServidor =
              _idServidorDeOp(op) ?? await _db.idServidorDe(op.tabla, op.idOff);
          if (idServidor == null) {
            // Nunca llegó al servidor: solo se quita de la cola.
            omitidas++;
            await _db.marcarOperacionSincronizada(op.id!);
            continue;
          }
          final url = _endpointDe(op.tabla, idServidor);
          await api.deleteJson(url);
          await _db.marcarOperacionSincronizada(op.id!);
        } on RidaApiException catch (e) {
          await _db.marcarErrorOperacion(op.id!, e.message);
          errores.add(
            'No se pudo eliminar ${op.tabla} ${op.idOff}: ${e.message}',
          );
        }
      }

      // 2) Altas y ediciones: empadronamiento (familias/integrantes/ubicaciones)
      //    y necesidades por su propio endpoint, en ese orden.
      final upsertsEmp = pendientes
          .where(
            (o) =>
                o.op != SyncOp.eliminar &&
                (o.tabla == tablaFamilia ||
                    o.tabla == tablaIntegrante ||
                    o.tabla == tablaUbicacion),
          )
          .toList();
      final upsertsNec = pendientes
          .where((o) => o.op != SyncOp.eliminar && o.tabla == tablaNecesidad)
          .toList();

      var sincronizadas = 0;
      if (upsertsEmp.isNotEmpty) {
        final lote = _construirLote(upsertsEmp);
        try {
          final body = await api.postJson(
            ApiConfig.empadronamientoSyncEndpoint,
            body: lote,
          );
          conn.reportarExito();
          final data = _dataDe(body);
          final aplicadas = await _aplicarRespuesta(upsertsEmp, data);
          sincronizadas += aplicadas.aplicadas;
          errores.addAll(aplicadas.errores);
        } on RidaApiException catch (e) {
          if (e.esSinConexion) conn.reportarErrorDeRed();
          for (final op in upsertsEmp) {
            await _db.marcarErrorOperacion(op.id!, e.message);
          }
          errores.add(e.message);
        }
      }

      if (upsertsNec.isNotEmpty) {
        final items = upsertsNec
            .map((o) => _payloadDe(o))
            .whereType<Map<String, dynamic>>()
            .toList();
        try {
          final body = await api.postJson(
            ApiConfig.necesidadesSyncEndpoint,
            body: {'necesidades': items},
          );
          conn.reportarExito();
          final data = _dataDe(body);
          final aplicadas = await _aplicarRespuestaNecesidades(
            upsertsNec,
            data,
          );
          sincronizadas += aplicadas.aplicadas;
          errores.addAll(aplicadas.errores);
        } on RidaApiException catch (e) {
          if (e.esSinConexion) conn.reportarErrorDeRed();
          for (final op in upsertsNec) {
            await _db.marcarErrorOperacion(op.id!, e.message);
          }
          errores.add(e.message);
        }
      }

      final restantes = await _db.contarPendientes();
      final exito = errores.isEmpty;

      return SyncResultado(
        exito: exito,
        mensaje: exito
            ? (sincronizadas == 0
                  ? 'No había cambios nuevos que subir.'
                  : 'Se sincronizaron $sincronizadas registros.')
            : 'Sincronización parcial: revisa los detalles.',
        enviadas: upsertsEmp.length + upsertsNec.length,
        sincronizadas: sincronizadas,
        omitidas: omitidas,
        errores: errores,
        pendientes: restantes,
      );
    } finally {
      _enCurso = false;
    }
  }

  /// Agrupa las operaciones por tabla en las claves que espera `/sync`.
  Map<String, dynamic> _construirLote(List<SyncOperacion> ops) {
    final lote = <String, List<Map<String, dynamic>>>{
      'familias': [],
      'integrantes': [],
      'ubicaciones': [],
      'necesidades': [],
    };

    for (final op in ops) {
      final item = _payloadDe(op);
      if (item == null) continue;
      switch (op.tabla) {
        case tablaFamilia:
          lote['familias']!.add(item);
        case tablaIntegrante:
          lote['integrantes']!.add(item);
        case tablaUbicacion:
          lote['ubicaciones']!.add(item);
        case tablaNecesidad:
          lote['necesidades']!.add(item);
      }
    }
    return lote;
  }

  Map<String, dynamic>? _payloadDe(SyncOperacion op) {
    try {
      final d = jsonDecode(op.payload);
      return d is Map ? d.cast<String, dynamic>() : null;
    } on FormatException {
      return null;
    }
  }

  /// Id del servidor guardado en la propia operación de borrado.
  ///
  /// Cuando se encola un borrado, la fila local ya se eliminó; por eso el id se
  /// capturó antes y viaja dentro del payload de la operación.
  int? _idServidorDeOp(SyncOperacion op) =>
      _aEntero(_payloadDe(op)?['id_servidor']);

  dynamic _dataDe(Map<String, dynamic> body) => body['data'] ?? body;

  /// Traduce la respuesta del servidor a ids reales y limpia la cola.
  ///
  /// El shape exacto de un lote no vacío no está documentado, así que el
  /// parseo es tolerante: acepta listas de objetos, listas planas de ids y
  /// cualquier nombre de campo para el id.
  Future<({int aplicadas, List<String> errores})> _aplicarRespuesta(
    List<SyncOperacion> ops,
    dynamic data,
  ) async {
    if (data is! Map) return (aplicadas: 0, errores: const <String>[]);

    // Primero se leen los errores por registro: lo que el servidor rechazó
    // **se queda en la cola** para no perder el trabajo del usuario.
    final errores = <String>[];
    final rechazados = <String>{};
    final bloqueErrores = data['errores'];
    if (bloqueErrores is List) {
      for (final e in bloqueErrores) {
        if (e is Map) {
          final m = e.cast<String, dynamic>();
          for (final op in ops) {
            final payload = _payloadDe(op);
            final uuidCampo = _uuidCampoDe(op.tabla);
            final uuidVal = payload?[uuidCampo]?.toString();
            final idVal = (m['id'] ?? m[columnaIdOff(op.tabla)] ?? m[uuidCampo])
                ?.toString();
            if (idVal == op.idOff ||
                (uuidVal != null && m[uuidCampo]?.toString() == uuidVal)) {
              rechazados.add('${op.tabla}:${op.idOff}');
            }
          }
          errores.add(
            (m['mensaje'] ??
                    m['message'] ??
                    m['detalle'] ??
                    'Registro rechazado')
                .toString(),
          );
        } else {
          errores.add(e.toString());
        }
      }
    }

    var aplicadas = 0;
    for (final op in ops) {
      if (rechazados.contains('${op.tabla}:${op.idOff}')) {
        await _db.marcarErrorOperacion(op.id!, 'Rechazado por el servidor');
        continue;
      }

      final idServidor = _buscarIdServidor(data, op);
      if (idServidor != null) {
        await _db.registrarIdServidor(
          tabla: op.tabla,
          idOff: op.idOff,
          idServidor: idServidor,
        );
      }
      await _db.marcarOperacionSincronizada(op.id!);
      aplicadas++;
    }

    return (aplicadas: aplicadas, errores: errores);
  }

  /// Campo UUID que corresponde a una tabla.
  String _uuidCampoDe(String tabla) => switch (tabla) {
    tablaFamilia => 'uuid_familia',
    tablaIntegrante => 'uuid_integrante',
    tablaUbicacion => 'uuid_ubicacion',
    tablaNecesidad => 'uuid_necesidad',
    _ => 'uuid',
  };

  /// Aplica la respuesta de `POST /rida/necesidades/sync`.
  Future<({int aplicadas, List<String> errores})> _aplicarRespuestaNecesidades(
    List<SyncOperacion> ops,
    dynamic data,
  ) async {
    final container = (data is List && data.isNotEmpty) ? data.first : data;
    if (container is! Map) {
      return (aplicadas: 0, errores: const <String>[]);
    }
    final mContainer = container.cast<String, dynamic>();

    final errores = <String>[];
    final rechazados = <String>{};
    final bloqueErrores = mContainer['errores'];
    if (bloqueErrores is List) {
      for (final e in bloqueErrores) {
        if (e is Map) {
          final m = e.cast<String, dynamic>();
          for (final op in ops) {
            final payload = _payloadDe(op);
            final uuidVal = payload?['uuid_necesidad']?.toString();
            final idVal = (m['uuid_necesidad'] ?? m['id_necesidad_off'])
                ?.toString();
            if (idVal == op.idOff ||
                (uuidVal != null &&
                    m['uuid_necesidad']?.toString() == uuidVal)) {
              rechazados.add('${op.tabla}:${op.idOff}');
            }
          }
          errores.add(
            (m['error'] ?? m['detalle'] ?? m['message'] ?? 'Registro rechazado')
                .toString(),
          );
        } else {
          errores.add(e.toString());
        }
      }
    }

    var aplicadas = 0;
    for (final op in ops) {
      if (rechazados.contains('${op.tabla}:${op.idOff}')) {
        await _db.marcarErrorOperacion(op.id!, 'Rechazado por el servidor');
        continue;
      }

      final idServidor = _buscarIdServidorNecesidad(mContainer, op);
      if (idServidor != null) {
        await _db.registrarIdServidor(
          tabla: op.tabla,
          idOff: op.idOff,
          idServidor: idServidor,
        );
      }
      await _db.marcarOperacionSincronizada(op.id!);
      aplicadas++;
    }

    return (aplicadas: aplicadas, errores: errores);
  }

  int? _buscarIdServidorNecesidad(Map<String, dynamic> data, SyncOperacion op) {
    final bloque = data['necesidades'];
    if (bloque is! List || bloque.isEmpty) return null;

    final payload = _payloadDe(op);
    final uuidVal = payload?['uuid_necesidad']?.toString();

    if (bloque.first is Map) {
      for (final item in bloque.whereType<Map>()) {
        final m = item.cast<String, dynamic>();
        final offMatch = m['id_necesidad_off']?.toString() == op.idOff;
        final uuidMatch =
            uuidVal != null && m['uuid_necesidad']?.toString() == uuidVal;
        if (offMatch || uuidMatch) {
          return _idDe(m);
        }
      }
      if (bloque.length == 1) {
        return _idDe(bloque.first.cast<String, dynamic>());
      }
      return null;
    }
    return _aEntero(bloque.first);
  }

  /// Busca el id del servidor de una entidad dentro de la respuesta de `/sync`.
  int? _buscarIdServidor(dynamic data, SyncOperacion op) {
    final clave = switch (op.tabla) {
      tablaFamilia => 'familias',
      tablaIntegrante => 'integrantes',
      tablaUbicacion => 'ubicaciones',
      tablaNecesidad => 'necesidades',
      _ => '',
    };
    if (clave.isEmpty) return null;

    final bloque = data[clave];
    if (bloque is! List || bloque.isEmpty) return null;

    // 1) Lista de objetos: se busca por `*_off` o `uuid_*`.
    if (bloque.first is Map) {
      final payload = _payloadDe(op);
      final uuidCampo = _uuidCampoDe(op.tabla);
      final uuidVal = payload?[uuidCampo]?.toString();
      for (final item in bloque.whereType<Map>()) {
        final m = item.cast<String, dynamic>();
        final offMatch = m[columnaIdOff(op.tabla)]?.toString() == op.idOff;
        final uuidMatch =
            uuidVal != null && m[uuidCampo]?.toString() == uuidVal;
        if (offMatch || uuidMatch) {
          return _idDe(m);
        }
      }
      // 2) Sin coincidencia explícita: si viene un único elemento, es el nuestro.
      if (bloque.length == 1) {
        return _idDe(bloque.first.cast<String, dynamic>());
      }
      return null;
    }

    // 3) Lista plana de ids, alineada con el orden enviado.
    return _aEntero(bloque.first);
  }

  int? _idDe(Map<String, dynamic> m) {
    for (final campo in [
      'id_familia',
      'id_integrante',
      'id_ubicacion_familia',
      'id_necesidad',
      'id',
    ]) {
      final v = _aEntero(m[campo]);
      if (v != null) return v;
    }
    return null;
  }

  int? _aEntero(dynamic v) {
    if (v is int) return v;
    if (v == null) return null;
    return int.tryParse(v.toString());
  }

  /// Endpoint REST de borrado para una tabla.
  String _endpointDe(String tabla, int id) => switch (tabla) {
    tablaFamilia => '${ApiConfig.familiasEndpoint}/$id',
    tablaIntegrante => '${ApiConfig.integrantesEndpoint}/$id',
    tablaUbicacion => '${ApiConfig.ubicacionesEndpoint}/$id',
    tablaNecesidad => '${ApiConfig.necesidadPorIdEndpoint}/$id',
    _ => throw ArgumentError('Tabla sin endpoint de borrado: $tabla'),
  };

  /// Cuenta operaciones pendientes para el badge del botón.
  Future<int> pendientes() => _db.contarPendientes();
}
