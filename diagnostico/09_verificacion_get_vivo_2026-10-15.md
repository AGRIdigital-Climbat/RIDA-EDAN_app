# 09 — Verificación viva de GET V2 + invariante `grup_*` (2026-10-15)

Fuente: `https://api.climbat.net` en vivo, usuario `7051296` (id 30, rol 7).
OpenAPI `openapi.v2.json` consultado: confirma rutas y parámetros, pero los
schemas de respuesta son genéricos (`SuccessResponse`), así que la estructura
real se verificó llamada por llamada.

## 1. `GET /api/v2/edan/formularios?limit=3` → 200

- Envelope `{success, message, data[], total}`; `total=2` (scope propio OK).
- Cada ítem es **plano**: todas las columnas de `edan_localidades` + FK
  anidadas (`departamento`, `municipio`, `provincia`, `tipo_evento`,
  `tipo_localidad`, `estado_localidad`, `usuario`, `edan`) + **14 `imp_*`** +
  **9 `grup_*` planos**. **Sin nodo `grupos`** (cambio vigente).
- Trae `uuid_edan_localidad` + `id_edan_localidad` + `version` + `id_usuario`.

## 2. `GET /formularios/{uuid}` y `/{id}` → 200, misma forma

- `data = {cabecera, secciones_resumen}` (**BREAKING** confirmado).
- `cabecera` = 57 claves (fila completa + FK + planas).
- `secciones_resumen` = conteo por sección, ej. `{"danos_agricultura": 1}`.

## 3. `GET /formularios/{uuid}/completo` → 200

- `data = {cabecera, <14 secciones>, fotos}`. **Sin nodo `grupos`**;
  cabecera con `grup_*` planos.
- Secciones por `llaveJson` (`danos_agricultura`, `establecimientos_salud`,
  `necesidad_primera_respuesta`, …); `danos_vivienda` con `viviendas[]`.
- Filas con `uuid_registro`, `version`, `id_seccion`, FK anidadas
  (`cultivo`), `fotografia` (espejo path), coords.
- `fotos[]` (solo activas) con `uuid_fotografia`, `uuid_registro`,
  `tipo_entidad`, `ruta_archivo`, `sha256`, `borrado_logico`.
- **Diferencia vs pull**: el `fotos[]` del `/completo` **NO trae
  `uuid_edan_localidad`** (12 claves); el del pull y el `GET /fotografias`
  sí (13 claves). Reportar al servidor o resolver por join local.

## 4. `GET /formularios/estados?limit=&todos=` → 200

- `data = {items[], resumen{por_estado[], por_grupo[]}, total}`
  (**BREAKING** confirmado).
- Ítems con `uuid/id/version/estado/localidad/pendiente_*`,
  `tiene_cambios`, `es_huerfana`, **9 `grup_*` planos, SIN `imp_*`**.
- `resumen.por_estado[] = {id_edan_localidad_estado, estado, orden,
  cantidad}`; `resumen.por_grupo[] = {grupo, cantidad}` ×9.
- **Este resumen V2 reemplaza a `mis-resumen` legacy en el Inicio RESP.**

## 5. `GET /sync/pull?limit=50` → 200

- `data = {formularios[2], secciones[1], viviendas[0], fotos[1],
  tombstones[2], totals, watermark}`. **Sin nodo `grupos`**;
  formularios con 14 `imp_*` + 9 `grup_*` planos + FK anidadas.
- Secciones con `tipo_seccion` + `uuid_edan_localidad` + `uuid_registro` +
  `version` (cadena UUID completa, sin GET extra).
- Fotos con `uuid_edan_localidad` incluido.
- Tombstones ya solo 2 (servidor limpió los de prueba): forma
  `{id, tabla, id_registro, clave_legacy, borrado_en, ...}`.

## 6. `GET /fotografias/{uuid}` → 200

- Fila completa con `uuid_edan_localidad` + `uuid_registro` + `tipo_entidad`.

## 7. Legacy `GET /localidades/mis-resumen?id_usuario=30` → 200 (solo lectura)

- Solo agregados: `total_localidades=2`, `total_huerfanas=2`,
  `total_consolidadas=0`, `total_poblacion=102`, `total_familias=10`,
  `por_estado[]` (3:Aprobado UGR ×1, 6:En revisión UGR ×1),
  `por_grupo[]` (`grup_agropecuario=2`, resto 0 — coherente con el
  invariante: ambas filas tienen `imp_danos_agricultura=true`).
- **No trae filas**: no sirve como fuente de lista/detalle. Queda fuera
  del flujo RESP (lo reemplaza el resumen de `estados` + conteo local).

## 8. Invariante `grup_* = OR(imp miembros)` en vivo

- `GET /formularios?todos=true` (2 filas): **0 violaciones**.
- El servidor ya sincroniza las planas; el cliente debe leerlas directo
  y dejar de desconfiar de ellas / del nodo eliminado.

## Acciones para la app (Etapa 0)

1. Parsers: `data` lista **o** `{items,resumen,total}`; `/{uuid}` como
   `{cabecera,secciones_resumen}`; `/completo` sin nodo.
2. Grupos: leer `grup_*` planas; borrar lectores de `r['grupos']`.
3. Indicadores Inicio: resumen de `estados` V2 + fallback local; quitar
   `mis-resumen` del flujo RESP.
4. Fotos `/completo` sin `uuid_edan_localidad`: join por `uuid_registro`
   o pedir el campo al servidor.
5. `fotografia` nunca en POST/PUT (descartada por servidor); test que lo
   prohíba.
