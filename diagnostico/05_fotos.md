# 05 — Fotos offline (reglas verificadas 2026-10-13)

* Captura → `uuid_fotografia` único → `report_photos/<uuid>.jpg` + `sha256`.
* Tabla `fotografias` con `upload_state pending/uploading/synced/failed`,
  `file_name/mime/size`, `ruta_local` persistente.
* Subida individual multipart `uuid_fotografia + tipo_entidad (15 valores) +
  uuid_registro + archivo (+sha256 opcional)`, detrás de su dueña.
  `404` = reordenar, no backoff. Mismo uuid = upsert (cambiar foto),
  `DELETE /fotografias/{uuid}` = lógico + borra local al ver `borrado_logico=true` en pull.
* La subida sube `version` de la dueña (2→3 verificado): **pull tras fotos
  antes de cualquier PUT**.
* Nunca `fotografia` (path) en `POST /completo` / push; nunca Base64 en JSON;
  validar tamaño/MIME en cliente; no borrar archivo en timeout.
