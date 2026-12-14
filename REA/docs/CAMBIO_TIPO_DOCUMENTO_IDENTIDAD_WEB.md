# Cambio web: catálogo de tipo de documento de identidad (RIDA)

Guía para replicar en la **web** el cambio ya aplicado en la app móvil (Flutter).

## 1. API (verificada en pruebas)

- **Endpoint:** `GET /api/v2/rida/empadronamiento/cat-tipo-documento-identidad`
- **Auth:** JWT (mismo esquema que los demás catálogos RIDA).
- **Base URL:** misma base del entorno (`/api/v2`).
  - Pruebas: `https://api.climbat.net/api/v2/...`
  - Producción: `https://sinagersat.defensacivil.gob.bo/api/v2/...`
- **Parámetros:** ninguno (devuelve la lista completa de activos).
- **Respuesta:** envoltorio estándar `DataListResponse`.

Ejemplo de forma (según OpenAPI):

```json
{
  "success": true,
  "message": "...",
  "data": [
    {
      "id_tipo_documento_identidad": 1,
      "codigo": "CARNET",
      "nombre": "Carnet de Identidad",
      "orden": 1,
      "activo": true
    },
    {
      "id_tipo_documento_identidad": 2,
      "codigo": "CERTIFICADO",
      "nombre": "Certificado de Nacimiento",
      "orden": 2,
      "activo": true
    }
  ],
  "total": 2
}
```

### Schema del item (`CatTipoDocumentoIdentidadResponse`)
| Campo | Tipo | Nota |
|---|---|---|
| `id_tipo_documento_identidad` | int | ID del catálogo (nombre específico, no genérico `id`) |
| `codigo` | string | **Valor que se guarda/envía** en el integrante (`tipo_documento`) |
| `nombre` | string | Etiqueta para mostrar en el combo |
| `orden` | int \| null | Orden sugerido |
| `activo` | bool \| null | default `true` |

> Valores sembrados actuales (según descripción del API): `CARNET` (Carnet de Identidad) y `CERTIFICADO` (Certificado de Nacimiento).

## 2. Dónde cambiar en la web

La web debe dejar de usar una lista fija de tipos de documento y consumir este catálogo (igual que se hizo en móvil).

### 2.1 Config de endpoints
Agregar la constante/ruta del catálogo:
- `RIDA_EMP_CATALOGO_TIPO_DOCUMENTO_IDENTIDAD = /rida/empadronamiento/cat-tipo-documento-identidad`
(o el nombre que use el proyecto web, junto a `cat-parentesco`, `cat-tipo-discapacidad`, `cat-tipo-albergue`).

### 2.2 Servicio / cliente API
- Crear función para obtener el catálogo, p. ej. `listarTiposDocumentoIdentidad()`.
- Hacer `GET` al endpoint y devolver `response.data` (array).
- Reusar el mismo manejo de auth/errores que los otros catálogos RIDA.

### 2.3 Carga del catálogo (store/contexto/pantalla)
- Cargar este catálogo donde ya se cargan los catálogos de empadronamiento RIDA (parentesco, discapacidad, tipo de albergue).
- Cachearlo en memoria/estado (y en almacenamiento local si la web tiene modo offline/PWA) con una clave tipo `tiposDocumentoIdentidad`.
- Si falla la carga, usar fallback local (ver §3).

### 2.4 Formulario de integrante (alta/edición)
- Reemplazar el `<select>`/combo hardcodeado de “Tipo de documento de identidad” por opciones del catálogo.
- **value** de cada opción: `codigo` (ej. `CARNET`).
- **label** de cada opción: `nombre` (ej. “Carnet de Identidad”).
- Default recomendado: `CARNET` (o el primer activo).
- Si al editar llega un registro con un `codigo` que no está en el catálogo, mostrarlo igual como opción temporal (para no romper la edición).

### 2.5 Validación
- Aceptar los códigos que vengan del catálogo.
- Mantener fallback de validación offline con al menos: `CARNET`, `CERTIFICADO`, `CI`, `DNI`, `PASAPORTE`, `LIBRO`, `PARTIDA`.
- El valor se normaliza/guarda en mayúsculas (`codigo`).

### 2.6 Payload / modelo
No cambia el nombre del campo que se envía al guardar integrante: sigue siendo `tipo_documento` (string con el `codigo`). Ejemplo:

```json
{
  "tipo_documento": "CARNET",
  "numero_documento": "1234567"
}
```

## 3. Fallback recomendado (offline / error de API)

Usar esta lista provisional si el endpoint falla o responde vacío (misma que se dejó en móvil):

| id | codigo | nombre |
|---:|---|---|
| 1 | `CARNET` | Carnet de identidad |
| 2 | `CERTIFICADO` | Certificado de nacimiento |
| 3 | `CI` | Cédula de identidad |
| 4 | `DNI` | DNI |
| 5 | `PASAPORTE` | Pasaporte |
| 6 | `LIBRO` | Libro familiar |
| 7 | `PARTIDA` | Partida de nacimiento |

> Nota: el API hoy siembra solo CARNET y CERTIFICADO; los demás se mantienen por compatibilidad con registros históricos de la app. Confirmar con backend si se agregarán al catálogo oficial.

## 4. Referencia de lo que se cambió en móvil

- `REA/lib/rida/config/api_config.dart` → nuevo `catTipoDocumentoIdentidadEndpoint`.
- `REA/lib/rida/models/catalogos.dart` → mapea `id_tipo_documento_identidad`; agrega `tiposDocumentoIdentidadProvisional` y `Catalogos.tiposDocumentoIdentidad`.
- `REA/lib/rida/services/rida_service.dart` → descarga/lee/guarda el catálogo (`tiposDocumentoIdentidad`).
- `REA/lib/rida/providers/auth_provider.dart` → conserva el catálogo en el estado.
- `REA/lib/rida/utils/rida_validacion.dart` → acepta `CERTIFICADO`.
- `REA/lib/rida/screens/integrante_form_screen.dart` → el combo usa el catálogo (con fallback).

## 5. Criterio de aceptación

- [ ] El combo de tipo de documento se llena desde `GET /rida/empadronamiento/cat-tipo-documento-identidad`.
- [ ] Se envía `tipo_documento` con el `codigo` seleccionado.
- [ ] Con el API actual aparecen al menos `CARNET` y `CERTIFICADO`.
- [ ] Si el endpoint falla, el formulario sigue funcionando con el fallback.
- [ ] Registros existentes con códigos antiguos (CI/DNI/PASAPORTE/LIBRO/PARTIDA) siguen mostrando/guardando correctamente.
