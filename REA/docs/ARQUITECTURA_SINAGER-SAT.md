# Arquitectura de Software

## SINAGER-SAT — Aplicación multiplataforma EDAN + RIDA

| Campo | Valor |
|---|---|
| **Documento** | Arquitectura de software de la aplicación SINAGER-SAT (módulos EDAN y RIDA) |
| **Versión del documento** | 1.0 |
| **Fecha** | 8 de diciembre de 2026 |
| **Elaborado por** | [PENDIENTE: nombre del consultor / empresa] |
| **Dirigido a** | [PENDIENTE: institución / unidad solicitante] |
| **Repositorio analizado** | `AGRIdigital-Climbat/AppREA` (remoto `origin`), remoto secundario `RIDA-EDAN_app` |
| **Rama / commit de referencia** | `v1.0.2` — `fd08a2f` |
| **Versión de la aplicación** | `1.2.0+21` (`pubspec.yaml`), artefactos publicados con nombre `v1.0.1` |
| **Base documental** | Lectura directa del código fuente, esquemas SQLite, configuración de build y documentación interna del repositorio |

> **Nota metodológica.** Todo lo descrito en este documento se obtuvo leyendo el código y la configuración del repositorio en el commit indicado. No se completaron datos de infraestructura, servidores ni contratos que no estén evidenciados en el código; esos casos se marcan explícitamente como **[PENDIENTE]**. Las referencias a archivos usan rutas relativas a la raíz del repositorio.

---

## Índice

1. [Resumen ejecutivo](#1-resumen-ejecutivo)
2. [Alcance, método y fuentes](#2-alcance-método-y-fuentes)
3. [Visión general del sistema](#3-visión-general-del-sistema)
4. [Stack tecnológico](#4-stack-tecnológico)
5. [Organización del código](#5-organización-del-código)
6. [Arquitectura en capas](#6-arquitectura-en-capas)
7. [Módulos funcionales](#7-módulos-funcionales)
8. [Arranque, sesión y control de acceso](#8-arranque-sesión-y-control-de-acceso)
9. [Modelo de datos](#9-modelo-de-datos)
10. [Sincronización offline-first](#10-sincronización-offline-first)
11. [API v2](#11-api-v2)
12. [Asistentes de IA y voz](#12-asistentes-de-ia-y-voz)
13. [Observabilidad y registro](#13-observabilidad-y-registro)
14. [Arquitectura multiplataforma](#14-arquitectura-multiplataforma)
15. [Build, CI/CD y distribución](#15-build-cicd-y-distribución)
16. [Seguridad](#16-seguridad)
17. [Calidad y pruebas](#17-calidad-y-pruebas)
18. [Hallazgos y deuda técnica](#18-hallazgos-y-deuda-técnica)
19. [Recomendaciones y hoja de ruta](#19-recomendaciones-y-hoja-de-ruta)
20. [Anexos](#20-anexos)

---

## 1. Resumen ejecutivo

La solución analizada es una **aplicación cliente multiplataforma** (Android, Windows e iOS) desarrollada en Flutter que operativiza dos procesos del Sistema Nacional de Gestión de Riesgos y Atención de Emergencias **SINAGER-SAT**:

- **EDAN** — Evaluación de Daños y Análisis de Necesidades, ejecutada por el **Responsable Local (rol 7)** y supervisada por la **Unidad de Gestión de Recurso municipal (rol 6)**.
- **RIDA** — Registro Integral de Damnificados y Afectados, que se habilita a partir de un EDAN aprobado y se ejecuta mediante empadronamiento de familias, integrantes, ubicaciones y necesidades.

La aplicación está diseñada **offline-first**: todo el trabajo de campo se persiste primero en SQLite local y luego se reconcilia con la API v2 cuando hay conectividad. La sincronización de EDAN es **automática y manual** y opera por secciones con marca de agua (*watermark*), colas de envío y resolución de conflictos; RIDA, en cambio, sincroniza **solo de forma manual** mediante una cola de operaciones y UUID generados en el dispositivo.

Los rasgos arquitectónicos más relevantes son:

| Rasgo | Implementación |
|---|---|
| **Cliente único, dos sistemas** | Selector de sistema previo al login (`SistemaApp.edan` / `SistemaApp.rida`) con sesión compartida. |
| **Aislamiento por entorno** | Los entornos **Pruebas** (`api.climbat.net`) y **Oficial** (`sinagersat.defensacivil.gob.bo`) usan bases de datos, claves de almacenamiento seguro y credenciales separadas. |
| **Offline-first con contrato v2** | Identidad por UUID, sincronización incremental por sección, *watermark* por dispositivo y colas persistentes. |
| **Control de acceso por rol** | Solo roles 6 (UGR) y 7 (RESP) pueden iniciar sesión; el rol determina la pantalla inicial y las capacidades. |
| **IA integrada** | Asistente de llenado EDAN basado en Groq y un puente RAG/documental por túnel, con extracción, fusión y traducción al modelo local. |
| **Observabilidad en el dispositivo** | Registro global en SQLite con retención de 24 h, visor para roles 6/7 e instrumentación de HTTP, navegación y SQL. |

En materia de madurez, el proyecto cuenta con una suite amplia de pruebas (74 archivos de prueba, más de 1.200 casos) y con documentación funcional y de flujos extensa. Las brechas principales se concentran en **la cadena de firma y distribución** (release Android que cae a firma de depuración si falta `key.properties`, instalador Windows desactualizado, ausencia de firma iOS y de CI para Android/Windows) y en **la higiene del repositorio** (archivos residuales con posibles tokens en la raíz). El detalle y la priorización se presentan en la sección 18.

---

## 2. Alcance, método y fuentes

### 2.1 Alcance

**Incluido:**

- Arquitectura del cliente Flutter: capas, módulos, navegación, estado, persistencia local, sincronización, seguridad de sesión y observabilidad.
- Modelo de datos local EDAN (esquema 43) y RIDA (esquema 3).
- Contratos de integración con la API v2 consumidos por el cliente.
- Configuración de compilación y distribución para Android, Windows e iOS.
- Hallazgos de consultoría y recomendaciones.

**Excluido:**

- Arquitectura interna del backend SINAGER-SAT (no forma parte de este repositorio). Solo se documenta la interfaz consumida.
- Infraestructura de servidores, balanceadores, base de datos central, respaldos y monitoreo: **[PENDIENTE]** de relevamiento con el área de TI.
- Procedimientos administrativos, legales y de protección de datos institucionales: **[PENDIENTE]**.

### 2.2 Método

1. Inventario del repositorio y medición de tamaño (archivos y líneas por directorio).
2. Lectura de puntos de entrada, configuración, proveedores de estado y servicios.
3. Reconstrucción de los esquemas SQLite a partir de las sentencias `CREATE TABLE`.
4. Reconstrucción de los contratos HTTP a partir de las llamadas `Uri.parse` y de los servicios de API.
5. Verificación de la configuración de build (Gradle, CMake/runner de Windows, Xcode/Podfile, Codemagic).
6. Ejecución de `flutter analyze` y revisión del historial de pruebas.
7. Contraste con la documentación interna existente en `docs/`.

### 2.3 Fuentes principales

| Fuente | Uso |
|---|---|
| `pubspec.yaml`, `pubspec.lock` | Dependencias, versión y nombre del paquete. |
| `lib/main.dart` | Arranque, zona, *providers*, `MaterialApp`, observador de rutas. |
| `lib/config/*` | Entornos, roles, módulos, temas. |
| `lib/services/database_helper.dart` | Esquema EDAN y migraciones. |
| `lib/rida/services/database_helper.dart` | Esquema RIDA. |
| `lib/services/sync/edan_sync_engine_v2.dart` | Motor de sincronización EDAN. |
| `lib/rida/services/sync_manager.dart` | Sincronización RIDA. |
| `codemagic.yaml` | Integración continua iOS. |
| `android/app/build.gradle.kts`, `windows/runner/main.cpp`, `ios/` | Configuración por plataforma. |
| `docs/` (28 documentos Markdown en la raíz y 35 en total) | Flujos, guías de rol, mapeo de APIs, sincronización y diagramas. |

---

## 3. Visión general del sistema

### 3.1 Contexto

```mermaid
flowchart LR
    subgraph Usuarios["Usuarios institucionales"]
        U7["Responsable Local<br/>rol 7 - RESP"]
        U6["Unidad de Gestión<br/>rol 6 - UGR"]
    end

    subgraph Cliente["Aplicación SINAGER-SAT (Flutter)"]
        EDAN["Módulo EDAN"]
        RIDA["Módulo RIDA"]
        SES["Sesión y roles"]
        LOCAL[("SQLite local<br/>EDAN v43 / RIDA v3")]
    end

    subgraph Servidor["SINAGER-SAT"]
        API["API v2<br/>auth · shared · edan<br/>usuarios · firma · rida"]
        BD[("Base de datos central<br/>PENDIENTE: motor y topología")]
    end

    subgraph IA["Servicios de IA"]
        GROQ["Groq<br/>openai/gpt-oss-20b"]
        PUENTE["Puente RAG<br/>túnel TryCloudflare"]
    end

    U7 --> Cliente
    U6 --> Cliente
    EDAN --> LOCAL
    RIDA --> LOCAL
    SES --> API
    EDAN --> API
    RIDA --> API
    API --> BD
    EDAN --> GROQ
    EDAN --> PUENTE
    Cliente --> PUENTE
```

### 3.2 Componentes desplegables

| Componente | Tipo | Despliegue | Evidencia |
|---|---|---|---|
| Aplicación SINAGER-SAT | Cliente Flutter | APK/AAB Android; ejecutable Windows + instalador Inno Setup; `.app` iOS | `android/`, `windows/`, `ios/`, `installer/` |
| API v2 | Servicio HTTP | Servidor institucional / nube | `lib/config/api_config.dart` |
| Base de datos central | Persistencia servidor | **[PENDIENTE]** | Consumida indirectamente por la API |
| Puente RAG | Servicio HTTP + túnel | TryCloudflare (URL efímera) | `lib/config/api_config.dart` |
| Groq | API externa | Nube | `lib/services/ai/*` |
| Codemagic | CI | Nube | `codemagic.yaml` |

> **Riesgo de arquitectura:** el puente RAG se publica mediante un túnel TryCloudflare cuya URL cambia en cada reinicio y está **fijada en el código** (`ragBaseUrl`). Esto obliga a recompilar la app cuando cambia el túnel. Ver hallazgo H-08.

---

## 4. Stack tecnológico

### 4.1 Plataforma y lenguaje

| Elemento | Versión / valor | Fuente |
|---|---|---|
| Framework | Flutter 3.50.1 (stable) | Entorno de compilación |
| Lenguaje | Dart 3.14.0 | Entorno de compilación |
| SDK declarado | `^3.12.2` | `pubspec.yaml` |
| Nombre del paquete | `rea` | `pubspec.yaml` |
| Versión de la app | `1.2.0+21` | `pubspec.yaml` |
| Aplicación / *namespace* Android | `net.climbat.rea` | `android/app/build.gradle.kts` |
| Título visible Windows | `SINAGER-SAT` | `windows/runner/main.cpp` |
| Título visible Android | `EDAN` | `AndroidManifest.xml` |
| Localización | `es_BO` (principal), `en_US` | `lib/main.dart` |

### 4.2 Dependencias relevantes

| Categoría | Paquetes | Uso arquitectónico |
|---|---|---|
| Estado | `provider` | Inyección de `AuthProvider`, `ReporteProvider`, `ConnectivityProvider` y proveedores de módulo. |
| Red | `http`, `http_parser` | Cliente HTTP de la API v2 y descargas multiparte. |
| Persistencia | `sqflite`, `sqflite_common_ffi`, `shared_preferences` | SQLite en móvil; FFI en escritorio; preferencias simples. |
| Seguridad | `flutter_secure_storage` | Token, usuario, contraseña y permisos por entorno. |
| Conectividad | `connectivity_plus` | Detección de red y disparo de sincronización. |
| UI | `google_fonts`, `flutter_svg`, `shimmer`, `flutter_staggered_animations` | Identidad visual y animaciones. |
| Formularios / i18n | `intl`, `flutter_localizations` | Formatos y textos en español. |
| Geolocalización | `geolocator`, `geocoding` | GPS y geocodificación inversa. |
| Mapas | `flutter_map`, `latlong2`, `flutter_map_marker_cluster` | Visualización geoespacial. |
| Archivos | `path_provider`, `path`, `file_picker`, `open_filex`, `share_plus` | Rutas locales, evidencias y exportación. |
| Media | `image_picker`, `image`, `flutter_image_compress` | Cámara, galería y compresión. |
| Voz | `flutter_tts`, `speech_to_text` | Asistente por voz. |
| Seguridad de dispositivo | `permission_handler`, `local_auth`, `crypto` | Permisos, biometría y hashes SHA-256. |
| Documentos | `pdf`, `printing`, `signature` | Reportes y firma. |
| Identidad | `uuid` | UUID v4 para identidad offline. |
| Diagnóstico | `device_info_plus`, `package_info_plus` | Contexto del dispositivo. |

> El detalle completo de versiones está en `pubspec.yaml` y `pubspec.lock`.

---

## 5. Organización del código

### 5.1 Estructura de directorios

```text
AppREA/
├── android/                  Configuración Android (Gradle KTS, manifiesto, recursos)
├── ios/                      Proyecto Xcode, Podfile, Runner, asset catalog
├── windows/                  Runner C++ (ventana 1280×720), CMake, recursos
├── assets/                   Logo, íconos, imágenes y datos estáticos
├── docs/                     Documentación funcional, técnica y diagramas Mermaid
├── installer/                Scripts Inno Setup (SINAGER-SAT.iss, edan.iss)
├── lib/                      Código Dart de la aplicación
│   ├── config/               Entornos, roles, módulos, tema
│   ├── models/               Modelos de dominio y DTO
│   ├── providers/            Estado global (Provider/ChangeNotifier)
│   ├── screens/              Pantallas EDAN, roles, auth y módulos
│   ├── services/             API, SQLite, sync, IA, logging, plataforma
│   ├── widgets/              Componentes reutilizables
│   ├── previews/             Catálogo de pantallas para desarrollo
│   ├── rida/                 Mini-app RIDA (44 archivos)
│   ├── main.dart             Punto de entrada
│   └── main_preview.dart     Entrada alternativa para previsualizaciones
├── test/                     74 archivos de prueba
├── tool/                     Scripts de apoyo (diagnóstico, utilidades)
├── codemagic.yaml            CI iOS
└── pubspec.yaml              Dependencias y metadatos
```

### 5.2 Inventario cuantitativo

| Directorio | Archivos `.dart` | Líneas | Participación |
|---|---:|---:|---:|
| `lib/screens` | 61 | 33.466 | 39,5 % |
| `lib/services` | 65 | 25.041 | 29,6 % |
| `lib/rida` | 44 | 11.432 | 13,5 % |
| `lib/models` | 12 | 6.137 | 7,2 % |
| `lib/widgets` | 18 | 5.408 | 6,4 % |
| `lib/providers` | 5 | 2.440 | 2,9 % |
| `lib/config` | 6 | 341 | 0,4 % |
| `lib/previews` | 5 | 157 | 0,2 % |
| **Total `lib`** | **218** | **84.660** | **100 %** |
| `test` | 74 | — | — |

**Lectura de consultoría:** `screens` y `services` concentran el código; `lib/rida` es **mini-app propia** que comparte sesión con el núcleo.

## 6. Arquitectura en capas

### 6.1 Diagrama de capas

```mermaid
flowchart LR
    subgraph Cliente["Cliente (Flutter)"]
        direction TB
        P["Presentación<br/>pantallas · wizard · RIDA"]
        E["Estado<br/>proveedores"]
        D["Dominio y servicios<br/>EDAN · sync V2 · RIDA · IA"]
        DA["Datos<br/>SQLite · archivos"]
    end

    subgraph Remoto["Integraciones"]
        direction TB
        API["API v2"]
        RAG["Groq / puente RAG"]
    end

    P --> E --> D --> DA
    D --> API
    D --> RAG
```

### 6.2 Responsabilidades por capa

| Capa | Responsabilidad | Reglas observadas |
|---|---|---|
| **Presentación** | Composición visual, navegación, captura de datos y validación de formularios. | No accede directamente a HTTP; usa servicios o proveedores. El wizard EDAN se divide en páginas por sección. |
| **Estado** | Orquesta casos de uso, expone estado reactivo y coordina sincronización. | `ChangeNotifier` + `Provider`. `AuthProvider` centraliza login, restauración y primera sincronización. |
| **Dominio/servicios** | Reglas de negocio, contratos, persistencia, sync, IA y utilidades de plataforma. | Servicios *singleton* en su mayoría (`AuthService.instance`, `DatabaseHelper.instance`, `EdanStoreV2.instance`). |
| **Datos** | SQLite, almacenamiento seguro, preferencias y archivos. | Una base por entorno; una base por subsistema (EDAN/RIDA); rutas distintas en escritorio y móvil. |
| **Integraciones** | API v2, Groq y puente RAG. | HTTPS obligatorio en Android (`usesCleartextTraffic=false`). Reintentos y clasificación de errores. |

### 6.3 Reglas de dependencia

- `screens` → `providers` → `services` → `models`/`database_helper`.
- `lib/rida` mantiene su propio árbol de dependencias y **no** importa pantallas EDAN; comparte `config/api_config.dart` y la sesión.
- `models` no depende de `screens` ni de `services` (salvo helpers de serialización).
- La sincronización se invoca desde `AuthProvider` y desde la UI de sincronización, nunca desde widgets de formulario.
- El guardado del wizard **solo escribe SQLite**; la subida la realiza el motor de sincronización.

---

## 7. Módulos funcionales

### 7.1 EDAN — Evaluación de Daños y Análisis de Necesidades

| Aspecto | Implementación |
|---|---|
| **Actores** | Rol 7 (RESP) llena el formulario; rol 6 (UGR) supervisa, crea usuarios, consulta localidades y recursos. |
| **Entrada** | `homeForRole` enruta rol 6 → `UgrScreen` y rol 7 → `RespScreen`; el wizard se abre desde la pestaña de localidades/EDAN. `EdanScreen` es la entrada genérica del catálogo `kModules` usada por `HomeWithDrawer`. |
| **Wizard** | 12 pasos visibles: páginas `01`–`11` y `13` (`edan_page01.dart` … `edan_page13.dart`). La página 12 no existe en el código. |
| **Secciones** | 14 secciones declaradas en `EdanSeccionesRegistry.secciones`. |
| **Flags de grupo** | 9 columnas `grup_*` en `formularios` y 14 flags `imp_*` (uno por sección) en el JSON de datos. |
| **Persistencia** | `EdanStoreV2` sobre el esquema 43. |
| **Envío** | `EdanSeccionesEnvioFactory` + `edan_envio_v2.dart`, una estrategia por sección. |
| **Fotos** | `fotografias`, `cola_fotos`, `foto_pendiente_v2`; hash SHA-256 y estados de subida/descarga. |
| **IA** | Asistente de llenado por texto/voz y creación asistida desde documentos. |

**Secciones EDAN (registro declarativo):**

| # | Ruta v2 | Clave JSON | Cardinalidad | Tabla SQLite | Foto |
|---:|---|---|---|---|---|
| 1 | `impacto-poblacion` | `impacto_poblacion` | 1:N | `seccion_impacto_poblacion` | No |
| 2 | `salud-establecimientos` | `establecimientos_salud` | 1:N | `seccion_salud_establecimientos` | Sí |
| 3 | `danos-viales` | `danos_viales` | 1:N | `seccion_danos_viales` | Sí |
| 4 | `danos-infra-publica` | `danos_infra_publica` | 1:N | `seccion_danos_infra_publica` | Sí |
| 5 | `servicios-basicos` | `servicios_basicos` | 1:N | `seccion_servicios_basicos` | Sí |
| 6 | `unidades-educativas` | `unidades_educativas` | 1:N | `seccion_unidades_educativas` | Sí |
| 7 | `danos-vivienda` | `danos_vivienda` | 1:N | `seccion_danos_vivienda` | Sí |
| 8 | `danos-agricultura` | `danos_agricultura` | 1:N | `seccion_danos_agricultura` | Sí |
| 9 | `danos-pecuarios` | `danos_pecuarios` | 1:N | `seccion_danos_pecuario` | Sí |
| 10 | `infra-productiva` | `infra_productiva` | 1:N | `seccion_infra_productiva` | Sí |
| 11 | `proteccion` | `proteccion` | 1:N | `seccion_proteccion` | No |
| 12 | `primera-respuesta` | `necesidad_primera_respuesta` | 1:1 | `seccion_primera_respuesta` | No |
| 13 | `necesidad-salud` | `necesidad_salud` | 1:1 | `seccion_necesidad_salud` | No |
| 14 | `necesidad-humanitaria` | `necesidad_humanitaria` | 1:1 | `seccion_necesidad_humanitaria` | No |

**Matriz grupo → sección (fuente única del wizard):**

| Grupo (`grup_*`) | Secciones activadas |
|---|---|
| `grupPoblacion` | Impacto población, primera respuesta |
| `grupSalud` | Salud establecimientos, necesidad salud |
| `grupInfraestructura` | Daños viales, daños infraestructura pública |
| `grupServicios` | Servicios básicos |
| `grupEducacion` | Unidades educativas |
| `grupVivienda` | Daños vivienda |
| `grupAgropecuario` | Agricultura, pecuario, infraestructura productiva |
| `grupProteccion` | Protección |
| `grupNecesidades` | Necesidad humanitaria |

> La matriz se usa en **ambas direcciones**: al crear (grupos tildados → secciones activas) y al reabrir (secciones con datos → grupos tildados). Esto evita divergencias entre el formulario y lo descargado.

### 7.2 RIDA — Registro Integral de Damnificados y Afectados

| Aspecto | Implementación |
|---|---|
| **Entrada** | `RidaEntry` con `ShellProvider`; estados de sesión `inicializando`, `sinSesion`, `descargando`, `autenticado`. |
| **Dependencia funcional** | Solo se habilita un evento a partir de un **EDAN aprobado** (`edan_aprobado`). |
| **Pantallas** | Inicio, búsqueda, detalle de evento, formulario, familia, integrante, necesidades, perfil. |
| **Persistencia** | SQLite propia (`dbVersion = 3`) con 10 tablas. |
| **Identidad offline** | `id_*_off` (UUID) como PK local; `id_servidor` cuando el servidor confirma. |
| **Sincronización** | **Solo manual** desde el botón de sincronización; cola `sync_operacion`. |
| **Aislamiento** | Base y preferencias independientes; limpieza al cerrar sesión. |

### 7.3 SINB

`ModuleType.sinb` existe en `lib/config/modules.dart` y `sinb_screen.dart`, pero no se encontró lógica de sincronización ni modelo de datos asociado. Se trata de un **módulo declarado y presentado en la UI, sin implementación funcional completa** en este repositorio. Clasificación: **incompleto / fuera de alcance operativo actual**.

### 7.4 Servicios transversales

| Servicio | Archivo | Función |
|---|---|---|
| Autenticación | `lib/services/auth_service.dart` | Login, auto-login, refresh silencioso, logout, aislamiento por entorno. |
| API general | `lib/services/api_service.dart` | Catálogos, usuarios, upload, geografía. |
| API EDAN v2 | `lib/services/api/edan_api_v2.dart` | Formularios, secciones, viviendas, fotos, pull/push/ack. |
| Base EDAN | `lib/services/database_helper.dart` | Esquema 43 y migraciones. |
| Sync EDAN | `lib/services/sync/edan_sync_engine_v2.dart` | Orquestación de fases. |
| Store EDAN | `lib/services/edan/edan_store_v2.dart` | Persistencia y notificadores de pendientes/fase. |
| Sync RIDA | `lib/rida/services/sync_manager.dart` | Envío manual y tombstones. |
| Conectividad | `lib/services/connectivity_service.dart` | Estado de red y notificación. |
| Ubicación | `lib/services/location_service.dart` | GPS móvil; Windows Location API con fallback manual. |
| Imágenes | `lib/services/image_service.dart` | Captura, compresión y almacenamiento. |
| IA | `lib/services/edan_ia/*` | Pipeline de extracción, parche, fusión y traducción. |
| Registro | `lib/services/app_logger.dart` | Log en SQLite, retención 24 h, visor. |
| Plataforma | `lib/services/platform_features.dart` | Matriz de capacidades por SO. |

---

## 8. Arranque, sesión y control de acceso

### 8.1 Secuencia de arranque

#### 8.1.1 Arranque de la aplicación

```mermaid
sequenceDiagram
    autonumber
    participant Boot as Arranque<br/>OS · main.dart · log
    participant Splash as SplashScreen
    participant Auth as AuthService
    participant Sel as Selector de sistema

    Boot->>Boot: runApp en runZonedGuarded
    Boot->>Boot: sqfliteFfiInit si Windows/Linux
    Boot->>Boot: registro, IA y conectividad
    Boot->>Splash: MaterialApp(home)
    Splash->>Splash: animación 2 s
    Splash->>Auth: initialize()
    Auth->>Auth: migrar claves legacy y _autoLogin()
    Auth-->>Splash: sesión restaurada o nula
    Splash->>Sel: navegar al selector (siempre)
```

#### 8.1.2 Selección de sistema y login

```mermaid
sequenceDiagram
    autonumber
    participant Sel as Selector de sistema
    participant Login as LoginScreen
    participant Auth as AuthService
    participant Home as homeForRole

    Sel->>Sel: mostrar Pruebas/Oficial y sistemas
    Sel->>Login: _abrirLogin(sistema)
    Login->>Login: configurar entorno y _prepararSistema()
    alt Sesión o credenciales guardadas para ese entorno
        Login->>Home: entrar directo (RidaEntry si RIDA y rol 6)
    else Sin sesión
        Login->>Login: mostrar formulario
        Login->>Auth: login(usuario, contraseña)
        Auth-->>Login: token + rol + permisos
        Login->>Home: homeForRole
    end
```

Puntos clave:

- `WidgetsFlutterBinding.ensureInitialized()` y `runApp()` se ejecutan **en la misma zona** (`runZonedGuarded`) para evitar el error *Zone mismatch*.
- El **selector de sistema se muestra siempre**, incluso con sesión activa. Es el punto donde el usuario decide EDAN o RIDA y el entorno.
- El cambio de entorno **exige login** y **limpia** la sesión y la base del entorno anterior (decisión de diseño para evitar mezclar datos de pruebas con oficiales).
- `homeForRole` enruta: rol 6 → `UgrScreen`, rol 7 → `RespScreen`, cualquier otro → `HomeWithDrawer` (solo alcanzable si el backend devolviera un rol no permitido; el login ya lo bloquea).

### 8.2 Selector de sistema y entornos

| Elemento | Pruebas | Oficial |
|---|---|---|
| URL base | `https://api.climbat.net/api/v2` | `https://sinagersat.defensacivil.gob.bo/api/v2` |
| Archivo SQLite EDAN | `rea_database.db` | `rea_database_principal.db` |
| Claves de almacenamiento seguro | sufijo `_pruebas` | sufijo `_principal` |
| Preferencias | sufijo `_pruebas` | sufijo `_principal` |
| Uso previsto | Capacitación y validación | Operación institucional |

El switch se refleja desde la configuración activa al abrir el selector (`ApiConfig.esPruebas`) y se persiste en preferencias. El cambio de entorno dispara `DatabaseHelper.resetForEnvChange()` y `AuthService` limpia token, usuario, contraseña, rol y permisos del entorno anterior.

**Regla de visibilidad del selector:** antes del login se muestran ambos sistemas. Con sesión activa, **RIDA solo se ofrece al rol 6 (UGR)** y el rol 7 ve la tarjeta “EDAN LOCALIDAD”. Así se impide que un Responsable Local entre a un módulo que no le corresponde aunque la sesión siga abierta.

**Destino al entrar:** el login configura el entorno y ejecuta `_prepararSistema()`. Si hay sesión o credenciales guardadas para ese entorno, entra directo; si el sistema es RIDA y el rol es 6, el destino es `RidaEntry`; en caso contrario, `homeForRole`.

### 8.3 Roles y autorización

`lib/config/app_roles.dart` centraliza la política:

```dart
static const int ugrMunicipio = 6;
static const int respLocal = 7;
static const Set<int> permitidosEnApp = {ugrMunicipio, respLocal};
```

| Rol | Denominación | Pantalla inicial | Capacidades principales |
|---:|---|---|---|
| 6 | UGR municipal | `UgrScreen` | Dashboard, localidades, EDAN del municipio, reportes, usuarios, recursos, guía, visor de logs. |
| 7 | RESP local | `RespScreen` | Dashboard, EDAN propio, galería, mapa, guía, visor de logs. |
| Otro | — | Bloqueado en login | Mensaje: *“No puedes ingresar a esta aplicación con tu rol…”*. |

**Defensa en profundidad:** el rol se valida (a) al iniciar sesión, (b) al restaurar la sesión (`_autoLogin`), y (c) al recibir un rol revocado por el servidor. Un `idRol` nulo se rechaza.

### 8.4 Persistencia y vigencia de la sesión

| Aspecto | Comportamiento |
|---|---|
| Almacenamiento | `flutter_secure_storage` (Keychain/Keystore/DPAPI según plataforma). |
| Datos guardados | Token, `user_id`, usuario, nombre, contraseña, `id_rol`, `rol_name`, permisos, `last_login`. |
| Auto-login | Con token guardado la sesión **siempre** se restaura, incluso sin red. |
| Ventana de vigencia | Rol 7: sin vencimiento local. Rol 6: 3 días desde `last_login`; al vencer se intenta **re-login silencioso**. |
| Fallo de red en auto-login | Se conservan credenciales y `has_logged_in` para reintentar en el próximo arranque. |
| Rol revocado | Único caso que borra credenciales automáticamente. |
| iOS | Si el flag de sesión desapareció pero el Keychain conserva token/contraseña, se limpian por considerarse residuo de otra instalación. |
| Cambio de entorno | Limpieza total del entorno anterior. |

> **Observación de seguridad:** la contraseña se guarda en almacenamiento seguro para permitir el re-login silencioso. Es una decisión funcional consciente, pero aumenta la superficie si el dispositivo se ve comprometido. Ver H-06.

### 8.5 Mapa de navegación posterior al login

```mermaid
flowchart TB
    LOGIN["LoginScreen"] --> ROUTER{"Destino"}
    ROUTER -->|"rol 6"| UGR["UgrScreen<br/>Localidades · EDAN · Mapa · Guía · Perfil"]
    ROUTER -->|"rol 7"| RESP["RespScreen<br/>Reportes · Galería · Mapa · Guía · Perfil"]
    ROUTER -->|"RIDA + rol 6"| RIDA["ShellScreen<br/>Inicio · RIDA · Buscar · Perfil"]

    UGR --> WIZ["Wizard EDAN<br/>12 pasos"]
    WIZ --> RESUMEN["Resumen, firma y envío"]
    RIDA --> EMP["Empadronamiento<br/>evento → formulario → familia<br/>→ integrante → necesidad"]
    UGR -. "EDAN aprobado habilita" .-> EMP
```

| Contexto | Pestañas / destinos | Observación |
|---|---|---|
| **UGR (rol 6)** | Localidades, EDAN, Mapa, Guía, Perfil | El indicador de pendientes aparece en la barra inferior. |
| **RESP (rol 7)** | Reportes, Galería, Mapa, Guía, Perfil | La galería y el mapa se alimentan de los EDAN del usuario. |
| **RIDA (rol 6)** | Inicio, RIDA, Buscar, Perfil | “Buscar” existe para controlar duplicados de personas. |
| **Wizard EDAN** | Páginas 01–11 y 13 + resumen | Guarda en SQLite; el envío es un acto separado. |

---

## 9. Modelo de datos

La app mantiene **dos bases SQLite independientes**: una para EDAN (esquema 43) y otra para RIDA (esquema 3). Ambas se abren con `sqflite` en móvil y `sqflite_common_ffi` en escritorio. En Windows/Linux la ruta se obtiene con `getApplicationSupportDirectory()`; en móvil, con `getDatabasesPath()`.

### 9.1 EDAN — esquema 43

#### 9.1.1 Agrupación de tablas

| Dominio | Tablas | Propósito |
|---|---|---|
| **Sincronización y control** | `sincronizaciones`, `config`, `localidad_seccion_sync`, `localidad_secciones_activas` | Metadatos, marcas de agua y estado por sección. |
| **Catálogos** | `catalogo_estados`, `catalogo_categorias`, `catalogo_tipos_evento`, `catalogo_tipo_localidad`, `catalogo_estados_edan`, `catalogo_cultivos`, `catalogo_pecuario_grupos`, `catalogo_grupo_vulnerable`, `catalogo_grupo_etario`, `catalogo_departamentos`, `catalogo_provincias`, `catalogo_municipios`, `catalogo_tipos_repositorio`, `catalogo_manzanos`, `catalogo_comunidades` | Datos maestros descargados para uso offline. |
| **Geografía** | `municipio_geojson` | Polígonos para mapas. |
| **Documento EDAN** | `formularios`, `filas_seccion`, `viviendas` | Cabecera + secciones + viviendas afectadas. |
| **Evidencias** | `fotografias`, `foto_pendiente`, `foto_pendiente_v2` | Fotos, hashes y estados de subida/descarga. |
| **Colas** | `cola_sincronizacion`, `cola_fotos` | Operaciones pendientes de envío. |
| **Secciones materializadas** | `seccion_impacto_poblacion`, `seccion_salud_establecimientos`, `seccion_danos_viales`, `seccion_danos_infra_publica`, `seccion_servicios_basicos`, `seccion_unidades_educativas`, `seccion_danos_vivienda`, `seccion_danos_agricultura`, `seccion_danos_pecuario`, `seccion_infra_productiva`, `seccion_proteccion`, `seccion_primera_respuesta`, `seccion_salud_necesidades`, `seccion_necesidades_humanitarias` | Copia estructurada por sección para el sync incremental. |
| **Grupos y bajas** | `secciones_grupos_local`, `grupos_local`, `pendientes_eliminar` | Matriz grupo/sección y tombstones. |
| **Legacy** | `edans_offline`, `localidades_offline` | Estructuras del modelo anterior conservadas por compatibilidad. |

#### 9.1.2 Diagrama entidad-relación (simplificado)

```mermaid
erDiagram
    FORMULARIOS ||--o{ FILAS_SECCION : contiene
    FORMULARIOS ||--o{ VIVIENDAS : registra
    FORMULARIOS ||--o{ FOTOGRAFIAS : adjunta

    FORMULARIOS {
        text uuid_edan_localidad PK
        int id_server
        text sync_state
    }
    FILAS_SECCION {
        text uuid_registro PK
        text uuid_edan_localidad FK
        text tipo
    }
    VIVIENDAS {
        text uuid_registro PK
        text uuid_dano_vivienda
        text estado_sync
    }
    FOTOGRAFIAS {
        text uuid_fotografia PK
        text uuid_registro
        text upload_state
    }
```

**Catálogos geográficos:** `catalogo_departamentos` → `catalogo_provincias` → `catalogo_municipios` → `municipio_geojson`, descargados para uso sin red. Las colas (`cola_sincronizacion`, `cola_fotos`), la matriz grupo/sección y las tablas `seccion_*` se describen en el apartado 9.1.1.

#### 9.1.3 Campos de control del documento EDAN

| Campo | Tipo | Significado |
|---|---|---|
| `uuid_edan_localidad` | TEXT PK | Identidad permanente del formulario (contrato v2). |
| `id_server` | INTEGER | ID asignado por el servidor (único cuando no es nulo). |
| `estado_local` | TEXT | `borrador`, entre otros. |
| `sync_state` | TEXT | `pending_create`, `synced`, etc. |
| `pendiente_push` | INTEGER | Marca de cambios locales por subir. |
| `pending_submit` | INTEGER | Solicitud de envío definitivo. |
| `is_deleted` | INTEGER | Borrado lógico. |
| `datos_json` | TEXT | Documento completo local. |
| `datos_json_servidor` | TEXT | Última versión recibida del servidor. |
| `fecha_modificacion` | TEXT | Marca temporal usada por el *watermark*. |
| `secciones_activas_json` | TEXT | Secciones habilitadas. |
| `firma_contenido` / `firma_enviada` | TEXT | Estado de firma digital. |

**Estrategia de compatibilidad:** se conserva el JSON completo del documento (`datos_json`) **y** se materializan filas por sección (`filas_seccion` + tablas `seccion_*`). Esto permite que el sync incremental envíe solo lo modificado sin perder la capacidad de reconstruir el documento íntegro.

### 9.2 RIDA — esquema 3

```mermaid
erDiagram
    %% Diagrama simplificado: omite catalogo(kind,id) y meta(clave,valor).
    EVENTO ||--o{ FORMULARIO : origina
    FORMULARIO ||--o{ FAMILIA : empadrona
    FAMILIA ||--o{ UBICACION : ubica
    FAMILIA ||--o{ INTEGRANTE : integra
    FAMILIA ||--o{ NECESIDAD : requiere
    EDAN_APROBADO ||--o{ EVENTO : habilita

    EVENTO {
        int id_evento_rida PK
        int id_edan
        text estado_codigo
    }
    FORMULARIO {
        int id_formulario PK
        int id_evento_rida FK
        text estado_codigo
    }
    FAMILIA {
        text id_familia_off PK
        text uuid_familia
        int id_formulario FK
    }
    UBICACION {
        text id_ubicacion_off PK
        text uuid_ubicacion
        text id_familia_off FK
    }
    INTEGRANTE {
        text id_integrante_off PK
        text id_familia_off FK
        int es_jefe
    }
    NECESIDAD {
        text id_necesidad_off PK
        text id_familia_off FK
        int id_articulo
    }
    SYNC_OPERACION {
        int id PK
        text tabla
        text op
    }
```

**Particularidades del modelo RIDA:**

- **Doble identidad:** `id_*_off` (UUID local) como PK y `id_servidor` cuando el backend confirma. Índices únicos parciales evitan duplicados (`idx_familia_servidor`, `idx_familia_uuid`, etc.).
- **Catálogos polimórficos:** una sola tabla `catalogo(kind, id)` con `payload` JSON para parentesco, discapacidad, albergue, estados, categorías y artículos.
- **Foto del servidor:** `edan_aprobado` y `evento` guardan el `payload` completo para reconstruir la vista sin red.
- **Cola explícita:** `sync_operacion` registra tabla, id local, operación (`upsert`/`delete`), payload, intentos y último error.
- **Borrado local:** los borrados se separan del upsert porque el endpoint `/sync` solo acepta altas/ediciones.

### 9.3 Identidad, claves y versionado

| Tema | Decisión |
|---|---|
| Identidad de registros EDAN | `uuid_registro` / `uuid_edan_localidad` (UUID v4). `id_seccion` solo se acepta si ya es UUID. |
| Identidad de registros RIDA | `id_*_off` + `uuid_*` + `id_servidor`. |
| Versionado EDAN | `versionEsquema = 43`, migraciones incrementales en `_onUpgrade`. |
| Versionado RIDA | `dbVersion = 3`. |
| Bases por entorno | Nombres distintos para impedir cruces. |
| Huellas de fotos | SHA-256 en `fotografias.sha256`. |

---

## 10. Sincronización offline-first

### 10.1 Principios de diseño

1. **El dispositivo es la fuente de verdad mientras no haya red.** El guardado nunca depende del servidor.
2. **Identidad generada en el cliente** (UUID), de modo que un registro creado offline pueda reconciliarse después sin ambigüedad.
3. **Envío idempotente y por unidades pequeñas** (sección, foto, operación RIDA) para reducir el costo de un fallo.
4. **Reintento acotado y observable**: intentos, último error, fase visible en la UI.
5. **Conflicto explícito**: el servidor puede rechazar con `409`; el cliente lo clasifica (`EdanApiConflict`) y no lo trata como error de red.
6. **Aislamiento por dispositivo**: el *watermark* se firma con `id_dispositivo` para que dos usuarios del mismo equipo no hereden estados.

### 10.2 Motor EDAN V2

#### 10.2.1 Fases

El motor ejecuta un ciclo completo por invocación. Primero prepara el estado local (recupera los ítems que quedaron en «subiendo» y purga huérfanos), luego descarga los cambios, los aplica por sección, confirma el *watermark* y finalmente sube la cola local y las fotos pendientes. La secuencia siguiente muestra el intercambio con la API v2.

```mermaid
sequenceDiagram
    autonumber
    participant UI as UI / AuthProvider
    participant M as EdanSyncEngineV2
    participant API as API v2
    participant DB as SQLite EDAN

    UI->>M: sincronizar()
    M->>DB: preparar (recuperar subiendo, purgar huérfanas)
    M->>API: estados de formularios (cambios)
    API-->>M: lista de estados
    M->>DB: actualizar estado local
    M->>API: GET /sync/pull?desde=watermark
    API-->>M: colecciones + nuevo watermark
    M->>DB: aplicar por sección (tolerante a fallos)
    M->>API: POST /sync/ack (watermark aplicado)
    M->>DB: leer cola_sincronizacion
    M->>API: POST /sync/push (lote)
    API-->>M: aceptados / conflictos
    M->>DB: actualizar colas y estados
    M->>API: subir fotos pendientes
    M->>API: descargar fotos faltantes
    M->>DB: asentar watermark final y resumen
    M-->>UI: EdanSyncResumen
```

Fases reportadas a la UI (`EdanStoreV2.faseSync`): *Preparando → Revisando cambios → Descargando datos → Descargando fotos → Subiendo cambios → Subiendo fotos → Finalizando*.

#### 10.2.2 Mecánica del *watermark*

- Clave: `sync_watermark_v2`.
- Se envía como `desde` en `GET /sync/pull`.
- El servidor devuelve un `watermark` nuevo; el cliente lo aplica **solo después** de aplicar los datos (`ack`).
- Si una sección falla, el *watermark* no avanza para esa unidad y el próximo ciclo la reintenta.
- Los *tombstones* que no se pueden aplicar **no bloquean** el avance del *watermark* (decisión para evitar un bucle infinito con un registro corrupto).
- El *watermark* se reinicia cuando cambia el dueño de los datos en el dispositivo (`id_dispositivo`).

#### 10.2.3 Colas y máquina de estados

```mermaid
stateDiagram-v2
    [*] --> pendiente: guardar local
    pendiente --> subiendo: sync toma el ítem
    subiendo --> sincronizado: 2xx del servidor
    subiendo --> pendiente: error de red / 5xx
    subiendo --> conflicto: 409 del servidor
    conflicto --> pendiente: resolución / reintento manual
    subiendo --> error: rechazo definitivo
    error --> pendiente: reintento manual
    sincronizado --> [*]
```

Reglas:

- `subiendo` es un estado **transitorio** que se recupera al arrancar el motor (ítems que quedaron “colgados” por cierre de la app).
- Los conflictos no se reintentan a ciegas: requieren decisión.
- Los borrados de foto se envían en una fase aparte.
- El envío está aislado por sección: un fallo en “daños viales” no impide subir “salud”.

#### 10.2.4 Disparadores

| Disparador | Comportamiento |
|---|---|
| Inicio de sesión / primera sincronización | `AuthProvider` detecta sesión restaurada y lanza sync completo. |
| Recuperación de conectividad | `ConnectivityProvider` notifica y la UI/motor reintenta. |
| Botón **Sincronizar** | Sync manual bajo demanda. |
| Guardado del wizard | **No** sube; solo marca pendiente. |

### 10.3 Sincronización RIDA

| Aspecto | Comportamiento |
|---|---|
| Modo | **Exclusivamente manual.** Ningún proceso sube datos sin acción del usuario. |
| Unidad de envío | Operación de `sync_operacion` (tabla + id local + op + payload). |
| Orden | Alta/edición de familia → integrantes → ubicaciones → necesidades. |
| Borrados | Se separan del upsert; el endpoint `/sync` no los admite. |
| Reintentos | Se registran `intentos` y `ultimo_error`; el usuario decide cuándo reintentar. |
| Resultado | `SyncResultado` con enviadas, sincronizadas, omitidas, errores y pendientes. |

### 10.4 Comportamiento por estado de red

| Estado | EDAN | RIDA |
|---|---|---|
| Sin red | Guarda local, encola, muestra pendientes. | Guarda local, encola, muestra pendientes. |
| Red intermitente | Reintenta por fases; no avanza *watermark* si falla la aplicación. | Conserva la cola y el error. |
| Red estable | Pull, push y fotos completos. | Envío manual completo. |
| Token vencido | Re-login silencioso; si falla, mantiene sesión y datos. | Reutiliza la sesión compartida. |

---

## 11. API v2

### 11.1 Grupos y endpoints

| Grupo | Prefijo | Endpoints identificados | Uso |
|---|---|---|---|
| **auth** | `/auth` | `/login`, `/register`, `/verificar-identidad`, `/cambiar-contrasena`, `/mis-permisos` | Autenticación y perfil. |
| **shared** | `/shared` | `/departamentos`, `/provincias`, `/municipios`, `/municipios/{id}/geojson`, `/cultivos`, `/pecuario` | Catálogos geográficos y productivos. |
| **edan** | `/edan` | `/tipo-evento`, `/grupo-vulnerable`, `/grupo-etario`, `/localidades`, `/localidades/{id}/{seccion}`, `/formularios`, `/formularios/completo`, `/formularios/estados` | EDAN y sus secciones. |
| **sync** | `/sync` | `/pull`, `/push`, `/ack` | Reconciliación incremental. |
| **fotos** | `/edan/fotografias`, `/upload` | Subida, descarga y borrado | Evidencias. |
| **usuarios** | `/usuarios` | Listado, detalle, alta, edición | Gestión UGR. |
| **repositorio** | `/repositorio` | Tipos y documentos | Recursos y guías. |
| **firma-digital** | `/firma-digital` | Firma de documentos | Cierre del formulario. |
| **rida** | `/rida` | `/edan-aprobados`, `/evento`, `/evento/cat-estado-evento`, `/empadronamiento/formularios`, `/familias`, `/integrantes`, `/ubicaciones`, `/personas/buscar`, `/necesidad/{id}` | Empadronamiento. |

### 11.2 Patrón de acceso y errores

```mermaid
flowchart TB
    UI["Pantalla / Provider"] --> S["Servicio de API"]
    S --> H["_instrumented<br/>métricas + logging"]
    H --> R["_retry<br/>reintentos acotados"]
    R --> HTTP["http.Client"]
    HTTP --> API["API v2"]
    API --> C{"Código"}
    C -->|2xx| OK["Resultado tipado"]
    C -->|401| AUTH["Re-login / logout"]
    C -->|409| CONF["Conflicto de sync"]
    C -->|5xx / timeout| RETRY["Reintento / error de red"]
```

- Las llamadas pasan por `_instrumented`, que registra método, URL, duración y resultado en `AppLogger` (sin volcar cuerpos sensibles).
- `_retry` aplica reintentos con espera para fallos transitorios.
- Los errores de negocio se modelan con tipos (`EdanApiConflict`, `RidaApiException`) y no como cadenas.
- Todas las URL se construyen desde `ApiConfig`, lo que permite el cambio de entorno sin tocar servicios.

---

## 12. Asistentes de IA y voz

El módulo de asistentes combina reconocimiento de voz, un extractor basado en modelos de lenguaje y un puente documental (RAG). El objetivo es reducir la captura manual: el usuario dicta o adjunta un documento, la app propone un parche estructurado y el wizard lo revisa antes de guardar. Ningún resultado de la IA se escribe de forma directa en el formulario: siempre pasa por validación, fusión y confirmación del usuario.

### 12.1 Pipeline de llenado EDAN

El pipeline transforma una entrada libre en datos compatibles con `EdanLocalidad`. Cada etapa es reemplazable y el parche intermedio se valida contra un esquema antes de aplicarse.

```mermaid
flowchart TB
    F["Fuente<br/>texto, voz o documento"] --> EX["Extractor"]
    EX --> PA["Parche<br/>edan-parche.schema.json"]
    PA --> FU["Fusión con el borrador"]
    FU --> TR["Traducción a EdanLocalidad"]
    TR --> ST["EdanStoreV2"]
    ST --> UI["Wizard EDAN"]
    GR["Groq<br/>gpt-oss-20b"] -.-> EX
    PU["Puente RAG<br/>/puente y /chat"] -.-> EX
    PU -.-> DOC["Documentos y normativa"]
```

| Componente | Archivo | Función |
|---|---|---|
| Estado del asistente | `edan_estado_asistente.dart` | Máquina de estados de la conversación. |
| Extractor | `edan_extractor.dart` | Convierte lenguaje natural o documento en un parche estructurado. |
| Parche | `edan_parche.dart` | Validación y aplicación parcial de cambios. |
| Fusión | `edan_fusion.dart` | Combina el parche con el borrador sin pisar datos válidos. |
| Reglas de población | `edan_reglas_poblacion.dart` | Consistencia de totales y grupos. |
| Pendientes | `edan_pendientes.dart` | Detecta campos faltantes y guía el llenado. |
| Slots de foto | `edan_slots_foto.dart` | Asocia evidencias a secciones. |
| Traducción | `edan_traduccion.dart` | Convierte el resultado al modelo `EdanLocalidad`. |
| Groq | `edan_groq_service.dart` | Cliente de `https://api.groq.com/openai/v1` con `openai/gpt-oss-20b`. |
| Puente | `puente_service.dart` | Cliente del puente RAG/documental. |

### 12.2 Modos de uso

| Modo | Entrada | Salida |
|---|---|---|
| **Asistente conversacional** | Texto o voz del usuario | Campos sugeridos + preguntas de completitud. |
| **Creación desde documento** | PDF/imagen/texto normativo | Borrador EDAN precargado para revisión. |
| **Chat RAG** | Pregunta libre | Respuesta con fuentes documentales (`AsistenteFuente`). |
| **Lectura por voz** | Texto de la pantalla | Síntesis con `flutter_tts`. |
| **Dictado** | Voz | Texto con `speech_to_text`. |

### 12.3 Configuración y claves

| Clave | Origen | Almacenamiento |
|---|---|---|
| `GROQ_API_KEY` | `--dart-define` en build | `String.fromEnvironment` (compilada en el binario). |
| `RAG_API_KEY` | `--dart-define` en build | `String.fromEnvironment`; puede sobrescribirse en `flutter_secure_storage` (`rag_api_key`). |
| `ragBaseUrl` / `puenteBaseUrl` | Constante en `api_config.dart` | Código fuente. |

> **Riesgo:** una clave inyectada con `--dart-define` queda embebida en el binario y es extraíble con ingeniería inversa. Ver H-05.

---

## 13. Observabilidad y registro

### 13.1 Componentes

| Componente | Archivo | Alcance |
|---|---|---|
| `AppLogger` | `lib/services/app_logger.dart` | Registro global en SQLite: app, auth, HTTP, SQL, navegación, sync y errores. |
| `LogHttp` | `lib/services/app_logger_http.dart` | Instrumentación del cliente HTTP. |
| `LogRouteObserver` | `lib/services/app_logger.dart` | Navegación entre pantallas. |
| `DebugLog` | `lib/services/debug_log.dart` | Archivo de texto para depuración profunda. |
| `SyncDebugCollector` | `lib/services/sync_debug_collector.dart` | Trazas detalladas del motor de sync (solo en modo debug). |
| Visor | `lib/services/app_logger_ui.dart` / `app_debug_screen.dart` | Consulta y exportación desde la app (roles 6 y 7). |

### 13.2 Política de retención

| Parámetro | Valor |
|---|---|
| Retención | 24 horas exactas |
| Purga | Al arrancar y cada 10 minutos |
| Cola de escritura | Máximo 2.000 entradas; *flush* cada 400 ms |
| Máximo de filas | 200.000 |
| Ruido cosmético | Lista explícita de errores de framework que no se registran (`AppLogger.ruidoCosmeticoConocido`) |
| Acceso | Visor integrado para roles 6/7 |

### 13.3 Manejo global de errores

- `runZonedGuarded` captura errores asíncronos.
- `FlutterError.onError` captura errores de framework.
- `PlatformDispatcher.instance.onError` captura errores no controlados.
- Todos se registran con *stack trace*, salvo el ruido cosmético.
- La app **no se detiene** si el logger falla: los servicios quedan como *no-op*.

---

## 14. Arquitectura multiplataforma

### 14.1 Matriz de capacidades

| Capacidad | Android | Windows | iOS |
|---|---|---|---|
| Cámara | Sí (`image_picker`) | Sí si hay hardware | Sí |
| Galería | Sí | Sí (selector de archivos) | Sí |
| GPS | GPS real (`geolocator`) | Windows Location API; fallback a ingreso manual | GPS real |
| Permisos de runtime | Sí (`permission_handler`) | No requeridos | Sí |
| SQLite | `sqflite` | `sqflite_common_ffi` + `sqlite3.dll` | `sqflite` |
| Almacenamiento seguro | Keystore | DPAPI / almacenamiento del usuario | Keychain |
| Voz | `speech_to_text` + `flutter_tts` | `flutter_tts`; dictado según SO | Nativo |
| Notificaciones | Permiso `POST_NOTIFICATIONS` | No aplica | Sí |
| Ventana / tamaño | Pantalla completa | 1280×720, título `SINAGER-SAT` | Pantalla completa |

### 14.2 Android

| Elemento | Valor |
|---|---|
| `applicationId` | `net.climbat.rea` |
| `minSdk` | 26 |
| `targetSdk` / `compileSdk` | 36 |
| Java | 17 |
| Permisos | Internet, cámara, ubicación fina y gruesa, notificaciones, audio |
| Medios heredados | `READ_MEDIA_*` y `READ_EXTERNAL_STORAGE` removidos explícitamente |
| Tráfico claro | Deshabilitado (`usesCleartextTraffic="false"`) |
| Firma release | Lee `key.properties`; **si no existe, cae a la firma de depuración** |

### 14.3 Windows

| Elemento | Valor |
|---|---|
| Ventana | 1280×720, origen (10, 10) |
| Título | `SINAGER-SAT` |
| SQLite | FFI con `databaseFactoryFfi` |
| Ruta de datos | `getApplicationSupportDirectory()` |
| GPS | Windows Location API con fallback a diálogo manual de latitud/longitud |
| Distribución | Carpeta `dist/SINAGER-SAT-Windows` + instalador Inno Setup |
| Instalador | `installer/SINAGER-SAT.iss` (y `edan.iss` histórico) |

### 14.4 iOS

| Elemento | Valor |
|---|---|
| Deployment target | 15.0 (coherente con el paquete SPM de Flutter 3.50) |
| Firma | `CODE_SIGN_STYLE = Automatic`, sin `DEVELOPMENT_TEAM` (se elige en Xcode) |
| Podfile | Creado para `flutter_tts` y `open_filex` (solo distribuyen podspec) |
| Asset catalog | Configurado para el ícono de la app |
| CI | Compilación `--no-codesign` en Codemagic |
| Distribución | **[PENDIENTE]**: no hay configuración de TestFlight/App Store en el repositorio |

### 14.5 Diferencias de comportamiento relevantes

| Tema | Android | Windows | iOS |
|---|---|---|---|
| Cierre de sesión | Borra storage privado al desinstalar | Persistencia en perfil de usuario | Keychain sobrevive a la desinstalación; se limpia por código |
| Ubicación sin GPS | Error controlado | Diálogo manual | Error controlado |
| Ruta de base | `getDatabasesPath()` | `getApplicationSupportDirectory()` | `getDatabasesPath()` |
| Instalación | APK/AAB | Instalador EXE | Xcode / TestFlight |

---

## 15. Build, CI/CD y distribución

### 15.1 Artefactos

| Plataforma | Comando / proceso | Artefacto | Estado |
|---|---|---|---|
| Android | `flutter build apk --release` | APK | Funcional; firma release condicionada a `key.properties`. |
| Android | `flutter build appbundle --release` | AAB para Play Store | **[PENDIENTE]** de keystore real. |
| Windows | `flutter build windows --release` + Inno Setup | Carpeta + `SINAGER-SAT-Setup-*.exe` | Distribuido como `v1.0.1`; **desactualizado** respecto del código. |
| iOS | `flutter build ios --release --no-codesign` | `.app` + `.dSYM` | Compila en CI; sin firma ni publicación. |

### 15.2 Integración continua

```mermaid
flowchart TB
    DEV["Desarrollador<br/>push a rama"] --> GH["GitHub<br/>AppREA / RIDA-EDAN_app"]
    GH --> CM["Codemagic<br/>workflow flutter-ios"]
    CM --> MAC["mac_mini_m2<br/>Flutter stable · Xcode latest"]
    MAC --> B1["flutter pub get"]
    B1 --> B2["flutter build ios --release --no-codesign"]
    B2 --> ART["Artefactos<br/>.app · .dSYM · logs"]
    GH -. "sin pipeline" .-> AND["Android"]
    GH -. "sin pipeline" .-> WIN["Windows"]
    GH -. "sin pipeline" .-> TEST["Pruebas y análisis"]
```

| Aspecto | Estado |
|---|---|
| CI iOS | Implementado (`codemagic.yaml`). |
| CI Android | **No implementado.** |
| CI Windows | **No implementado.** |
| Ejecución automática de pruebas | **No implementada.** |
| Análisis estático bloqueante | **No implementado.** |
| Publicación automática | **No implementada.** |

### 15.3 Topología de despliegue

```mermaid
flowchart TB
    subgraph Campo["Puesto de campo"]
        AND["Android<br/>APK / AAB"]
        WIN["Windows<br/>EXE instalado"]
        IOS["iOS<br/>.app / TestFlight"]
        DB[("SQLite local<br/>por entorno y subsistema")]
        AND --- DB
        WIN --- DB
        IOS --- DB
    end

    subgraph Borde["Borde de red"]
        TLS["HTTPS 443<br/>TLS institucional"]
    end

    subgraph Servicios["Servicios"]
        API["API v2<br/>SINAGER-SAT"]
        RAG["Puente RAG<br/>TryCloudflare"]
        GROQ["Groq API"]
        BD2[("BD central<br/>PENDIENTE")]
    end

    AND --> TLS
    WIN --> TLS
    IOS --> TLS
    TLS --> API
    API --> BD2

    WIN --> RAG
    AND --> RAG
    IOS --> RAG
    RAG --> GROQ
    WIN --> GROQ
    AND --> GROQ
    IOS --> GROQ
```

> La app llama **directamente** a Groq para el asistente de llenado y, en paralelo, al puente RAG para consultas documentales. Ambos trayectos salen del dispositivo, por lo que la política de red institucional debe permitir esos dominios o interponer un proxy. El detalle de firewall, certificados y salida a Internet es **[PENDIENTE]** de validación con TI.

### 15.4 Repositorios y ramas

| Remoto | URL | Uso |
|---|---|---|
| `origin` | `https://github.com/AGRIdigital-Climbat/AppREA.git` | Repositorio principal. |
| `rida-edan` | `https://github.com/AGRIdigital-Climbat/RIDA-EDAN_app.git` | Entrega de la rama `v1.0.2`. |

Rama de trabajo actual: `v1.0.2`, con los commits `2b35713` (iOS) y `fd08a2f` (corrección de UI EDAN), sobre `e2194da` (fix de RIDA).

---

## 16. Seguridad

### 16.1 Controles implementados

| Control | Implementación | Valoración |
|---|---|---|
| Transporte | HTTPS obligatorio; tráfico claro deshabilitado en Android | Adecuado |
| Credenciales en reposo | `flutter_secure_storage` (Keystore/Keychain/DPAPI) | Adecuado |
| Aislamiento por entorno | Claves, bases y preferencias separadas | Adecuado |
| Autorización por rol | Validación en login, auto-login y revocación | Adecuado |
| Token | Ventana local por rol y re-login silencioso | Adecuado con observación |
| Integridad de fotos | SHA-256 | Adecuado |
| Borrado lógico | `is_deleted` y tombstones | Adecuado |
| Registro | Retención 24 h y sin cuerpos sensibles | Adecuado |
| Permisos | `permission_handler` y manifiesto mínimo | Adecuado |
| Ofuscación | **[PENDIENTE]**; no se identificó `--obfuscate` en los comandos de build | Brecha |

### 16.2 Superficie de riesgo

| Vector | Descripción | Mitigación actual |
|---|---|---|
| Dispositivo comprometido | Contraseña guardada para re-login silencioso | Almacenamiento seguro del SO |
| Binario | Claves `GROQ_API_KEY` y `RAG_API_KEY` embebidas | Ninguna adicional |
| Repositorio | Archivos `tok.txt`, `test_token.txt`, `test_*.json` con posibles tokens | **Ninguna** (ver H-02) |
| Firma Android | Release con firma de depuración si falta `key.properties` | Advertencia en build, no bloqueo |
| Túnel RAG | URL efímera fijada en código | Recompilación manual |
| Logs | Datos operativos en SQLite local por 24 h | Retención y acceso por rol |
| Dependencias | Paquetes de terceros | `pubspec.lock` fijado; sin auditoría automatizada |

---

## 17. Calidad y pruebas

### 17.1 Suite de pruebas

| Métrica | Valor |
|---|---|
| Archivos de prueba | 74 |
| Última corrida completa registrada | 1.240 casos: 1.231 en verde, 9 fallos |
| Fallos atribuibles a los ajustes de UI | 2 (corregidos) |
| Fallos preexistentes | 7 |
| Distribución de fallos preexistentes | 3 en `edan_db_migrated_logout_test.dart`, 2 en `edan_contrato_filas_solo_llenado_test.dart`, 2 en `proteccion_servicios_test.dart` |
| Cobertura de código | **[PENDIENTE]**: no hay reporte de cobertura ni umbral configurado |

> La cifra de 1.240 casos corresponde a la última corrida completa documentada durante esta consultoría. Antes de publicar el informe conviene repetir la suite en el commit final y actualizar la tabla.

### 17.2 Análisis estático

Resultado de `flutter analyze` en el commit analizado: **533 problemas**.

| Severidad | Cantidad | Detalle |
|---|---:|---|
| Errores | 0 | — |
| Advertencias | 140 | 135 por API obsoleta; 5 por variables/imports sin uso y `Future` sin `await` |
| Informativos | 393 | `avoid_print`, identificadores con guion bajo, `const`, llaves, comillas, etc. |

**Desglose de las advertencias por API obsoleta:**

| Causa | Cantidad | Comentario |
|---|---:|---|
| `package:flutter/material.dart` deprecado a favor de `material_ui` | 129 | Cambio introducido por Flutter 3.50; afecta a prácticamente todos los archivos de UI. |
| `GlobalMaterialLocalizations` / `GlobalCupertinoLocalizations` | 6 | Migración al nuevo paquete de localizaciones. |
| Otras | 5 | Variables sin uso, import sin uso y `Future` sin `await` en `try`. |

**Lectura de consultoría:** las 129 advertencias por `material.dart` son **deuda de migración del framework**, no defectos funcionales. Conviene planificarlas como una tarea única de actualización cuando `material_ui` esté estabilizado, no como 129 correcciones aisladas.

### 17.3 Cobertura funcional de pruebas (muestra)

| Área | Archivos representativos |
|---|---|
| Autenticación y sesión | `edan_db_migrated_logout_test.dart`, pruebas de auto-login y roles |
| Contrato EDAN | `edan_contrato_filas_solo_llenado_test.dart`, pruebas de secciones |
| Sincronización | Pruebas de cola, *watermark*, conflictos y recuperación |
| Wizard y UI | `edan_wizard_gate_real_test.dart`, `edan_page01_tandem_test.dart` |
| RIDA | Pruebas de empadronamiento, UUID y sync manual |
| Protección de servicios | `proteccion_servicios_test.dart` |
| Utilidades | Serialización, fechas, GeoTIFF/GeoJSON, guías |

---

## 18. Hallazgos y deuda técnica

Escala de severidad: **Crítica** (bloquea entrega o expone datos), **Alta** (riesgo operativo o de seguridad relevante), **Media** (afecta mantenibilidad o calidad), **Baja** (mejora deseable).

| ID | Severidad | Hallazgo | Evidencia | Impacto | Recomendación |
|---|---|---|---|---|---|
| **H-01** | Alta | El *build* release de Android cae a firma de depuración si no existe `android/key.properties`. | `android/app/build.gradle.kts`: `signingConfig = signingConfigs.getByName("debug")` cuando falta el archivo. | El APK no es apto para distribución institucional ni Play Store; actualizaciones incompatibles si cambia la clave. | Generar keystore institucional, custodiar `key.properties` fuera del repositorio, **fallar el build** si `release` no tiene firma real y documentar la custodia. |
| **H-02** | Alta | Archivos residuales en la raíz con posibles credenciales: `tok.txt`, `test_token.txt`, `test_edan.json`, `test_edan_detail.json`, `test_pendientes.json`, `test_put_result.json`, `test_users_rol8.json` y 17 `hs_err_pid*.log`. | Listado del directorio raíz. | Riesgo de filtración de tokens/usuarios; ruido en el repositorio; los *crash logs* de JVM pueden contener rutas y datos del entorno. | Eliminar del árbol, rotar cualquier token expuesto, agregar patrones a `.gitignore`, purgar el historial si ya fueron *commiteados* y establecer una revisión previa a cada entrega. |
| **H-03** | Alta | El instalador y el paquete Windows publicados corresponden a `v1.0.1` y **no incluyen** el fix `e2194da` (rebote de RIDA). | `dist/SINAGER-SAT-Setup-v1.0.1.exe`, `dist/SINAGER-SAT-Windows-v1.0.1.zip`. | La máquina afectada seguirá presentando el defecto aunque el código ya esté corregido. | Recompilar `flutter build windows --release`, regenerar el instalador con Inno Setup, versionar como `v1.0.2` y validar en la máquina de campo. |
| **H-04** | Media | No hay CI para Android, Windows ni ejecución automática de pruebas; solo existe el *workflow* iOS. | `codemagic.yaml` contiene un único workflow. | Las regresiones se detectan tarde y dependen de la disciplina local. | Añadir *workflows* de `flutter analyze`, `flutter test`, APK/AAB y Windows; publicar artefactos y exigir verde para fusionar. |
| **H-05** | Media | Claves de IA embebidas en el binario mediante `--dart-define` (`GROQ_API_KEY`, `RAG_API_KEY`). | `lib/config/api_config.dart`. | Extracción por ingeniería inversa y uso indebido con costo asociado. | Proxy institucional que custodie las claves, claves de corta duración, límites por usuario y rotación; no compilar secretos en el cliente. |
| **H-06** | Media | La contraseña del usuario se almacena en el dispositivo para el re-login silencioso. | `auth_service.dart` guarda `contrasena` en `flutter_secure_storage`. | Si el dispositivo se compromete, la credencial queda recuperable. | Evaluar *refresh tokens* de corta duración en lugar de contraseña; si se mantiene, documentar el riesgo y la política de borrado remoto. |
| **H-07** | Media | 129 advertencias por el cambio de `flutter/material.dart` a `material_ui` (Flutter 3.50) y 6 por localizaciones. | `flutter analyze`. | Ruido en el análisis y riesgo de quedar atrás en actualizaciones del framework. | Planificar una migración única cuando `material_ui` sea estable; mientras tanto, fijar la versión de Flutter en CI para builds reproducibles. |
| **H-08** | Media | El puente RAG usa una URL de túnel TryCloudflare fijada en código y cambia en cada reinicio. | `ragBaseUrl` en `api_config.dart`. | La app deja de acceder al asistente sin recompilar; dependencia de un servicio efímero. | Publicar el puente en un dominio estable con TLS, autenticación y monitoreo; externalizar la URL a configuración remota. |
| **H-09** | Media | 7 pruebas preexistentes en fallo. | `edan_db_migrated_logout_test.dart` (3), `edan_contrato_filas_solo_llenado_test.dart` (2), `proteccion_servicios_test.dart` (2). | La suite no es una señal confiable; se normaliza el fallo. | Corregir o marcar explícitamente como *skip* con incidencia asociada; no aceptar una suite roja como línea base. |
| **H-10** | Media | iOS sin equipo de firma, sin perfiles ni publicación configurada. | `project.pbxproj` sin `DEVELOPMENT_TEAM`; CI con `--no-codesign`. | No se puede distribuir a usuarios iOS. | Definir titularidad de la cuenta Apple, *bundle ID*, perfiles y un *pipeline* de TestFlight. |
| **H-11** | Baja | `main_preview.dart`, `lib/previews/` y `tool/` se compilan/versionan junto con la app. | Estructura del repositorio. | Peso y superficie innecesarios en el binario. | Excluir del *build* de producción o mover a un paquete de desarrollo. |
| **H-12** | Baja | 129 usos de `print` y 87 identificadores locales con guion bajo. | `flutter analyze`. | Ruido y malas prácticas; los `print` no pasan por el logger. | Reemplazar por `AppLogger`/`debugPrint` condicionado y limpiar identificadores. |
| **H-13** | Baja | El módulo SINB está declarado en la UI pero sin implementación funcional. | `modules.dart`, `sinb_screen.dart`. | Expectativa incumplida si se muestra a usuarios. | Ocultarlo tras una bandera de funcionalidad o retirarlo hasta su implementación. |
| **H-14** | Baja | El nombre del paquete (`rea`), el título Android (`EDAN`) y los artefactos (`v1.0.1`) no coinciden con la marca `SINAGER-SAT` ni con la versión `1.2.0+21`. | `pubspec.yaml`, `AndroidManifest.xml`, `dist/`. | Confusión en soporte, instalación y auditoría de versiones. | Unificar nomenclatura y derivar el nombre del artefacto de la versión de `pubspec.yaml`. |
| **H-15** | Baja | El esquema EDAN conserva tablas legacy (`edans_offline`, `localidades_offline`) y duplica estructuras de fotos (`foto_pendiente`, `foto_pendiente_v2`). | `database_helper.dart`. | Complejidad y riesgo de escribir en la tabla equivocada. | Documentar el ciclo de vida y planificar la eliminación en una migración mayor. |

### 18.1 Fortalezas identificadas

- **Offline-first real**, probado en campo: el guardado nunca depende de la red.
- **Identidad por UUID** y sincronización incremental por sección, con *watermark* por dispositivo.
- **Aislamiento estricto por entorno**, incluida la limpieza al cambiar entre Pruebas y Oficial.
- **Control de acceso centralizado** en `AppRoles`, sin literales dispersos.
- **Registro en el dispositivo** con retención acotada y visor para soporte.
- **Documentación interna abundante** (`docs/` con 28 documentos Markdown en la raíz, 35 en total, y 5 diagramas de flujo).
- **Suite de pruebas amplia** para un proyecto de este tamaño.

---

## 19. Recomendaciones y hoja de ruta

### 19.1 Prioridad inmediata (0–30 días)

1. **Cerrar la entrega Windows:** recompilar, regenerar el instalador y validar el fix de RIDA en la máquina afectada (H-03).
2. **Sanear el repositorio:** eliminar archivos residuales, rotar tokens y actualizar `.gitignore` (H-02).
3. **Asegurar la firma Android:** crear el keystore institucional, custodiar `key.properties` y hacer que el build release falle sin firma (H-01).
4. **Repetir la suite completa** en el commit de entrega y registrar el resultado real (H-09).

### 19.2 Prioridad alta (30–90 días)

5. **CI completo:** análisis estático, pruebas, APK/AAB y Windows en Codemagic u otro servicio, con artefactos versionados (H-04).
6. **Externalizar secretos de IA** detrás de un proxy institucional (H-05).
7. **Estabilizar el puente RAG** en un dominio propio con TLS y autenticación (H-08).
8. **Definir la estrategia iOS:** cuenta Apple, *bundle ID*, perfiles y TestFlight (H-10).

### 19.3 Prioridad media (90–180 días)

9. **Migración a `material_ui`** y limpieza de advertencias, fijando la versión de Flutter en CI (H-07).
10. **Revisar el modelo de sesión:** evaluar *refresh tokens* frente a la contraseña almacenada (H-06).
11. **Unificar nomenclatura y versionado** de artefactos (H-14).
12. **Plan de retiro de tablas legacy** con migración documentada (H-15).

### 19.4 Prioridad baja (mantenimiento continuo)

13. Reemplazar `print` por el logger y limpiar identificadores (H-12).
14. Excluir `previews/` y `tool/` del binario de producción (H-11).
15. Decidir el destino de SINB: bandera de funcionalidad o retiro (H-13).
16. Incorporar auditoría de dependencias y política de actualización.

### 19.5 Indicadores sugeridos para el informe de seguimiento

| Indicador | Meta propuesta |
|---|---|
| Build release Android con firma institucional | 100 % de las entregas |
| Advertencias de análisis estático | Reducción ≥ 80 % |
| Pruebas en verde | 100 % (o *skips* justificados) |
| Cobertura de pruebas | ≥ 60 % en servicios y sync |
| Tiempo de sincronización EDAN | **[PENDIENTE]** de medición en campo |
| Incidentes por versión desactualizada | 0 |

---

## 20. Anexos

### Anexo A. Glosario

| Término | Definición |
|---|---|
| **EDAN** | Evaluación de Daños y Análisis de Necesidades. |
| **RIDA** | Registro Integral de Damnificados y Afectados. |
| **UGR** | Unidad de Gestión de Recurso (rol 6). |
| **RESP** | Responsable Local (rol 7). |
| **SINAGER-SAT** | Sistema Nacional de Gestión de Riesgos y Atención de Emergencias. |
| **Watermark** | Marca de agua temporal que indica hasta dónde se sincronizó un dispositivo. |
| **Tombstone** | Registro de borrado lógico que debe propagarse a otros nodos. |
| **Pull / Push / Ack** | Descargar cambios / subir cambios / confirmar aplicación. |
| **Offline-first** | Diseño en el que la operación principal ocurre sin red y la red es una mejora. |
| **UUID** | Identificador único universal generado en el cliente. |
| **RAG** | Generación aumentada por recuperación documental. |

### Anexo B. Documentación interna relacionada

| Documento | Contenido |
|---|---|
| `docs/README.md` | Visión funcional histórica del proyecto. |
| `docs/DESCRIPCION_PROYECTO.md` | Descripción general. |
| `docs/MAPA_APIS_WEB_EDAN.md` | Mapa pantalla → API para roles 6 y 7. |
| `docs/EDAN_BD.md` | Modelo de datos EDAN. |
| `docs/DOCUMENTO_V2_SYNC.md` | Contrato y operación del sync v2. |
| `docs/SINCRONIZACION (4).md` | Estrategia de sincronización. |
| `docs/SINCRONIZACION_SECCIONES_FOTOS (1).md` | Sync por secciones y fotos. |
| `docs/SINCRONIZACION_FOTOS_EJEMPLOS.md` | Ejemplos de fotos. |
| `docs/ROLE_6_UGR.md` / `docs/ROLE_7_RESP.md` | Guías por rol. |
| `docs/GUIA_UGR.md` / `docs/GUIA_RESP.md` / `docs/Guia_EDAN.md` | Guías operativas. |
| `docs/MAPEO_FORMULARIO_EDAN.md` | Mapeo del formulario. |
| `docs/FLUJO_EDAN_UGR.md` | Flujo EDAN/UGR. |
| `docs/diagramas/01…05` | Diagramas de sesión, guardado, wizard y flags. |
| `docs/puente.md`, `docs/PUENTE/` | Contrato del puente de IA y esquemas JSON. |
| `docs/GUIA_FIRMA_DIGITAL.md` | Firma digital. |
| `docs/PUBLICAR_PLAY_STORE.md` | Publicación Android. |
| `FLUJO_PANTALLAS_POST_AUTH.md` | Flujo de pantallas posterior al login. |
| `INFRAESTRUCTURA_MOVIL.md` | Infraestructura móvil (con datos **[PENDIENTE]**). |
| `INVENTARIO_ACTIVOS_TI_INSTITUCIONAL.md` | Inventario de activos (con datos **[PENDIENTE]**). |

### Anexo C. Evidencia de versión

| Commit | Descripción |
|---|---|
| `fd08a2f` | Corrección de *overflow* de chips y aviso de `ListTile` en página 01 del wizard EDAN. |
| `2b35713` | Proyecto iOS listo para compilar en macOS/Xcode. |
| `e2194da` | RIDA no rebota al selector al entrar con sesión activa. |
| `5cd76b4` | Íconos de *launcher* desde el logo oficial y ajuste de build Android. |
| `9e42162` | GPS automático en Windows. |
| `7a3193c` | Logo oficial SINAGER y entornos Pruebas/Oficial con limpieza obligatoria. |
| `cb9554c` | Ventana estándar de escritorio. |
| `312ff75` | Botones para volver atrás en la app de escritorio. |

### Anexo D. Datos pendientes de completar

| Dato | Estado |
|---|---|
| Nombre del consultor y de la institución | **[PENDIENTE]** |
| Motor, topología y respaldos de la base central | **[PENDIENTE]** |
| Especificaciones de servidores y balanceadores | **[PENDIENTE]** |
| Certificados TLS y dominio definitivo del puente RAG | **[PENDIENTE]** |
| Cuenta Apple, *bundle ID* y perfiles de firma | **[PENDIENTE]** |
| Keystore Android y custodio de `key.properties` | **[PENDIENTE]** |
| Métricas de uso en campo y tiempos de sincronización | **[PENDIENTE]** |
| Reporte de cobertura de pruebas | **[PENDIENTE]** |

---

*Fin del documento.*
