# 01 — Contrato API v2 verificado en vivo (2026-10-13)

Base: `https://api.climbat.net`. Grupo Swagger `EDAN > APIs nuevas`.
Usuario: 30 / rol 7 / municipio 70101. Todo con `Authorization: Bearer`.

## Reglas duras (no negociables para la app limpia)

1. **POST solo uuid, nunca ids.** `id_seccion` en POST → `400 "Campo desconocido o no escribible"` (verificado §8-9).
2. **GET por uuid o id en path**, no query. `GET /formularios/{uuid}`, `GET /formularios/{id}`, `GET /formularios/{ref}/completo`. Toda respuesta trae `id + uuid + version`.
3. **14 `imp_*` obligatorias en `POST /completo`.** Flag true sin filas → 400 atómico. Flag false con filas → 400. `grup_*` en POST → 400.
4. **Topes enforced:** `impacto_poblacion=true` = exactamente 4 (`id_grupo_etario` 1-4); `proteccion=true` = exactamente 8 (`id_grupo_vulnerable_catalogo` 1-8).
5. **PUT exige `version`.** Sin version → 400. Vieja → 409 con `{version_servidor, version_cliente, registro_servidor}`. POST nunca lleva `version`.
6. **Fotos: fila → foto.** Dueña inexistente → 404. `tipo_entidad` solo 15 valores (14 tablas + `vivienda`); `filas_seccion` → 400. Subida hace upsert por `uuid_fotografia`, espeja `fotografia` en dueña y sube su `version` (v2→v3 verificado).
7. **Sync:** `GET /sync/pull?desde=&limit=` (vacío = full) → `{watermark, formularios, secciones, viviendas, fotos, tombstones, totals}`; `POST /sync/push` siempre 200 con `resultados[] aplicado/conflicto/error`; `POST /sync/ack` idempotente por `id_dispositivo`.
8. **Viviendas:** `danos_vivienda` 1:1 + `viviendas[]`; conteos derivados por trigger; si hay hijas, `coordenada_lat/lon` padre = null; si no (legacy) se conservan — en app limpia siempre null + hijas.
9. **Escritura solo roles 6/7 propios** (ajeno → 403). Lectura con scope.

## Nombres de sección en GET /completo (data.*)
`cabecera, grupos, impacto_poblacion, establecimientos_salud, necesidad_salud,
danos_viales, danos_infra_publica, servicios_basicos, unidades_educativas,
danos_vivienda (+viviendas[]), danos_agricultura, danos_pecuarios,
infra_productiva, proteccion, necesidad_primera_respuesta, necesidad_humanitaria, fotos`

Ojo: `llaveJson` ≠ `tabla` en 2 casos (`establecimientos_salud` vs `salud_establecimientos`,
`necesidad_primera_respuesta` vs `primera_respuesta`). Para `tipo_entidad` usar `tabla`.

## Errores → estado local

| HTTP | Significado | Estado local |
|---|---|---|
| 200 push `aplicado` / foto 200 | OK | confirmado → purgar |
| 200 push `conflicto` / 409 PUT | versión vieja | conflicto (guardar `registro_servidor`, UI tuya/suya) |
| 200 push `error` / 400 / 403 / 404 | dato/regla | rechazado (no reintenta solo) |
| 401 / red / timeout / 5xx | transitorio | pendiente + backoff `min(1h, 2^n)` + jitter |

## `GET /formularios/estados` — listado ligero para badges (verificado 2026-10-13)

* `GET /formularios/estados?limit=&todos=` trae por fila: `id_edan_localidad`,
  `uuid_edan_localidad`, `localidad`, `id_edan_localidad_estado`,
  `estado_localidad{id_edan_localidad_estado,nombre,orden}`, `version`,
  `pendiente_*`, `fecha_modificacion`, `grupos{9}`, `tiene_cambios`.
* `tiene_cambios=true` solo cuando se envía `fecha_modificacion_desde`
  (snake_case; `fechaModificacionDesde` camel NO filtra — verificado).
* Uso en sync (paso 0, antes del pull): actualiza badges
  (`id_server`, estado, `version`, `grupos`) sin bajar documentos; baja
  `GET /{uuid}/completo` solo si `tiene_cambios=true`; ignora localidades
  sucias (push local manda). Nunca crea filas (solo actualiza existentes).
* Bugs corregidos 2026-10-13: el paso no capturaba `EdanApiConflict`
  (un 409 en el GET tumbaba todo el sync con conflictos=0) y leía
  `estado_localidad.id` cuando el server envía `id_edan_localidad_estado`.
