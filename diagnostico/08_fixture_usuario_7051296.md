# 08 — Fixture vivo: usuario 7051296 (rol 7, municipio 70101)

Fuente: `GET /formularios/{uuid}/completo` en vivo (2026-10-14). No borrar sin
avisar: son los registros reales del usuario de prueba.

## Urubo (id 325668, estado 3 Aprobado UGR, v2)

- Cabecera: Distrito, Granizadas (id_tipo_evento 5), 2026-09-16, pob 100 /
  fam 5 / damnif 2, `pendiente_actualizacion=true`.
- `imp_*` en true: SOLO `imp_danos_agricultura`.
- Nodo `grupos`: SOLO `grup_agropecuario=true` (crudas `grup_*` en false).
- Secciones con filas: `danos_agricultura[1]` (Algodón, id_cultivo 56,
  2/3 ha, uuid `c3484037-…`, `id_seccion` legacy `1k2ma9o87-…`, coords
  -16.5024179/-68.1210078, foto `/uploads/reports/general/…`).
- `fotos[1]`: `danos_agricultura` → fila de arriba (`sha256` null).
- Vista esperada: badge Agropecuaria → pág. 09 con la fila + foto; evento
  "Granizadas".

## Prueba10 (id 342930, estado 6 En revision UGR, v4)

- Cabecera: evento Deforestación (44), 2026-10-12, pob 2 / fam 5 / damnif 10,
  `tipo_localidad` null.
- `imp_*` en true: `imp_danos_agricultura` PERO **cero filas en las 14
  secciones** (huérfana de detalle: fila borrada sin tombstone o flag
  obsoleta). Nodo `grup_agropecuario=true` (derivado del flag).
- `fotos[]` vacío.
- Riesgo: `POST /completo` con ese flag responde **400 atómico** ("flag true
  sin filas") → el motor lo autocorrige a `false` y reintenta una vez
  (self-heal, sin borrar nada: upsert no borra). Lado API, lo propio son los
  tombstones de secciones (`v2.55.0`).
