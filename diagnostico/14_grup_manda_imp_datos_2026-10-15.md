# 14 — Regla grup-manda: `imp` = datos ahora, con excepciones 4/8 (2026-10-15)

Caso: al crear nuevo, el resumen salía vacío aunque las páginas tenían
datos. Causa: nada encendía los `imp_*` en memoria (ninguna página los
asigna; solo corrían en rutas de carga).

## Regla única (mostrar, guardar SQLite, armar JSON)

1. **`grup` manda y nunca se re-deriva de filas**: fuentes page01
   (creación) / planas del servidor (descarga).
2. **`imp` = tiene datos AHORA**, evaluado en el formulario.
3. **Emisión**: sección viaja ⟺ `imp` AND `grup`; sin grupo no van sus
   filas y su `imp` sale false.
4. **Excepciones**: `impacto_poblacion` con datos → exactamente 4 filas;
   `proteccion` → 8 solo con `imp`; sin grupo no viaja ninguna.
5. **SQLite**: `grup_*` se guardan sí o sí desde su fuente.

## Cambios

- Modelo: `recalcularImpDesdeListas()` (imp solo, jamás grup) +
  `vaciarSecciones(rutas)` (listas→[], 1:1→null).
- Wizard: deriva en `_prepararSnapshot` (baseline coherente), al entrar al
  resumen y en `_guardar`; page01 al destildar vacía el modelo + purga DB.
- Store `purgarSecciones(uuid, rutas)`: borra filas + hijas viviendas +
  fotos (borrado lógico si ya subidas) + `D` si estaban confirmadas.
  `guardarTodo(..., purgarInactivas)` para guardados completos.
- `guardarFormularioTx`: con activas explícitas, los 9 `grup` del modelo
  y columnas = selección page01 exacta.
- Motor: `derivarFlagsDesdeFilas` ya NO hace UPDATE de `grup_*` (solo imp
  en memoria); payload con gate por grupo + fallback legacy (sin info en
  `grupos_local` mandan los datos).
- Repair `repararGruposLegacy()` (idempotente, llamado al abrir RESP)
  para borradores viejos sin info de grupos.

## Tests (+13): modelo, vaciar, purga (D/no-D), repair (aplica/respeta),
## gate del payload (omite/incluye/legacy), mocks e2e a forma viva.
## Suite full 966 OK, analyze 0 errores.
