# 02 — SQLite local limpia v35 (solo rol 7, sin legacy)

Se borra: `localidades_offline`, `seccion_*`, `localidad_secciones_activas`,
`borradores`, `foto_pendiente*` legacy. Quedan 7 tablas V2 + config.

```mermaid
erDiagram
  formularios ||--o{ filas_seccion : "uuid_edan_localidad"
  filas_seccion ||--o{ viviendas : "uuid_registro padre danos-vivienda"
  filas_seccion ||--o{ fotografias : "uuid_registro + tipo_entidad"
  viviendas ||--o{ fotografias : "uuid_registro vivienda"
  formularios ||--o{ sync_outbox : "form_uuid"
  formularios ||--o{ grupos_local : "uuid"
  formularios {
    text uuid_edan_localidad PK
    integer remote_id UK "id_edan_localidad servidor"
    integer business_state "id_edan_localidad_estado"
    text sync_state "pending_create|pending_update|synced|conflict|failed"
    integer server_version "version servidor conocida"
    text payload_json "snapshot local (no verdad)"
    int pending_submit "intención de envío"
    int is_deleted "tombstone local"
    text server_snapshot "registro_servidor del 409"
    text datos_json_servidor "doc crudo GET /completo"
    text watermark "pull aplicado"
  }
  filas_seccion {
    text uuid_registro PK
    integer remote_id "id_* servidor, UNIQUE"
    text uuid_edan_localidad FK
    text tipo "ruta v2 guionada"
    text tipo_entidad "tabla canónica 15 valores"
    text datos_json "campos sección, SIN fotografia/id/version"
    text sync_state
    int is_deleted
  }
  viviendas {
    text uuid_registro PK
    text uuid_dano_vivienda FK
    text tipo_dano "TOTAL|PARCIAL"
    real lat "nullable"
    real lon "nullable"
    text sync_state
    int is_deleted
  }
  fotografias {
    text uuid_fotografia PK
    text uuid_edan_localidad FK
    text tipo_entidad
    text uuid_registro FK_logica
    text ruta_local "report_photos/<uuid>.jpg"
    text ruta_servidor
    text sha256
    text file_name
    text mime_type
    integer size_bytes
    text upload_state "pending|uploading|synced|failed"
    int is_deleted
  }
  sync_outbox {
    text operation_uuid PK
    text form_uuid FK
    text entity_type "form|seccion|vivienda|foto"
    text entity_uuid
    text operation_type "create|update|delete|upload_photo"
    text payload_json
    text idempotency_key
    text status "pending|processing|done|failed|conflict"
    integer attempts
    text next_retry_at
    text depends_on "operation_uuid previa"
  }
  grupos_local {
    text uuid_edan_localidad PK_FK
    text grupo PK "9 grup_*"
    int seleccion_usuario "checks page01"
    int grup_servidor "caché nodo grupos"
  }
```

## Reglas

* `uuid` se genera una vez (`Uuid().v4()`) al crear, jamás al re-guardar/reintentar.
* `remote_id` solo lo escribe el sync con respuesta 200 (mapeo por uuid en transacción).
* Todo `guardar` (cabecera + filas + viviendas + foto + outbox) en **una `db.transaction`**.
* `estado_local`/`business_state` (borrador/enviado) ≠ `sync_state`. No marcar enviado sin 200.
* `fotografia` (path) nunca se guarda en `filas.datos_json` ni viaja en POST; vive en `fotografias`.
* `id_dispositivo` (uuid instalación) en persistente para `ack`.
