# 10 — Implementación robusta (2026-10-15): breaking 2026-10-14 + arranque + CRUD + fotos

Alcance: `edan_localidades` (no `edan` padres), rol 7 RESP, wizard EDAN.
Base: `CAMBIOS_2026-10-14_INVARIANTE_GRUP_OFFLINE.md` + verificación viva
`diagnostico/09` + `arquitectura_flutter_offline_first.md`.

## Etapa 0 — Adaptación a breaking changes (aplicado)

1. **Envelopes nuevos** (`edan_api_v2.dart`):
   - `EdanApiResult.resumen` nuevo campo.
   - `_unpackList` acepta `data` lista **o** `{items, resumen, total}`.
   - `obtenerFormulario` desempaqueta `{cabecera, secciones_resumen}`.
   - `obtenerResumenEstados()` (limit=1, el resumen cubre todo el alcance).
2. **`grup_*` planas autoritativas** (`edan_sync_engine_v2.dart`):
   - `_columnasGrupo` lee planas primero, nodo `grupos` solo fallback.
   - `_aplicarGruposPull(uuid, fila)` llena columnas + caché desde planas.
   - Invariante vivo verificado: 0 violaciones.
3. **Inicio sin legacy**: `resp_dashboard_tab._cargarIndicadores` usa el
   resumen V2 de `estados` (`por_estado` → conteos, total = suma;
   huérfanas/consolidadas locales) + fallback local. `mis-resumen` fuera
   del flujo RESP.
4. **Fotos `/completo` sin `uuid_edan_localidad`**: ya resuelto por
   `_normalizarDocCompleto` (`?? uuid` del documento); documentado en 09.
5. **`fotografia` prohibida en POST/PUT**: `sanitizePostPayload` + test.

## Etapa 1 — Arranque robusto (aplicado)

1. **Primera pintura no bloqueante**: `resp_screen` muestra el contenido
   + franja delgada de progreso (se eliminó el overlay de pantalla
   completa que bloqueaba SQLite hasta terminar la red).
2. **Red en segundo plano**: `ReporteProvider.initialize()` publica lo
   local y corre geografía+catálogos con `unawaited`; al terminar bump
   `EdanStoreV2.catalogosVersion` y ambas pestañas recargan nombres.
3. **Recuperación de arranque**: `_recuperarSubiendoVencidos()` al inicio
   de cada corrida (`subiendo` → `pendiente` en ambas colas).
4. **Multi-cuenta**: `EdanSyncEngineV2(usuarioId:)` → watermark
   `sync_watermark_v2_<userId>`; push de formularios y fotos filtrado por
   dueño (filas sin dueño se siguen procesando).
5. Login y botón sync pasan `usuarioId` (auth + resp_screen).

## Etapa 2 — CRUD + borrados + fotos (aplicado)

1. **Borrado `D` + 404 = éxito**: se purga la cola y cuenta como enviado
   (antes quedaba `rechazado` eterno por una fila que ya no existe).
2. **Archivo de foto ausente**: purga la cola pero deja
   `fotografias.upload_state='failed'` + `last_error` visible (antes
   silencio total).
3. Creación/edición ya eran transaccionales (`guardarTodo`, UUID único);
   envío con `pending_submit` + confirmación solo con 200; fotos solo con
   dueña confirmada y gate por tipo.

## Tests nuevos (+10, suite 945 OK)

- API: `{cabecera,secciones_resumen}`, `{items,resumen,total}`,
  `obtenerResumenEstados` (limit=1), `sanitizePostPayload` prohíbe
  fotografia/version/grup_/ids.
- Motor: planas persistidas sin nodo, estados actualiza desde items,
  D+404 purga, recuperación de `subiendo`, watermark por usuario, push
  solo filas propias.

## Pendiente (manual en dispositivo)

- Recompilar APK, desinstalar, login 7051296: lista con 2 reportes,
  badges, indicadores desde resumen V2.
- Probar kill a mitad de guardado/subida de foto, modo avión, cambio de
  usuario con pendientes.
