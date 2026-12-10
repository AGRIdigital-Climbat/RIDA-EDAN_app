# 21 — POST-solo-crea + PUT-edita + estados manda (2026-10-16)

## TL;DR
- La app ya habla §20.15: POST crea, PUT edita, dirty 100% local, estados con `true` decide qué bajar. Verificado en vivo + 994 tests.

## Fase 0 viva (prod, TEST `bbbb…d001` + limpieza DELETE ok)
- POST crea→200; POST mismo→409 "SOLO creación…use PUT"; PUT edita→`hubo_cambios:true, cambios:[cabecera]`; PUT idéntico→"Documento sin cambios", `hubo_cambios:false`; PUT inexistente→400-reglas-primero (payload mínimo; con payload válido sería 404); estados sin wm→`false`, igualdad wm→`false`, lista no filtra. Foto→`fila_dueña` (re-verificado).

## Implementado
- ApiClient: `actualizarFormularioCompleto()` (PUT); `EdanPostSoloCreacion` tipado (detecta "SOLO creaci"/"use PUT" en detail string; el 409-objeto viejo sigue a `EdanApiConflict` defensivo).
- Motor `_enviarCompleto`: `id_server==null`→POST, else→PUT; POST-409→PUT×1; PUT-404→POST×1 (y si 409ea por carrera, PUT final; tope anti-loop). Self-heal flag-sin-filas extraído a `_completoConSelfHeal` (ambas vías). 200 confirma y limpia dirty sin mirar `hubo_cambios` (regla 6: lo limpio no viaja; no-op = servidor ya en ese estado).
- Dirty local: solo viaja `pendiente_push=1`; sucio + `true` en estados NO se pisa (gana el PUT posterior); `false`/ausente no baja nada.
- Estados: `todos=true` + watermark string opaco siempre; `true`+nuevo/limpio→GET /completo→insert/refresco + metadatos de fotos + watermark=max(fm); el pull posterior sigue avanzando al máximo del servidor.
- Foto nueva de doc nuevo: metadatos quedan locales y `_descargarFotosPendientes` baja bytes en la misma corrida.

## Tests (4 nuevos, grupo `estados §20.15`)
- `false`→0 GET /completo + BD intacta; `true`+nuevo→doc+fila+foto+watermark; `true`+sucio→skip sin pisar; `todos=true`+wm en query.
- Hallazgo de paso: `_idDeFila` exige uuid válido (reemplaza por determinista) — test corregido a uuids reales, comportamiento correcto.

## Verificación
- `flutter test`: **994 OK, 3 skipped, 0 fallos**. `flutter analyze lib test`: 0 errores/warnings.
- OpenAPI json no respondió desde este entorno (transport ×3); contrato tomado de MD + HTTP directo vivo.
