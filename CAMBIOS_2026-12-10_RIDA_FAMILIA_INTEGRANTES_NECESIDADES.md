# Cambios 2026-12-10 — RIDA: contexto de familia, jefe/integrantes y necesidades humanitarias

> **Alcance.** Este documento registra la integración del flujo RIDA de
> **registro de familias, jefe de familia, integrantes y necesidades
> humanitarias** dentro del módulo de **empadronamiento** que ya existía en la
> app Flutter (`REA/lib/rida/`). No se creó app, menú, autenticación ni
> navegación independiente. No se tocó el EDAN ni módulos ajenos.
>
> Se reutilizaron las APIs, catálogos, modelos, servicios y componentes
> visuales existentes. **No se inventaron endpoints.**

---

## 1. Decisión de arquitectura

El módulo ya existía con el nombre **empadronamiento**:

```
Formulario RIDA (localidad)
  └── Familias
        ├── Integrantes (el jefe es un integrante con esJefe = true)
        └── Necesidades (una por categoría por familia)
```

Todo el trabajo fue **completar y endurecer** ese flujo, no duplicarlo.

Decisiones de alcance confirmadas:

| Tema | Decisión |
|---|---|
| Apellidos | La app captura **Nombres** y **Apellidos** en dos campos; el apellido completo se envía en el campo `apellido` para no cambiar el backend ni el sync. |
| Necesidades | Se mantiene **una necesidad por categoría por familia** (regla del modal web y del motor E1). La app registra **solo la categoría**: sin artículo, cantidad, unidad de medida ni prioridad. |
| Observaciones en necesidad | **No se incluyen** (no existen en el backend; no se agregan). |
| Tipos de documento de identidad | Se usa una **lista local** (`CARNET`, `CI`, `DNI`, `PASAPORTE`, `LIBRO`, `PARTIDA`). El catálogo `repositorio.tipo_documento` es de archivos UGR, **no** de identidad de personas. |
| Sincronización del listado RIDA | El **refresco/descarga** del listado es automático (ver sección 4). El **envío** de operaciones sigue siendo manual. |

---

## 2. Etapa 1 — Contexto de la familia (solo lectura)

**Archivo:** `lib/rida/screens/familia_screen.dart`

- Se reemplazó la ficha genérica por **`_FichaContexto`**, que reúne en una sola
  tarjeta:
  - código de familia (`OfflineId.corto`);
  - tipo de albergue (de la ubicación);
  - departamento, provincia (desde `RidaAuthProvider`), municipio y
    comunidad/localidad;
  - fecha de registro formateada `dd/mm/aaaa`;
  - observación (si existe);
  - estado: “Registrada en la plataforma” o “Guardada en este equipo (borrador
    local)”.
- Se agregó **`_ResumenFamilia`** con métricas: personas, menores, adultos
  mayores y personas con condiciones especiales.

**Archivos de modelo:** `lib/rida/models/familia.dart`

- Nuevos getters: `totalMenores`, `totalAdultosMayores`,
  `totalConDiscapacidad`, `totalGestantes`, `totalLactantes`,
  `totalConCondicionEspecial`, `tieneCondicionesEspeciales`.
- `copyWith` ahora acepta `fechaModificacion`.

Sin cambios de BD ni de API.

---

## 3. Etapas 2 y 3 — Jefe de familia e integrantes

**Archivo:** `lib/rida/screens/integrante_form_screen.dart`

- Campos **Nombres** y **Apellidos** (dos campos). El apellido se guarda tal
  como se escribe en el único campo `apellido` que usa la API.
- **Edad calculada en vivo** debajo de la fecha de nacimiento, con aviso si la
  fecha es futura (`_textoEdad`).
- Etiquetas de identidad: “Número de documento de identidad” y “Tipo de
  documento de identidad”.
- **Parentesco obligatorio** con error visible en el selector.
- Alta en una familia sin jefe: se propone por defecto **“Jefe/a de hogar”**
  (id 1) y se marca `esJefe`.
- Aviso explícito **“Sin condiciones especiales registradas”** cuando no hay
  discapacidad, gestación ni lactancia.
- Validación de **documento duplicado** dentro de la familia antes de guardar.

**Archivo:** `lib/rida/utils/rida_validacion.dart`

- `normalizarDocumento`: mayúsculas, sin espacios, guiones ni puntos (para
  comparar duplicados).
- `separarApellido`: separa un apellido completo en paterno/materno; se conserva
  solo por compatibilidad con datos antiguos.
- `ValidadorIntegrante.validar` ahora recibe `apellido` e `idParentesco`; exige
  nombres, apellidos y parentesco.
- **Rechazo de fecha de nacimiento futura** (antes solo se controlaba edad
  > 120).
- `ValidadorNecesidad.validar` solo exige la **categoría** (`idCategoriaAyuda`).

**Archivo:** `lib/rida/models/integrante.dart`

- Getters: `esMenorDeEdad` (< 18), `esAdultoMayor` (≥ 60), `tieneDiscapacidad`,
  `esGestante`, `esLactante`, `tieneCondicionEspecial`.
- `copyWith` acepta `idEnfermedad`, `enfermedadNombre`, `fechaCreacion` y
  `fechaModificacion`.

**Archivo:** `lib/rida/providers/empadronamiento_provider.dart`

- `_documentoDuplicado` / `documentoDuplicadoEnFamilia`: comparación
  normalizada, excluyendo la propia fila al editar.
- Guardas anti-duplicado en `agregarIntegrante` y `actualizarIntegrante`.
- `fechaModificacion` se escribe al actualizar integrante y familia.

Sin cambios de BD: el documento sigue en la columna existente y el índice local
de documento ya existía.

---

## 4. Refresco automático del listado RIDA

**Archivos:** `lib/rida/providers/rida_provider.dart`,
`lib/rida/providers/sync_provider.dart`, `lib/rida/rida_entry.dart`,
`lib/rida/screens/shell_screen.dart`, `lib/rida/screens/rida_tab.dart`.

- El listado de RIDA abiertos se **refresca solo**, sin recargar la pestaña ni
  exigir pull-to-refresh.
- Filtro inicial **“Todos”** para que la lista no arranque vacía.
- Refresco **coalescente** (local + red) con *throttle* de 20 s.
- Disparadores: entrar a la pestaña, recuperar conexión, volver a primer plano y
  terminar una sincronización.

> Lo automático es el **refresco/descarga** del listado. El **envío** de
> operaciones RIDA (sync de familias/integrantes/necesidades) sigue siendo
> manual, como antes.

---

## 5. Etapa 4 — Necesidades humanitarias

**Archivo:** `lib/rida/screens/necesidades_sheet.dart`

El formulario captura **solo**:

- **Categoría** (una por familia; las ya usadas salen bloqueadas con
  “(ya registrada)”).

No se capturan artículo, cantidad, unidad de medida ni prioridad: esos valores
los calcula el motor E1 en la plataforma web. Además:

- **Confirmación** antes de guardar, mostrando únicamente la categoría.
- Listado con el nombre de la categoría y el estado de sincronización.
- Edición de la categoría conservando la identidad (`uuid_necesidad`,
  `id_necesidad_off`).

**Archivo:** `lib/rida/widgets/tarjetas.dart`

- `TarjetaNecesidad` muestra solo la categoría y el aviso de pendiente de
  sincronizar; se eliminó la etiqueta de prioridad (`ValidadorNecesidadLabel`).

**Archivo:** `lib/rida/providers/empadronamiento_provider.dart`

- `editarNecesidadCategoria`: cambia solo la categoría, valida unicidad y escribe
  `fechaModificacion`.
- `agregarNecesidad`: valida la unicidad por categoría (se eliminaron las
  validaciones de cantidad y prioridad). Los parámetros de cantidad/prioridad
  quedan opcionales por compatibilidad con el payload de sync existente.

Sin cambios de BD/API: `necesidad` ya tenía `id_categoria_ayuda`, `cantidad`,
`unidad_de_medida`, `prioridad` y `estado`; la app envía esos campos con sus
valores por defecto históricos.

### Ajuste final (2026-12-11)

- Se retiraron del formulario de necesidad los campos de **artículo**,
  **cantidad requerida**, **unidad de medida** y **prioridad**. Solo queda la
  **categoría**.
- Se retiró del formulario de integrante la separación paterno/materno: quedan
  **Nombres** y **Apellidos** en dos campos.
- La tarjeta y el listado de necesidades muestran solo la categoría.
- Se actualizaron las pruebas y la API del validador (`apellido`,
  `idCategoriaAyuda`).

---

## 6. Reglas de validación aplicadas

| Regla | Dónde |
|---|---|
| Nombre obligatorio | `ValidadorIntegrante.validar` |
| Apellidos obligatorios | `ValidadorIntegrante.validar` |
| Parentesco obligatorio | `ValidadorIntegrante.validar` + selector |
| Documento 4–20 caracteres y caracteres permitidos | `ValidadorIntegrante` |
| Documento no duplicado en la familia | UI + provider |
| Fecha de nacimiento no futura y edad ≤ 120 | `ValidadorIntegrante` |
| Un solo jefe/a por familia | UI + `ValidadorIntegrante` |
| Gestación/lactancia solo en sexo femenino | `ValidadorIntegrante` + UI |
| Categoría de necesidad obligatoria | UI + `ValidadorNecesidad` |
| Una necesidad por categoría por familia | UI (chips bloqueados) + provider |
| Integridad familia → jefe/integrantes → necesidades | `EmpadronamientoProvider` |

---

## 7. Pruebas realizadas

- `flutter analyze lib/rida` → **sin errores de compilación**. Solo quedan
  warnings preexistentes de `package:flutter/material.dart` deprecado e infos
  `prefer_const_constructors`.
- `flutter test test\rida` → **10/10 OK** (`validaciones_rida_test.dart` con
  documentos, separación de apellido, nombres/apellidos, fecha futura, gestación
  en masculino y necesidad solo por categoría).
- `flutter build apk --debug --split-per-abi` → genera
  `build/app/outputs/flutter-apk/app-arm64-v8a-debug.apk` (los warnings de
  Kotlin/Gradle son preexistentes y no impiden el APK).
- `adb install -r app-arm64-v8a-debug.apk` en **STK LX3**
  (`85L4C19C26003774`, arm64-v8a) → **Success**.
- La app abrió con la sesión existente (“Andres / Santa Cruz de la Sierra”) y
  mostró “2 RIDA abiertos”.

### Verificación en pantalla (STK LX3)

Con el equipo desbloqueado se recorrió el flujo real:

1. **Refresco automático:** al entrar a la pestaña **RIDA**, la lista se cargó
   sin pull-to-refresh ni recargar la pestaña. El filtro mostró
   **Todos / Por habilitar / Habilitados** con “Todos” activo.
2. **Contexto de la familia:** en la familia *Lucrecia Vargas* se mostró la
   tarjeta con código, albergue, departamento, provincia, municipio, comunidad,
   fecha, observación y estado “Registrada en la plataforma”.
3. **Resumen:** 3 personas, 1 menor, 0 adultos mayores, 1 condición especial.
4. **Integrante:** el formulario mostró **dos campos de nombre** (Nombres y
   Apellidos) y el resto igual: tipo de documento, fecha de nacimiento, sexo,
   parentesco y discapacidad.
5. **Necesidad:** el formulario mostró **solo la categoría** (chips, con las ya
   registradas bloqueadas) y ningún campo de artículo, cantidad, unidad ni
   prioridad. El listado muestra únicamente la categoría. Se canceló para no
   escribir datos de prueba.
6. **Primer plano:** al mandar la app al fondo y reabrirla se conservó la
   pantalla y el estado, sin reiniciar el módulo.

> No se subió/sincronizó ningún cambio al servidor durante las pruebas. Los
> “cambios por subir” que muestra el equipo son previos a esta verificación.

---

## 8. Pendiente / propuestas que requieren backend (no implementadas)

Estas mejoras **no** se hicieron porque cambian BD/API y necesitan aprobación y
coordinación con el equipo backend:

1. `apellido_paterno` / `apellido_materno` como columnas propias en servidor
   (hoy la app captura un único campo **Apellidos**).
2. `usuario_creacion` / `usuario_modificacion` en servidor (hoy solo se escribe
   `fecha_modificacion` local; el usuario de sesión se muestra en la app).
3. Catálogo de **tipos de documento de identidad** (no existe endpoint; el
   único `tipo_documento` es el del repositorio UGR).
4. `observaciones` en necesidad (decisión actual: no incluir).
5. Múltiples necesidades por categoría/artículo (decisión actual: una por
   categoría).

---

## 9. Archivos tocados

```
REA/lib/rida/models/familia.dart
REA/lib/rida/models/integrante.dart
REA/lib/rida/models/rida_registro.dart
REA/lib/rida/providers/empadronamiento_provider.dart
REA/lib/rida/providers/rida_provider.dart
REA/lib/rida/providers/sync_provider.dart
REA/lib/rida/rida_entry.dart
REA/lib/rida/screens/familia_screen.dart
REA/lib/rida/screens/integrante_form_screen.dart
REA/lib/rida/screens/necesidades_sheet.dart
REA/lib/rida/screens/rida_tab.dart
REA/lib/rida/screens/shell_screen.dart
REA/lib/rida/utils/rida_validacion.dart
REA/lib/rida/widgets/tarjetas.dart
REA/test/rida/validaciones_rida_test.dart
```

> Los cambios no se han subido a ninguna rama ni remoto. Quedan locales a la
> espera de revisión y de la verificación en el dispositivo.

---

## 10. Ajuste posterior — flujo de 2 pantallas + hojas (2026-12-13)

Se redujo el empadronamiento a **dos pantallas** con hojas emergentes para el
detalle, sin crear navegación ni módulos nuevos:

1. **Pantalla 1 — Empadronamiento:** `empadronamiento_screen.dart` fusiona el
   evento, el selector de localidad y la lista de familias. Si el evento tiene
   una sola localidad se selecciona sola; con varias se muestran chips. Desde
   aquí se registra una familia y se abre de inmediato la hoja del jefe/a.
2. **Pantalla 2 — Familia:** `familia_screen.dart` se mantiene como detalle;
   ahora usa `showIntegranteSheet` para alta/edición de integrantes.

Las hojas son:

- **Integrante** (`integrante_form_screen.dart`): deja de ser pantalla y pasa a
  `showIntegranteSheet` con `IntegranteFormulario` reutilizable.
- **Necesidades** (`necesidades_sheet.dart`): permite **seleccionar varias
  categorías** y guardarlas en lote con `agregarNecesidadesLote`; la edición
  sigue siendo de una sola categoría. Se mantiene la regla de una necesidad por
  categoría.
- **Nueva familia** (`nueva_familia_sheet.dart`): ya era hoja y no cambió.

Entradas migradas a `abrirEmpadronamiento(...)`:

- `inicio_screen.dart` (tarjetas de RIDA abiertos).
- `rida_tab.dart` (RIDA ya habilitado y flujo posterior a habilitar).
- `buscar_screen.dart` (abre la localidad de la persona ya seleccionada).

Se eliminaron `evento_detail_screen.dart` y `formulario_screen.dart`. El conteo
de la tarjeta de Inicio se cachea por tarjeta para no repetir la petición en
cada `build`.

**Verificación:** `flutter analyze lib\rida test\rida` sin errores (solo
warnings preexistentes); `flutter test test\rida` 10/10; APK arm64 compilado e
instalado en el STK LX3. En el dispositivo se comprobó la pantalla fusionada,
la migaja “familia / localidad”, la hoja de integrante y la selección múltiple de
necesidades (“Guardar 2 necesidades”), cancelando sin escribir datos.

### Archivos agregados/eliminados en este ajuste

```
+ REA/lib/rida/screens/empadronamiento_screen.dart
- REA/lib/rida/screens/evento_detail_screen.dart
- REA/lib/rida/screens/formulario_screen.dart
```

---

## 11. Reorganización de pestañas y paleta RIDA (2026-12-13)

Se reorganizó la navegación sin crear pantallas ni módulos nuevos:

1. **Pestaña «RIDAs» (antes «Inicio»):** `habilitados_screen.dart` lista los
   RIDA **ya habilitados** (`eventosHabilitados`, abiertos primero) con sus
   totales reales de familias, personas y necesidades. Cada tarjeta abre
   `abrirEmpadronamiento`; las cerradas se muestran como historial.
2. **Pestaña «RIDA»:** es la **cola de EDAN por habilitar**. El provider arranca
   con `FiltroEdan.porHabilitar` y el shell vuelve a fijar ese filtro cada vez
   que se entra a la pestaña. El filtro segmentado sigue disponible.
3. **Buscar y Perfil** se mantienen sin cambios funcionales.

Diseño: cabecera con degradado azul de RIDA (`footer → primary → accent`),
contadores translúcidos, tarjetas con barra de acento, iconos en degradado y
métricas destacadas. Se reemplazaron los naranjas explícitos de las pantallas
de empadronamiento por la paleta de RIDA (chips de pendiente, avisos y banner
sin conexión).

### Corrección del naranja en rutas y hojas

Las rutas y hojas de RIDA se abren sobre el `Navigator` raíz, por encima del
`PaletteScope`/`Theme` de `RidaEntry`; por eso `PaletteScope.of` caía en
`Palettes.edan` (naranja). Se agregó `envolverRida(...)` en
`widgets/base.dart` y se aplicó en:

- `abrirEmpadronamiento` y la ruta a `FamiliaScreen`.
- `showIntegranteSheet`, `mostrarNecesidadesSheet` y `mostrarNuevaFamilia`.
- `confirmarAccion` (diálogos).

**Verificación:** `flutter analyze lib\rida test\rida` sin errores (solo
warnings preexistentes); `flutter test test\rida` 10/10.

### Archivos agregados/eliminados en este ajuste

```
+ REA/lib/rida/screens/habilitados_screen.dart
- REA/lib/rida/screens/inicio_screen.dart
```

