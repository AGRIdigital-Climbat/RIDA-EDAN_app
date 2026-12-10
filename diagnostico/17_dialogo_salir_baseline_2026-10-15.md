# 17 — Diálogo "Guardar y salir" salía siempre + salía sin guardar (2026-10-15)

Flujo reportado: marcar grupo en page01 → atrás → diálogo SIEMPRE
("Tiene cambios sin guardar"), y "Guardar y salir" cerraba aunque el
guardado fallara (form vacío).

## Causas (verificadas en código)

1. El baseline (`_snapshotInicial`) se capturaba UNA vez al abrir y nunca
   tras Guardar: como guardar asigna uuids y deriva `imp`, el modelo
   siempre difería del baseline → `_huboCambios()` eternamente `true`.
2. `case 'guardar'` hacía pop con `guardado:true` sin mirar si
   `_guardarSinSalir` guardó: en form vacío (snackbar "no se puede
   guardar") igual salía creyendo que guardó.
3. Sin cambios mostraba igual un diálogo informativo (un tap extra).

## Fix (solo wizard)

- `_guardar`: refresca el baseline tras éxito.
- `_guardarSinSalir` devuelve `bool`; "Guardar y salir" solo cierra si
  fue `true` (si falla o está vacío, te quedas con el motivo visible).
- `_confirmarSalir`: sin cambios sale directo, sin diálogo.
- Long-press POST: banner `_origen_grupos` (solo informativo, fuera del
  payload) con lo tildado en page01 vs `imp` enviados. `grup_*` sigue sin
  viajar por contrato (400 del servidor).

## Aclaración de contrato (sin bug)

Con tick guardado pero sin filas, el JSON es correcto: sin claves
`grup_*` (nunca viajan) e `imp` en false (sin datos no hay envío).

## Tests (+2 modelo): idempotencia de la derivación (normalizando fechas
## automáticas que `toApiJson` incrusta) + vaciar sin tocar grupos.
## Suite full 984 OK, analyze 0 errores.
## Checklist en dispositivo: guardar → atrás sale directo; editar → atrás
## ofrece guardar; "Guardar y salir" en vacío se queda con aviso.
