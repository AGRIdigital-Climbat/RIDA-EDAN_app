import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../models/catalogos.dart';
import '../models/familia.dart';
import '../models/integrante.dart';
import '../models/rida_evento.dart';
import '../models/rida_registro.dart';
import '../utils/offline_id.dart';
import '../utils/rida_texto.dart';
import '../../config/api_config.dart';

/// Nombres de tabla en la cola offline.
const String tablaFamilia = 'familia';
const String tablaIntegrante = 'integrante';
const String tablaUbicacion = 'ubicacion';
const String tablaNecesidad = 'necesidad';

/// Tablas que viajan en un lote de `POST /rida/empadronamiento/sync`.
const List<String> tablasEmpadronamiento = [
  tablaFamilia,
  tablaIntegrante,
  tablaUbicacion,
  tablaNecesidad,
];

/// Columna que contiene la identidad offline en cada tabla.
String columnaIdOff(String tabla) => switch (tabla) {
  tablaFamilia => 'id_familia_off',
  tablaIntegrante => 'id_integrante_off',
  tablaUbicacion => 'id_ubicacion_off',
  tablaNecesidad => 'id_necesidad_off',
  _ => 'id_off',
};

/// Nombre de la tabla SQLite que almacena la entidad.
String tablaSqlite(String tabla) => switch (tabla) {
  tablaFamilia => 'familia',
  tablaIntegrante => 'integrante',
  tablaUbicacion => 'ubicacion',
  tablaNecesidad => 'necesidad',
  _ => tabla,
};

/// Tipo de operación pendiente de subir.
enum SyncOp { crear, actualizar, eliminar }

/// Fila de la cola offline.
class SyncOperacion {
  const SyncOperacion({
    this.id,
    required this.tabla,
    required this.idOff,
    required this.op,
    required this.payload,
    this.idFormulario,
    this.idFamiliaOff,
    this.intentos = 0,
    this.ultimoError,
    this.creadoEn,
  });

  final int? id;
  final String tabla;
  final String idOff;
  final SyncOp op;
  final String payload;
  final int? idFormulario;
  final String? idFamiliaOff;
  final int intentos;
  final String? ultimoError;
  final DateTime? creadoEn;

  /// Tablas que viajan en `POST /rida/empadronamiento/sync`.
  bool get esEmpadronamiento => tablasEmpadronamiento.contains(tabla);

  factory SyncOperacion.desdeFila(Map<String, dynamic> f) => SyncOperacion(
    id: f['id'] as int?,
    tabla: f['tabla'] as String,
    idOff: f['id_off'] as String,
    op: SyncOp.values.firstWhere(
      (o) => o.name == f['op'],
      orElse: () => SyncOp.actualizar,
    ),
    payload: (f['payload'] as String?) ?? '{}',
    idFormulario: f['id_formulario'] as int?,
    idFamiliaOff: f['id_familia_off'] as String?,
    intentos: (f['intentos'] as int?) ?? 0,
    ultimoError: f['ultimo_error'] as String?,
    creadoEn: f['creado_en'] == null
        ? null
        : DateTime.tryParse(f['creado_en'] as String),
  );
}

/// Base de datos local del RIDA.
///
/// **La identidad offline es la PK local.** Cada tabla empadronada se indexa por
/// su `*_off` y guarda `id_servidor` (nulo hasta que el sync responde). Así el
/// sync nunca duplica y el deduplicado del backend coincide con el local.
///
/// **Aislamiento por entorno (switch Pruebas/Capacitación):** el archivo SQLite
/// depende del servidor activo —pruebas: `rida.db` (nombre histórico, conserva
/// los datos ya empadronados), oficial: `rida_principal.db`—. Al mover el
/// switch, `cambiarEntornoActivo` invoca [resetForEnvChange] y la próxima
/// [abrir] usa el archivo del entorno nuevo; los datos de uno nunca se leen
/// desde el otro.
class RidaDatabaseHelper {
  RidaDatabaseHelper._();

  static final RidaDatabaseHelper instance = RidaDatabaseHelper._();

  /// Nombre del archivo SQLite para el entorno indicado.
  /// Pruebas conserva el histórico `rida.db` para no perder datos locales.
  static String nombreDbParaEnv(bool esPruebas) =>
      esPruebas ? 'rida.db' : 'rida_principal.db';

  /// Nombre del archivo del entorno ACTIVO (según `ApiConfig.esPruebas`).
  /// Público para que el cambio de entorno pueda VERIFICAR la BD del RIDA.
  static String nombreArchivoDb() => nombreDbParaEnv(ApiConfig.esPruebas);

  static const int dbVersion = 3;

  /// Ruta fija de la base. Solo para tests (`:memory:`); en la app es `null`.
  static String? rutaDePrueba;

  Database? _db;

  /// Debe invocarse antes de [abrir] en Windows/Linux/macOS.
  static void inicializarPlataforma() {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
  }

  Future<Database> abrir() async {
    if (_db != null) return _db!;
    final ruta = await _ruta();
    _db = await databaseFactory.openDatabase(
      ruta,
      options: OpenDatabaseOptions(
        version: dbVersion,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: _crearEsquema,
        onUpgrade: _actualizarEsquema,
      ),
    );
    return _db!;
  }

  Future<String> _ruta() async {
    final prueba = rutaDePrueba;
    if (prueba != null) return prueba;
    final dir = await databaseFactory.getDatabasesPath();
    return p.join(dir, nombreArchivoDb());
  }

  /// Cierra el handle actual para que la próxima [abrir] use el archivo del
  /// entorno activo. Se invoca al mover el switch Pruebas/Capacitación.
  Future<void> resetForEnvChange() async {
    final db = _db;
    _db = null;
    if (db != null) {
      try {
        await db.close();
      } catch (_) {}
    }
  }

  Future<void> _actualizarEsquema(Database db, int anterior, int nueva) async {
    // v2: `necesidad.creado_en` (la UI ordena las necesidades por fecha de alta).
    if (anterior < 2) {
      await db.execute('ALTER TABLE necesidad ADD COLUMN creado_en TEXT');
    }

    // v3: UUID técnico estable por entidad sincronizable (idempotencia/sync).
    if (anterior < 3) {
      await db.execute('ALTER TABLE familia ADD COLUMN uuid_familia TEXT');
      await db.execute(
        'ALTER TABLE integrante ADD COLUMN uuid_integrante TEXT',
      );
      await db.execute('ALTER TABLE integrante ADD COLUMN uuid_familia TEXT');
      await db.execute('ALTER TABLE ubicacion ADD COLUMN uuid_ubicacion TEXT');
      await db.execute('ALTER TABLE necesidad ADD COLUMN uuid_necesidad TEXT');
      await db.execute('ALTER TABLE necesidad ADD COLUMN uuid_familia TEXT');

      // Backfill: generar UUID una sola vez para filas viejas sin UUID.
      await _backfillUuid(db, 'familia', 'id_familia_off', 'uuid_familia');
      await _backfillUuid(
        db,
        'integrante',
        'id_integrante_off',
        'uuid_integrante',
      );
      await _backfillUuid(
        db,
        'ubicacion',
        'id_ubicacion_off',
        'uuid_ubicacion',
      );
      await _backfillUuid(
        db,
        'necesidad',
        'id_necesidad_off',
        'uuid_necesidad',
      );

      // Vínculo uuid_familia en hijos: derivar del padre cuando exista.
      await db.execute('''
        UPDATE integrante SET uuid_familia = (
          SELECT f.uuid_familia FROM familia f
          WHERE f.id_familia_off = integrante.id_familia_off
        ) WHERE uuid_familia IS NULL
      ''');
      await db.execute('''
        UPDATE necesidad SET uuid_familia = (
          SELECT f.uuid_familia FROM familia f
          WHERE f.id_familia_off = necesidad.id_familia_off
        ) WHERE uuid_familia IS NULL
      ''');

      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_familia_uuid ON familia(uuid_familia) WHERE uuid_familia IS NOT NULL',
      );
      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_integrante_uuid ON integrante(uuid_integrante) WHERE uuid_integrante IS NOT NULL',
      );
      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_ubicacion_uuid ON ubicacion(uuid_ubicacion) WHERE uuid_ubicacion IS NOT NULL',
      );
      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_necesidad_uuid ON necesidad(uuid_necesidad) WHERE uuid_necesidad IS NOT NULL',
      );
    }
  }

  Future<void> _backfillUuid(
    Database db,
    String tabla,
    String columnaPk,
    String columnaUuid,
  ) async {
    final filas = await db.query(
      tabla,
      columns: [columnaPk],
      where: '$columnaUuid IS NULL',
    );
    for (final f in filas) {
      final pk = f[columnaPk] as String?;
      if (pk == null || pk.isEmpty) continue;
      await db.update(
        tabla,
        {columnaUuid: OfflineId.generar()},
        where: '$columnaPk = ?',
        whereArgs: [pk],
      );
    }
  }

  Future<void> _crearEsquema(Database db, int version) async {
    // --- Catálogos (kind discrimina el catálogo) ---
    await db.execute('''
      CREATE TABLE catalogo (
        kind    TEXT NOT NULL,
        id      INTEGER NOT NULL,
        nombre  TEXT NOT NULL,
        codigo  TEXT,
        payload TEXT NOT NULL,
        PRIMARY KEY (kind, id)
      )
    ''');

    await db.execute('''
      CREATE TABLE edan_aprobado (
        id_edan             INTEGER PRIMARY KEY,
        id_evento_rida      INTEGER,
        rida_habilitado     INTEGER NOT NULL DEFAULT 0,
        puede_habilitar     INTEGER NOT NULL DEFAULT 0,
        evento_estado_codigo TEXT,
        codigo_edan         TEXT,
        municipio_nombre    TEXT,
        tipo_evento_nombre  TEXT,
        fecha_evento        TEXT,
        payload             TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE evento (
        id_evento_rida INTEGER PRIMARY KEY,
        id_edan        INTEGER,
        estado_codigo  TEXT,
        anulado        INTEGER NOT NULL DEFAULT 0,
        payload        TEXT NOT NULL
      )
    ''');

    // El formulario existe en el servidor (lo crea `habilitar`), PK = id real.
    await db.execute('''
      CREATE TABLE formulario (
        id_formulario     INTEGER PRIMARY KEY,
        id_evento_rida    INTEGER,
        id_edan_localidad INTEGER,
        localidad_nombre  TEXT,
        estado_codigo     TEXT,
        payload           TEXT NOT NULL
      )
    ''');

    // --- Tablas empadronadas: PK = id offline ---
    await db.execute('''
      CREATE TABLE familia (
        id_familia_off TEXT PRIMARY KEY,
        uuid_familia   TEXT,
        id_servidor    INTEGER,
        id_formulario   INTEGER,
        id_edan_localidad INTEGER,
        observacion    TEXT,
        fecha_creacion TEXT,
        payload        TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE UNIQUE INDEX idx_familia_servidor ON familia(id_servidor) WHERE id_servidor IS NOT NULL',
    );
    await db.execute(
      'CREATE INDEX idx_familia_formulario ON familia(id_formulario)',
    );
    await db.execute(
      'CREATE UNIQUE INDEX idx_familia_uuid ON familia(uuid_familia) WHERE uuid_familia IS NOT NULL',
    );

    await db.execute('''
      CREATE TABLE ubicacion (
        id_ubicacion_off TEXT PRIMARY KEY,
        uuid_ubicacion   TEXT,
        id_servidor      INTEGER,
        id_familia_off   TEXT NOT NULL,
        payload          TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_ubicacion_familia ON ubicacion(id_familia_off)',
    );
    await db.execute(
      'CREATE UNIQUE INDEX idx_ubicacion_uuid ON ubicacion(uuid_ubicacion) WHERE uuid_ubicacion IS NOT NULL',
    );

    await db.execute('''
      CREATE TABLE integrante (
        id_integrante_off TEXT PRIMARY KEY,
        uuid_integrante   TEXT,
        uuid_familia      TEXT,
        id_servidor       INTEGER,
        id_familia_off    TEXT NOT NULL,
        id_familia        INTEGER,
        nombre            TEXT,
        apellido          TEXT,
        numero_documento  TEXT,
        es_jefe           INTEGER NOT NULL DEFAULT 0,
        fecha_nacimiento  TEXT,
        id_discapacidad   INTEGER,
        payload           TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_integrante_familia ON integrante(id_familia_off)',
    );
    await db.execute(
      'CREATE INDEX idx_integrante_doc ON integrante(numero_documento)',
    );
    await db.execute(
      'CREATE UNIQUE INDEX idx_integrante_uuid ON integrante(uuid_integrante) WHERE uuid_integrante IS NOT NULL',
    );

    await db.execute('''
      CREATE TABLE necesidad (
        id_necesidad_off TEXT PRIMARY KEY,
        uuid_necesidad   TEXT,
        uuid_familia     TEXT,
        id_servidor      INTEGER,
        id_familia_off   TEXT NOT NULL,
        id_familia       INTEGER,
        id_formulario    INTEGER,
        id_articulo      INTEGER,
        estado           INTEGER NOT NULL DEFAULT 0,
        creado_en        TEXT,
        payload          TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_necesidad_familia ON necesidad(id_familia_off)',
    );
    await db.execute(
      'CREATE UNIQUE INDEX idx_necesidad_uuid ON necesidad(uuid_necesidad) WHERE uuid_necesidad IS NOT NULL',
    );

    // --- Cola offline ---
    await db.execute('''
      CREATE TABLE sync_operacion (
        id              INTEGER PRIMARY KEY AUTOINCREMENT,
        tabla           TEXT NOT NULL,
        id_off          TEXT NOT NULL,
        op              TEXT NOT NULL,
        payload         TEXT NOT NULL,
        id_formulario   INTEGER,
        id_familia_off  TEXT,
        intentos        INTEGER NOT NULL DEFAULT 0,
        ultimo_error    TEXT,
        creado_en       TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_sync_pendiente ON sync_operacion(tabla, id_off)',
    );

    // --- Flags / metadatos ---
    await db.execute('''
      CREATE TABLE meta (
        clave TEXT PRIMARY KEY,
        valor TEXT NOT NULL
      )
    ''');
  }

  Future<void> cerrar() async {
    await _db?.close();
    _db = null;
  }

  /// Borra todos los datos del RIDA (logout). Deja la estructura.
  Future<void> limpiarTodo() async {
    final db = await abrir();
    const tablas = [
      'catalogo',
      'edan_aprobado',
      'evento',
      'formulario',
      'familia',
      'ubicacion',
      'integrante',
      'necesidad',
      'sync_operacion',
      'meta',
    ];
    await db.transaction((txn) async {
      for (final t in tablas) {
        await txn.delete(t);
      }
    });
  }

  // --- meta -----------------------------------------------------------------

  Future<String?> leerMeta(String clave) async {
    final db = await abrir();
    final filas = await db.query(
      'meta',
      columns: ['valor'],
      where: 'clave = ?',
      whereArgs: [clave],
      limit: 1,
    );
    return filas.isEmpty ? null : filas.first['valor'] as String?;
  }

  Future<void> escribirMeta(String clave, String valor) async {
    final db = await abrir();
    await db.insert('meta', {
      'clave': clave,
      'valor': valor,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // --- catálogos ------------------------------------------------------------

  /// Catalogos, siempre ordenados alfabéticamente.
  ///
  /// El backend los entrega en su propio orden; los selectores los muestran
  /// como una lista alfabética (ver `ordenarAlfabetico`).
  Future<void> guardarCatalogo(String kind, List<ItemCatalogo> items) async {
    final db = await abrir();
    final ordenados = ordenarAlfabetico(items, (i) => i.nombre);
    await db.transaction((txn) async {
      await txn.delete('catalogo', where: 'kind = ?', whereArgs: [kind]);
      for (final it in ordenados) {
        await txn.insert('catalogo', {
          'kind': kind,
          'id': it.id,
          'nombre': it.nombre,
          'codigo': it.codigo,
          'payload': it.toJsonString(),
        });
      }
    });
  }

  /// Catálogo cacheado, **ordenado alfabéticamente** para los selectores.
  ///
  /// El `ORDER BY` de SQLite solo ordena por byte; el orden real se resuelve en
  /// Dart con `ordenarAlfabetico` (ver [leerCatalogo]).
  Future<List<ItemCatalogo>> leerCatalogo(String kind) async {
    final db = await abrir();
    final filas = await db.query(
      'catalogo',
      where: 'kind = ?',
      whereArgs: [kind],
    );
    final items = filas
        .map((f) => ItemCatalogo.desdeJson(_objetoDe(f['payload'])))
        .toList();
    return ordenarAlfabetico(items, (i) => i.nombre);
  }

  /// Decodifica un payload JSON almacenado como TEXT.
  static Map<String, dynamic> _objetoDe(Object? payload) {
    if (payload is! String || payload.isEmpty) return <String, dynamic>{};
    try {
      final d = jsonDecode(payload);
      return d is Map ? d.cast<String, dynamic>() : <String, dynamic>{};
    } on FormatException {
      return <String, dynamic>{};
    }
  }

  // --- lectura del árbol empadronado ---------------------------------------

  Future<List<Familia>> leerFamilias(int idFormulario) async {
    final db = await abrir();
    final filas = await db.query(
      'familia',
      where: 'id_formulario = ?',
      whereArgs: [idFormulario],
      orderBy: 'fecha_creacion ASC',
    );
    return Future.wait(filas.map((f) => _armarFamilia(db, f)));
  }

  Future<Familia?> leerFamilia(String idFamiliaOff) async {
    final db = await abrir();
    final filas = await db.query(
      'familia',
      where: 'id_familia_off = ?',
      whereArgs: [idFamiliaOff],
      limit: 1,
    );
    if (filas.isEmpty) return null;
    return _armarFamilia(db, filas.first);
  }

  Future<Familia> _armarFamilia(Database db, Map<String, dynamic> f) async {
    final off = f['id_familia_off'] as String;
    final serverId = f['id_servidor'] as int?;

    final filasInt = await db.query(
      'integrante',
      where: 'id_familia_off = ?',
      whereArgs: [off],
      orderBy: 'es_jefe DESC, apellido ASC',
    );
    final integrantes = filasInt.map((i) {
      final base = _objetoDe(i['payload']);
      if (i['uuid_integrante'] != null) {
        base['uuid_integrante'] = i['uuid_integrante'];
      }
      if (i['uuid_familia'] != null) {
        base['uuid_familia'] = i['uuid_familia'];
      }
      return Integrante.desdeJson(base);
    }).toList();

    final filasUbi = await db.query(
      'ubicacion',
      where: 'id_familia_off = ?',
      whereArgs: [off],
      limit: 1,
    );
    final ubicaciones = filasUbi.map((u) {
      final base = _objetoDe(u['payload']);
      if (u['uuid_ubicacion'] != null) {
        base['uuid_ubicacion'] = u['uuid_ubicacion'];
      }
      return UbicacionFamilia.desdeJson(base);
    }).toList();

    return Familia.desdeJson({
      ..._objetoDe(f['payload']),
      'id_familia': serverId,
      'id_familia_off': off,
      if (f['uuid_familia'] != null) 'uuid_familia': f['uuid_familia'],
      'id_formulario': f['id_formulario'],
      'integrantes': integrantes.map((e) => e.toJson()).toList(),
      'ubicaciones': ubicaciones.map((e) => e.toJson()).toList(),
    });
  }

  /// Integrantes de una familia.
  Future<List<Integrante>> leerIntegrantes(String idFamiliaOff) async {
    final db = await abrir();
    final filas = await db.query(
      'integrante',
      where: 'id_familia_off = ?',
      whereArgs: [idFamiliaOff],
      orderBy: 'es_jefe DESC, apellido ASC',
    );
    return filas.map((i) {
      final base = _objetoDe(i['payload']);
      if (i['uuid_integrante'] != null) {
        base['uuid_integrante'] = i['uuid_integrante'];
      }
      if (i['uuid_familia'] != null) {
        base['uuid_familia'] = i['uuid_familia'];
      }
      return Integrante.desdeJson(base);
    }).toList();
  }

  /// Orden de las necesidades: por fecha de alta, tolerante a `NULL`.
  ///
  /// En bases migradas desde la v1 la columna llega vacía; `rowid` desempata
  /// para que el orden siga siendo estable.
  static const String ordenNecesidades =
      "COALESCE(creado_en, '') ASC, rowid ASC";

  /// Necesidades de una familia.
  Future<List<Necesidad>> leerNecesidades(String idFamiliaOff) async {
    final db = await abrir();
    final filas = await db.query(
      'necesidad',
      where: 'id_familia_off = ?',
      whereArgs: [idFamiliaOff],
      orderBy: ordenNecesidades,
    );
    return filas.map((n) {
      final base = _objetoDe(n['payload']);
      if (n['uuid_necesidad'] != null) {
        base['uuid_necesidad'] = n['uuid_necesidad'];
      }
      if (n['uuid_familia'] != null) {
        base['uuid_familia'] = n['uuid_familia'];
      }
      return Necesidad.desdeJson(base);
    }).toList();
  }

  Future<List<Necesidad>> leerNecesidadesFormulario(int idFormulario) async {
    final db = await abrir();
    final filas = await db.query(
      'necesidad',
      where: 'id_formulario = ?',
      whereArgs: [idFormulario],
      orderBy: ordenNecesidades,
    );
    return filas.map((n) {
      final base = _objetoDe(n['payload']);
      if (n['uuid_necesidad'] != null) {
        base['uuid_necesidad'] = n['uuid_necesidad'];
      }
      if (n['uuid_familia'] != null) {
        base['uuid_familia'] = n['uuid_familia'];
      }
      return Necesidad.desdeJson(base);
    }).toList();
  }

  /// Busca integrantes en la caché local por nombre, apellido o documento.
  ///
  /// Es la búsqueda que funciona **sin conexión**: recorre lo ya descargado y
  /// devuelve, junto a la persona, la familia y la localidad donde está, para
  /// poder abrir ese formulario y corregir sin red.
  Future<List<ResultadoLocal>> buscarIntegrantesLocales(
    String termino, {
    int limite = 40,
  }) async {
    final t = normalizar(termino);
    if (t.isEmpty) return const [];

    final db = await abrir();
    final filas = await db.rawQuery('''
      SELECT i.payload       AS i_payload,
             i.id_servidor   AS i_servidor,
             i.id_familia_off AS i_familia_off,
             i.id_familia    AS i_familia,
             f.payload       AS f_payload,
             f.id_servidor   AS f_servidor,
             f.id_formulario AS f_formulario,
             f.id_edan_localidad AS f_edan_localidad
      FROM integrante i
      LEFT JOIN familia f ON f.id_familia_off = i.id_familia_off
      ORDER BY i.es_jefe DESC, i.apellido ASC
    ''');

    final resultados = <ResultadoLocal>[];
    for (final fila in filas) {
      final persona = Integrante.desdeJson(_objetoDe(fila['i_payload']));
      final nombre = normalizar('${persona.nombre} ${persona.apellido}');
      final doc = normalizar(persona.numeroDocumento);
      if (!nombre.contains(t) && !doc.contains(t)) continue;

      final fPayload = _objetoDe(fila['f_payload']);
      final localidad = fPayload['localidad_nombre']?.toString() ?? '';
      resultados.add(
        ResultadoLocal(
          persona: PersonaEncontrada.desdeJson({
            ...persona.toJson(),
            'id_integrante': fila['i_servidor'] as int? ?? 0,
            'id_integrante_off': persona.idIntegranteOff,
            'id_familia':
                fila['i_familia'] as int? ?? fila['f_servidor'] as int?,
            'localidad_nombre': localidad,
            'id_edan_localidad': fila['f_edan_localidad'] as int?,
          }),
          idFamiliaOff: fila['i_familia_off'] as String?,
          idFormulario: fila['f_formulario'] as int?,
          idEdanLocalidad: fila['f_edan_localidad'] as int?,
          localidadNombre: localidad,
          sincronizado: persona.sincronizado,
        ),
      );

      if (resultados.length >= limite) break;
    }
    return resultados;
  }

  // --- escritura: familia + ubicación + integrantes --------------------------

  /// Inserta o actualiza una familia y **encola** el sync en la misma
  /// transacción, para que la UI nunca espere a la red.
  Future<void> guardarFamilia(
    Familia f, {
    required SyncOp op,
    UbicacionFamilia? ubicacion,
  }) async {
    final db = await abrir();
    final off = f.idFamiliaOff!;
    await db.transaction((txn) async {
      await txn.insert('familia', {
        'id_familia_off': off,
        'uuid_familia': f.uuidFamilia,
        'id_servidor': f.idFamilia,
        'id_formulario': f.idFormulario,
        'id_edan_localidad': f.idEdanLocalidad,
        'observacion': f.observacion,
        'fecha_creacion': f.fechaCreacion ?? DateTime.now().toIso8601String(),
        'payload': f.toJsonString(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);

      if (ubicacion != null && ubicacion.idUbicacionOff != null) {
        await txn.insert('ubicacion', {
          'id_ubicacion_off': ubicacion.idUbicacionOff,
          'id_servidor': ubicacion.idUbicacionFamilia,
          'id_familia_off': off,
          'payload': ubicacion.toJsonString(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }

      await _encolar(
        txn,
        tabla: tablaFamilia,
        idOff: off,
        op: op,
        payload: f.toPayloadSync(),
        idFormulario: f.idFormulario,
        idFamiliaOff: off,
        incluirUbicacion: ubicacion,
      );
    });
  }

  Future<void> guardarIntegrante(
    Integrante i, {
    required String idFamiliaOff,
    required SyncOp op,
    int? idFormulario,
  }) async {
    final db = await abrir();
    final off = i.idIntegranteOff!;
    await db.transaction((txn) async {
      await txn.insert('integrante', {
        'id_integrante_off': off,
        'uuid_integrante': i.uuidIntegrante,
        'uuid_familia': i.uuidFamilia,
        'id_servidor': i.idIntegrante,
        'id_familia_off': idFamiliaOff,
        'id_familia': i.idFamilia,
        'nombre': i.nombre,
        'apellido': i.apellido,
        'numero_documento': i.numeroDocumento,
        'es_jefe': i.esJefe ? 1 : 0,
        'fecha_nacimiento': i.fechaNacimiento,
        'id_discapacidad': i.idDiscapacidad,
        'payload': i.toJsonString(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);

      await _encolar(
        txn,
        tabla: tablaIntegrante,
        idOff: off,
        op: op,
        payload: i.toPayloadSync(idFamiliaOff: idFamiliaOff),
        idFormulario: idFormulario,
        idFamiliaOff: idFamiliaOff,
      );
    });
  }

  Future<void> guardarNecesidad(
    Necesidad n, {
    required String idFamiliaOff,
    required SyncOp op,
    int? idFormulario,
  }) async {
    final db = await abrir();
    final off = n.idNecesidadOff!;
    await db.transaction((txn) async {
      await txn.insert('necesidad', {
        'id_necesidad_off': off,
        'uuid_necesidad': n.uuidNecesidad,
        'uuid_familia': n.uuidFamilia,
        'id_servidor': n.idNecesidad,
        'id_familia_off': idFamiliaOff,
        'id_familia': n.idFamilia,
        'id_formulario': idFormulario,
        'id_articulo': n.idArticulo,
        'estado': n.estado ? 1 : 0,
        'creado_en': n.fechaCreacion ?? DateTime.now().toIso8601String(),
        'payload': n.toJsonString(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);

      await _encolar(
        txn,
        tabla: tablaNecesidad,
        idOff: off,
        op: op,
        payload: n.toPayloadSync(idFamiliaOff: idFamiliaOff),
        idFormulario: idFormulario,
        idFamiliaOff: idFamiliaOff,
      );
    });
  }

  /// Marca una entidad local como sincronizada con el id del servidor.
  ///
  /// Actualiza la columna `id_servidor` Y parchea el `payload` (campo
  /// `id_familia`/`id_integrante`/`id_ubicacion_familia`/`id_necesidad`): los
  /// getters `sincronizada` se derivan del payload, así que sin el parche la
  /// fila seguiría "Pendiente" tras un sync exitoso y una edición posterior
  /// encolaría `crear` en vez de `actualizar`. El parche es tolerante: si el
  /// JSON no se puede leer, deja solo la columna (no rompe el sync).
  Future<void> registrarIdServidor({
    required String tabla,
    required String idOff,
    required int idServidor,
  }) async {
    final db = await abrir();
    final nombreTabla = switch (tabla) {
      tablaFamilia => 'familia',
      tablaIntegrante => 'integrante',
      tablaNecesidad => 'necesidad',
      tablaUbicacion => 'ubicacion',
      _ => tabla,
    };
    final campoPayload = switch (tabla) {
      tablaFamilia => 'id_familia',
      tablaIntegrante => 'id_integrante',
      tablaNecesidad => 'id_necesidad',
      tablaUbicacion => 'id_ubicacion_familia',
      _ => 'id_servidor',
    };
    final valores = <String, Object?>{'id_servidor': idServidor};

    try {
      final filas = await db.query(
        nombreTabla,
        columns: ['payload'],
        where: '${columnaIdOff(tabla)} = ?',
        whereArgs: [idOff],
        limit: 1,
      );
      final raw = filas.isEmpty ? null : filas.first['payload'] as String?;
      if (raw != null && raw.isNotEmpty) {
        final d = jsonDecode(raw);
        if (d is Map) {
          final m = d.cast<String, dynamic>();
          m[campoPayload] = idServidor;
          valores['payload'] = jsonEncode(m);
        }
      }
    } catch (_) {}

    await db.update(
      nombreTabla,
      valores,
      where: '${columnaIdOff(tabla)} = ?',
      whereArgs: [idOff],
    );
  }

  /// Resuelve el id del servidor de una entidad local.
  ///
  /// Devuelve `null` si la fila nunca llegó al servidor: en ese caso un borrado
  /// pendiente solo se descarta localmente, sin llamar a la API.
  Future<int?> idServidorDe(String tabla, String idOff) async {
    final db = await abrir();
    final filas = await db.query(
      tablaSqlite(tabla),
      columns: ['id_servidor'],
      where: '${columnaIdOff(tabla)} = ?',
      whereArgs: [idOff],
      limit: 1,
    );
    if (filas.isEmpty) return null;
    return filas.first['id_servidor'] as int?;
  }

  Future<void> eliminarFamilia(String idFamiliaOff) async {
    final db = await abrir();
    await db.transaction((txn) async {
      await txn.delete(
        'integrante',
        where: 'id_familia_off = ?',
        whereArgs: [idFamiliaOff],
      );
      await txn.delete(
        'ubicacion',
        where: 'id_familia_off = ?',
        whereArgs: [idFamiliaOff],
      );
      await txn.delete(
        'necesidad',
        where: 'id_familia_off = ?',
        whereArgs: [idFamiliaOff],
      );
      await txn.delete(
        'familia',
        where: 'id_familia_off = ?',
        whereArgs: [idFamiliaOff],
      );
    });
  }

  Future<void> eliminarIntegrante(String idIntegranteOff) async {
    final db = await abrir();
    await db.delete(
      'integrante',
      where: 'id_integrante_off = ?',
      whereArgs: [idIntegranteOff],
    );
  }

  // --- caché de lectura (eventos / edan / formularios) ----------------------

  Future<void> guardarEdan(List<EdanAprobado> items) async {
    final db = await abrir();
    await db.transaction((txn) async {
      await txn.delete('edan_aprobado');
      for (final e in items) {
        await txn.insert('edan_aprobado', {
          'id_edan': e.idEdan,
          'id_evento_rida': e.idEventoRida,
          'rida_habilitado': e.ridaHabilitado ? 1 : 0,
          'puede_habilitar': e.puedeHabilitar ? 1 : 0,
          'evento_estado_codigo': e.eventoEstadoCodigo,
          'codigo_edan': e.codigoEdan,
          'municipio_nombre': e.municipioNombre,
          'tipo_evento_nombre': e.tipoEventoNombre,
          'fecha_evento': e.fechaEvento,
          'payload': e.toJsonString(),
        });
      }
    });
  }

  Future<List<EdanAprobado>> leerEdan() async {
    final db = await abrir();
    final filas = await db.query(
      'edan_aprobado',
      orderBy: 'rida_habilitado DESC, fecha_evento DESC',
    );
    return filas
        .map((f) => EdanAprobado.desdeJson(_objetoDe(f['payload'])))
        .toList();
  }

  Future<void> guardarEvento(EventoRida e) async {
    final db = await abrir();
    await db.insert('evento', {
      'id_evento_rida': e.idEventoRida,
      'id_edan': e.idEdan,
      'estado_codigo': e.estado.codigo,
      'anulado': e.anulado ? 1 : 0,
      'payload': e.toJsonString(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<EventoRida?> leerEvento(int idEventoRida) async {
    final db = await abrir();
    final filas = await db.query(
      'evento',
      where: 'id_evento_rida = ?',
      whereArgs: [idEventoRida],
      limit: 1,
    );
    if (filas.isEmpty) return null;
    final base = _objetoDe(filas.first['payload']);
    // Offline: las localidades no viajan en el payload del evento (se guardan
    // como formularios). Se inyectan desde la tabla `formulario` para que el
    // detalle del RIDA funcione sin red.
    if (base['localidades'] is! List ||
        (base['localidades'] as List).isEmpty) {
      final forms = await leerFormulariosDeEvento(idEventoRida);
      if (forms.isNotEmpty) {
        base['localidades'] = forms
            .map(
              (f) => <String, dynamic>{
                'id_formulario': f.idFormulario,
                'id_edan_localidad': f.idEdanLocalidad,
                'id_edan': f.idEdan,
                'id_evento_rida': idEventoRida,
                'localidad': f.localidadNombre,
                'localidad_nombre': f.localidadNombre,
                'id_departamento': f.idDepartamento,
                'id_municipio': f.idMunicipio,
                'departamento_nombre': f.departamentoNombre,
                'municipio_nombre': f.municipioNombre,
                'estado_codigo': f.estado,
                'estado_nombre': f.estado,
                'n_familias': f.nFamilias,
                'n_integrantes': f.nIntegrantes,
                'n_necesidades': f.nNecesidades,
                'codigo_edan': f.codigoEdan,
              },
            )
            .toList();
      }
    }
    return EventoRida.desdeJson(base);
  }

  Future<void> guardarFormulario(FormularioRida f) async {
    final db = await abrir();
    await db.insert('formulario', {
      'id_formulario': f.idFormulario,
      'id_evento_rida': f.idEventoRida,
      'id_edan_localidad': f.idEdanLocalidad,
      'localidad_nombre': f.localidadNombre,
      'estado_codigo': f.estado,
      'payload': f.toJsonString(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<FormularioRida?> leerFormulario(int idFormulario) async {
    final db = await abrir();
    final filas = await db.query(
      'formulario',
      where: 'id_formulario = ?',
      whereArgs: [idFormulario],
      limit: 1,
    );
    if (filas.isEmpty) return null;
    return FormularioRida.desdeJson(_objetoDe(filas.first['payload']));
  }

  Future<List<FormularioRida>> leerFormulariosDeEvento(int idEventoRida) async {
    final db = await abrir();
    final filas = await db.query(
      'formulario',
      where: 'id_evento_rida = ?',
      whereArgs: [idEventoRida],
    );
    return filas
        .map((f) => FormularioRida.desdeJson(_objetoDe(f['payload'])))
        .toList();
  }

  /// Necesidades ya existentes en el servidor, buscadas por `id_servidor`.
  Future<List<Necesidad>> leerNecesidadesPorServidor(int idFamilia) async {
    final db = await abrir();
    final filas = await db.query(
      'necesidad',
      where: 'id_familia = ?',
      whereArgs: [idFamilia],
      orderBy: ordenNecesidades,
    );
    return filas.map((n) {
      final base = _objetoDe(n['payload']);
      if (n['uuid_necesidad'] != null) {
        base['uuid_necesidad'] = n['uuid_necesidad'];
      }
      if (n['uuid_familia'] != null) {
        base['uuid_familia'] = n['uuid_familia'];
      }
      return Necesidad.desdeJson(base);
    }).toList();
  }

  /// Cachea una familia que ya tiene id del servidor, sin encolar sync.
  ///
  /// La familia entra con su id remoto; si además trae `id_familia_off` (el
  /// backend lo devuelve) se respeta como PK local para que los integrantes
  /// descargados enlacen correctamente.
  Future<void> persistirFamiliaRemota(Familia f) async {
    final off = f.idFamiliaOff;
    final serverId = f.idFamilia;
    if (off == null || serverId == null) return;
    final db = await abrir();
    await db.transaction((txn) async {
      await txn.insert('familia', {
        'id_familia_off': off,
        'uuid_familia': f.uuidFamilia,
        'id_servidor': serverId,
        'id_formulario': f.idFormulario,
        'id_edan_localidad': f.idEdanLocalidad,
        'observacion': f.observacion,
        'fecha_creacion': f.fechaCreacion ?? DateTime.now().toIso8601String(),
        'payload': f.toJsonString(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);

      for (final i in f.integrantes) {
        if (i.idIntegranteOff == null) continue;
        await txn.insert('integrante', {
          'id_integrante_off': i.idIntegranteOff,
          'uuid_integrante': i.uuidIntegrante,
          'uuid_familia': i.uuidFamilia,
          'id_servidor': i.idIntegrante,
          'id_familia_off': off,
          'id_familia': serverId,
          'nombre': i.nombre,
          'apellido': i.apellido,
          'numero_documento': i.numeroDocumento,
          'es_jefe': i.esJefe ? 1 : 0,
          'fecha_nacimiento': i.fechaNacimiento,
          'id_discapacidad': i.idDiscapacidad,
          'payload': i.toJsonString(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }

      for (final u in f.ubicaciones) {
        if (u.idUbicacionOff == null) continue;
        await txn.insert('ubicacion', {
          'id_ubicacion_off': u.idUbicacionOff,
          'uuid_ubicacion': u.uuidUbicacion,
          'id_servidor': u.idUbicacionFamilia,
          'id_familia_off': off,
          'payload': u.toJsonString(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  /// Cachea una necesidad remota, sin encolar sync.
  Future<void> persistirNecesidadRemota(Necesidad n) async {
    final off = n.idNecesidadOff;
    if (off == null) return;
    final db = await abrir();
    await db.insert('necesidad', {
      'id_necesidad_off': off,
      'uuid_necesidad': n.uuidNecesidad,
      'uuid_familia': n.uuidFamilia,
      'id_servidor': n.idNecesidad,
      'id_familia_off': n.idFamiliaOff ?? '',
      'id_familia': n.idFamilia,
      'id_formulario': n.idFormulario,
      'id_articulo': n.idArticulo,
      'estado': n.estado ? 1 : 0,
      'creado_en': n.fechaCreacion ?? DateTime.now().toIso8601String(),
      'payload': n.toJsonString(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // --- cola offline ---------------------------------------------------------

  Future<void> _encolar(
    Transaction txn, {
    required String tabla,
    required String idOff,
    required SyncOp op,
    required Map<String, dynamic> payload,
    int? idFormulario,
    String? idFamiliaOff,
    UbicacionFamilia? incluirUbicacion,
  }) async {
    // Colapsa operaciones: una familia creada y luego editada es un solo UPSERT.
    final existentes = await txn.query(
      'sync_operacion',
      where: 'tabla = ? AND id_off = ?',
      whereArgs: [tabla, idOff],
    );
    if (existentes.isNotEmpty) {
      await txn.update(
        'sync_operacion',
        {'op': op.name, 'payload': _jsonDe(payload)},
        where: 'id = ?',
        whereArgs: [existentes.first['id']],
      );
    } else {
      await txn.insert('sync_operacion', {
        'tabla': tabla,
        'id_off': idOff,
        'op': op.name,
        'payload': _jsonDe(payload),
        'id_formulario': idFormulario,
        'id_familia_off': idFamiliaOff,
        'creado_en': DateTime.now().toIso8601String(),
      });
    }

    if (incluirUbicacion != null && incluirUbicacion.idUbicacionOff != null) {
      await _encolar(
        txn,
        tabla: tablaUbicacion,
        idOff: incluirUbicacion.idUbicacionOff!,
        op: SyncOp.crear,
        payload: incluirUbicacion.toPayloadSync(
          idFamiliaOff: idFamiliaOff ?? '',
        ),
        idFormulario: idFormulario,
        idFamiliaOff: idFamiliaOff,
      );
    }
  }

  String _jsonDe(Map<String, dynamic> m) => jsonEncode(m);

  /// Operaciones pendientes, ordenadas por antigüedad.
  Future<List<SyncOperacion>> leerPendientes() async {
    final db = await abrir();
    final filas = await db.query('sync_operacion', orderBy: 'id ASC');
    return filas.map(SyncOperacion.desdeFila).toList();
  }

  Future<int> contarPendientes() async {
    final db = await abrir();
    final r = await db.rawQuery('SELECT COUNT(*) AS c FROM sync_operacion');
    return (r.first['c'] as int?) ?? 0;
  }

  Future<void> marcarOperacionSincronizada(int id) async {
    final db = await abrir();
    await db.delete('sync_operacion', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> marcarErrorOperacion(int id, String error) async {
    final db = await abrir();
    await db.rawUpdate(
      'UPDATE sync_operacion SET intentos = intentos + 1, ultimo_error = ? WHERE id = ?',
      [error, id],
    );
  }

  Future<void> limpiarCola() async {
    final db = await abrir();
    await db.delete('sync_operacion');
  }

  /// Elimina una necesidad local.
  Future<void> eliminarNecesidad(String idNecesidadOff) async {
    final db = await abrir();
    await db.delete(
      'necesidad',
      where: 'id_necesidad_off = ?',
      whereArgs: [idNecesidadOff],
    );
  }

  /// Id del servidor de una entidad, dentro de una transacción en curso.
  Future<int?> _idServidorEnTransaccion(
    Transaction txn,
    String tabla,
    String idOff,
  ) async {
    final filas = await txn.query(
      tablaSqlite(tabla),
      columns: ['id_servidor'],
      where: '${columnaIdOff(tabla)} = ?',
      whereArgs: [idOff],
      limit: 1,
    );
    if (filas.isEmpty) return null;
    return filas.first['id_servidor'] as int?;
  }

  /// Marca una entidad para borrado en el servidor.
  ///
  /// Borra la fila local de inmediato (la UI debe reflejar el cambio al toque)
  /// y deja en la cola una operación `eliminar` que lleva **el id del servidor
  /// ya capturado**: al borrarse la fila, el sync ya no podría resolverlo.
  /// Los hijos de una familia se borran con ella sin generar operaciones
  /// propias: el backend los elimina en cascada.
  Future<void> marcarEliminacion(
    String tabla,
    String idOff, {
    String? idFamiliaOff,
    int? idFormulario,
  }) async {
    final db = await abrir();
    await db.transaction((txn) async {
      final idServidor = await _idServidorEnTransaccion(txn, tabla, idOff);
      final payload = jsonEncode({'id_servidor': idServidor});
      final existentes = await txn.query(
        'sync_operacion',
        where: 'tabla = ? AND id_off = ?',
        whereArgs: [tabla, idOff],
      );

      switch (tabla) {
        case tablaFamilia:
          for (final t in ['integrante', 'ubicacion', 'necesidad', 'familia']) {
            await txn.delete(
              t,
              where: 'id_familia_off = ?',
              whereArgs: [idOff],
            );
          }
          // La familia arrastra a sus hijos: sus operaciones propias se van con
          // ella, o el sync intentaría subir integrantes de una familia borrada.
          for (final t in [tablaIntegrante, tablaUbicacion, tablaNecesidad]) {
            await txn.delete(
              'sync_operacion',
              where: 'tabla = ? AND id_familia_off = ?',
              whereArgs: [t, idOff],
            );
          }
        case tablaIntegrante:
          await txn.delete(
            'integrante',
            where: 'id_integrante_off = ?',
            whereArgs: [idOff],
          );
        case tablaNecesidad:
          await txn.delete(
            'necesidad',
            where: 'id_necesidad_off = ?',
            whereArgs: [idOff],
          );
      }

      // Nunca llegó al servidor (solo hay un `crear` pendiente y no tiene id):
      // no hay nada que borrar allá, se descarta sin generar operación.
      final nuncaSubido =
          idServidor == null &&
          existentes.isNotEmpty &&
          existentes.first['op'] == SyncOp.crear.name;
      if (nuncaSubido) {
        await txn.delete(
          'sync_operacion',
          where: 'tabla = ? AND id_off = ?',
          whereArgs: [tabla, idOff],
        );
        return;
      }

      if (existentes.isNotEmpty) {
        await txn.update(
          'sync_operacion',
          {'op': SyncOp.eliminar.name, 'payload': payload},
          where: 'id = ?',
          whereArgs: [existentes.first['id']],
        );
      } else {
        await txn.insert('sync_operacion', {
          'tabla': tabla,
          'id_off': idOff,
          'op': SyncOp.eliminar.name,
          'payload': payload,
          'id_formulario': idFormulario,
          'id_familia_off': idFamiliaOff,
          'creado_en': DateTime.now().toIso8601String(),
        });
      }
    });
  }

  /// Atajo de [marcarEliminacion] para una familia.
  Future<void> marcarEliminacionFamilia(String idFamiliaOff) =>
      marcarEliminacion(tablaFamilia, idFamiliaOff, idFamiliaOff: idFamiliaOff);

  /// Verifica que la cola no tenga operaciones huérfanas (entidad borrada local
  /// sin llegar al servidor).
  ///
  /// Las operaciones `eliminar` se conservan siempre: su fila ya no existe en
  /// SQLite por diseño, y el backend es quien debe recibir el borrado.
  Future<void> depurarCola() async {
    final db = await abrir();
    await db.rawDelete(
      '''
      DELETE FROM sync_operacion
      WHERE op != ?
        AND tabla = ? AND id_off NOT IN (SELECT id_familia_off FROM familia)
    ''',
      [SyncOp.eliminar.name, tablaFamilia],
    );
    await db.rawDelete(
      '''
      DELETE FROM sync_operacion
      WHERE op != ?
        AND tabla = ? AND id_off NOT IN (SELECT id_integrante_off FROM integrante)
    ''',
      [SyncOp.eliminar.name, tablaIntegrante],
    );
    await db.rawDelete(
      '''
      DELETE FROM sync_operacion
      WHERE op != ?
        AND tabla = ? AND id_off NOT IN (SELECT id_necesidad_off FROM necesidad)
    ''',
      [SyncOp.eliminar.name, tablaNecesidad],
    );
    await db.rawDelete(
      '''
      DELETE FROM sync_operacion
      WHERE op != ?
        AND tabla = ? AND id_off NOT IN (SELECT id_ubicacion_off FROM ubicacion)
    ''',
      [SyncOp.eliminar.name, tablaUbicacion],
    );
  }
}
