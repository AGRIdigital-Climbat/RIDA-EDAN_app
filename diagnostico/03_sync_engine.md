# 03 — Sync engine limpio (orden + estados)

Solo 3 endpoints + fotos. Nada de `/documento` ni motor v1.

```mermaid
sequenceDiagram
  participant App
  participant API
  App->>API: GET /formularios/estados?fecha_modificacion_desde=<wm>
  API-->>App: id+uuid+estado+version+grupos+tiene_cambios (ligero, badges)
  App->>App: actualiza badges locales (NO pisa sucio; NO crea filas)
  App->>API: GET /formularios/{uuid}/completo (solo tiene_cambios=true)
  App->>API: GET /sync/pull?desde=<watermark>
  API-->>App: watermark + formularios/secciones/viviendas/fotos/tombstones
  App->>App: aplicar (NO pisar pendiente/subiendo; tombstone respeta sucio)
  App->>API: POST /sync/ack {id_dispositivo, watermark}
  App->>API: POST /formularios/completo (1 por form pendiente_push)
  API-->>App: resultados[] + formulario
  App->>API: DELETE secciones/viviendas/fotos (cola D)
  App->>API: POST /fotografias multipart 1x1 (dueña confirmada)
  App->>API: GET /sync/pull (releer version bump por foto)
  App->>API: POST /sync/ack
```

## Máquina de estados (outbox + fotos)

| Respuesta | Estado | Acción |
|---|---|---|
| 200 `aplicado` / foto 200 | confirmado → purgar | guardar `remote_id + version` |
| 200 `conflicto` / 409 | conflicto | guardar `server_snapshot`, UI "tuya o suya"; reintentar con `version_servidor` |
| 200 `error` / 400 / 403 / 404 foto huérfana | rechazado | no reintenta solo; corrige dato o reordena (foto detrás de fila) |
| 401 / red / timeout / 5xx | pendiente + backoff | `attempts+1`, `next_retry = now + min(1h, 2^n) + jitter` |

* `subiendo/processing` antes de enviar; al arrancar, `processing` vencido → `pending`.
* Fotos con concurrencia 2, gate `dueña synced`, `404` no es backoff.
* `watermark` avanza solo tras aplicar + ack.
