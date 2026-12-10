# 11 — Auditoría exhaustiva del sync + aprovechamiento de respuestas (2026-10-15)

## Auditoría (solo lectura, sin cambios)

- Catches `catch (_)`: los de UI crítica ya eran por-ítem con mensaje;
  los restantes son benignos (formato fecha/hora en page01, hidratación
  por-ítem del mapa, borrado de archivo local).
- Preview RESP: errores con `_errorCarga` visible + descarga perezosa.
- `_retry`: 502/503/504/429/408 con 2 reintentos; 4xx nunca se reintentan.
- `fetchAndCacheCatalogs`: solo asigna en memoria si la red respondió.
- Hueco real encontrado: **401 sin manejo** (backoff eterno con token
  muerto) + re-lectura post-POST como no-op + respuestas descartadas.

## Fixes aplicados

1. **401 = sesión expirada**: aborta la corrida con mensaje accionable
   (`_esSesionExpirada`, `_mensajeSesionExpirada`) en push de
   formularios, cola, fotos y catch general. Sin rechazos ni backoffs.
2. **Dueño en cola D**: con `usuarioId`, los ítems ajenos quedan
   pendientes sin tocarse (`_colaItemEsDeUsuario`).
3. **Descarga de fotos por-foto aislada**: `writeAsBytes` ya no tumba la
   corrida (disco lleno = 1 foto omitida, no sync fallido).
4. **`loadGeography`/`loadProvincias`/`loadMunicipios`**: sin red se
   conserva la lista en memoria (antes se vaciaba).
5. **`_sincronizar` (resp_screen)**: catch de seguridad con resumen de
   fallo + refresco (nunca UI colgada muda).
6. **Reconciliación POST/PUT** (antes se descartaba todo):
   - `POST /fotografias` → `ruta_servidor/sha256/remote_id/synced` en
     `fotografias` (sin esto, el borrado posterior no se propagaba).
   - `POST /completo` → `id_server/version/grup_*` directos de
     `data.formulario` (sin depender del re-GET).
   - Re-GET post-POST corregido: era no-op (`_aplicarFormularioPull`
     con doc `{cabecera,...}` retornaba en silencio); ahora usa
     `_normalizarDocCompleto`.
   - C/U de cola (`_pushFormulario/Fila/Vivienda`) guardan
     `version` (+`id_server`) de la respuesta.

## Tests (+8 en motor, suite 950 OK, analyze 0 errores)

- 401 aborta con mensaje de sesión; cola ajena intacta y pendiente;
  foto subida guarda confirmación; `/completo` reconcilia sin re-GET;
  C de cola guarda version/id.

## Pendiente manual en dispositivo

- APK limpio, login 7051296, kill a mitad de subida, avión durante
  sync, token vencido (debe pedir re-login, no fallar en silencio).
