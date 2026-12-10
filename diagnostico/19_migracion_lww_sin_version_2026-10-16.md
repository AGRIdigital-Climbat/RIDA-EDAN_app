# 19 — Migración LWW: fuera `version`/409 de la app (2026-10-16)

## TL;DR
- Verificado en vivo contra prod (`api.climbat.net`, usuario 7051296, datos `TEST_LWW_*` + limpieza total): LWW desplegado — PUT sin `version`→200, `POST /completo` sin `version` sobre existente→200 (el 400 previo era por `imp_*` faltantes, regla que se mantiene), respuestas sin `version`, `POST /fotografias` trae **`fila_dueña`** con el espejo. Limpieza: foto + sección + formulario TEST borrados (3×DELETE ok).
- La app ya no envía `version` en ningún PUT/POST, no maneja 409, no muestra UI de conflictos. BD limpia v37 (upgrade destructivo: recrea tablas sin columnas de versión).

## Qué se borró
- Motor: comparador canónico completo (`_canon/_norm/_igualValor/_canonFila/_filasCanon/_listasIguales/_filasIguales/mismoContenidoEnviado`), `_intentarAutoRebase`, self-heal exige-version, `EdanApiConflict`→error genérico (catch defensivo conservado), `conflictos++` y writes de `server_snapshot`/`servidor_snapshot` (3 sitios), envío de `version` en PUT cabecera/sección/vivienda y POST `/completo`, `_aplicarVersionFila`→`_aplicarIdsRespuesta` (solo ids), re-pull post-fotos (reemplazado por espejo `fila_dueña`).
- Store: `listarConflictos/uuidsEnConflicto/leerSnapshotConflicto/resolverConflictoMio/descartarLocalParaSuya/contarConflictosSync/conflictosNotifier/stream`; D se decide por `id_server` / `estado_sync='confirmado' || remote_id`.
- UI: pantalla tuya/suya, chip "Conflicto", acción "Ver" del snackbar, menciones en UGR; `sync_diagnostico case 'conflicto'`→aviso genérico.
- Modelos: `version` en `EdanRegistroV2/EdanVivienda`, `versionAEnviar/servidorSnapshot` en `EdanColaItem`.
- Tests: borrados `edan_conflicto_resolucion_test.dart` + grupo 409/auto-rebase + test 409-snapshot + test exige-version; nuevo grupo `LWW sin version` (POST/PUT sin version, confirmación sin version, espejo `fila_dueña`).

## Qué se agregó (LWW)
- `_aplicarConfirmacionFoto`: espejo `fotografia` de la dueña desde `fila_dueña` (parseo defensivo `fila_dueña`/`fila_duena`) a `datos_json` (sección) o columna (vivienda); marca `borrado_logico=1` a fotos locales anteriores de la misma dueña (1 activa por fila).
- BD v37: CREATE sin `version/server_version/server_snapshot/version_a_enviar/servidor_snapshot`; `_onUpgrade` con `oldVersion<37`→DROP+recreate+return. **Aviso: el equipo que actualice pierde lo pendiente no sincronizado; sincronizar antes de instalar.**

## Verificación
- `flutter test`: **990 OK, 3 skipped, 0 fallos**. `flutter analyze lib test`: 0 errores.
- Sin referencias restantes a conflicto/snapshot/version-wire en lib/test (solo comentarios y migración vieja inalcanzable).

## Revisión exhaustiva post-migración (2026-10-16, segunda pasada)
- Barrido total `version|409|conflicto|snapshot` en lib/test: solo quedan comentarios actualizados, `EdanApiConflict` defensivo (parseo por si el servidor viejo responde) y asserts de ausencia en tests. Cero `conflictos++`, cero writes de snapshot.
- 3 comentarios obsoletos corregidos (`version (solo PUT)`, `PUT requiere version`, `estados devuelve version`, `estado/versiones locales`).
- Consistencia esquema v37: ninguna query/insert/modelo referencia columnas eliminadas (verificado por grep + suite que ejercita los inserts).
- Brecha detectada y cerrada (CAMBIOS §7.5): `registrarFoto` no retiraba la anterior → nuevo `_retirarFotosAnterioresDuena` (purga si nunca subió; `borrado_logico=1` si ya está arriba para que `_pushBorradosFotos` propague el DELETE). Pull también impone 1-activa (`_aplicarFotoPull` retira la sincronizada anterior, respeta pendientes de subida). 3 tests nuevos en `edan_foto_lifecycle_v2_test.dart`.
- Checklist CAMBIOS §7 verificado 5/5: (1) `version` fuera de modelos, (2) fuera del wire PUT/POST, (3) fuera UI/manejo 409, (4) espejo desde `fila_dueña.fotografia`, (5) reemplazo borra la anterior local.

## Caso Ghgg (`eb39…`, 409 del 15/10)
- Con LWW ese loop no puede repetirse: el push sin `version` aplica (último gana) y la foto sube con `fila_dueña`. Si el equipo aún tiene el snapshot/estado viejo, al actualizar a v37 la BD se recrea y el próximo sync baja el estado real por pull.
