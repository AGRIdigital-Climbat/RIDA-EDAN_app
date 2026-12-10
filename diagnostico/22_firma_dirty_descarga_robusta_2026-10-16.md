# 22 — Firma de contenido (dirty derivado) + descarga robusta (2026-10-16)

## TL;DR
- Dirty real: `pendiente_push = (firma_actual != firma_enviada)` sobre TODA la localidad (cabecera + 14 secciones + viviendas; fotos por su canal). Guardar sin cambios no viaja; revertir limpia solo; la carrera save-durante-push conserva el dirty.
- Descarga dura: preserva ruta_local, timeout 30s, tmp+rename, sha256, tope 3 + failed visible con backoff; auto-reparo de fantasmas solo-nunca-confirmados. Regla uuid respetada: nada inventado al leer.

## Fase A · firma (v38 aditiva, sin pérdida)
- `firma_contenido`/`firma_enviada` en `formularios`; canónica sha256 (claves ordenadas, listas ordenadas, `5.0≡5`; sin colapsar vacíos; excluye `fotografia` y timestamps).
- Paridad motor⟷store: `firmaDePayload(prepararPayloadCompleto)` == `firmaContenido(DB)` (misma Fuente, gate por grupo, whitelist viviendas, padding catálogo, coords padre nuladas). Test de paridad lo fija.
- `recargarFirma` al cierre de guardarTodo/guardarFormulario/guardarFilas/eliminarFila/purgarSecciones; `_formularioToRow` blindado (`pendiente_push:1` + preserva `firma_enviada` en REPLACE — bug real encontrado por test: el re-guardado borraba la referencia y todo nacía sucio).
- Confirm con guardia: `firma_enviada`=hash del payload REALMENTE enviado (post self-heal); dirty recomputado (intención nueva durante el push también ensucia); `estado_destino`/`pending_submit` solo si no se movieron; filas/cola solo anteriores al push (`strftime %s`, NULL=tardío-viejo).
- Pull/estados asientan firma (`_asentarFirma`, nunca sobre sucio).

## Fase B · fotos
- Pull preserva `ruta_local`/`last_error` (rehabilita si cambia `ruta_archivo`).
- Regla uuid: revertida mi derivación `espejo-<hash>` (duplicaba identidad real del servidor). Espejos sin fila quedan remote-only hasta que el pull traiga la foto real. `_idDeFila`/`uuidFilaSintetica` se conservan: solo cuando el uuid NO existe, deterministas (estables, sin duplicar).
- Descarga: timeout 30s, tmp+rename, sha256, backoff 1/5/15min, tope 3 + `failed` visible; `dirFotos==null` se reporta.
- Auto-reparo: `pending` + archivo + sin `ruta_servidor` + sin cola → re-encola. Corrección de paso: lo bajado jamás entra a cola de subida (eso lo exponía a la purga y borraba bytes recién descargados — bug encontrado por test).
- `_purgarFotosHuerfanas` intacta para huérfanos reales de subida.

## Verificación
- `flutter test`: **1005 OK** (firma 5 + descarga/fantasma 5+3 + v38/v39 + resto), 3 skipped, 0 fallos. `flutter analyze lib test`: 0 errores/warnings.
- Vivos pendientes (sin red al cierre): paridad ya cubierta por tests; PUT/estados se reverifican en dispositivo.
