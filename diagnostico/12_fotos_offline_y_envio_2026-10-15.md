# 12 — Fotos: endpoints correctos, Android y progreso + Envío offline (2026-10-15)

## 1. Endpoints de fotos corregidos (verificado en vivo con dato TEST + limpieza)

- El cliente usaba `GET /upload/descargar/{path}` (404). Los oficiales son:
  - Metadatos: `GET /api/v2/edan/fotografias/{uuid_foto}`.
  - Bytes: URL estática `host + ruta_archivo` (vivo: HTTP 200, bytes,
    `image/png`).
  - Subida: `POST /api/v2/edan/fotografias` (multipart verificado).
- Round-trip TEST 2026-10-15: `POST /completo` (form + 1 fila agri) →
  `POST /fotografias` (200, `id_fotografia: 445`, `ruta_archivo`,
  `sha256`) → `GET` metadata 200 → bytes estáticos 200 → `DELETE`
  foto 200 + `DELETE` formulario 200 (0 residuos).
- `EdanApiV2.descargarBytesFoto({uuidFotografia, rutaArchivo?})` nuevo;
  `descargarImagen` (endpoint viejo) eliminado.
- Descarga guarda la **extensión real** del servidor (antes forzaba
  `.jpg` y rompía el mime inferido).

## 2. Captura Android multi-marca/modelo/versión

- `minSdk 26`, `target/compile 36`; dir app-privada `report_photos/` (sin
  permiso de almacenamiento en ninguna versión); Photo Picker en 33+.
- Cámara: permiso `CAMERA` declarado + runtime; `takePhoto` con
  `imageQuality 80` + `1920×1080` (normaliza EXIF/rotación al reescalar).
- Nuevo: `recuperarFotoPerdida()` (`retrieveLostData`) si el SO mata la
  app con la cámara abierta (Xiaomi/Huawei poca RAM); `takePhoto` nunca
  lanza (`PlatformException` → rescate → `null`).
- `savePhotoLocally` con try/catch en `capturarFoto` (disco lleno =
  `false`, reintentable desde el sheet).

## 3. Progreso visible en descarga inicial

- Catálogos: `ReporteProvider.progresoCatalogos` (0..1 derivado de la
  fase, sin tocar los 10 pasos).
- Fotos: `EdanStoreV2.descargaFotosTotal/Hechas` publicados por el motor.
- `resp_screen`: franja delgada no bloqueante con ambas barras apiladas.

## 4. "Enviar" offline no pierde la intención (v36)

- Nueva columna `formularios.estado_destino` (migración v36, preservada
  en `guardarTodo`).
- `marcarEnvioPendiente(uuid, destino)` (store + legacy stub); el wizard
  la registra SIEMPRE (con o sin red).
- `_pushFormularioCompleto` aplica destino antes del payload y revierte
  si falla; `_confirmarPushLocalidad` lo limpia.
- `enviarLocalidad` simplificado (sin revert manual).
- Modelo `envioPendiente` + overlay en lista + chip "Envío pendiente".
- Snackbar de primera descarga silenciado si el fallo es solo "Sin
  conexión".
- Al volver internet: diálogo "Hay conexión de nuevo" (sin auto-sync).

## Tests (+12 aprox): download metadata+estática, ruta directa, null en
## 404, offline→online con destino, v36 preservado en re-guardado.
## Suite full 954 OK, analyze 0 errores.
