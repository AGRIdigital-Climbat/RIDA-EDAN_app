# Arquitectura robusta Flutter offline-first para formularios dinámicos, sincronización y fotografías

> **Objetivo:** servir como boceto técnico para una aplicación Flutter que captura formularios con secciones habilitables/deshabilitables, preguntas o hijos dentro de cada sección, creación offline, edición específica online/offline, consulta ligera de estados y sincronización independiente de fotografías.
>
> Los nombres de rutas HTTP y algunas columnas son ejemplos. Deben adaptarse al contrato real de tu API. Los fragmentos muestran una arquitectura coherente y las funciones principales; no son una aplicación completa lista para compilar sin integrar los nombres de tus modelos, endpoints y autenticación.

## 1. Decisiones de diseño

1. **Offline-first:** la pantalla lee de SQLite. Las peticiones HTTP actualizan la base local, pero la interfaz no depende de una petición para abrir o guardar un formulario.
2. **Un UUID estable por entidad:** formulario, sección, hijo/respuesta y fotografía tienen su propio UUID. No se genera un UUID nuevo al reintentar una operación.
3. **Conservar ID y UUID:** los `id` numéricos o del servidor sirven para relacionarse con la API y la base remota; el UUID sirve para correlacionar la misma entidad entre dispositivos, base local y servidor. En un registro descargado se guardan ambos.
4. **El POST de un formulario envía el UUID en la cabecera** y la estructura anidada de secciones e hijos en el cuerpo. En este ejemplo la cabecera se llama `uuid`; si el backend espera otra denominación, usar exactamente la acordada.
5. **El GET trae `id` y `uuid`:** nunca se deben reconstruir los UUID a partir del ID ni descartarlos porque el servidor también tenga un ID numérico.
6. **La cola de salida (outbox) es persistente:** cada cambio que todavía debe llegar al servidor se registra en SQLite. No basta con una lista Dart en memoria ni con un booleano general `sincronizado`.
7. **Los estados de negocio y de sincronización son distintos:** por ejemplo, estado de negocio `0 = borrador`, `2 = enviado`; estado de sincronización `pending_create`, `pending_update`, `synced`, `conflict`, etc.
8. **Las fotos son archivos más metadatos:** el binario queda en almacenamiento persistente de la aplicación y una tabla separada registra UUID, formulario, UUID/nombre de sección, ruta local, hash, ID remoto y estado de subida.
9. **Toda escritura local relacionada se hace en una transacción:** actualizar las respuestas y registrar la operación pendiente debe ocurrir como una sola unidad.
10. **Reintentar no debe duplicar:** el UUID identifica la entidad; una clave de idempotencia identifica una operación HTTP concreta. Son funciones relacionadas, pero no son la misma cosa.

La guía oficial de Flutter describe el repositorio como punto de acceso único a los datos, combinando fuentes locales y remotas. También advierte que el trabajo en segundo plano debe ajustarse al sistema operativo y al consumo de batería.

Referencias:
- Flutter, Offline-first support: https://docs.flutter.dev/app-architecture/design-patterns/offline-first
- Flutter, arquitectura de aplicaciones: https://docs.flutter.dev/app-architecture
- `connectivity_plus`: la conexión Wi-Fi/móvil no garantiza que Internet o la API respondan: https://pub.dev/packages/connectivity_plus
- `image_picker`: recuperación de imágenes perdidas en Android y archivos temporales: https://pub.dev/packages/image_picker
- `path_provider`: directorios persistentes de la aplicación: https://pub.dev/packages/path_provider
- `sqflite`: https://pub.dev/packages/sqflite
- `dio`: https://pub.dev/packages/dio
- HTTP Semantics (PUT, ETag, If-Match): https://datatracker.ietf.org/doc/html/rfc9110
- Borrador IETF de Idempotency-Key: https://datatracker.ietf.org/doc/draft-ietf-httpapi-idempotency-key-header/

---

## 2. Arquitectura y responsabilidades

```text
lib/
├── app/
│   └── app.dart
├── core/
│   ├── network/
│   │   └── api_client.dart
│   ├── errors/
│   │   └── app_exception.dart
│   └── utils/
│       └── date_utils.dart
├── data/
│   ├── local/
│   │   ├── app_database.dart
│   │   ├── form_local_data_source.dart
│   │   ├── photo_local_data_source.dart
│   │   └── outbox_data_source.dart
│   ├── remote/
│   │   └── report_api.dart
│   ├── models/
│   │   ├── report_dto.dart
│   │   └── sync_state.dart
│   └── repositories/
│       └── report_repository.dart
├── features/
│   └── report_form/
│       ├── report_form_page.dart
│       ├── report_form_view_model.dart
│       └── section_rules.dart
└── sync/
    ├── sync_manager.dart
    ├── sync_lock.dart
    └── sync_result.dart
```

### Qué hace cada capa

- **Widget/UI:** muestra datos, invoca funciones del ViewModel y presenta estados de conexión/sincronización. No hace peticiones HTTP directamente.
- **ViewModel/Controller:** orquesta acciones de pantalla: cargar, guardar borrador, enviar, capturar foto.
- **Repository:** única puerta de acceso de la función a los datos. Lee SQLite, guarda cambios y decide cuándo encolar sincronización.
- **Local data source:** SQL y transacciones de SQLite.
- **API service:** serializa solicitudes y maneja HTTP. No decide reglas del formulario.
- **SyncManager:** procesa la outbox, descarga estados/cambios y resuelve dependencias.
- **Photo service:** persiste archivos de imagen y sincroniza cada foto como entidad independiente.

---

## 3. Dependencias

Instala las dependencias con:

```bash
flutter pub add sqflite path path_provider dio uuid connectivity_plus image_picker crypto mime http_parser
```

- `sqflite`: persistencia relacional local.
- `path_provider` y `path`: directorios y rutas.
- `dio`: peticiones HTTP y transferencia multipart.
- `uuid`: identificadores estables.
- `connectivity_plus`: detectar cambios en el tipo de conexión; no reemplaza el manejo de errores HTTP.
- `image_picker`: cámara/galería.
- `crypto`: hash SHA-256 para verificar archivo/duplicados.
- `mime` / `http_parser`: tipos MIME si necesitas construirlos explícitamente.

Los ejemplos usan `sqflite`, por simplicidad y para mostrar SQL visible. También se puede implementar con Drift, que añade consultas tipadas, generación de código y flujos reactivos. La arquitectura no depende de una librería concreta.

---

## 4. Modelo de IDs: ID remoto y UUID local

Cada entidad sincronizable conserva ambos campos:

| Entidad | ID remoto | UUID estable | Padre por UUID | Uso |
|---|---|---|---|---|
| Formulario | `remote_id` nullable | `form_uuid` | — | Identidad del formulario |
| Sección | `remote_id` nullable | `section_uuid` | `form_uuid` | Relación con el formulario |
| Hijo/respuesta | `remote_id` nullable | `child_uuid` | `section_uuid` y `form_uuid` | Identidad de cada campo/ítem |
| Foto | `remote_id` nullable | `photo_uuid` | `form_uuid`, `section_uuid`, opcional `child_uuid` | Archivo asociado a una ubicación del formulario |

**Reglas obligatorias:**

- Crear el UUID una sola vez al crear la entidad y persistirlo inmediatamente.
- No sustituirlo por el ID remoto después del POST. Guardar el ID remoto adicionalmente.
- Una respuesta GET que tenga `{ "id": 21, "uuid": "..." }` se reconcilia por UUID y después actualiza el ID; no se inserta automáticamente como una entidad nueva por el solo hecho de que no se haya encontrado su ID local.
- Si hay entidades remotas antiguas sin UUID, acordar un mecanismo de migración o asignación con el backend. No improvisar UUID diferentes en cada descarga.
- UUID únicos en cada nivel. El UUID del formulario no sustituye al UUID de sección, hijo ni foto.

### Cabecera de creación e idempotencia

Ejemplo de solicitud POST:

```http
POST /api/reportes
Content-Type: application/json
uuid: 4a96f139-bb17-4e1b-97d4-3b2d4a9c61e2
Idempotency-Key: 1da5d5ed-fc04-4d49-bf23-3d4f0c1920b1
```

- `uuid`: UUID de la entidad formulario, según el contrato requerido por tu API.
- `Idempotency-Key`: UUID de la operación HTTP para que una repetición del mismo POST no cree un duplicado. El servidor debe implementar idempotencia para que esta cabecera tenga efecto.
- El cuerpo lleva también UUIDs de secciones e hijos. El servidor debe devolver esos UUID junto con IDs remotos para confirmar el mapeo.
- Si la API no soporta `Idempotency-Key`, la alternativa mínima es una restricción única por UUID en el servidor y un POST idempotente basado en ese UUID.

**No es correcto prometer que POST/GET/PUT “jamás fallarán” solo por enviar UUID.** Los UUID evitan ambigüedades de identidad y ayudan a evitar duplicados, pero todavía pueden ocurrir timeouts, validaciones, permisos insuficientes, conflictos de versión, servidor caído o errores de contrato. La aplicación debe soportarlos.

---

## 5. Esquema de JSON

### 5.1 Payload de un formulario

El siguiente formato es ilustrativo. Adáptalo a los nombres de campos que ya expone tu backend.

```json
{
  "id": 145,
  "uuid": "4a96f139-bb17-4e1b-97d4-3b2d4a9c61e2",
  "estado": 0,
  "version": 3,
  "updated_at": "2026-10-12T15:30:00Z",
  "sections": [
    {
      "id": 31,
      "uuid": "a2b3c4d5-1111-4444-8888-123456789abc",
      "nombre": "Datos generales",
      "habilitada": true,
      "children": [
        {
          "id": 21,
          "uuid": "b2b3c4d5-2222-4444-8888-123456789abc",
          "campo": "comunidad",
          "tipo": "texto",
          "valor": "Chojñapata"
        }
      ]
    }
  ]
}
```

Para un registro nuevo, los `id` remotos pueden omitirse o ser `null`, según el contrato. Los UUID deben existir antes de intentar el POST.

### 5.2 Edición de campos específicos

Si tu API acepta ediciones parciales mediante PUT por diseño, puede acordarse un formato explícito de parche. En HTTP estándar, `PUT` normalmente representa reemplazar el recurso; para cambios parciales suele ser más claro `PATCH`. Si mantienes `PUT`, **documenta que el backend fusiona los campos recibidos y no elimina los omitidos**.

Ejemplo de contenido parcial:

```json
{
  "uuid": "4a96f139-bb17-4e1b-97d4-3b2d4a9c61e2",
  "version": 3,
  "sections": [
    {
      "id": 31,
      "uuid": "a2b3c4d5-1111-4444-8888-123456789abc",
      "children": [
        {
          "id": 21,
          "uuid": "b2b3c4d5-2222-4444-8888-123456789abc",
          "campo": "comunidad",
          "valor": "Chojñapata Nueva"
        }
      ]
    }
  ]
}
```

Si el servidor exige un PUT de reemplazo completo, la app debe construir y enviar la representación completa del recurso. No envíes arbitrariamente una estructura parcial con un endpoint PUT que interpreta los campos omitidos como eliminación.

---

## 6. Estados: no mezclar negocio y sincronización

### Estado de negocio

Los códigos reales los define tu backend. Ejemplo:

- `0`: borrador.
- `2`: enviado.
- otros códigos: revisión, aprobado, rechazado, cerrado, etc.

### Estado local de sincronización

Ejemplo de valores:

- `synced`: datos locales confirmados en servidor.
- `pending_create`: formulario aún no existe en servidor.
- `pending_update`: cambios locales por enviar.
- `pending_submit`: usuario solicitó enviar; falta confirmación remota.
- `conflict`: el servidor ha cambiado y no se puede fusionar automáticamente.
- `failed`: error que requiere atención o reintento controlado.

### Ejemplo crítico: borrador local enviado sin conexión

No marques inmediatamente `estado_servidor = 2`: el servidor no confirmó el envío. Guarda en local la intención de envío.

```json
{
  "form_uuid": "4a96f139-bb17-4e1b-97d4-3b2d4a9c61e2",
  "remote_id": null,
  "estado_servidor": null,
  "estado_local_ui": "pendiente_de_envio",
  "estado_sync": "pending_create",
  "pending_submit": true
}
```

Al volver la conexión:

1. POST del formulario, con UUID en cabecera y secciones/hijos en el cuerpo.
2. Guardar ID remoto y mapeos de UUIDs de secciones/hijos.
3. Subir las fotos requeridas.
4. Ejecutar el endpoint de envío o transición a estado `2`.
5. Marcar `estado_servidor = 2` y `estado_sync = synced` solo con respuesta confirmada.

Si la API permite crear directamente en estado 2, puede omitirse una etapa; eso depende de las reglas del backend. Si el registro ya existía en servidor en estado 0, no hacer POST de creación: subir los cambios pendientes y ejecutar el envío.

---

## 7. SQLite: tablas sugeridas

Una estructura mínima, ajustable al modelo real:

### `forms`

- `uuid TEXT PRIMARY KEY`: UUID local inmutable.
- `remote_id INTEGER NULL UNIQUE`: ID de la API.
- `business_state INTEGER NULL`: estado remoto conocido.
- `sync_state TEXT NOT NULL`: estado de sincronización local.
- `server_version TEXT NULL`: versión o ETag del servidor.
- `payload_json TEXT NOT NULL`: campos del formulario que no se normalizaron.
- `pending_submit INTEGER NOT NULL DEFAULT 0`.
- `is_deleted INTEGER NOT NULL DEFAULT 0`: marca de borrado lógico.
- `updated_local TEXT NOT NULL`.
- `updated_server TEXT NULL`.
- `last_sync_error TEXT NULL`.

### `form_sections`

- `uuid TEXT PRIMARY KEY`.
- `remote_id INTEGER NULL`.
- `form_uuid TEXT NOT NULL`.
- `section_name TEXT NOT NULL`: nombre visible, útil para mostrar, no identidad única.
- `enabled INTEGER NOT NULL`.
- `payload_json TEXT NOT NULL`.
- `sync_state TEXT NOT NULL`.
- `is_deleted INTEGER NOT NULL DEFAULT 0`.

### `form_children`

- `uuid TEXT PRIMARY KEY`.
- `remote_id INTEGER NULL`.
- `form_uuid TEXT NOT NULL`.
- `section_uuid TEXT NOT NULL`.
- `field_key TEXT NOT NULL`.
- `payload_json TEXT NOT NULL`.
- `sync_state TEXT NOT NULL`.
- `is_deleted INTEGER NOT NULL DEFAULT 0`.

### `photos` — tabla independiente

- `uuid TEXT PRIMARY KEY`: UUID de la foto, fijo durante todos los reintentos.
- `remote_id INTEGER NULL`.
- `form_uuid TEXT NOT NULL`.
- `section_uuid TEXT NOT NULL`: relación estable.
- `section_name TEXT NOT NULL`: copia del nombre en el momento de la captura para trazabilidad/visualización.
- `child_uuid TEXT NULL`: opcional si la foto corresponde a una pregunta hija específica.
- `local_path TEXT NOT NULL`: ruta persistente en el dispositivo.
- `file_name TEXT NOT NULL`.
- `mime_type TEXT NOT NULL`.
- `size_bytes INTEGER NOT NULL`.
- `sha256 TEXT NOT NULL`.
- `upload_state TEXT NOT NULL`: `pending`, `uploading`, `synced`, `failed`, `pending_delete`.
- `is_deleted INTEGER NOT NULL DEFAULT 0`.
- `created_at TEXT NOT NULL`.
- `last_error TEXT NULL`.

**Importante:** guarda el UUID de sección además del nombre. Los nombres pueden repetirse, traducirse o cambiar; el UUID es la relación fiable. Guarda el nombre como metadato informativo. No uses el nombre de la sección como clave primaria ni como única asociación de la foto.

### `sync_outbox` — cola de operaciones

- `operation_uuid TEXT PRIMARY KEY`.
- `form_uuid TEXT NOT NULL`.
- `entity_type TEXT NOT NULL`: `form`, `section`, `child`, `photo`.
- `entity_uuid TEXT NOT NULL`.
- `operation_type TEXT NOT NULL`: `create`, `update`, `submit`, `delete`, `upload_photo`, `delete_photo`.
- `payload_json TEXT NULL`.
- `idempotency_key TEXT NOT NULL`.
- `status TEXT NOT NULL`: `pending`, `processing`, `failed`, `done`, `conflict`.
- `attempts INTEGER NOT NULL DEFAULT 0`.
- `next_retry_at TEXT NULL`.
- `depends_on TEXT NULL`: operation UUID previa si hay dependencia.
- `last_error TEXT NULL`.
- `created_at TEXT NOT NULL`.
- `updated_at TEXT NOT NULL`.

### `sync_metadata`

- `key TEXT PRIMARY KEY`.
- `value TEXT NOT NULL`.

Guarda aquí el cursor de estados/cambios, la fecha de última sincronización, versión de esquema descargada y, si la app admite varios usuarios, el contexto del usuario o tenant al que pertenece la sincronización.

---

## 8. SQL inicial de ejemplo

Archivo `lib/data/local/app_database.dart` (esqueleto con `sqflite`):

```dart
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;
  Future<Database> get database async => _db ??= await _open();

  Future<Database> _open() async {
    final base = await getDatabasesPath();
    return openDatabase(
      p.join(base, 'offline_forms.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE forms (
            uuid TEXT PRIMARY KEY,
            remote_id INTEGER UNIQUE,
            business_state INTEGER,
            sync_state TEXT NOT NULL,
            server_version TEXT,
            payload_json TEXT NOT NULL,
            pending_submit INTEGER NOT NULL DEFAULT 0,
            is_deleted INTEGER NOT NULL DEFAULT 0,
            updated_local TEXT NOT NULL,
            updated_server TEXT,
            last_sync_error TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE form_sections (
            uuid TEXT PRIMARY KEY,
            remote_id INTEGER,
            form_uuid TEXT NOT NULL,
            section_name TEXT NOT NULL,
            enabled INTEGER NOT NULL DEFAULT 1,
            payload_json TEXT NOT NULL,
            sync_state TEXT NOT NULL,
            is_deleted INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE form_children (
            uuid TEXT PRIMARY KEY,
            remote_id INTEGER,
            form_uuid TEXT NOT NULL,
            section_uuid TEXT NOT NULL,
            field_key TEXT NOT NULL,
            payload_json TEXT NOT NULL,
            sync_state TEXT NOT NULL,
            is_deleted INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE photos (
            uuid TEXT PRIMARY KEY,
            remote_id INTEGER,
            form_uuid TEXT NOT NULL,
            section_uuid TEXT NOT NULL,
            section_name TEXT NOT NULL,
            child_uuid TEXT,
            local_path TEXT NOT NULL,
            file_name TEXT NOT NULL,
            mime_type TEXT NOT NULL,
            size_bytes INTEGER NOT NULL,
            sha256 TEXT NOT NULL,
            upload_state TEXT NOT NULL,
            is_deleted INTEGER NOT NULL DEFAULT 0,
            created_at TEXT NOT NULL,
            last_error TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE sync_outbox (
            operation_uuid TEXT PRIMARY KEY,
            form_uuid TEXT NOT NULL,
            entity_type TEXT NOT NULL,
            entity_uuid TEXT NOT NULL,
            operation_type TEXT NOT NULL,
            payload_json TEXT,
            idempotency_key TEXT NOT NULL,
            status TEXT NOT NULL,
            attempts INTEGER NOT NULL DEFAULT 0,
            next_retry_at TEXT,
            depends_on TEXT,
            last_error TEXT,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
        await db.execute('CREATE INDEX idx_outbox_ready ON sync_outbox(status, next_retry_at, created_at)');
        await db.execute('CREATE INDEX idx_sections_form ON form_sections(form_uuid)');
        await db.execute('CREATE INDEX idx_children_section ON form_children(section_uuid)');
        await db.execute('CREATE INDEX idx_photos_form ON photos(form_uuid, upload_state)');
        await db.execute('CREATE INDEX idx_photos_section ON photos(section_uuid)');
        await db.execute('''
          CREATE TABLE sync_metadata (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        // Añade migraciones versionadas aquí. No borres y recrees la base
        // de producción: podrías perder borradores o fotos pendientes.
      },
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }
}
```

Para una aplicación real, añade migraciones explícitas por versión, manejo de errores de disco lleno, política de retención, índices adicionales y pruebas de migración. No uses `onUpgrade` para borrar datos y crear todo nuevamente.

---

## 9. Cliente HTTP centralizado

No crees una instancia HTTP distinta en cada pantalla. Centraliza URL base, timeout, autenticación, encabezados y registro de errores.

Archivo `lib/core/network/api_client.dart`:

```dart
import 'package:dio/dio.dart';

class ApiClient {
  ApiClient({required String baseUrl, required Future<String?> Function() tokenProvider})
      : _tokenProvider = tokenProvider {
    dio = Dio(BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 60),
      receiveTimeout: const Duration(seconds: 45),
      headers: {'Accept': 'application/json'},
    ));

    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await _tokenProvider();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
    ));
  }

  late final Dio dio;
  final Future<String?> Function() _tokenProvider;
}
```

No registres contraseñas, tokens ni datos personales en logs. El token se debe obtener de un mecanismo de almacenamiento apropiado para credenciales, no de un archivo de texto compartido.

---

## 10. Funciones del servicio remoto (GET, POST, PUT, estado y fotos)

Archivo `lib/data/remote/report_api.dart`:

```dart
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:http_parser/http_parser.dart';
import '../../core/network/api_client.dart';

class ReportApi {
  ReportApi(this._client);
  final ApiClient _client;

  // GET inicial: configuración, catálogos y/o formularios asignados.
  // No debería ejecutarse en cada cambio de pantalla.
  Future<Map<String, dynamic>> getBootstrap() async {
    final response = await _client.dio.get('/bootstrap');
    return Map<String, dynamic>.from(response.data as Map);
  }

  // GET ligero: consulta solo el inventario de IDs, UUIDs, estados y versiones.
  Future<Map<String, dynamic>> getStates({String? cursor}) async {
    final response = await _client.dio.get(
      '/reportes/estados',
      queryParameters: {if (cursor != null) 'cursor': cursor},
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  // GET detalle por ID remoto, conservando y validando el UUID.
  Future<Map<String, dynamic>> getReport({
    required int remoteId,
    required String formUuid,
  }) async {
    final response = await _client.dio.get(
      '/reportes/$remoteId',
      queryParameters: {'uuid': formUuid},
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  // POST creación: UUID de FORMULARIO en cabecera; el body contiene
  // el formulario, secciones e hijos, todos con sus UUID estables.
  Future<Map<String, dynamic>> createReport({
    required String formUuid,
    required String idempotencyKey,
    required Map<String, dynamic> payload,
  }) async {
    final response = await _client.dio.post(
      '/reportes',
      data: payload,
      options: Options(headers: {
        'uuid': formUuid, // usa el nombre exacto que exige tu backend
        'Idempotency-Key': idempotencyKey,
      }),
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  // PUT de edición. El ejemplo usa PUT porque así puede requerirlo la API.
  // Solo es seguro enviar payload parcial si el backend documenta semántica
  // de actualización parcial. En caso contrario, enviar recurso completo o usar PATCH.
  Future<Map<String, dynamic>> updateReport({
    required int remoteId,
    required String formUuid,
    required String idempotencyKey,
    required Map<String, dynamic> payload,
    String? ifMatch,
  }) async {
    final response = await _client.dio.put(
      '/reportes/$remoteId',
      data: payload,
      options: Options(headers: {
        'uuid': formUuid,
        'Idempotency-Key': idempotencyKey,
        if (ifMatch != null) 'If-Match': ifMatch,
      }),
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  // Alternativa semántica para cambios parciales, si está soportada por la API.
  Future<Map<String, dynamic>> patchReport({
    required int remoteId,
    required String formUuid,
    required String idempotencyKey,
    required Map<String, dynamic> patch,
    String? ifMatch,
  }) async {
    final response = await _client.dio.patch(
      '/reportes/$remoteId',
      data: patch,
      options: Options(headers: {
        'uuid': formUuid,
        'Idempotency-Key': idempotencyKey,
        if (ifMatch != null) 'If-Match': ifMatch,
      }),
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  // Envío definitivo: mejor como acción explícita si cambia el estado y
  // ejecuta validaciones, notificaciones o un flujo de aprobación.
  Future<Map<String, dynamic>> submitReport({
    required int remoteId,
    required String formUuid,
    required String idempotencyKey,
  }) async {
    final response = await _client.dio.post(
      '/reportes/$remoteId/enviar',
      data: {'uuid': formUuid},
      options: Options(headers: {
        'uuid': formUuid,
        'Idempotency-Key': idempotencyKey,
      }),
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  // Carga una foto. Los metadatos se mandan además del archivo binario.
  Future<Map<String, dynamic>> uploadPhoto({
    required int remoteId,
    required String formUuid,
    required String photoUuid,
    required String sectionUuid,
    required String sectionName,
    String? childUuid,
    required String idempotencyKey,
    required String filePath,
    required String fileName,
    required String mimeType,
  }) async {
    final formData = FormData.fromMap({
      'form_uuid': formUuid,
      'photo_uuid': photoUuid,
      'section_uuid': sectionUuid,
      'section_name': sectionName,
      if (childUuid != null) 'child_uuid': childUuid,
      'file': await MultipartFile.fromFile(
        filePath,
        filename: fileName,
        contentType: MediaType.parse(mimeType),
      ),
    });

    final response = await _client.dio.post(
      '/reportes/$remoteId/fotos',
      data: formData,
      options: Options(headers: {
        'uuid': formUuid,
        'Idempotency-Key': idempotencyKey,
      }),
    );
    return Map<String, dynamic>.from(response.data as Map);
  }
}
```

### Contrato que se debe verificar con el backend

- ¿La cabecera se llama exactamente `uuid`, `X-UUID` u otra cosa?
- ¿El POST devuelve `id` y `uuid` de formulario, secciones e hijos? Lo ideal es que sí.
- ¿El PUT es una sustitución completa o permite campos parciales?
- ¿Qué formato de versión/ETag devuelve el GET y acepta el PUT?
- ¿El envío puede ejecutarse solo después de subir fotos?
- ¿La API de fotografías acepta `photo_uuid` idempotente y devuelve el ID de foto?
- ¿Cómo representa el backend eliminaciones, incluidas las fotos eliminadas?

---

## 11. Construcción del payload anidado

Conviene construir un DTO desde SQLite o desde el modelo de dominio. La forma exacta del ejemplo:

```dart
Map<String, dynamic> buildCreatePayload({
  required Map<String, dynamic> form,
  required List<Map<String, dynamic>> sections,
  required Map<String, List<Map<String, dynamic>>> childrenBySectionUuid,
}) {
  return {
    // No hace falta incluir ID remoto cuando todavía no existe.
    'uuid': form['uuid'],
    'estado': form['business_state'] ?? 0,
    'data': form['data'] ?? <String, dynamic>{},
    'sections': sections.where((s) => s['is_deleted'] != 1).map((section) {
      final sectionUuid = section['uuid'] as String;
      final children = childrenBySectionUuid[sectionUuid] ?? const [];
      return {
        if (section['remote_id'] != null) 'id': section['remote_id'],
        'uuid': sectionUuid,
        'nombre': section['section_name'],
        'habilitada': section['enabled'] == 1 || section['enabled'] == true,
        'data': section['data'] ?? <String, dynamic>{},
        'children': children.where((c) => c['is_deleted'] != 1).map((child) => {
          if (child['remote_id'] != null) 'id': child['remote_id'],
          'uuid': child['uuid'],
          'campo': child['field_key'],
          'data': child['data'] ?? <String, dynamic>{},
        }).toList(),
      };
    }).toList(),
  };
}
```

Es una función de ejemplo; al leer JSON almacenado en `payload_json`, primero hay que decodificarlo con `jsonDecode`. Para campos críticos, es mejor crear clases DTO tipadas en vez de pasar mapas dinámicos por todas las capas.

### Aplicar IDs remotos devueltos por POST

El backend debería devolver un resultado correlacionable, por ejemplo:

```json
{
  "id": 145,
  "uuid": "4a96f139-bb17-4e1b-97d4-3b2d4a9c61e2",
  "version": 1,
  "sections": [
    {
      "id": 31,
      "uuid": "a2b3c4d5-1111-4444-8888-123456789abc",
      "children": [
        {"id": 21, "uuid": "b2b3c4d5-2222-4444-8888-123456789abc"}
      ]
    }
  ]
}
```

La app debe hacer el mapeo `uuid -> remote_id` dentro de una transacción local. Si la respuesta del POST se pierde por un timeout, se reintenta con la misma clave de idempotencia o se consulta por UUID antes de volver a crear. No se genera un UUID nuevo.

---

## 12. Guardar un borrador de forma transaccional

Regla: la modificación local y la creación/actualización de la outbox deben confirmarse juntas. El widget llama a una única función de repositorio; nunca guarda primero la pantalla y deja la cola para después.

Esquema de función en `ReportRepository`:

```dart
Future<void> saveDraft({
  required Map<String, dynamic> form,
  required List<Map<String, dynamic>> sections,
  required List<Map<String, dynamic>> children,
  required List<String> changedFieldPaths,
}) async {
  final db = await AppDatabase.instance.database;
  final now = DateTime.now().toUtc().toIso8601String();
  final formUuid = form['uuid'] as String;
  final remoteId = form['remote_id'] as int?;

  await db.transaction((txn) async {
    // 1. Persistir el formulario.
    await txn.insert('forms', {
      'uuid': formUuid,
      'remote_id': remoteId,
      'business_state': form['business_state'],
      'sync_state': remoteId == null ? 'pending_create' : 'pending_update',
      'server_version': form['server_version'],
      'payload_json': jsonEncode(form['data'] ?? <String, dynamic>{}),
      'pending_submit': form['pending_submit'] == true ? 1 : 0,
      'is_deleted': 0,
      'updated_local': now,
      'updated_server': form['updated_server'],
      'last_sync_error': null,
    }, conflictAlgorithm: ConflictAlgorithm.replace);

    // 2. Guardar secciones e hijos en tablas propias. Los UUID de cada
    // entidad se conservan durante todas las ediciones.
    for (final section in sections) {
      await txn.insert('form_sections', {
        'uuid': section['uuid'],
        'remote_id': section['remote_id'],
        'form_uuid': formUuid,
        'section_name': section['section_name'],
        'enabled': section['enabled'] == true ? 1 : 0,
        'payload_json': jsonEncode(section['data'] ?? <String, dynamic>{}),
        'sync_state': remoteId == null ? 'pending_create' : 'pending_update',
        'is_deleted': section['is_deleted'] == true ? 1 : 0,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }

    for (final child in children) {
      await txn.insert('form_children', {
        'uuid': child['uuid'],
        'remote_id': child['remote_id'],
        'form_uuid': formUuid,
        'section_uuid': child['section_uuid'],
        'field_key': child['field_key'],
        'payload_json': jsonEncode(child['data'] ?? <String, dynamic>{}),
        'sync_state': remoteId == null ? 'pending_create' : 'pending_update',
        'is_deleted': child['is_deleted'] == true ? 1 : 0,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }

    // 3. Encolar create o update. En producción extrae esto a OutboxDao.
    // Para una entidad sin ID remoto, se conserva una única creación pendiente.
    final operationType = remoteId == null ? 'create' : 'update';
    final pending = await txn.query(
      'sync_outbox',
      where: 'form_uuid = ? AND entity_uuid = ? AND operation_type = ? AND status = ?',
      whereArgs: [formUuid, formUuid, operationType, 'pending'],
      limit: 1,
    );
    final operationUuid = const Uuid().v4();
    final idempotencyKey = const Uuid().v4();
    final payload = jsonEncode({
      'form_uuid': formUuid,
      'changed_field_paths': changedFieldPaths,
      // En create se encola snapshot completo; update puede contener campos
      // modificados si el backend acepta ese contrato parcial.
      'data': form['data'] ?? <String, dynamic>{},
    });

    if (pending.isNotEmpty) {
      // La operación todavía está pending, así que puede coalescerse. Conserva
      // operation_uuid (otras filas podrían depender de él), pero cambia la
      // idempotency key porque el payload lógico cambió antes de ser enviado.
      await txn.update('sync_outbox', {
        'payload_json': payload,
        'idempotency_key': idempotencyKey,
        'updated_at': now,
      }, where: 'operation_uuid = ?', whereArgs: [pending.first['operation_uuid']]);
    } else {
      await txn.insert('sync_outbox', {
        'operation_uuid': operationUuid,
        'form_uuid': formUuid,
        'entity_type': 'form',
        'entity_uuid': formUuid,
        'operation_type': operationType,
        'payload_json': payload,
        'idempotency_key': idempotencyKey,
        'status': 'pending',
        'attempts': 0,
        'created_at': now,
        'updated_at': now,
      });
    }

    // Si existe una operación en status=processing, no la modifiques. Encola
    // una operación posterior o registra los cambios por separado.
  });
}
```

Imports que necesita este fragmento:

```dart
import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../local/app_database.dart';
```

**Nota de implementación:** el código ilustra el límite transaccional y la idea de coalescer operaciones; ajusta el UPSERT de la outbox para no cambiar la clave primaria de una operación que esté siendo procesada. La opción preferida es actualizar el `payload_json` y la `idempotency_key` de la fila pendiente conservando `operation_uuid`; no cambies su clave primaria porque otras operaciones pueden depender de ella. No alteres operaciones `processing` ni `done`.

Para evitar que el código genérico degrade un formulario grande, una implementación madura suele tener métodos específicos: `saveForm`, `saveSection`, `saveChildAnswer`, `recordPhoto` y `enqueueOperation`, todos ejecutados sobre la misma transacción cuando la acción lógica lo necesita.

---

## 13. Crear UUIDs para formulario, sección, hijo y foto

```dart
import 'package:uuid/uuid.dart';

const _uuid = Uuid();

String newFormUuid() => _uuid.v4();
String newSectionUuid() => _uuid.v4();
String newChildUuid() => _uuid.v4();
String newPhotoUuid() => _uuid.v4();
String newOperationUuid() => _uuid.v4();
```

Se pueden usar funciones separadas para que el significado sea claro, aunque todas utilicen UUID v4. El UUID se genera solo al crear una entidad nueva. **Editar un campo no genera un nuevo UUID para la respuesta existente.**

---

## 14. Secciones condicionales y respuestas hijas

Separa tres conceptos:

1. **Regla de habilitación:** si una sección se muestra o habilita según las respuestas.
2. **Datos capturados:** las respuestas que el usuario escribió.
3. **Estado de sincronización:** si esas respuestas deben enviarse o no.

Ejemplo de reglas:

```dart
bool isDamageSectionEnabled(Map<String, dynamic> answers) {
  return answers['hubo_danos'] == true || answers['hubo_danos'] == 'si';
}

List<Map<String, dynamic>> payloadChildrenForSection({
  required bool enabled,
  required List<Map<String, dynamic>> children,
}) {
  // Política A: enviar solo datos de secciones habilitadas.
  if (!enabled) return const [];
  return children.where((c) => c['is_deleted'] != true).toList();
}
```

Antes de elegir esa política, verifica el contrato del backend. Algunas APIs requieren conservar los datos de secciones deshabilitadas para permitir reactivarlas; otras exigen que no se incluyan. No borres silenciosamente hijos al ocultar una sección.

Si una respuesta ya existe en servidor y se elimina de manera real, registra la eliminación (soft delete/tombstone o endpoint DELETE); omitirla del JSON no necesariamente significa borrarla. En una sincronización offline, los borrados también son operaciones que deben viajar al servidor.

---

## 15. Fotos: captura, persistencia y tabla aparte

### Por qué no basta con guardar la ruta que devuelve la cámara

Algunos selectores devuelven archivos temporales. Para una app robusta, copia inmediatamente el archivo a una carpeta persistente de la aplicación, genera nombre basado en el UUID de la foto y guarda metadatos en SQLite.

### Ejemplo de entidad de foto

```json
{
  "uuid": "53a0af22-8cb7-4af2-8d48-02731c7634da",
  "remote_id": null,
  "form_uuid": "4a96f139-bb17-4e1b-97d4-3b2d4a9c61e2",
  "section_uuid": "a2b3c4d5-1111-4444-8888-123456789abc",
  "section_name": "Daños observados",
  "child_uuid": "b2b3c4d5-2222-4444-8888-123456789abc",
  "local_path": "/.../documents/report_photos/53a0af22-8cb7-4af2-8d48-02731c7634da.jpg",
  "file_name": "53a0af22-8cb7-4af2-8d48-02731c7634da.jpg",
  "mime_type": "image/jpeg",
  "size_bytes": 482901,
  "sha256": "...",
  "upload_state": "pending"
}
```

La foto tiene su propio UUID; no uses el UUID del formulario como UUID de todas las fotos. El archivo local se nombra con `photo_uuid` para que sea localizable y no colisione. En la tabla se guarda el UUID de sección y también el nombre legible de la sección.

### Captura y copia persistente

```dart
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class CapturedPhoto {
  const CapturedPhoto({
    required this.uuid,
    required this.path,
    required this.fileName,
    required this.sha256,
    required this.sizeBytes,
  });
  final String uuid;
  final String path;
  final String fileName;
  final String sha256;
  final int sizeBytes;
}

class PhotoCaptureService {
  final ImagePicker _picker = ImagePicker();
  final Uuid _uuid = const Uuid();

  Future<CapturedPhoto?> captureAndPersist() async {
    final picked = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 85,
    );
    if (picked == null) return null;

    final photoUuid = _uuid.v4();
    final docs = await getApplicationDocumentsDirectory();
    final photoDir = Directory(p.join(docs.path, 'report_photos'));
    await photoDir.create(recursive: true);

    final extension = p.extension(picked.path).isNotEmpty
        ? p.extension(picked.path)
        : '.jpg';
    final fileName = '$photoUuid$extension';
    final targetPath = p.join(photoDir.path, fileName);
    final file = await File(picked.path).copy(targetPath);
    final bytes = await file.readAsBytes();

    return CapturedPhoto(
      uuid: photoUuid,
      path: file.path,
      fileName: fileName,
      sha256: sha256.convert(bytes).toString(),
      sizeBytes: await file.length(),
    );
  }
}
```

Para imágenes grandes, evita leer el archivo completo en RAM para calcular el hash si puede alcanzar decenas de MB; utiliza un cálculo en streaming o procesa las imágenes a tamaño/calidad objetivo. Verifica espacio de almacenamiento, permisos y que `File.exists()` sea verdadero antes de subir.

### Registrar foto en SQLite

```dart
Future<void> savePhotoMetadata({
  required DatabaseExecutor db,
  required CapturedPhoto photo,
  required String formUuid,
  required String sectionUuid,
  required String sectionName,
  String? childUuid,
}) async {
  await db.insert('photos', {
    'uuid': photo.uuid,
    'remote_id': null,
    'form_uuid': formUuid,
    'section_uuid': sectionUuid,
    'section_name': sectionName,
    'child_uuid': childUuid,
    'local_path': photo.path,
    'file_name': photo.fileName,
    'mime_type': 'image/jpeg',
    'size_bytes': photo.sizeBytes,
    'sha256': photo.sha256,
    'upload_state': 'pending',
    'is_deleted': 0,
    'created_at': DateTime.now().toUtc().toIso8601String(),
    'last_error': null,
  });
}
```

Usa esta función dentro de una transacción que también encole `upload_photo`. El parámetro `DatabaseExecutor` permite recibir una `Database` o la transacción (`Transaction`) activa.

### Reglas de fotos

- Subir una foto individualmente, salvo que la API soporte y garantice un lote transaccional.
- En el multipart enviar `photo_uuid`, `form_uuid`, `section_uuid`, `section_name` y `child_uuid` si corresponde.
- El backend debe almacenar `photo_uuid` con restricción única por ámbito apropiado; así el reintento no crea otra foto.
- Validar tamaño, formato MIME y dimensiones; limitar concurrencia de cargas para no saturar red o memoria.
- No guardar Base64 en `payload_json` para fotos grandes.
- Marcar `synced` y guardar `remote_id` solo con respuesta confirmada por la API.
- Si el servidor devuelve error temporal, mantener el archivo y programar reintento.
- Si un usuario elimina una foto que no se ha subido, se puede cancelar su carga pendiente y borrar el archivo tras actualizar SQLite de manera segura.
- Si ya estaba en servidor, enviar una operación de eliminación y limpiar localmente según la política de retención.
- No borrar un archivo local solo porque una petición HTTP haya empezado o haya devuelto un timeout.
- Implementar recuperación de archivos perdidos del `image_picker` en Android al iniciar, tal como recomienda el paquete: https://pub.dev/packages/image_picker#handling-mainactivity-destruction

---

## 16. Outbox: operaciones y dependencias

Cada operación debe ser identificable y reintentable. Flujo típico:

```text
create form
   ├── update form/answers (si hacen falta)
   ├── upload photo A
   ├── upload photo B
   └── submit form (si el proceso exige fotos primero)
```

Para una foto creada offline, la carga normalmente depende de que exista el formulario remoto. Una edición depende de la creación previa cuando aún no existía el registro. El envío definitivo puede depender de las fotos si son obligatorias.

### Operaciones típicas

| Operación | Condición | Efecto al confirmarse |
|---|---|---|
| `create` | No existe `remote_id` | Guardar ID remoto y mapeo de UUIDs |
| `update` | Ya existe `remote_id` y hay cambios | Actualizar versión confirmada; limpiar solo cambios enviados |
| `upload_photo` | Formulario existe y archivo local existe | Guardar ID remoto de la foto, marcar `synced` |
| `submit` | Registro creado y validaciones previas cumplidas | Guardar estado de negocio 2 confirmado |
| `delete` | Eliminación pendiente | Confirmar tombstone/soft delete en servidor |
| `delete_photo` | Foto existe en remoto | Confirmar eliminación remota |

### No convertir un timeout en fracaso definitivo

Si el servidor recibió un POST y la respuesta se perdió, la app ve un timeout, pero el registro puede existir. Debe repetirse con la misma identidad e idempotencia, o consultarse por UUID, antes de asumir que no se creó. El backend debe resolver los reintentos de manera idempotente.

### Estados de una fila outbox

- `pending`: lista para ejecutarse.
- `processing`: una tarea la ha reservado.
- `done`: el servidor confirmó el efecto.
- `failed`: error registrado, puede ser reintentable o necesitar corrección.
- `conflict`: requiere reconciliación antes de continuar.

Al empezar una operación, cambia a `processing` en una transacción. Al terminar, marca `done` solo después de validar la respuesta y guardar el resultado en SQLite. Si la app muere mientras está en `processing`, una recuperación al iniciar debe liberarla a `pending` cuando haya vencido el lease/tiempo de reserva.

---

## 17. Sincronizador principal

El `SyncManager` coordina pasos independientes. Evita que dos sincronizaciones simultáneas procesen la misma cola. Este es un boceto de orquestación:

```dart
class SyncManager {
  SyncManager({
    required this.repository,
    required this.api,
    required this.photoSync,
    required this.stateSync,
  });

  final ReportRepository repository;
  final ReportApi api;
  final PhotoSyncService photoSync;
  final StateSyncService stateSync;
  bool _running = false;

  Future<SyncSummary> syncNow() async {
    if (_running) return const SyncSummary(skipped: true);
    _running = true;
    var completed = 0;
    var failed = 0;
    try {
      // Cada etapa procesa operaciones pendientes elegibles y no debe
      // abortar todo el lote porque una entidad falle.
      final createResult = await syncPendingCreates();
      completed += createResult.completed;
      failed += createResult.failed;

      final updateResult = await syncPendingUpdates();
      completed += updateResult.completed;
      failed += updateResult.failed;

      final photoResult = await syncPendingPhotos();
      completed += photoResult.completed;
      failed += photoResult.failed;

      final submitResult = await syncPendingSubmissions();
      completed += submitResult.completed;
      failed += submitResult.failed;

      final stateResult = await syncServerStates();
      completed += stateResult.completed;
      failed += stateResult.failed;

      final detailResult = await syncChangedDetails();
      completed += detailResult.completed;
      failed += detailResult.failed;

      return SyncSummary(completed: completed, failed: failed);
    } finally {
      _running = false;
    }
  }

  Future<StepResult> syncPendingCreates() async {
    // 1. Leer filas outbox create elegibles.
    // 2. Reservar operación processing.
    // 3. Construir snapshot completo con secciones e hijos.
    // 4. POST (uuid de formulario en cabecera + Idempotency-Key).
    // 5. Validar que respuesta.uuid == UUID local esperado.
    // 6. Guardar remote_id, IDs por UUID y versión en una transacción.
    // 7. Marcar operación done. En error, clasificar y reprogramar.
    return repository.processPendingCreates(api);
  }

  Future<StepResult> syncPendingUpdates() async {
    // Solo registros con remote_id. Enviar cambios específicos que estén
    // documentados como parciales; incluir versión/If-Match si existe.
    return repository.processPendingUpdates(api);
  }

  Future<StepResult> syncPendingPhotos() async {
    return photoSync.syncPending();
  }

  Future<StepResult> syncPendingSubmissions() async {
    // Ejecutar submit solo si create/update/fotos requeridas están confirmados.
    return repository.processPendingSubmissions(api);
  }

  Future<StepResult> syncServerStates() async {
    return stateSync.pullStates();
  }

  Future<StepResult> syncChangedDetails() async {
    // Obtener GET detalle solo para los registros que realmente lo requieran.
    return stateSync.pullChangedDetails();
  }
}

class StepResult {
  const StepResult({this.completed = 0, this.failed = 0});
  final int completed;
  final int failed;
}

class SyncSummary extends StepResult {
  const SyncSummary({super.completed = 0, super.failed = 0, this.skipped = false});
  final bool skipped;
}
```

Las llamadas a `repository.processPendingCreates/Updates/Submissions` son puntos de integración que debes implementar usando los DAOs. No se incluyen como métodos mágicos: deben realizar la reserva, llamada remota, reconciliación y finalización transaccional descritas en este documento.

Para una app de producción, sustituye el booleano `_running` por un lock que viva en una única instancia del sincronizador y, si hay posibilidad de procesos aislados, también por un mecanismo de reserva persistente en SQLite. El booleano evita solapamiento dentro de una instancia, pero no bloquea dos instancias distintas.

---

## 18. API ligera de estados: consultar sin descargar formularios completos

El backend puede devolver un resumen:

```json
{
  "items": [
    {"id": 145, "uuid": "4a96f139-bb17-4e1b-97d4-3b2d4a9c61e2", "estado": 0, "version": 3, "updated_at": "2026-10-12T15:30:00Z"},
    {"id": 146, "uuid": "f2a77f85-1557-4505-bb4e-4c801291c728", "estado": 2, "version": 5, "updated_at": "2026-10-12T16:00:00Z"}
  ],
  "deleted": [],
  "next_cursor": "cursor-002"
}
```

El cursor es opcional, pero es preferible para sincronización incremental. Si la API retorna siempre el inventario de estados completo, evita descargar el detalle de cada formulario si no cambió su versión o `updated_at`.

### Función de reconciliación de estados

Reglas:

1. Localizar formulario por UUID primero; si no existe, se puede intentar por ID remoto como compatibilidad, y validar el UUID antes de actualizar.
2. Guardar por separado `business_state`, `server_version` y `updated_server`.
3. Si hay una operación local `pending_submit`, no declarar enviado hasta que el servidor confirme la operación o el estado remoto confirme de forma inequívoca esa transición.
4. Si el contenido local tiene `pending_update`, no reemplazar su payload completo solo porque el estado cambió.
5. Si hay estado remoto nuevo y no hay cambios locales, actualizar estado; descargar detalle solo si una pantalla o regla necesita información que el resumen no trae.
6. Aplicar eliminaciones del servidor como tombstones, evitando borrar datos locales que tengan modificaciones pendientes sin una política de conflicto.
7. Guardar `next_cursor` solo una vez aplicados los cambios localmente en la misma estrategia transaccional. Si falla la aplicación del lote, no avanzar el cursor y perder cambios.

Pseudocódigo:

```dart
Future<void> reconcileServerState(Map<String, dynamic> remote) async {
  final uuid = remote['uuid'] as String;
  final remoteId = remote['id'] as int;
  final remoteState = remote['estado'] as int?;
  final remoteVersion = remote['version']?.toString();

  final local = await repository.findFormByUuid(uuid);
  if (local == null) {
    // Registrar referencia/resumen si corresponde, o descargar solo el detalle
    // si la app tiene permiso y necesita ofrecer ese registro al usuario.
    await repository.upsertRemoteSummary(remote);
    return;
  }

  final hasLocalPendingChanges = await repository.hasPendingChanges(uuid);
  if (hasLocalPendingChanges) {
    await repository.updateRemoteMetadataOnly(
      formUuid: uuid,
      remoteId: remoteId,
      businessState: remoteState,
      serverVersion: remoteVersion,
      updatedServer: remote['updated_at'] as String?,
    );
    // No reemplazar respuestas locales. La política de conflicto evalúa si
    // las ediciones locales dependen de los mismos campos que cambiaron remotos.
  } else {
    await repository.updateRemoteMetadataOnly(
      formUuid: uuid,
      remoteId: remoteId,
      businessState: remoteState,
      serverVersion: remoteVersion,
      updatedServer: remote['updated_at'] as String?,
    );
  }
}
```

Los nombres `findFormByUuid`, `upsertRemoteSummary`, `hasPendingChanges` y `updateRemoteMetadataOnly` son métodos que debe exponer tu repositorio/DAO; son intencionalmente separados para poder invocarlos y probarlos individualmente.

---

## 19. Sincronizador de fotos

El proceso de cada foto debería ser independiente. Un error al subir una foto no debe invalidar las fotos que ya se sincronizaron ni eliminar el formulario local.

Pseudocódigo de `PhotoSyncService`:

```dart
import 'dart:io';

class PhotoSyncService {
  PhotoSyncService({required this.database, required this.api});
  final AppDatabase database;
  final ReportApi api;

  Future<StepResult> syncPending() async {
    final db = await database.database;
    final rows = await db.query(
      'photos',
      where: "upload_state IN ('pending', 'failed') AND is_deleted = 0",
      orderBy: 'created_at ASC',
      limit: 10,
    );

    var completed = 0;
    var failed = 0;
    for (final photo in rows) {
      try {
        final formUuid = photo['form_uuid'] as String;
        final localPath = photo['local_path'] as String;
        final file = File(localPath);
        if (!await file.exists()) {
          await markPhotoFailed(photo['uuid'] as String, 'Archivo local no encontrado');
          failed++;
          continue;
        }

        final form = await loadLocalForm(formUuid);
        final remoteId = form['remote_id'] as int?;
        if (remoteId == null) {
          // El formulario primero debe obtener su ID remoto. No marcar como failed
          // definitivo; queda esperando la dependencia de creación.
          continue;
        }

        await markPhotoUploading(photo['uuid'] as String);
        final response = await api.uploadPhoto(
          remoteId: remoteId,
          formUuid: formUuid,
          photoUuid: photo['uuid'] as String,
          sectionUuid: photo['section_uuid'] as String,
          sectionName: photo['section_name'] as String,
          childUuid: photo['child_uuid'] as String?,
          idempotencyKey: await getPhotoUploadIdempotencyKey(photo['uuid'] as String),
          filePath: localPath,
          fileName: photo['file_name'] as String,
          mimeType: photo['mime_type'] as String,
        );

        // Validar que la API confirme la foto correcta.
        if (response['uuid'] != null && response['uuid'] != photo['uuid']) {
          throw StateError('La API devolvió un UUID de foto diferente');
        }
        await markPhotoSynced(
          photoUuid: photo['uuid'] as String,
          remoteId: response['id'] as int?,
        );
        completed++;
      } catch (e) {
        await markPhotoFailed(photo['uuid'] as String, e.toString());
        failed++;
      }
    }
    return StepResult(completed: completed, failed: failed);
  }

  // Implementar estos métodos con consultas/transacciones SQLite.
  Future<Map<String, dynamic>> loadLocalForm(String uuid) => throw UnimplementedError();
  Future<String> getPhotoUploadIdempotencyKey(String uuid) => throw UnimplementedError();
  Future<void> markPhotoUploading(String uuid) => throw UnimplementedError();
  Future<void> markPhotoSynced({required String photoUuid, int? remoteId}) => throw UnimplementedError();
  Future<void> markPhotoFailed(String uuid, String error) => throw UnimplementedError();
}
```

Puntos de producción:

- Implementa concurrencia limitada (por ejemplo, 2–3 subidas a la vez, según tamaño y red).
- Calcula y verifica el hash de la foto antes de subir si necesitas garantizar integridad.
- No vuelvas a generar la `Idempotency-Key` para cada intento de la misma operación de carga; mantenla estable mientras se reintenta el mismo archivo y payload.
- Si el archivo cambió, trátalo como una nueva operación/foto o crea una revisión según el backend.
- Si la foto ya se cargó en remoto pero el cliente perdió la respuesta, el servidor debe reconocer la misma `photo_uuid`/idempotency key.
- Considera compresión y límites de tamaño, sin destruir el original si necesitas evidencia fotográfica.

---

## 20. PUT de ediciones específicas y control de conflictos

### Cambios de campo

Mantén una lista de los campos modificados desde la última versión confirmada, por ejemplo:

```json
[
  "sections/a2b3c4d5-1111-4444-8888-123456789abc/children/b2b3c4d5-2222-4444-8888-123456789abc/valor"
]
```

Al sincronizar, construye un payload acorde al contrato. No uses índices de lista como identidad estable, porque el orden de las secciones puede cambiar. Usa UUIDs para localizar sección e hijo.

### Evitar perder modificaciones de otro usuario

Si el servidor devuelve ETag o versión, enviar la versión conocida en `If-Match` (o en un campo de versión según el contrato). Si no coincide, el servidor puede devolver `412 Precondition Failed` o `409 Conflict` y la app conserva su copia local para resolverlo.

Estrategia de conflicto:

1. Descargar la versión actual del servidor.
2. Comparar por UUID de sección/hijo y campo, no solo comparar JSON completo.
3. Si se modificaron campos distintos, se puede fusionar con seguridad mediante reglas definidas.
4. Si se modificó el mismo campo en ambos lados, marcar `conflict` y pedir resolución o aplicar una política aprobada por negocio.
5. Guardar la copia local y el detalle del conflicto; no descartar datos silenciosamente.

### Cuándo limpiar una edición pendiente

No limpies todos los cambios locales solo porque el PUT devolvió 200. Guarda la versión/resultado remoto y marca sincronizados únicamente los campos/operación incluidos en esa solicitud. Si el usuario modificó otro campo mientras la solicitud estaba en tránsito, ese nuevo cambio debe seguir pendiente.

---

## 21. Errores y política de reintentos

Ejemplo orientativo:

| Error | Estrategia |
|---|---|
| Error de conexión, DNS o timeout | Reintentar con espera exponencial y aleatoriedad; mantener pendiente. |
| HTTP 401 | Renovar token si procede; si no, solicitar sesión. Mantener datos locales. |
| HTTP 403 | No insistir sin fin; indicar que no hay permiso. |
| HTTP 400/422 | Error de datos/validación; conservar entrada y mostrar campo o detalle corregible. |
| HTTP 409/412 | Conflicto; descargar versión actual y reconciliar. |
| HTTP 413 | Archivo/payload demasiado grande; reducir tamaño o dividir lote. |
| HTTP 429 | Respetar `Retry-After` cuando exista. |
| HTTP 5xx | Reintentar con backoff. |

Una fórmula común para backoff es `min(maxDelay, baseDelay * 2^attempt) + jitter`; evita que cientos de clientes reintenten exactamente a la vez. Establece máximo de intentos automáticos, pero conserva los datos y ofrece reintento manual. No marques `done` en la outbox en función de un código genérico sin validar el cuerpo cuando la API lo requiera.

---

## 22. Inicio de app, GET inicial y GET de sincronización

### GET inicial / bootstrap

Se usa para preparar la app: formularios asignados, catálogos, esquema dinámico, permisos, configuración y versión de las reglas de secciones. Guarda los datos en SQLite. Evita descargarlo en cada entrada al formulario.

### GET de estados

Se usa para comprobar datos mínimos de registros remotos: `id`, `uuid`, estado, versión, `updated_at` y borrados lógicos. No sustituye al detalle.

### GET de detalle

Se llama cuando:

- el usuario abre un registro que existe remoto y no está disponible localmente;
- el resumen indica nueva versión y la app necesita refrescar el detalle;
- debe resolverse un conflicto;
- la caché está incompleta o el usuario solicita actualizar.

### GET de fotos

Puede ser un endpoint separado de metadatos de fotos. El listado remoto contiene IDs/UUIDs, sección relacionada, hash o versión y URL/descriptor de descarga. Descargar los binarios solo cuando haga falta para visualización offline o si la política exige conservarlos localmente.

### Borrados

Si el GET de estados deja de devolver una fila, no asumas por sí solo que fue eliminada: puede ser un filtro de permisos/paginación. Para sincronizar borrados, lo mejor es un `deleted: true`, un tombstone o una lista de eliminaciones con cursor. De lo contrario, consulta un endpoint que distinga inexistencia, permisos y filtros.

---

## 23. Arranque y recuperación

Al iniciar la aplicación:

1. Abrir SQLite y ejecutar migraciones.
2. Recuperar operaciones que quedaron en `processing` por cierre inesperado y devolverlas a `pending` si la reserva venció.
3. Recuperar archivos perdidos de `image_picker` en Android, si aplica.
4. Cargar la UI desde SQLite.
5. Programar una sincronización foreground sin bloquear la interfaz.
6. Si hay sesión válida, ejecutar `syncNow()` y presentar estados de carga parciales.

Si se permite cambiar de usuario, las operaciones pendientes deben conservar el propietario/tenant. Nunca enviar por accidente registros creados por una cuenta usando credenciales de otra. Decide explícitamente si antes de cerrar sesión se bloquea hasta sincronizar, se permite cerrar conservando una cola asociada a ese usuario, o se exige exportar/confirmar los datos pendientes.

---

## 24. Conectividad y trabajos en segundo plano

No uses `connectivity_plus` como prueba final de que la API está disponible. Úsalo como señal para intentar sincronizar; captura siempre excepciones y timeouts de Dio.

Es recomendable iniciar sincronización:

- al abrir la app o recuperar foreground;
- después de guardar una operación cuando la red parece disponible;
- cuando vuelve la conectividad;
- mediante botón **Sincronizar ahora**;
- opcionalmente con tarea de segundo plano.

No dependas exclusivamente de tareas background para guardar datos. Android WorkManager agenda trabajo persistente sujeto a restricciones, y iOS decide cuándo ejecutar tareas en segundo plano; no garantizan ejecución inmediata. La app debe poder completar la sincronización al volver a foreground.

Documentación:
- https://pub.dev/packages/connectivity_plus
- https://pub.dev/packages/workmanager
- https://developer.android.com/develop/background-work/background-tasks/persistent/getting-started/define-work
- https://developer.apple.com/documentation/backgroundtasks/bgtaskscheduler

---

## 25. UI: indicar claramente el estado

Evita un único icono de nube ambiguo. Muestra información concreta por formulario:

- **Guardado en el dispositivo:** los datos sobreviven al cierre.
- **Pendiente de creación:** todavía no tiene ID remoto.
- **Pendiente de sincronización:** hay operaciones que aún no confirmó la API.
- **Enviando fotos: 2 de 5:** avance real de archivos pendientes.
- **Enviado:** solo cuando el servidor ha confirmado la transición de negocio.
- **Requiere atención:** validación, permiso o conflicto que no se resuelve automáticamente.

Separa visualmente “guardado localmente” de “enviado al servidor”. En trabajo offline es especialmente importante no mostrar un éxito remoto falso.

---

## 26. Pruebas que debe superar una app robusta

### Creación y UUID

- Crear formulario sin conexión, cerrar y abrir app: UUID, secciones, hijos y fotos siguen presentes.
- Sincronizar POST: la respuesta enlaza cada ID remoto con el UUID correcto.
- Forzar timeout después de que el servidor acepte el POST: reintento no duplica el formulario.
- Crear dos secciones con el mismo nombre: no colisionan porque tienen UUID distintos.

### Ediciones

- Editar una respuesta sin conexión y reiniciar: el cambio sigue pendiente.
- Editar durante una sincronización en curso: la edición más reciente no se pierde ni queda marcada como sincronizada por error.
- Simular versión remota diferente: se detecta conflicto y no se sobrescribe silenciosamente.
- Comprobar que un PUT parcial no borre campos omitidos bajo el contrato acordado.

### Estados

- El GET ligero cambia de 0 a 2: se actualiza el estado local sin reemplazar respuestas pendientes.
- Un registro local nuevo aún sin ID remoto no se trata como enviado aunque el usuario haya pulsado Enviar.
- Los cambios de estado respetan permisos y transiciones válidas del backend.

### Fotos

- Capturar foto offline: archivo existe en ruta persistente y fila SQLite registrada.
- Cerrar app durante carga: reintento seguro.
- Subir 3 fotos y fallar 1: las 2 confirmadas no vuelven a cargarse sin necesidad.
- Foto de una sección renombrada: la asociación por `section_uuid` sigue correcta; `section_name` queda como etiqueta/metadato.
- Borrar foto local pendiente y foto que ya existe en remoto: ambas rutas se procesan de forma correcta y distinta.
- Archivo ausente o disco lleno: la app informa el problema y no afirma que la foto está sincronizada.

### Red y autorización

- API fuera de servicio con Wi-Fi activo.
- Token caducado.
- Respuesta 429, 500, 409 y 422.
- Pérdida de conexión durante multipart.
- Cambio de usuario con operaciones pendientes.

---

## 27. Contrato de backend que más protege al cliente

Pediría al backend, por orden de prioridad:

1. Restricción única para UUID del formulario, secciones, hijos y fotos dentro de su ámbito.
2. POST idempotente, o bien `Idempotency-Key` con resultado repetible y documentado.
3. Respuesta del POST con ID + UUID para todas las entidades anidadas.
4. GET de detalle que siempre devuelva ID y UUID.
5. API de estados que devuelva ID, UUID, estado, versión/`updated_at`, eliminaciones lógicas y cursor de cambios.
6. PUT/PATCH con semántica definida y control de versión.
7. Endpoint explícito para transición de estado/envío si el envío es una acción de negocio.
8. Fotos como recursos independientes con `photo_uuid`, `form_uuid`, `section_uuid`, `section_name`, `child_uuid` opcional, hash y respuesta de confirmación.
9. Errores estructurados con código estable, mensaje y errores por campo.
10. Consulta por UUID para recuperar el caso en que el servidor guardó una operación pero el cliente no recibió la respuesta.

Una API consistente hace la app más resistente, pero los UUID por sí solos no sustituyen la idempotencia del servidor, las transacciones locales ni el control de conflictos.

---

## 28. Checklist de implementación por etapas

### Fase 1 — base offline

- [ ] Crear tablas y migraciones SQLite.
- [ ] Crear UUIDs persistentes para formularios, secciones, hijos y fotos.
- [ ] Guardar y leer formulario exclusivamente desde Repository/SQLite.
- [ ] Persistir las fotos en un directorio de documentos de la aplicación.
- [ ] Implementar borrador transaccional y outbox.

### Fase 2 — API

- [ ] GET inicial/bootstrap.
- [ ] GET de detalle que preserve IDs y UUIDs.
- [ ] POST con cabecera UUID y payload anidado.
- [ ] Mapear IDs devueltos usando UUID dentro de una transacción.
- [ ] PUT/PATCH de campos modificados con contrato claro.
- [ ] Manejar reintentos, idempotencia, errores y versiones.

### Fase 3 — estados y envío

- [ ] GET ligero de estados con cursor/versión.
- [ ] Reconciliar estado sin reemplazar cambios locales.
- [ ] Cola `pending_submit` independiente.
- [ ] Marcar estado `2` únicamente cuando el servidor lo confirme.

### Fase 4 — fotos

- [ ] Crear tabla independiente `photos`.
- [ ] Registrar `photo_uuid`, `form_uuid`, `section_uuid`, `section_name` y `child_uuid` opcional.
- [ ] Subida multipart por foto, concurrencia limitada e idempotencia.
- [ ] Reintentos individuales, validación de archivo y gestión de eliminación.

### Fase 5 — robustez

- [ ] Bloqueo para impedir sincronizaciones solapadas.
- [ ] Recuperación de operaciones `processing` al iniciar.
- [ ] Migraciones de base de datos.
- [ ] Pruebas de timeout, duplicados, conflictos, fotos y cambio de usuario.
- [ ] Indicadores de estado que distingan guardado local de enviado remoto.
- [ ] Tareas background como optimización, no como único mecanismo.

---

## 29. Resumen de funciones que conviene exponer

La UI y otras partes de la aplicación deberían llamar a funciones explícitas con una responsabilidad cada una:

```dart
// Lectura y borrador
loadFormFromLocal(formUuid)
createLocalDraft(initialData)
saveDraft(form, sections, children, changedFieldPaths)
watchForm(formUuid)

// Fotos
captureAndPersistPhoto(formUuid, sectionUuid, sectionName, childUuid)
registerPhotoMetadata(photo)
removeLocalPhoto(photoUuid)

// Sincronización puntual
syncNow()
syncPendingCreates()
syncPendingUpdates()
syncPendingPhotos()
syncPendingSubmissions()
syncServerStates()
syncChangedDetails()

// Reconciliación
applyCreateResponseByUuid(response)
reconcileServerState(remoteState)
mergeRemoteDetail(remoteDetail)
resolveConflict(formUuid, resolution)

// Diagnóstico y control
getPendingOperationsCount()
getPendingPhotosCount()
getLastSyncResult()
retryFailedOperation(operationUuid)
```

Estos nombres son una interfaz sugerida, no funciones existentes automáticamente. Mantenerlas pequeñas facilita probarlas y llamarlas desde distintos lugares sin duplicar lógica.

## Conclusión

Para este tipo de formulario, la combinación más fiable es **SQLite como fuente local, UUID inmutable por entidad, ID remoto conservado aparte, outbox transaccional, API ligera de estados, sincronización incremental, control de versiones y fotos como archivos con metadatos en una tabla independiente**.

El principio operativo más importante es: **guardar localmente primero; enviar después; confirmar como sincronizado solo cuando la API confirme; jamás descartar una edición o una foto por un error de red**. Así el formulario puede empezar offline, completarse en web o móvil, continuar luego en otro dispositivo y sincronizarse sin crear duplicados, siempre que el backend respete el contrato de UUID/idempotencia y permita reconciliar conflictos.
