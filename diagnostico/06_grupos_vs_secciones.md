# 06 — Grupos (9) vs secciones (14) — matriz verificada

Fuente viva: `EdanSeccionesRegistry.matrizGrupoSecciones` + `secciones[]`.
Verificación: unit tests (`edan_completo_v2_test` matriz, 15 `tipo_entidad`
fijados) + engine tests (multipart CHECK, topes 4/8) + **los 15
`tipo_entidad` probados en vivo el 2026-10-14** (válido=404 dueña inexistente,
inválido=400 — tres valores estaban mal y se corrigieron:
`danos_pecuarios→danos_pecuario`, `necesidad_salud→salud_necesidades`,
`necesidad_humanitaria→necesidades_humanitarias`).

| Grupo check page01 (`grup_*`, GET, no viajan) | Sección ruta v2 → `imp_*` (POST, 14 obligatorias) | Tipo | Pág. | `tipo_entidad` (CHECK fotos) |
|---|---|---|---|---|
| `grupPoblacion` | `impacto-poblacion` → `imp_impacto_poblacion` | 1:N, **tope 4** (`id_grupo_etario` 1-4) | 03 | `impacto_poblacion` |
| | `primera-respuesta` → `imp_primera_respuesta` | 1:1 | 03 | `primera_respuesta` ⚠️ (JSON: `necesidad_primera_respuesta`) |
| `grupSalud` | `salud-establecimientos` → `imp_salud_establecimientos` | 1:N | 04 | `salud_establecimientos` ⚠️ (JSON: `establecimientos_salud`) |
| | `necesidad-salud` → `imp_necesidad_salud` | 1:1 | 04 | `salud_necesidades` ⚠️ |
| `grupInfraestructura` | `danos-viales` → `imp_danos_viales` | 1:N | 05 | `danos_viales` |
| | `danos-infra-publica` → `imp_danos_infra_publica` | 1:N | 05 | `danos_infra_publica` |
| `grupServicios` | `servicios-basicos` → `imp_servicios_basicos` | 1:N | 06 | `servicios_basicos` |
| `grupEducacion` | `unidades-educativas` → `imp_unidades_educativas` | 1:N | 07 | `unidades_educativas` |
| `grupVivienda` | `danos-vivienda` → `imp_danos_vivienda` | 1:1 + `viviendas[]` (conteos derivados, coords padre null) | 08 | `danos_vivienda` / hijas `vivienda` |
| `grupAgropecuario` | `danos-agricultura` → `imp_danos_agricultura` | 1:N | 09 | `danos_agricultura` |
| | `danos-pecuarios` → `imp_danos_pecuarios` | 1:N | 09 | `danos_pecuario` ⚠️ (singular) |
| | `infra-productiva` → `imp_infra_productiva` | 1:N | 09 | `infra_productiva` |
| `grupProteccion` | `proteccion` → `imp_proteccion` | 1:N, **tope 8** (`id_grupo_vulnerable_catalogo` 1-8) | 10 | `proteccion` |
| `grupNecesidades` | `necesidad-humanitaria` → `imp_necesidad_humanitaria` | 1:1 (9 bool + `obs_*` solo si `true`) | 11 | `necesidades_humanitarias` ⚠️ |

* `grup_* = OR` de sus secciones miembro (activa = flag `true` **o** tiene filas).
* `imp_* = true ⟺ ≥1 fila`; `true` sin filas → 400 atómico; `false` con filas → 400.
* `grup_*` en POST → 400; `fotografia` en POST → solo espejo (va por `POST /fotografias`).
* ⚠️ = ruta/tabla/llaveJson difieren — causa documentada de 400/CHECK.
* Tope 4/8: el server exige el set exacto (400 si falta/sobra); el cliente
  rellena faltantes en 0 con uuid determinista (`_completarFilasDeCatalogo`).
