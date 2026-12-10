# 13 — Preview vacío con datos: `tipo_seccion` tabla vs ruta (2026-10-15)

Caso: Urubo (325668). Badges del inicio OK (grup planas), `imp_*` OK, JSON
con 1 fila en `danos_agricultura`, pero al tocar el item la vista sale vacía.

## Causa raíz (verificada en vivo + código)

El pull trae `secciones[].tipo_seccion` con nombre de TABLA
(`'danos_agricultura'`, guion bajo — verificado en vivo hoy). La app lo
guardaba tal cual en `filas_seccion.tipo`, pero TODOS los lectores usan
RUTA (`'danos-agricultura'`, guion):

1. `cargarSecciones` consulta `WHERE tipo='danos-agricultura'` → 0 filas →
   modelo vacío → preview sin datos.
2. `rutasConDatos` SÍ veía la fila (clave cruda) → `_sinDatosLocales()=false`
   → la descarga perezosa del `/completo` se omitía ("ya hay datos").
3. Badges OK porque leen las `grup_*` planas de cabecera, no las filas.
4. Efecto colateral: payload `/completo`, flags derivadas y `_parseSeccion`
   tampoco veían esas filas (un re-push las ignoraba).

El wizard no tenía el bug: `_guardarFilasTx` escribe ruta. El único
escritor en forma tabla era `_aplicarSeccionPull`.

## Fix (convención única: `tipo` siempre guarda ruta)

1. `EdanSeccionesRegistry.rutaDesdeTabla()` nuevo (tabla→ruta, passthrough
   si ya es ruta o desconocida).
2. `_aplicarSeccionPull` normaliza al guardar.
3. Reparo idempotente al abrir la DB (`_onOpen` →
   `repararTiposFilaSeccion`): 14 `UPDATE` solo sobre forma tabla. Los
   equipos actuales se reparan solos al abrir la app (sin reinstalar).
   Mapa duplicado en `DatabaseHelper.mapaTablaARuta` (evita import
   circular) con test de paridad contra el registry.
4. Lectores tolerantes: `seccionesConDatos` agrupa por ruta normalizada;
   `cargarSecciones` busca `IN (ruta, tabla)`.

## Tests

- Mocks del e2e Urubo corregidos a la forma VIVA (underscore): antes
  usaban guion y por eso todo pasaba en tests y fallaba en el equipo.
- Nuevos: normalización en pull, `rutaDesdeTabla` 14+passthrough,
  paridad del mapa, reparo (solo tabla, idempotente).
- Suite full 958 OK, analyze 0 errores.
