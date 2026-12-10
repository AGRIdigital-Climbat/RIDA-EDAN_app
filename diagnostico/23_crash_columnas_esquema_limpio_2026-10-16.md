# 23 — Crash `pendiente_actualizacion` + esquema limpio v40 (2026-10-16)

## El crash (reporte vivo: borró datos, login, sync → "La sincronización falló")
- `DatabaseException(no such column: pendiente_actualizacion)`: `_actualizarEstadoLocalDesdeEstados` escribía `pendiente_actualizacion`/`pendiente_eliminacion` en `formularios`, columnas inexistentes en el esquema limpio. En BDs viejas existían (migración legacy); en instalación fresca explota. Los mocks nunca traían esas keys → tests ciegos.

## Fix
- Fuera esas dos escrituras: son flags informativos del servidor sin equivalente necesario (lo local usa `pendiente_push` + cola `D`).
- Segundo fantasma de la auditoría (120 escrituras vs esquema, 1 más): `viviendas.remote_id` en `purgarSecciones` — no existe en el esquema; la señal ahora es el padre confirmado (el doc viaja anidado; un DELETE de más 404-purga sin pérdida).
- Resto: OK (incl. `fotografias.remote_id` y `filas_seccion.remote_id`, que sí existen).

## Diseño limpio v40 (política aprobada: crear limpias, no migrar)
- `versionEsquema` 39→40; `_onUpgrade` = solo `DROP + CREATE` de las 6 tablas V2 (cualquier versión anterior se alinea; sincronizar antes: lo no subido se pierde).
- Eliminadas ~800 líneas muertas: cadena ALTER v2→v39, `_resetDatabase`, `_addColumnIfMissing`, `_hasTable/_hasColumn`, `_renameColumnIfPresent`, 3 backfills.
- Tests de migración reescritos a semántica v40 (wipe verificado: sin restos del esquema viejo).

## Verificación
- `flutter test`: **1006 OK, 3 skipped, 0 fallos** (incl. regresión Ghgg con forma real del servidor + v40 wipe + v38/v39 columnas). `flutter analyze lib test`: 0 errores/warnings.
