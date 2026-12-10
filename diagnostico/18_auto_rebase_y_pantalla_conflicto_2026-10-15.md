# 18 — 409 idéntico se auto-resuelve; conflicto real tiene pantalla tuya/suya (2026-10-15)

## TL;DR
- El 409 **idéntico** (foto subida que bumpió versión) ya no pide nada al usuario: se adopta versión+id y se reintenta **una vez** (auto-rebase). Sin esto, cada foto exitosa dejaba un "conflicto" fantasma.
- El 409 **real** ahora es visible y resoluble: chip "Conflicto" en la tarjeta + pantalla de comparación mía/suya con dos acciones.

## Comparador `mismoContenidoEnviado` (motor, puro, testeado)
- Cabecera: compara **valor normalizado** (`_igualValor`): `null ≡ 0 ≡ '' ≡ []` (el servidor rellena con 0/'' lo que el POST omitió; ej. `total_poblacion_afectada 0 vs null`).
- Filas: multiset por sección (`_listasIguales` empareja sin importar orden) + normalización de vacíos **por par** (`_norm`/`_igualValor` por clave).
- Ignora: `version`, fechas, espejo `fotografia`, ids internos, `fotos[]` (verificado vivo §9: la foto NO cambia el doc).
- Dirección segura: ante la duda → `false` (conflicto visible, nunca pisar cambios ajenos).

## Auto-rebase (`_intentarAutoRebase`)
- Solo si el comparador dice idéntico: adopta `version`+`id_server` del doc, limpia snapshot, **reintenta el PUT una vez** con versión fresca. `conflictos` no suma; si el retry falla, el 409 se marca como antes.
- Tests nuevos en `edan_sync_engine_v2_test.dart`: idéntico→auto-resuelto (PUT una vez), distinto→conflicto.

## Pantalla tuya/suya (`edan_conflicto_screen.dart`)
- Lista conflictos desde `listarConflictos()` (filas con `server_snapshot`); detalle = tabla campo × mía/suya con diferencias resaltadas (el snapshot ya trae la cabecera del servidor: **funciona offline**).
- "Usar la mía" (`resolverConflictoMio`): adopta versión/id, limpia snapshot, deja `pendiente_push=1`. Sin red.
- "Usar la suya" (`descartarLocalParaSuya` + `aplicarDocumentoCompleto` del GET `/completo`): purga filas/viviendas/fotos+cola **sin `D`** (el servidor ya tiene su verdad), limpia pendientes/intención/snapshot, normaliza el doc. Requiere red.
- Entradas: chip "Conflicto" en la tarjeta (navega directo al uuid) + acción "Ver" en el snackbar de sync. El back devuelve si hubo resoluciones para refrescar las pestañas.

## Verificación
- `flutter test`: **996 OK** (~3 omitidos preexistentes).
- `flutter analyze` en tocados: 0 errores/warnings (solo infos de estilo preexistentes).
- Casos borde cubiertos: vacíos cruzados (`0 vs null`, `'' vs null`, clave ausente), orden de filas, `mismoContenidoEnviado=false` sin cabecera.

## Checklist dispositivo (manual, pendiente)
1. APK limpio → login 7051296 → sync: un 409-idéntico NO debe dejar chip (auto-rebase silencioso).
2. Editar en 2 dispositivos → sync → chip "Conflicto" + pantalla compara + "mía" reenvía / "suya" reemplaza.
3. "Suya" sin red → mensaje de error, nada se borra.
