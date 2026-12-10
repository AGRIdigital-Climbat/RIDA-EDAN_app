# 04 — Wizard rol 7 RESP (limpio)

## Guardado

* Un solo `_guardar` en transacción: `formularios + filas + viviendas + foto + outbox`.
  Nada de `localidades_offline / updateLocalidadJson / espejo legacy`.
* `uuid_edan_localidad` = `id_local` (uno solo). `uuid_registro` al crear fila,
  `uuid_fotografia` al capturar (no al subir).
* Re-guardar preserva `estado_local`, `datos_json_servidor`, `version`.
* `pending_submit` separado: pulsar Enviar sin red deja `borrador + pending_submit=1`,
  nunca `enviado` falso.

## Fotos en wizard

* Captura (todas las plataformas): GPS → copia a
  `report_photos/<photo_uuid>.jpg` → `sha256` streaming → insert `fotografias`
  (`tipo_entidad` = tabla canónica, nunca `filas_seccion`) + `upload_photo` con
  `depends_on` a la fila dueña — todo en la misma transacción.
* GPS bloqueante prohibido: si `accuracy>30m` o 45s, permite guardar con warning
  + coordenadas editables (como ya tiene Windows).
* Reabrir hidrata por `uuid_registro`, no por nombre de sección.

## Robustez

* Autosave + `didChangeAppLifecycleState`; `PageView` sin swipe libre a resumen
  sin guardar; conserva página al reabrir; `_huboCambios` incluye catálogos.
* Rotar no pierde sheet/GPS; kill sin guardar no deja huérfano (todo o nada).
