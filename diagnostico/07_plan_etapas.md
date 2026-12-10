# 07 — Plan por etapas (limpio, sin legacy)

## Etapa 0 — Cliente API (0.5d) ✅ base verificada hoy
- [ ] Path `GET /formularios/{ref}[/completo]` (quitar `?id=`).
- [ ] POST sin `id_seccion/id/version/fotografia/grup_*`; PUT con `version`.
- [ ] `tipo_entidad` = `tabla` canónica en captura (no `filas_seccion`).
- [ ] `Idempotency-Key` por operación + `409 → registro_servidor`.
- Hecho cuando: `flutter test test/edan_v2` verde + test rutas.

## Etapa 1 — DB v35 + outbox (2-3d)
- [ ] Borrar legacy (tablas, `EdanStoreLegacy`, `/documento`, espejos).
- [ ] Esquema `02_db_local_limpia.md` + `db.transaction` en todo guardar.
- [ ] `remote_id UNIQUE`, `sync_state` vs `business_state`, `pending_submit`.
- Hecho cuando: kill a mitad de guardar no deja huérfanos.

## Etapa 2 — Sync engine (2d)
- [ ] Secuencia `03_sync_engine.md`; parsear `resultados[]`; 400/403/404→rechazado;
      tombstone respeta sucio; pull-final tras fotos; backoff solo transitorios.
- Hecho cuando: mixto aplicado/conflicto/error no marca falso confirmado.

## Etapa 3 — Wizard rol 7 (2d)
- [ ] `_guardar` único transaccional, uuid una vez, autosave, GPS no bloqueante.
- Hecho cuando: crear offline → matar app → reabrir intacto + 1 pendiente.

## Etapa 4 — Fotos (1d)
- [ ] `report_photos/<uuid>.jpg`, sha streaming, encola en captura, gate dueña, conc. 2.
- Hecho cuando: 3 fotos, falla 1 → 2 synced + 1 pending.

## Etapa 5 — Grupos/badges (1d)
- [ ] Fuente única filas; `seleccion` vs `servidor` separados.
- Hecho cuando: badge = preview = wizard = POST.

## Etapa 6 — Verificación
- [ ] `flutter analyze` 0 errores, suite completa verde, checklist §26
      `arquitectura_flutter_offline_first.md` (timeout no duplica, 409, tombstone,
      cambio usuario, disco lleno).
