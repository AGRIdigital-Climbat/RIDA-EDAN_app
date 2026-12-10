# PLAN — Capa offline EDAN (Flutter) sobre `/api/v2/edan/formularios/completo`

> **Proyecto:** `D:\CLIMBAT\OpenCodeProyect\APP_REA\REA` (Flutter · alcance = **rol 7 RESP**)
> **Fuentes canónicas:** `PLAN_APIS_V2_EDAN.md` (§19 guía app, **§20 actualización 2026-10-11**) y `EDAN_ESQUEMA_BD.md` (§3 esquema físico).
> **Spec vivo:** `https://api.climbat.net/openapi.v2.json` — ante discrepancia doc vs spec, **manda el spec vivo**.
> **Última reescritura:** 2026-10-11 — alineada al contrato `formularios/completo`.

---

## 0. Decisiones cerradas

| # | Decisión | Detalle |
|---|---|---|
| D1 | **Objetivo** | App Flutter `APP_REA/REA`. Web fuera de alcance. |
| D2 | **Alcance** | Capa de datos + sync nueva; la UI se conserva y se rear-cablea. |
| D3 | **Roles** | Solo **rol 7 (RESP)**. UGR/IA se quedan en `EdanStoreLegacy`. |
| D4 | **Ruta de ENVÍO** | **`POST /formularios/completo`** — todo-en-uno, un request por formulario. |
| D5 | **Ruta de LECTURA** | **`GET /formularios/{uuid}/completo`** — devuelve todo anidado (cabecera + grupos + secciones + fotos + viviendas). |
| D6 | **Ruta de RECEPCIÓN** | **`GET /sync/pull` + `POST /sync/ack`** — para traer cambios hechos por otros dispositivos. |
| D7 | **`danos_vivienda`** | **1:1** (una fila por localidad) + **`viviendas[]`** como hijos. |
| D8 | **Tabla de grupos** | Nueva tabla SQLite que guarda la **selección del usuario** + **caché del nodo `grup_*`** del servidor. |
| D9 | **Borrados** | `/completo` **no borra** → los deletes van por `DELETE /secciones/{tipo}/{uuid_fila}` y `.../viviendas/{uuid_v}`. |
| D10 | **Datos locales** | Reset total de la BD al actualizar (bump de versión). |

---

## 1. Diagnóstico y correcciones ya aplicadas

### 1.1 Bugs críticos encontrados y corregidos

| # | Bug | Causa raíz | Estado |
|---|---|---|---|
| B1 | El wizard no guardaba ("No se pudo guardar el formulario") | `EdanGrupoVulnerable.toApiJson` exigía un arg posicional y se llamaba sin él → `NoSuchMethodError` | ✅ Corregido (`edan.dart:1595`) |
| B2 | Al reabrir un borrador desaparecían las páginas 03–11 | `insertLocalidad` llamaba `recalcularFlagsImpacto()` que **pisaba los 9 flags gruesos** a `false` con las secciones aún vacías | ✅ Corregido (`database_helper.dart:2151`) |
| B3 | page08 mostraba 0/0 y **borraba viviendas del servidor** al re-guardar | `cargarViviendas` **nunca se llamaba** → `viviendas` vacío → se encolaba `D` para todas | ✅ Corregido (`edan_store_v2.dart`) |
| B4 | Ítems nuevos no borrables; borrado iba a la tabla legacy | `eliminarItemSeccion` devolvía `false` si `idSeccion==null` y borraba de `seccion_<tabla>`, no de `filas_seccion` | ✅ Corregido (`edan_dialog_helper.dart`) |
| B5 | Desmarcar "población" destruía "protección" | Acoplamiento destructivo `impPoblacion ↔ impProteccion` en page01 | ✅ Corregido (`edan_page01.dart`) |
| B6 | page10 asignaba `id_grupo_vulnerable` equivocado | Emparejamiento **por índice** contra el catálogo | ✅ Corregido (ahora por nombre) |
| B7 | page03/04 se rompían con datos incompletos | `necesidadPrimeraRespuesta!` / `necesidadSalud!` con `fromJson` null | ✅ Corregido (seed perezoso) |

### 1.2 Brecha respecto al nuevo contrato (estado tras las fases A–C)

| Área | Estado | Detalle |
|---|---|---|
| API `/completo` | ✅ | `crearFormularioCompleto` + `obtenerFormularioCompleto` en `edan_api_v2.dart` |
| Rutas secciones/viviendas | ✅ | **Bug corregido**: faltaba el segmento `/formularios/` en `_seccionBase`/`_viviendaBase` |
| Grupos (tabla nueva) | ✅ | `grupos_local` (v32) con `seleccion_usuario` + `grup_servidor`; store lee/escribe |
| Cabecera de la localidad | ✅ | `responsable`/`nombre_alcalde`/`fono_alcalde` **NO viajan** (son del EDAN padre); se conservan en local (`EdanLocalidad.toJson`) para page13 |
| `danos_vivienda` 1:1 | ✅ | page08 ya era 1:1 + `viviendas[]`; el payload ahora envía objeto único con hijos anidados |
| Motor de sync | ✅ | **Fase D completa**: empuja vía `POST /formularios/completo`; cola solo para `D` |
| Pull con nodo `grupos` | ✅ | **Fase E completa**: `grup_*` del pull se cachea en `grupos_local.grup_servidor` |

---

## 2. Contrato de referencia

### 2.1 ENVÍO — `POST /api/v2/edan/formularios/completo`

```
· Upsert idempotente por uuid_edan_localidad
· SIN `version`  ·  NO borra
· Payload: cabecera + 14 imp_* (OBLIGATORIOS) + 14 secciones + viviendas[]
· `grup_*` NO se envían (el servidor los DERIVA)
· Regla flag↔fila:
    · flag `true` ⇒ exige filas (enviadas o existentes); si no → 400 ATÓMICO
    · filas existentes ⇒ fuerzan el flag `true` (nunca se auto-apaga)
· Responde: resultados[] + formulario
```

### 2.2 LECTURA — `GET /api/v2/edan/formularios/{uuid|id}/completo[?comprimido=true]`

```
Documento ANIDADO:
  · cabecera (14 imp_*)
  · nodo `grupos` (9 grup_*)            ← solo lectura, derivado
  · 14 secciones (1:N = arrays, 1:1 = objeto)
  · fotos[]  (solo las activas)
  · danos_vivienda incluye viviendas[]
`comprimido=true` omite secciones sin filas.
```

### 2.3 FOTOS — `POST /api/v2/edan/fotografias` (multipart)

| Campo | Req | Nota |
|---|---|---|
| `uuid_fotografia` | sí | Generado por el cliente **una sola vez**; reintentar = upsert, nunca duplica |
| `tipo_entidad` | sí | Una de las **14 secciones** (canónico, p. ej. `danos_vivienda`) o **`vivienda`** |
| `uuid_registro` | sí | uuid de la fila dueña (para `vivienda`, el uuid de la casa) |
| `archivo` | sí | Binario |
| `sha256` | no | Anti-duplicado |

> **Orden obligatorio: FILA → FOTO.** Si la fila dueña no existe → **404** *"sincronice primero su fila"*.
> Subir una foto **incrementa la `version`** de la fila dueña.

### 2.4 RECEPCIÓN — `sync/pull` + `sync/ack`

```
GET  /sync/pull?desde=<watermark>&limit=N
   → {watermark, formularios, secciones, viviendas, fotos, tombstones, totals}
   (aplicar local; guardar watermark)
POST /sync/ack {id_dispositivo, watermark}   → upsert idempotente por id_dispositivo
```

### 2.5 Identidad: `uuid` en POST, `id` + `uuid` en GET

| Concepto | POST (escritura) | GET (lectura) |
|---|---|---|
| Localidad | `uuid_edan_localidad` | `id_edan_localidad` **+** `uuid_edan_localidad` |
| Fila de sección | `uuid_registro` | `id_seccion` **+** `uuid_registro` |
| Vivienda | `uuid_registro` | **+** `uuid_dano_vivienda` |
| Foto | `uuid_fotografia` | **+** `uuid_fotografia` |

> **`version`:** solo la exige el `PUT` (si difiere → **409** con `version_servidor`, `version_cliente`, `registro_servidor`). El `POST` **nunca** la exige.

### 2.6 Nodo `grupos` — 9 `grup_*`, derivados en el servidor

| `grup_*` | Secciones miembro (OR) |
|---|---|
| `grup_poblacion` | `impacto_poblacion`, `primera_respuesta` |
| `grup_salud` | `salud_establecimientos`, `salud_necesidades` |
| `grup_infraestructura` | `danos_viales`, `danos_infra_publica` |
| `grup_servicios` | `servicios_basicos` |
| `grup_educacion` | `unidades_educativas` |
| `grup_vivienda` | `danos_vivienda` |
| `grup_agropecuario` | `danos_agricultura`, `danos_pecuario`, `infra_productiva` |
| `grup_proteccion` | `proteccion` |
| `grup_necesidades` | `necesidades_humanitarias` |

Regla: `grup_* = true` si **alguna** sección miembro está activa (*activa* = flag `imp_*` en `true` **O** la sección tiene filas).

---

## 3. Matriz `grupo × secciones` — fuente única de verdad

Ubicación: `lib/services/edan_secciones_registry.dart` → `matrizGrupoSecciones`.

| Grupo (check page01) | Flag `grup_*` | Ruta(s) v2 (flag `imp_*`) | Tipo | Pág. |
|---|---|---|---|---|
| En población | `grupPoblacion` | `impacto-poblacion`<br>`primera-respuesta` | 1:N<br>1:1 | 03 |
| En salud | `grupSalud` | `salud-establecimientos`<br>`necesidad-salud` | 1:N<br>1:1 | 04 |
| En infraestructuras | `grupInfraestructura` | `danos-viales`<br>`danos-infra-publica` | 1:N<br>1:N | 05 |
| En servicios básicos | `grupServicios` | `servicios-basicos` | 1:N | 06 |
| En educación | `grupEducacion` | `unidades-educativas` | 1:N | 07 |
| En viviendas | `grupVivienda` | `danos-vivienda` | **1:1** (+hijos) | 08 |
| En agropecuaria | `grupAgropecuario` | `danos-agricultura`<br>`danos-pecuarios`<br>`infra-productiva` | 1:N<br>1:N<br>1:N | 09 |
| Necesidades en protección | `grupProteccion` | `proteccion` | 1:N | 10 |
| Necesidades humanitarias | `grupNecesidades` | `necesidad-humanitaria` | 1:1 | 11 |

> **Dos vocabularios, nunca mezclados** (Fase J): **9 grupos = `grup_*`**
> (los checkboxes de page01; NO viajan en el POST, el servidor los deriva) y
> **14 secciones = `imp_*`** (obligatorias en `POST /completo`). Antes los
> grupos se llamaban internamente `impPoblacion`…, colisión que en
> `proteccion` era literal: la misma variable servía de flag de grupo y de
> bandera de la sección 14. Hoy son `grupProteccion` y `impProteccion`.

**Direccionalidad (los 3 escenarios del usuario):**

| Escenario | Regla | Función |
|---|---|---|
| **Nuevo (crear)** | checks de page01 → matriz → qué secciones mostrar | `rutasDesdeGrupos(marcados)` |
| **Incompleto (editar)** | leer SQLite → **descifrar grupos** desde los `true` | `gruposDesdeActivas(rutas)` |
| **Completo (leer)** | leer SQLite tal cual → pintar grupos **y** secciones | misma lectura, sin modificar |

> `grupPoblacion` y `grupProteccion` son **independientes** (el acoplamiento destructivo se eliminó).

---

## 4. Esquema SQLite v34

### 4.1 Tablas existentes (se conservan)

`formularios` · `filas_seccion` · `viviendas` · `fotografias` · `cola_sincronizacion` · `cola_fotos` · `config`

### 4.2 Tablas de grupos y secciones activas

**Decisión (Fase B):** la tabla v31 `secciones_grupos_local` **se conserva con
su nombre actual** — ya cumple el rol de "secciones activas" (PK
`(uuid, seccion)`, con `origen` y `activa`). Renombrarla a
`secciones_activas_local` habría sido churn sin beneficio y con riesgo de
romper los 70 tests que ya pasa. Lo **nuevo** en v32 es la tabla de grupos:

```sql
-- GRUPOS (9 máx): selección del usuario + caché del servidor  [NUEVA v32]
CREATE TABLE IF NOT EXISTS grupos_local (
  uuid_edan_localidad TEXT NOT NULL,
  grupo               TEXT NOT NULL,          -- grupPoblacion … grupNecesidades (Fase J)
  seleccion_usuario   INTEGER NOT NULL DEFAULT 0,   -- lo que tildó en page01
  grup_servidor       INTEGER,                       -- caché del nodo `grupos` del GET
  PRIMARY KEY (uuid_edan_localidad, grupo)
);
CREATE INDEX IF NOT EXISTS idx_grupos_local ON grupos_local(uuid_edan_localidad);

-- Secciones activas (existente, v31, SIN cambios)
-- secciones_grupos_local(uuid_edan_localidad, seccion, grupo, origen, activa)
--   PK (uuid_edan_localidad, seccion)   ·   origen ∈ usuario|datos|backfill
```

**Roles explícitos (D8):**
- `grupos_local.seleccion_usuario` → **qué secciones mostrar** al crear/editar (origen: los checks de page01). Gobernado por la matriz de §3.
- `grupos_local.grup_servidor` → **badges y vista** sin re-leer el formulario completo (se llena desde el nodo `grupos` del `GET /completo` o del `pull`).
- `secciones_grupos_local` → la verdad por sección (activa + por qué origen); es la que decide qué páginas se muestran.

### 4.3 Cambios en `formularios`

```sql
-- Añadir a la tabla existente:
ALTER TABLE formularios ADD COLUMN pendiente_push INTEGER NOT NULL DEFAULT 0;   -- v32
ALTER TABLE formularios ADD COLUMN datos_json_servidor TEXT;                     -- v34
```
`pendiente_push = 1` marca que el formulario tiene cambios sin enviar vía `/completo`.
`cola_sincronizacion` queda **solo para borrados (`accion='D'`)**.

**Dos copias JSON con roles distintos (v34):**
- `datos_json` — snapshot del **modelo local** (`_formularioToRow` → `toJson()`).
  Lo escribe SOLO el wizard al guardar. Queda **demoted a rescate legacy**
  (localidades cuyas filas viven solo en el snapshot, nunca en `filas_seccion`).
- `datos_json_servidor` — el documento **CRUDO** del
  `GET /formularios/{uuid}/completo`. Lo escribe SOLO el motor
  (`_normalizarDocCompleto`, vía pull/descargar/Refrescar del diálogo). Es la
  verdad del servidor y la fuente de la **pestaña GET** del depurador.

`prepararPayloadCompleto` **NO** envía `responsable`/`nombre_alcalde`/
`fono_alcalde`: no son columnas de `edan_localidades` ni están declaradas en
`FormularioCompletoUpsert`; pertenecen al EDAN padre (`edan.edan`,
`EdanCreate`/`EdanUpdate`). Se conservan en local (`EdanLocalidad.toJson`) y en
la UI (page13), pero no viajan.

### 4.4 Migración v33 — rename de grupos (Fase J)

Renombra las 9 columnas de grupo en `formularios` y `localidades_offline`
(`impPoblacion` → `grupPoblacion`, …) con `_renameColumnIfPresent`
(recreate-table en SQLite), y traduce los literales de `grupos_local.grupo`
y `secciones_grupos_local.grupo` (`'impPoblacion'` → `'grupPoblacion'`, …).
`_payloadFormulario` (endpoint `POST/PUT /formularios`) **NO envía ninguna
flag** (ni las 9 de grupo ni las 14 detalladas): `FormularioUpsert` es
`additionalProperties:false` y no declara ningún `imp_*`; enviarlas da 422. El
endpoint `/completo` sí lleva las 14 detalladas (las deriva el server para los
grupos).

> **Sin compatibilidad hacia atrás** (decisión del usuario): la app nueva nace
> con BD limpia; no hay shims de `datos_json` ni protección de installs previos.

### 4.5 Migración v34 — `datos_json_servidor` (GET/POST del depurador)

Añade `formularios.datos_json_servidor TEXT` con `_addColumnIfMissing`
(idempotente, sin reset). **NO toca datos existentes**: solo agrega la columna.
El pull de `sync/pull` **dejó de escribir `datos_json`** (antes había un
doble-escritor: el wizard y el pull se pisaban la copia); el documento crudo
del servidor pasa a vivir en `datos_json_servidor`, que escribe
`_normalizarDocCompleto`. Ver §6.4.

---

## 5. Modelo `danos_vivienda` → 1:1 + `viviendas[]` (D7)

### 5.1 Cambio de modelo

| Antes (1:N) | Ahora (1:1) |
|---|---|
| N filas de `danos-vivienda`, una por comunidad | **Una sola fila** por localidad |
| `dano_total`/`dano_parcial` escritos a mano por fila | **Derivados** de `viviendas[]` (`COUNT(*)` por `tipo_dano`) |
| 1 foto por fila | Foto de la **fila** (agregada) + foto por **vivienda** |

### 5.2 Estructura

```
danos-vivienda  (1:1)  → uuid_registro, comunidad, necesidades_inmediatas,
                          observaciones, coordenada_lat/lon (solo si NO hay hijas)
   └── viviendas[]  (1:N) → uuid_registro, tipo_dano TOTAL|PARCIAL,
                             coordenada_lat/lon
```

> **`fotografia` NO viaja en ningún POST** (§20.10.C): es solo el espejo del
> path que el servidor copia al subir la foto. La subida real es
> `POST /fotografias` (multipart, con su `uuid_fotografia`), **después** de que
> la fila dueña exista. `uuid_dano_vivienda` tampoco se envía: la relación
> padre↔hija va por anidamiento.

> **Regla de coordenadas del padre (server 2026-10-11):** si la fila **tiene** `viviendas[]` → `coordenada_lat/lon = null` (las coords viven en cada hija); si **no** tiene (fila legacy) → **se conservan**.

### 5.3 Impacto

- **page08** se reescribe: una cabecera de sección + lista expandible de viviendas.
- `EdanDanoVivienda.dano_total/dano_parcial` pasan a ser `get` derivados cuando `viviendas.isNotEmpty`.
- Migración v32: colapsar las N filas legacy en **una** + sus viviendas derivadas.

---

## 6. Flujo de envío y lectura

### 6.1 Envío (D4)

```
[Sync] → 1. Para cada formulario con pendiente_push=1:
            POST /formularios/completo   (payload completo: cabecera + 14 imp_* + 14 secciones)
         2. DELETE de cada borrado en cola (accion='D'):
            · DELETE …/secciones/{tipo}/{uuid_fila}
            · DELETE …/secciones/danos-vivienda/{uuid_dano}/viviendas/{uuid_v}
         3. POST /fotografias por cada foto pendiente (DETRÁS de su fila dueña)
         4. GET /formularios/{uuid}/completo   → refrescar version, grup_servidor, fotos[]
         5. Resumen UI
```

### 6.2 Lectura / edición (D5)

```
Al abrir un EDAN:
  GET /formularios/{uuid}/completo
    → guardar cabecera en `formularios`
    → guardar las 14 secciones en `filas_seccion`
    → guardar `viviendas[]` en `viviendas`
    → guardar `fotos[]` en `fotografias`
    → guardar nodo `grupos` en `grupos_local.grup_servidor`
    → derivar `secciones_activas_local` y `grupos_local.seleccion_usuario`
```

### 6.3 Recepción de cambios ajenos (D6)

```
GET  /sync/pull?desde=<watermark>
   → aplicar LWW (sin pisar filas locales sucias)
   → borrar por tombstones
   → descargar bytes de fotos con `ruta_servidor` y sin `ruta_local`
POST /sync/ack {id_dispositivo, watermark}
```

> **Conflicto:** `/completo` no tiene `version`, así que **el último en enviar gana**. El `pull` amortigua pero no resuelve del todo; ver R2 en §9.

### 6.4 Normalización del `GET /completo` y depurador GET/POST

**Problema que resuelve:** el `GET /formularios/{uuid}/completo` devuelve las 14
secciones **anidadas** en sus claves `llaveJson`, pero
`_aplicarFormularioPull` solo escribía la cabecera + `datos_json`. Las filas
quedaban viviendo SOLO en el snapshot, mientras `prepararPayloadCompleto`
lee `filas_seccion` → el payload salía con las 14 `imp_*` en `false` "sin
datos" aunque la localidad sí tenía datos (bug "tengo datos y el JSON dice
que no").

**Solución (Opción B, decisión del usuario):** `filas_seccion` es la única
verdad local (POST) y `datos_json_servidor` la verdad del servidor (GET).
`_normalizarDocCompleto(doc)` (llamado por `aplicarDocumentoCompleto`, que
usan `EdanEnvioV2.descargar` y el *Refrescar* del depurador) aplica el
documento a las tablas fila-a-fila:

```
GET /completo → _normalizarDocCompleto(doc)
  1. cabecera → formularios  (+ datos_json_servidor = doc crudo)
  2. nodo grupos → grupos_local.grup_servidor
  3. 14 secciones anidadas → filas_seccion   (fuente del POST)
  4. danos_vivienda.viviendas[] → tabla viviendas
  5. fotos[] → tabla fotografias
```

`EdanSeccionesFuente.filasDesdeDocumentoApi(doc, uuid)` extrae las filas por
`rutaV2` directo del documento (sin pasar por el modelo Dart: ya viene en la
forma API), reusando el mismo `uuid_registro` determinista que el rescate de
snapshot. `sync/pull` converge: sus `secciones[]` ya iban a `filas_seccion` vía
`_aplicarSeccionPull`; las dos vías normalizan a la MISMA fuente.

**Depurador (long-press, `EdanJsonPreviewDialog`)** — 2 pestañas grandes con
conmutador GET/POST dentro de cada una:
- **Datos**
  - **GET**: el documento crudo del servidor (caché `datos_json_servidor` o en
    vivo con *Refrescar*, badge `caché`/`vivo`). Funciona también en
    localidades legacy (sin fila `formularios`): el uuid basta para el GET.
  - **POST**: exactamente el `body` de `POST /formularios/completo`
    (`prepararPayloadCompleto`, limpio, sin bloque de grupos), tal cual se
    codifica y envía — **sin el envoltorio `payload`/`fotos`** que antes
    inventaba el diálogo.
- **Fotos**
  - **GET**: la clave `fotos[]` del documento del servidor.
  - **POST**: los `multipart` pendientes de `POST /fotografias` (uno por foto;
    resuelve `tipo_entidad` en solo lectura).

El *Refrescar* persiste la caché vía `aplicarDocumentoCompleto`, que **omite**
la escritura si la localidad está sucia (`pendiente_push`/cola), así que un
borrador en edición no se pisa.

**Panel de sync (`SyncDebugScreen`, botón 🐞 con `kSyncDebugMode`)** — el
cliente V2 (`EdanApiV2._get/_post/_put/_delete` y el multipart de
`subirFotografia`) reporta **cada** llamada a `SyncDebugCollector` con método,
endpoint, request, response, status y duración; así el push deja ver el status
y el body reales de cada API. Además, `EdanSyncEngineV2._pushSync` propaga el
`detail` del servidor a `EdanSyncResumen.ultimoError` (y los pasos de fotos lo
conservan), de modo que el snackbar muestra el motivo real del fallo en lugar
del genérico "La sincronización falló".

---

## 7. Fotos — orden obligatorio

```
1. Capturar → generar uuid_fotografia (una sola vez) → guardar archivo + fila local
2. POST /formularios/completo   (la fila dueña YA existe)
3. POST /fotografias  (multipart)   ← si responde 404, la fila aún no llegó: reordenar
4. GET /formularios/{uuid}/completo (la foto subió la version de la fila dueña)
```

- Cambiar foto = re-subir **mismo** `uuid_fotografia` (upsert).
- Borrar foto = `DELETE /fotografias/{uuid}` (lógico server) + borrar archivo local.
- Pull → descarga de fotos ajenas por `ruta_archivo`; `borrado_logico=true` ⇒ elimina copia local.

---

## 8. Fases de trabajo

### ✅ Fase A — Correcciones de bugs (COMPLETADA)
B1–B7 de §1.1. `flutter test test\edan_v2` = **70/70**. `flutter analyze` sin errores.

### ✅ Fase B — Cliente API + esquema de grupos (COMPLETADA)
- `edan_api_v2.dart`: `crearFormularioCompleto` + `obtenerFormularioCompleto`
  (`?comprimido`). **Bug corregido de paso:** las rutas de secciones/viviendas
  generaban `edan/{uuid}/secciones/{tipo}` en vez de
  `edan/formularios/{uuid}/secciones/{tipo}` — faltaba el segmento
  `/formularios/` (verificado contra el spec vivo).
- `database_helper.dart` → **v32**: tabla nueva `grupos_local`
  (`seleccion_usuario` + `grup_servidor`) + columna `formularios.pendiente_push`.
  **Decisión:** `secciones_grupos_local` (v31) **se conserva tal cual** (ya es la
  tabla de secciones activas; renombrarla era churn sin beneficio). Backfill
  v31→v32 deriva `grupos_local.seleccion_usuario` desde las secciones activas.
- `edan_store_v2.dart` / `edan_store.dart` / `edan_store_legacy.dart`:
  `guardarSeleccionGrupos`, `leerSeleccionGrupos`, `guardarGruposServidor`,
  `leerGruposServidor`. `gruposActivos()` prefiere la selección explícita y
  cae a la derivación inversa. `guardarFormulario` escribe ambas tablas;
  `marcarBorradoFormulario` limpia `grupos_local`.
- **Hecho cuando:** round-trip guardar→cargar reconstruye grupos y secciones. ✅

### ✅ Fase C — `danos_vivienda` 1:1 + `viviendas[]` (COMPLETADA)
- `edan_page08.dart` **ya estaba** reescrito (fila única + lista de viviendas con
  tipo/coords/foto propias; contadores derivados y de solo lectura).
- `EdanLocalidad.toApiJson` envía `danos_vivienda` como **objeto único** (no
  lista) con `viviendas[]` anidadas, y anula `coordenada_lat/lon` del padre
  cuando tiene hijas (regla §20.4). `EdanDanoVivienda.toApiJson` ya derivaba
  `dano_total`/`dano_parcial` de `viviendas[]`.
- `EdanVivienda.toJson` no cambió (el servidor ignora `version` /
  `fecha_modificacion_local` en los hijos anidados).
- **Hecho cuando:** 1 fila + 3 viviendas (2 TOTAL/1 PARCIAL) ⇒ contadores 2/1. ✅

### ✅ Fase D — Motor de sync por `/completo` (COMPLETADA)
- `guardarFormulario` marca `pendiente_push=1` en vez de encolar `C`/`U` en
  `cola_sincronizacion`. `guardarFilas` y `_sincronizarViviendasDeFila` ya no
  encolan `C`/`U`; solo encolan `D` para borrados (el endpoint `/completo` es
  upsert sin borrado).
- `_pushSync` del motor: (1) procesa cada `formularios` con `pendiente_push=1`
  vía `_pushFormularioCompleto` → `POST /formularios/completo`; (2) procesa la
  cola (ahora solo `D`); (3) fotos.
- `_payloadCompletoDesdeSqlite` reconstruye el payload completo desde SQLite
  (cabecera + 14 `imp_*` + las 14 secciones con sus filas + `viviendas[]`
  anidadas para `danos-vivienda`; sin `responsable`/`alcalde` y sin
  `fotografia`, §20.10.C).
- Tras el POST exitoso: `pendiente_push=0`, `estado_local='enviado'`,
  `filas_seccion.estado_sync='confirmado'`, purga la cola de C/U, y relee
  `GET /formularios/{uuid}/completo` para aplicar LWW.
- `_esLocalidadSucia` ahora también consulta `formularios.pendiente_push=1`
  (la cola ya no tiene C/U), resolviendo el padre para filas/viviendas.
- **Hecho cuando:** enviar 1 formulario = 1 POST + N DELETE + M fotos. ✅

### ✅ Fase E — Recepción pull/ack con nodo `grupos` (COMPLETADA)
- `_aplicarFormularioPull` llama `_aplicarGruposPull` al final: si el pull
  trae el nodo `grupos` (9 `grup_*`), cachea cada uno en
  `grupos_local.grup_servidor` vía `_columnasGrupo` (nodo `grupos` plano,
  mapa `grup_poblacion` → `grupPoblacion`).
- **Bug propio corregido:** `ConflictAlgorithm.replace` borraba la fila
  entera y pisaba `seleccion_usuario` con 0. Ahora `INSERT OR IGNORE` +
  `UPDATE` de la sola columna `grup_servidor` (tanto en el motor como en
  `EdanStoreV2.guardarGruposServidor`).
- **Hecho cuando:** un EDAN editado en web aparece con sus grupos correctos en
  la app, sin perder la selección local del usuario. ✅

### ✅ Fase F — Verificación (COMPLETADA)
Nuevo suite `test/edan_v2/edan_completo_v2_test.dart` (**34 pruebas**) que fija
el contrato de las fases A–C:

| Grupo | Qué fija |
|---|---|
| **matriz grupo × secciones** | rutas por grupo; cobertura exacta de las 14 rutas; `grupoDeRuta` inverso de `rutasDeGrupo`; ida/vuelta exacta; `grupPoblacion`⊥`grupProteccion`; `necesidad-salud` ya no enciende `grup_necesidades`; **23 flags siempre presentes** (14 `imp_*` + 9 `grup_*`) |
| **EdanApiV2 · rutas** | secciones/viviendas/DELETE llevan `/formularios/` (el bug corregido); `POST /formularios/completo`; `GET /{uuid}/completo` (+ `?comprimido=true`); 400 atómico → `EdanApiError` |
| **toApiJson · /completo** | `danos_vivienda` como **objeto único**; `viviendas[]` anidadas; contadores derivados (ignora los manuales); coords del padre anuladas con hijas y **conservadas** en fila legacy; sin `fotografia` (§20.10.C) y sin `responsable`/`alcalde` (son del EDAN padre); 14 `imp_*` siempre presentes; 1:N → lista, 1:1 → objeto |
| **grupos_local (v32)** | roundtrip selección; replace pisa la anterior y deja los 9; caché del servidor no pisa la selección del usuario; `gruposActivos` prefiere la explícita y cae a la derivación inversa; `marcarBorradoFormulario` limpia la tabla |
| **migración v32** | tabla y columna existen; `pendiente_push` nace en 0; **backfill real v31→v32** (BD pre-creada a mano, secciones desactivadas no tildan su grupo) |

> **Nota:** el motor por ítem (`_pushFormulario`/`_pushFilaSeccion`/
> `_pushVivienda`) se conserva como fallback para ítems legacy en la cola
> (p.ej. datos de antes de la migración). El camino principal es `/completo`.

**Bug post-fases corregido:** `_sincronizarVistaSeccionesActivas` ahora espeja
en `localidad_secciones_activas` (tabla legacy). El listado RESP
(`resp_edan_localidad_tab.dart`) lee de ahí vía `aplicarFlagsDesdeSeccionesActivas`;
sin el espejo, los badges del listado no reflejaban lo marcado en page01.

**Bug del preview corregido (sección 09 oculta):**
`EdanLocalidadesEnvioV2Service.aplicarFlagsDesdeSeccionesActivas` leía solo la
tabla legacy `localidad_secciones_activas`, que está **vacía** para un reporte
V2 guardado solo en `filas_seccion`/`secciones_grupos_local`. Consecuencia: el
preview (`EdanPreviewRespScreen`) obtenía `impAgropecuario=false` y
`EdanResumenPage` ocultaba la sección 09 aunque el badge del listado sí la
mostraba (ese usaba `unionConGuardados:true`). Corrección: nuevo
`_leerActivasV2(idLocal)` que prioriza `EdanStoreV2.leerSeccionesActivas()`
(`secciones_grupos_local` ∪ `filas_seccion`) cuando existe fila en
`formularios`; el preview además pasa `unionConGuardados:true` como defensa.
Fuente única de verdad = los grupos true/false, como se decidió.

**Fase G — auditoría del JSON de depuración (long-press) y del payload real:**

La auditoría del JSON que genera `EdanJsonPreviewDialog` (long-press en las
tarjetas) contra el contrato vivo `FormularioCompletoUpsert` descubrió **tres
bugs** y una divergencia:

1. **🔴 CRÍTICO — el payload `/completo` enviaba las flags equivocadas.**
   `_payloadCompletoDesdeSqlite` enviaba las **9 flags de grupo**
   (`imp_poblacion`, `imp_agropecuario`, …), que el servidor **deriva** y no
   pide. El contrato exige las **14 flags de sección**
   (`imp_impacto_poblacion` … `imp_necesidad_humanitaria`) y dice textual
   *"Los grupos (`grup_*`) NO se envían"*. Corregido: se derivan desde
   `filas_seccion` vía `construirFlagsDesdeActivas`. El test que "afirmaba
   los 14" solo iteraba 9 — corregido.
   *Nota:* el endpoint cabecera `/formularios` **no acepta flags** (ni de grupo
   ni detalladas): `FormularioUpsert` es `additionalProperties:false` sin ningún
   `imp_*`, así que `_payloadFormulario` no envía ninguna y evita el 422.
2. **🟠 El JSON de long-press no era el payload real.** Mostraba el
   documento legacy `/documento` (`construirDocumento`), no lo que Fase D
   empuja por `/completo`. Ahora, si hay fila en `formularios`, el diálogo
   llama a `EdanSyncEngineV2.prepararPayloadCompleto()` (hizo falta volverlo
   estático) y el rótulo dice el endpoint. El legacy conserva su camino.
3. **🟡 `construirDocumento` leía flags solo de la legacy.** Misma clase de
   bug que el preview: ahora usa `leerActivas()` (V2-aware, renombrado de
   `_leerActivasV2`).
4. **🔴 2do bug encontrado por los tests nuevos — `danos_vivienda` llegaba
   como `[]`.** La sección se construía bien como objeto con `viviendas[]`,
   pero la asignación final del bucle (`unoAN → lista`) la **sobrescribía**
   con la lista vacía. También se emitían secciones sin filas; ahora una
   sección vacía no genera clave (consistente con flag=false).
 5. **Falta — nodo `grupos` invisible en la depuración.** Añadido un panel
    debajo del JSON con `seleccion_usuario`, `grup_servidor` y
    `secciones_activas`, claramente marcado como *no se envía* (el JSON
    copiable sigue siendo solo el payload).

**Fase I — fuente única de secciones (`filas_seccion` ∪ `datos_json`):**

El reporte en campo ("tengo datos y el JSON/preview dicen que no los hay",
localidad *Urubo*) se Reprodujo y se diagnosticó: **convivían tres mundos de
persistencia** y cada vista leía uno distinto.

| Fuente | La escribe | La leía |
|---|---|---|
| `filas_seccion` (V2) | wizard `guardarFilas` | `prepararPayloadCompleto`, `cargarSecciones` |
| `seccion_*` (legado) | `guardarSecciones` UGR/IA | `cargarSeccionesDesdeSQLite` |
| `formularios.datos_json` / `localidades_offline.datos_json` | `enviarLocalidadDocumento` → `updateLocalidad` | `cargarFormulario` |

Un reporte creado por el camino legado tenía los arrays **solo** en
`datos_json`; entonces:

* el JSON de long-press marcaba las 14 `imp_*` en `false` (leía solo
  `filas_seccion`) → y **el `POST /completo` del motor habría subido el
  documento sin secciones**: pérdida de datos real, no solo visual;
* `cargarSecciones` reescribía los arrays con `[]` encima del modelo ya
  restaurado y `EdanResumenPage` sentenciaba *"Sección no marcada, actualmente
  sin datos, solo marque si es necesario."*

Corrección — nuevo `lib/services/edan/edan_secciones_fuente.dart`
(`EdanSeccionesFuente`), **prioridad estricta por tipo** (nunca mezcla, para no
duplicar filas): `filas_seccion` → snapshot de cabecera. Detalles:

* El rescate usa `EdanLocalidad.toApiJson()` del snapshot, así aplica las
  transformaciones propias de cada sección (`_impactoPoblacionApi`,
  `_danosViviendaApi`, `_proteccionApi`) en vez de reinventar la serialización.
* `EdanLocalidad()` trae **objetos por defecto no vacíos** (`necesidadSalud`,
  `necesidadHumanitaria`, `proteccion` con sus grupos, `impactoPoblacion`):
  "la clave existe" ≠ "hay datos". Se filtra con
  `rutasConDatosEnSnapshot`, que reutiliza `recalcularFlagsImpacto()` — la única
  definición de "sección con contenido" que tiene la app. Sin esto se
  reactivaban secciones vacías y el servidor las castiga con 400.
* `id_seccion` del snapshot se promueve a `uuid_registro`; si no hay ninguno se
  deriva un **UUID determinista** (sha256 de `uuid|tipo|índice`), porque uno
  aleatorio duplicaría la fila en cada re-empuje.
* `fotografia` solo viaja si es path del servidor (`/uploads/…`); un `/data/…`
  se omite y la foto sigue su propio camino de subida.
* `prepararPayloadCompleto`, `cargarSecciones` (ya no pisa arrays vacíos) y
  `rutasConDatos` consumen la misma fuente ⇒ **badge, preview, wizard y JSON no
  pueden divergir**, y la invariante del contrato queda garantizada por
  construcción: **`imp_* = true` ⟺ ≥1 fila de esa sección en el payload**.

**Vocabulario `imp_*` vs `grup_*` (pre-Fase J):** mientras se ejecuta el
renombre interno completo, el `GET /completo` ya se traducía con un mapa privado
del motor. Se promovió al registry como única copia autorizada
(`EdanSeccionesRegistry.grupApiDeId` / `idDeGrupApi`, 9 `grup_*`), el motor la
consume, y el panel de depuración imprime `grup_poblacion…` en vez de
`impPoblacion…`, con la etiqueta explícita *Grupos grup\_* (9) · secciones
imp\_* (14)*.

**Fase H — una sola vía de envío: las APIs nuevas (`/completo` + `/fotografias`):**

Premisa del usuario: *app nueva, BD limpia y vacía* ⇒ sin deuda de
compatibilidad. Y el contrato: **POST = `POST /api/v2/edan/formularios/completo`
con las 14 `imp_*`; fotos = `POST /fotografias` (multipart `uuid_fotografia` +
`tipo_entidad` + `uuid_registro` + `archivo`) y `GET /fotografias/{uuid_foto}`**;
el grupo legado `EDAN_LOCALIDADES` (`/localidades/…/documento`) queda retirado
del envío.

Lo que estaba pasando: el botón **Enviar** de RESP usaba
`EdanDocumentoSyncService.enviarLocalidadDocumento` → `POST/PUT
/localidades/…/documento` y subía las fotos por `POST /upload`, mientras el
motor de fondo ya iba por `/completo`. **Dos vías de escritura conviviendo** —
esa es la raíz del estado dividido (`datos_json` con datos, `filas_seccion`
vacío) que producente el síntoma de la Fase I.

| Cambio | Antes (legado `EDAN_LOCALIDADES`) | Ahora (`EDAN > APIs nuevas`) |
|---|---|---|
| Enviar localidad (dashboard y pestaña) | `EdanDocumentoSyncService().enviarLocalidadDocumento` → `POST/PUT …/documento` | `EdanEnvioV2.enviar` → `EdanSyncEngineV2.enviarLocalidad` → **`POST /formularios/completo`** |
| Fotos | `POST /upload` (genérico, 1 por request) | **`POST /fotografias`** (multipart con `uuid_registro` de la dueña) |
| Ver reporte de OTRO usuario | `GET /localidades/{id}/documento` | **`EdanEnvioV2.descargar`** → `GET /formularios/{id}/completo` + aplicar + releer por la fuente V2 |
| Borrar localidad | `DELETE /localidades/{id}/documento` | **`EdanEnvioV2.borrar`** → `DELETE /formularios/{uuid_ref}` |
| Borrar fila desde el wizard | `procesarColaDeletes()` (cola legacy) | **`EdanSyncEngineV2.procesarBorrados()`** (cola `D` → `DELETE …/secciones/{tipo}/{uuid}`, `…/viviendas/{uuid}`, `DELETE /fotografias/{uuid}`) sin `pull` |
| JSON de long-press | rama `/documento` (23 `imp_*` con grupos mezclados + subida de fotos como efecto lateral) | **solo `/completo`**; si no hay cabecera V2 se imprime el modelo rotulado *"modelo local (sin formulario V2)"*. Diálogo de **solo lectura** |

Detalles de implementación:

* `EdanEnvioV2` (`lib/services/edan/edan_envio_v2.dart`) es la **única puerta**
  de envío/lectura/borrado de una localidad: resuelve el uuid, materializa la
  cabecera V2 si falta, persiste los `id_grupo_vulnerable_catalogo` que la UI
  resuelve en memoria (antes solo vivían en el modelo y `/completo` los perdía,
  porque el payload se arma desde SQLite) y delega en el motor.
* `enviarLocalidad(uuid, {idEdanLocalidadEstado})`: escribe el estado destino
  **antes** de armar el payload (el servidor recibe el documento ya enviado),
  empuja `/completo`, re-lee `GET /completo` (LWW + nodo `grupos`), confirma
  estados y después sube **solo las fotos de ESA localidad** (`_pushFotos`
  aceptó un filtro por uuid para no arrastrar fotos ajenas). Con 400/409/sin
  red deja `pendiente_push=1` **y no sube fotos**.
* `EdanDanoVivienda` leía solo listas: se añadió `parseObjetoOLista` en
  `EdanLocalidad.fromJson`, porque el `GET /completo` del servidor trae
  `danos_vivienda` como **objeto** y se perdían las `viviendas[]` al reabrirlas.

**Fase J — renombre completo `imp*` → `grup*` y retiro total de `/documento`:**

Decisión del usuario: *renombrar grupos, **todo, incluyendo modelo/BD***, y
*retirar `/documento` del todo*. La colisión que motivaba el cambio era
literal: `impProteccion` servía a la vez de flag de **grupo** y de bandera de
la **sección 14**, así que los 23 valores del mapa de grupos se estorbaban
entre sí.

* **Modelo (`edan.dart`)**: 9 propiedades `grupPoblacion…grupNecesidades` +
  `grupProteccion`, separadas de las 14 `imp_*` (que ahora solo describen
  secciones). `fromJson` lee el nodo `grupos` si viene y si no el plano.
* **BD → v33**: `_renameColumnIfPresent` recrea `formularios` y
  `localidades_offline` con las 9 columnas `grup_*`; UPDATE de literales
  `'impPoblacion'`… en `grupos_local.grupo` y `secciones_grupos_local.grupo`.
  `versionEsquema = 33`. El renombre es puramente LOCAL; `_payloadFormulario`
  (endpoint `/formularios`) **no envía ninguna flag** (`FormularioUpsert` es
  `additionalProperties:false` sin `imp_*`), y `/completo` envía las 14
  detalladas. Los `grup_*` los deriva el servidor del nodo `grupos`.
* **Registry**: `matrizGrupoSecciones`/`grupos`/labels en `grup*`,
  `grupApiDeId`/`idDeGrupApi` (única copia autorizada del mapa 9),
  `construirFlagsDesdeActivas` devuelve **23 claves** (14 `imp_*` + 9
  `grup_*`) — antes la colisión dejaba 22. `imp` de grupo quedó excluido del
  renombre masivo por regex y se resolvió a mano.
* **UI**: `ugr_edan_tab` acepta las 3 grafías en el badge y añade el grupo
  *Necesidades*; el diálogo de preview etiqueta *Grupos grup\_* (9) ·
  secciones `imp_*` (14).

**Retiro de `/documento` (grupo `EDAN_LOCALIDADES`):**

* Borrados `lib/services/edan/edan_documento_service.dart`,
  `EdanDocumentoSyncService.construirDocumento`/`enviarLocalidadDocumento` y
  `test/sync_payload_test.dart`; `EdanDocumentoSyncService` queda reducido a
  `procesarColaDeletes()` (solo `DELETE` de ítems legacy UGR/IA, que sí usan
  esas tablas).
* Eliminados del motor v1 `EdanSyncRespoService.sincronizar`,
  `eliminarLocalidad` y sus helpers `_pullDatos`/`_subirSucios`/
  `_subirFotosPendientes`/`_eliminarPendientes`/`_tablaPorSeccion`, y
  `EdanSyncService.sincronizar`/`_pullEdans`/`_pushEdans`/`_pushDeletions`/
  `SyncResult`; ambos servicios quedan como `recargar*` del listado.
* `ApiService`: extirpados `crearDocumento`, `actualizarDocumento`,
  `obtenerDocumento`, `eliminarLocalidadDocumento`,
  `_registrarDocumentoDelete` y `LocalidadConsolidadaException` (234 líneas,
  cero llamadores). **Sí se conservan** `POST /upload` (genérico, fuera de
  EDAN) y `/documentos` del repositorio de PDFs (otra feature).
* El GET migró a `EdanEnvioV2.descargar`; el `GET/DELETE /documento` de
  UGR/IA quedó solo en `edan_dialog_helper`/`ugr_localidades_tab` como
  camino legado documentado (riesgo R6).
* **Hecho cuando:** no queda ni una referencia viva a `POST/PUT/GET/DELETE
  /localidades/{id}/documento` en el envío de RESP. ✅

**Bug de contrato encontrado al revisar las fotos (`tipo_entidad`).**
`edan.fotografias.tipo_entidad` tiene un **CHECK con 15 valores**: los 14 nombres
cortos de **tabla** + `'vivienda'` (EDAN_ESQUEMA_BD §3.7, PLAN §7/§20.7). Pero las
páginas 04-09 del wizard registran sus fotos con el marcador local
**`'filas_seccion'`**, que **no es uno de los 15** → todo `POST /fotografias` del
wizard habría sido rechazado por el servidor.

Trampas al corregirlo:
* el valor válido es `EdanSeccionDescriptor.tabla`, **no** `llaveJson`. Difieren
  en dos secciones: `salud_establecimientos` ≠ `establecimientos_salud` y
  `primera_respuesta` ≠ `necesidad_primera_respuesta`. Usar la clave JSON también
  viola el CHECK.
* `filas_seccion.tipo` guarda la **ruta v2 con guiones** (`danos-agricultura`),
  mientras que los seeds de prueba y datos viejos usan guiones bajos.

Solución en un solo punto: `EdanSyncEngineV2._resolverTipoEntidad`, invoked al
subir (la fila dueña ya está `confirmada` por el gate, así el lookup siempre
resuelve). Traduce por `fila.tipo` con `EdanSeccionesRegistry.tipoEntidadDesdeTipo`
(tolerante a las 3 formas), deja `fotografias`/`cola_fotos` normalizados en local
y, **si no puede resolver, NO sube** la foto (la deja en cola con el motivo) en
vez de mandar un valor inválido. Nuevos helpers en el registry:
`tipoEntidadDeRuta`, `tipoEntidadDesdeTipo`, `esTipoEntidadValido`.

**Fase K — depurador GET/POST + normalización del `/completo` (v34):**

Decisión del usuario: rediseñar el diálogo de long-press en **2 pestañas**
(GET = documento del servidor, POST = lo que envía la app) y hacer de
`filas_seccion` la única verdad local (POST) y de `datos_json_servidor` la
verdad del servidor (GET). Detalle completo en **§4.5 y §6.4**.

* **BD → v34**: `formularios.datos_json_servidor TEXT` (`_addColumnIfMissing`,
  idempotente). El pull de `sync/pull` **dejó de escribir `datos_json`** (se
  eliminó el doble-escritor wizard↔pull).
* **Motor**: `_aplicarFormularioPull` refactorizado sobre `_columnasCabecera`
  + `_columnasPreservadas`; `_normalizarDocCompleto` normaliza el documento
  anidado del `GET /completo` hacia `filas_seccion`/`viviendas`/`fotografias`
  y guarda el doc crudo en `datos_json_servidor`. `aplicarDocumentoCompleto`
  ahora apunta a `_normalizarDocCompleto`.
* **Fuente**: `EdanSeccionesFuente.filasDesdeDocumentoApi(doc, uuid)` extrae
  las filas por `rutaV2` directo del doc API (sin pasar por el modelo),
  reusando `uuid_registro` determinista + `_normalizarFotografia`.
* **Payload**: `prepararPayloadCompleto` arma cabecera + 14 `imp_*` + secciones
  desde SQLite; **no** incluye `responsable`/`nombre_alcalde`/`fono_alcalde`
  (son del EDAN padre) ni `fotografia` (§20.10.C).
* **Tope de catálogo**: `impacto_poblacion` (flag true) = exactamente 4 filas
  (`id_grupo_etario` 1-4) y `proteccion` (flag true) = exactamente 8
  (`id_grupo_vulnerable_catalogo` 1-8); las faltantes se rellenan en 0 con
  `uuid_registro` determinista (`EdanSeccionesFuente.uuidFilaSintetica`).
* **Helpers estáticos** (diálogo + tests, sin instanciar el motor):
  `fotosPendientesDeLocalidad` (join dueña sin gate de `confirmado`) y
  `resolverTipoEntidadSoloLectura` (no escribe en la cola).
* **Diálogo (`edan_json_preview_dialog.dart`)**: reescrito con
  `TabController` (GET/POST). GET con badge `caché`/`vivo` + *Refrescar*
  (persiste vía `aplicarDocumentoCompleto`, omite si la localidad está sucia);
  POST con payload limpio + multipart de cada foto pendiente. **Eliminado** el
  panel de grupos que leía `grupos_local`/`secciones_grupos_local` (causa del
  bug reportado: todo `false`/`null` en localidades legacy).
* **Tests**: `edan_get_completo_norm_test.dart` (3 nuevos) fija la
  normalización (filas/viviendas/fotos/grupos/caché), el payload que ya ve
   las filas, y que NO se pisa una localidad sucia.

**Fase L — revisión de flujos (abrir/visualizar/editar/crear) y consistencia SQLite:**

- **Crear**: el FAB `+` de `resp_screen.dart` abre `EdanFormWizard`; al guardar,
  `_guardar` (`edan_form_wizard.dart`) genera el `id_local`/uuid
  (`insertLocalidad`), y luego `guardarFormulario` (cabecera) +
  `guardarFilas` (secciones/viviendas). El `uuid_edan_localidad` **es** el
  `id_local`; el guardado de cabecera usa `INSERT OR REPLACE`.
- **Abrir/visualizar**: la tarjeta del listado
  (`resp_edan_localidad_tab.dart`) lee `localidades_offline`; el preview
  (`edan_preview_resp_screen.dart`) detecta V2 con
  `EdanStoreV2.cargarFormulario` y carga las secciones desde `filas_seccion` +
  `viviendas`. El botón *editar* solo se habilita en estado borrador.
- **Editar/guardar**: mismo `_guardar`; marca `pendiente_push=1`; la
  `cola_sincronizacion` queda **solo** para borrados (`accion='D'`). Cabecera,
  secciones, viviendas y fotos van por `/completo` + `/fotografias`.
- **Consistencia SQLite** (`database_helper.dart` v32–v34): identidad
  `uuid_edan_localidad == id_local == EdanLocalidad.idLocal`;
  `filas_seccion.tipo` con rutas guionadas; `viviendas.uuid_dano_vivienda →
  filas_seccion.uuid_registro` (tipo `danos-vivienda`); FKs **lógicas** (no hay
  `FOREIGN KEY` en el DDL, borrado manual ordenado). Sin columnas fantasma ni
  columnas leídas ausentes en las 8 tablas V2.
- **🔴 Bug corregido — la edición local borraba la caché GET.**
  `guardarFormulario` usa `INSERT OR REPLACE` con un row que **omitía**
  `datos_json_servidor` (v34), así que cada guardado local dejaba la columna en
  NULL y el depurador (long-press) perdía el documento del servidor (pestaña
  GET). Corregido: se arrastra `datos_json_servidor` (y `version`) de la fila
  previa, igual que ya se hacía con `version`. Test nuevo en
  `edan_store_cola_v2_test.dart`.
- **Defaults del esquema alineados:** `filas_seccion.estado_sync` pasa a
  `DEFAULT 'pendiente'` y `formularios.secciones_activas_json` a `DEFAULT '[]'`
  (antes `'confirmado'`/`'{}'`). Eran valores muertos (todo escritor los fija
  explícito) pero ahora el DDL coincide con el valor real; solo afecta a
  instalaciones nuevas.
- **Observación menor (sin cambio):** `fotografias.uuid_edan_localidad` puede
  quedar `''` si no se resuelve la fila dueña (la foto permanece en `cola_fotos`
  con su motivo y no se sube).

**Verificación final (tras Fases D+E+G+I+H+J+K+L):**

| Comando | Resultado |
|---|---|
| `flutter analyze lib test` | **0 errores, 0 warnings** (276 `info` de estilo preexistentes: comillas dobles, `prefer_const`, `avoid_print` en tests, etc.). Los **17 warnings preexistentes** de la reescritura EDAN (restos J8) fueron **limpiados**: métodos muertos `_resumenDocumento`/`_registrarFalloDocumento` en `api_service.dart`, `_crearFicha` + import huérfano en `resp_screen.dart`, `_esMasNueva`/`_preservarEncabezado`/`_EstadosServidor`/`_EstadoItem` en `edan_sync_respo_service.dart`, 4 imports sin uso en `edan_sync_service.dart`, 6 imports sin uso en `edan_sync_respo_service.dart`, campo `_aEscuchar` en `edan_ia_voz_real_test.dart`. |
| `flutter test test\edan_v2` | **153 OK, 0 fallos** (+ tope 4/8, `fotografia` fuera de todo POST, fuentes del depurador long-press, preservación de la caché GET) |
| `flutter test` (suite completa) | **892 OK, 0 fallos** (3 skipped). Sin regresiones del cambio de pull ni de la limpieza de warnings. |

---

## 9. Riesgos

| # | Riesgo | Mitigación |
|---|---|---|
| **R1** | `/completo` **no borra** → una sección borrada localmente se conserva en el server | ✅ Mitigado: `cola_sincronizacion` con `accion='D'` se procesa tras el `/completo` (Fase D) |
| **R2** | Sin `version` en el POST → **el último en enviar gana** entre dos dispositivos | `pull` + `ack`; en edición concurrente severa, resolver a mano |
| **R3** | **400 atómico** si un flag queda `true` sin filas | ✅ Mitigado: las 14 `imp_*` se derivan del mismo conjunto que las secciones (`EdanSeccionesFuente`, Fase I), así flag↔fila son la misma variable; y el rescate de `datos_json` filtra los objetos por defecto con `recalcularFlagsImpacto` |
| **R4** | Reset de BD = pérdida de lo no sincronizado | Operación: sincronizar antes de instalar |
| **R5** | Fotos subidas antes de que exista la dueña → 404 | Orden estricto fila→foto; 404 ⇒ reordenar y reintentar |
| **R6** | UGR/IA comparten tablas viejas | Se inyecta `EdanStoreLegacy`; no evolucionan |

---

## 10. Referencias rápidas

- Contrato de endpoints y payloads: **`PLAN_APIS_V2_EDAN.md` §19 (guía app) y §20 (actualización 2026-10-11)**.
- Esquema físico del servidor: **`EDAN_ESQUEMA_BD.md` §3** (§3.7 fotos, §3.9 viviendas, §3.10 `dispositivo_sync`).
- Spec vivo: `GET https://api.climbat.net/docs/v2` → grupo `EDAN > APIs nuevas`; spec `/openapi.v2.json`.
- Código: `lib/services/edan_secciones_registry.dart` (matriz), `lib/services/edan/edan_store_v2.dart` (store), `lib/services/api/edan_api_v2.dart` (cliente), `lib/services/sync/edan_sync_engine_v2.dart` (motor).
