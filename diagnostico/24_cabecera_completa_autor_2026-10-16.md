# 24 — Cabecera completa §20.16: autor y nombres disgregados (2026-10-16)

## TL;DR
- POST verificado exacto: 42 claves ⊆ 46 del schema (0 extras, 0 riesgo 422). Sin cambios de código, bloqueado con test.
- GET→SQLite→form alineados con orden canónico: cada `id_*` + su objeto anidado recursivo. Columnas espejo nuevas (v41) + UI muestra al autor real.

## Orden canónico de cabecera (fuente única)
`uuid_edan_localidad` → escalares (localidad, geo ids, evento/tipo/estado ids, fechas, totales) → por cada id su objeto (`usuario{+rol}`, `municipio{+departamento,provincia}`, `tipo_evento`, `tipo_localidad`, `estado_localidad`, `edan`, `importacion`; `null` si el id es null) → 14 `imp_*` → 14 secciones → fotos. Solo lectura servidor: espejos nunca viajan ni entran a firma.

## Implementado
- v41 (alineamiento DROP+CREATE, sincronizar antes): `usuario_nombre/login`, `id_rol`, `usuario_rol`, `estado_nombre`, `tipo_evento/localidad_nombre`, geo `nombre+codigo_ine` (dep/prov/mun), `id_edan`, `edan_codigo`.
- `_columnasNodos` en `_columnasCabecera`: cubre pull + `/completo` + normalize + estados (fallback id plano; tolera `edan`/`importacion` null).
- Modelo hidrata `usuario` (autor), geo, evento, tipo, `idEdan`; tarjeta "Reportado por" = autor real (fallback logueado); preview suma "Registrado por / Cuenta / Rol".
- Blindaje REPLACE: re-guardar preserva espejos (misma clase de bug que `firma_enviada`).

## Verificación
- `flutter test`: **1017 OK, 3 skipped, 0 fallos** (+4 nodos: parse, hidratación, preserva-espejos, subconjunto POST). `flutter analyze lib test`: 0 errores/warnings.
- Incidente de edición: inserción cayó dentro de otro test; recuperado por cirugía por líneas + suite verde que lo confirma.
