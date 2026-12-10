# 25 — Guardado no guarda: causa, rastreo y blindaje (2026-10-16)

## Síntoma vivo
Nuevo formulario → "No se pudo guardar el formulario. Intente de nuevo" (DB limpia, código actual). Enviar cae igual (primero guarda: misma cadena).

## Rastreo (14 eslabones tap→SQLite, verificado)
Tap → `_guardarSinSalir` → `_guardar` → `guardarTodo` (Tx: cabecera+filas+viviendas) → `purgarSecciones` → `recargarFirma` → `false` solo si algo lanzó. Esquema fresco verificado COMPLETO (8/8 tablas, 22/22 + 2/2 columnas; upgrade recrea lo que dropea): la BD nueva no es la causa.

## Errores encontrados y corregidos (lugares exactos)
1. `edan_store_v2.dart:recargarFirma` sin `try/catch` → falso "no guardó" con dato sí guardado. Wrapper + `pendiente_push=1` seguro.
2. `jsonDecode` sin `try` en `_guardarFormularioTx` (auxiliar), `cargarSecciones` 1:N/1:1, `_localidadFromRow` → auxiliar corrupto tumbaba guardado/reapertura/lista. Nuevo `decodificarSeguro`.
3. `jsonEncode` sin sanear (`_formularioToRow`, `_guardarFilasTx`, `_huboCambios`) → NaN GPS real aborta la Tx. Nuevo `sanearJson` (NaN/Inf→null, DateTime→ISO) + fallback "sí hubo cambios".
4. `_formularioToRow` sin `pendiente_push` → insert futuro nace limpio (data-loss). Blindado a 1.
5. `REPLACE` + UNIQUE `id_server`: borraba la otra fila en vez de fallar. Pre-chequeo + soltar id (POST→409→PUT autocura).
6. `tipo_dano` CHECK: normaliza a TOTAL/PARCIAL en vez de abortar Tx.
7. `_huboCambios` + snackbar: causa real visible (log + snackbar 6s), no más "reintente" mudo.
8. Confirm sin guardia (carrera) — ver §22.

## Causa raíz del vivo (botón Copiar)
- `NoSuchMethodError: EdanImpactoPoblacion.toApiJson()`: `registrarFila` lo llama en dinámico y 4 clases no lo tenían (`EdanImpactoPoblacion`, `EdanNecesidadPrimeraRespuesta`, `EdanProteccion`, `EdanNecesidadHumanitaria`). Como impacto-población casi siempre tiene datos, casi todo formulario nuevo crasheaba.
- Fix: `toApiJson` en las 3 que llegan a fila (impacto resuelve `id_grupo_etario` para el padding 4/8 del servidor; primera e humanitaria en forma 1:1) + fallback a `toJson` en `registrarFila` (ninguna clase futura tumba el guardado). `EdanProteccion` no lo necesita (su lista es `EdanGrupoVulnerable`, que sí lo tiene).
- Extra: ruta desconocida en `tipos` ahora avisa por log en vez de saltarse en silencio.

## Verificación
- `flutter test`: **1017 OK, 3 skipped, 0 fallos** (+2 crash). `flutter analyze lib test`: 0 errores/warnings.
