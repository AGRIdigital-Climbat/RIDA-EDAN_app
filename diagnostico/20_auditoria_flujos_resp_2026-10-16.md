# 20 — Auditoría de flujos RESP bajo LWW + 3 fixes (2026-10-16)

## Alcance auditado (lectura + verificación)
Botón Enviar, Sincronizar (manual/auto/diálogo), Editar, primera carga login, modo offline, fotos al inicio, fotos tras formulario, guardado incompleto, borrador vs enviado UGR.

## Veredicto: 9/10 OK, 1 bug + 2 riesgos corregidos
- OK sin cambios: sincronizar (corte, checkNow, refresh tabs, diálogo anti-apilado), editar (preserva id/pendientes/fotos, D por confirmación), primera carga (pull 5 colecciones + bytes con dirFotos, watermark solo con éxito y por usuario, UI no bloqueante con retry), offline (pendiente+reintento, sin spam), fotos inicio/gate misma-corrida, borrador parcial (transacción, retoma), borrador vs UGR (validación, restore de estado en 400, badges).
- BUG corregido — `resp_dashboard_tab.dart::_marcarEnviada`: anticipaba `estadoLocalidad=destino` y NO restauraba al fallar (mentía offline + divergía espejo legacy). Ahora igual que la pestaña: registra intención, restaura previo sin 200.
- RIESGO corregido — `edan_preview_resp_screen.dart::_confirmarEnvio`: solo hacía `pop(true)`; kill entre pop y `_marcarEnviada` perdía la intención. Ahora registra `marcarEnvioPendiente` ANTES del pop (idempotente).
- RIESGO corregido — `edan_envio_v2.dart`: instanciaba el motor sin `usuarioId` (watermark/push global vs por-usuario del sync). Ahora pasa `AuthService.instance.userId` (sin ciclo de imports: auth no depende de envío).

## Verificación
- `flutter test`: **990 OK, 3 skipped, 0 fallos**. `flutter analyze lib test`: 0 errores/warnings.
- Los 3 fixes son UI/inyección (misma lógica ya cubierta): sin tests nuevos; analyze limpio.
