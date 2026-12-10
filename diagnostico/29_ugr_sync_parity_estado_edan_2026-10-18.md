# 29 - UGR: mapa offline-first, sync paridad RESP y estado EDAN (2026-10-18)

## Contexto
Secuela de `28_...` (paridad Localidades/FAB↔wizard). Aquí se cerraron las
demás pantallas UGR **con las APIs ya vivas** (sin la adaptación completa de
edan padre, que queda en fase 2) y se alineó el **botón sincronizar** a la
lógica de RESP.

Decisiones del usuario: **Guía/IA intactas** (túnel trycloudflare caído; no se
toca). **EDAN → fase 2** salvo estado/secciones. **Mapa → filtro `idMunicipio`
explícito en el store.** Recordatorio operativo: las **fotos** ahora viajan por
`POST /edan/fotografias` + pull con `ruta_local` (el sync necesita `usuarioId` y
la carpeta para descargarlas).

## 1. Mapa UGR offline-first (antes: server puro)
- `ugr_screen.dart` inyectaba a `RespMapaTab` un `cargarLocalidades` que llamaba
  `ApiService.getLocalidadesMunicipio` (**solo online**). RESP usa el **store**.
- Ahora el mapa lee SQLite filtrado por municipio:
  ```dart
  cargarLocalidades: () async {
    final municipio = AuthService.instance.currentToken?.idMunicipio;
    if (municipio == null) return <EdanLocalidad>[];
    return EdanStoreV2.instance.listarFormularios(idMunicipio: municipio);
  }
  ```
- El sync pull **sí** escribe `id_municipio` en `formularios` (verificado:
  `_columnasCabecera` del motor, y `_formularioToRow` del store), así que el
  municipio se pinta igual sin conexión.
- **Store**: `listarFormularios({int? usuarioId, int? idMunicipio})` — WHERE
  compuesto AND (antes solo `usuarioId`). Se quitó el import `api_service.dart`
  huérfano de `ugr_screen.dart`.

## 2. Recursos (sub-pestaña de EDAN) offline
- `UgrRecursoTab._cargarDatos` antes, sin red, **no cargaba nada**.
- Ahora: caché JSON en `SharedPreferences` (`recurso_documentos_cache_v1`) de la
  lista de `filtrarDocumentos`; offline (y en el `catch` de la corrida online) se
  pinta la última lista. Los **tipos** ya vienen de SQLite vía `ReporteProvider`.
- La descarga/ver de PDF ya cacheaba el archivo en `documents_cache/`; los
  handlers tienen `try/catch` con snackbar, así que un tap offline degrada bien.

## 3. Botón sincronizar = paridad RESP (`ugr_screen.dart`)
Divergencias encontradas vs `resp_screen._sincronizar` y corregidas:
- `dirFotos`: era `edan_fotos` **sin `create`** → el motor no tenía dónde escribir
  → **fotos nunca se bajaban**. Ahora `report_photos` + `create(recursive: true)`
  (única carpeta, igual que RESP).
- `EdanSyncEngineV2` **sin `usuarioId`** → ahora `usuarioId: AuthService.instance.userId`
  (scoping de la bajada de fotos propias).
- `try { sincronizar } finally {...}` **sin `catch`** → un throw escapaba sin
  snackbar. Ahora `catch (e) => EdanSyncResumen(exito:false, ultimoError:...)`.
- Snackbar: se agregó `fotosDescargadas` a `partes` y al `auto-gate`; duración
  3s → **5s**.
- **Auto-sync al reconectar**: `_onConnectivityChanged` llamaba `_sincronizar`
  directo (podía apilar). Ahora espejo RESP: `_sincronizandoAuto` +
  `_sincronizarSiHayPendientes()` (chequea `refrescarPendientes`, `sincronizando`,
  `pendientes>0`) vía `unawaited`. Se agregó `import 'dart:async';`.
- El botón de la AppBar ya tenía el mismo gating (online && chequeado &&
  !sincronizando, estados "verificando"/"sin conexión", badge de pendientes).
- Los **estados** (`GET /formularios/estados?fecha_modificacion_desde=`) ya los
  aplica el motor dentro de `sincronizar()` (compartido) y las pestañas se
  refrescan al terminar → badges/`id_edan_localidad_estado` actualizados.

## 4. Estado EDAN (familia cabecera §20.16/§20.17)
- Los GET nuevos traen `estado_edan: {id_estado, nombre}` anidado (no el `estado`
  plano). Consecuencias corregidas:
  - **`Edan.fromJson`**: helpers `_nodoEstadoEdan`/`_estadoIdEdan`/`_estadoNombreEdan`
    leen `estado_edan` y toleran las formas viejas (`estado` string/map,
    `estado_obj`, `id_estado` plano con prioridad). Default `borrador`/1, nunca vacío.
  - **Card `_EdanServidorCard`**: `edan['estado'] ?? edan['estado_edan']`
    (`_safeStr` resuelve el Map a su `nombre`).
- **Secciones del card**: con `localidades[]` como **documento**, los `grup_*`/`imp_*`
  están bajo `cabecera` (y su nodo `grupos`). `_enriquecerEdanMap.marcado.plano`
  ahora lee raíz + `grupos` + `cabecera` + `cabecera['grupos']`.
- Pendiente fase 2 (no hecho): desempacar el **documento completo** en
  `Edan.fromJson` (`localidades[]` → `EdanLocalidad`), re-identificar la copia
  local por `uuid_edan`/`id_edan` (los GET ya no traen `id_local`), consolidar
  canónico por uuid, `/usuarios/` con slash, `consolidarAuto` body→query.

## Verificación
- Nuevos tests: `test/ugr/ugr_localidades_dedup_test.dart` (+6, fase anterior),
  `test/edan_v2/edan_store_listar_municipio_test.dart` (+4),
  `test/ugr/ugr_edan_estado_test.dart` (+5).
- `flutter analyze lib test`: **0 errores / 0 warnings** (337 `info` preexistentes;
  mis líneas limpias).
- `flutter test`: **1112 OK, 0 fallos (3 skipped)**.
