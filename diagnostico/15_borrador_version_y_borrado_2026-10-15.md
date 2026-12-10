# 15 — "POST exige version" + borrado nunca-sincronizado (2026-10-15)

## Situación 1: "POST exige version" (reproducido en vivo con TEST + limpieza)

- `POST /formularios/completo` en creación: 200 sin versión.
- Re-POST del EXISTENTE sin versión: **400 "POST /formularios/completo
  sobre un formulario EXISTENTE exige `version`"** (el mensaje del usuario).
- Re-POST con versión vigente: 200. Con vieja: 409 + `registro_servidor`.
- Ojo: hasta un re-POST idéntico sube la versión del servidor → lo local
  DEBE refrescar versión en cada 200.

Cadena del bug en la app: el 1er push creaba bien, pero la reconciliación
leía `data.formulario` como plano cuando viene `{cabecera: {...}}`
anidado → `version`/`id_server` nunca se guardaban → el 2do push (editar
y sincronizar) caía en el 400 para siempre.

Fix:
1. `_aplicarCabeceraPost` desempaqueta con `unwrapCabecera` (y ya no toca
   `id_edan_localidad_estado`: el doc trae el estado viejo y lo revertía).
2. El payload lleva `version` solo si `id_server` conocido (creación
   sigue uuid-only).
3. Self-heal: ante ese 400 se relee la cabecera, se reconcilian
   id/version y se reintenta UNA vez con versión (si 409ea, va a
   conflicto visible, no a silencio).

## Situación 2: borrar nunca-sincronizado (bugs confirmados)

- Las 2 pestañas borraban con `deleteLocalidad` legacy (solo tabla
  `localidades_offline`): en filas V2 **no borraba nada** y el item
  reaparecía. `marcarBorradoFormulario` no tenía llamadas.
- Nuevo `EdanStoreV2.eliminarLocalidad(uuid)` usado por ambas pestañas
  (decisión por `id_server`, no por flags de snapshot):
  - Nunca sincronizado: borrado total local (cabecera, filas, viviendas,
    fotos + archivos, auxiliares, colas de sus uuids). **Cero red.**
  - Sincronizado: lo mismo + encola `D {tabla:'formulario'}` → el motor
    hace `DELETE /formularios/{uuid}` (404 se purga solo).

## Tests (+6): version en crear/omitir, self-heal exige-version (2 POST,
## versión releída, confirm), borrado local total sin red, borrado con D.
## Suite full 970 OK, analyze 0 errores.
