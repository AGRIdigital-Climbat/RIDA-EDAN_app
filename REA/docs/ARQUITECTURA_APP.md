# Arquitectura de la app SINAGER-SAT (EDAN / RIDA)

## 1. Visión general

- **Producto:** `APLICACION MOVIL` (*SINAGER-SAT), aplicación Flutter multiplataforma.
- **Versión actual:** `1.2.3+24` (`SINAGER-SAT/pubspec.yaml`).
- **Objetivo:** registro y gestión operativa de eventos/daños (EDAN) y registro de información de daños por familia (RIDA), con operación en campo **offline-first** y sincronización con servidor cuando hay conectividad.
- **Plataformas:** Android, iOS (mínimo iOS 15.0), Windows y Linux. Base Flutter (Dart `^3.12.2`).

## 2. Estructura del repositorio

```text
AppEDAN-RIDA...
├── EDAN-RIDA/                  # App Flutter principal
│   ├── lib/
│   │   ├── config/       # Configuración global (tema, API, etc.)
│   │   ├── models/       # Modelos EDAN/app
│   │   ├── providers/    # Estado global EDAN/app (Provider / ChangeNotifier)
│   │   ├── screens/      # Pantallas EDAN/app
│   │   ├── services/     # Servicios EDAN/app (API, DB, sync, auth, logs, IA)
│   │   ├── widgets/      # UI reutilizable
│   │   ├── previews/     # Previews de UI
│   │   └── rida/         # Módulo RIDA integrado
│   │       ├── config/   # Endpoints/config RIDA
│   │       ├── models/   # Modelos RIDA (catálogos, evento, familia, etc.)
│   │       ├── providers/# Estado RIDA
│   │       ├── screens/  # Pantallas RIDA
│   │       ├── services/ # API/DB/sync/conectividad RIDA
│   │       ├── utils/    # Validaciones y utilidades
│   │       └── widgets/  # Componentes UI RIDA
│   ├── android/ ios/ windows/ linux/ web/
│   ├── docs/             # Documentación funcional/técnica
│   └── pubspec.yaml
├── diagnostico/          # Material de diagnóstico/soporte
└── EDAN-Tutor/           # Material/tutor EDAN
```

## 3. Arquitectura por capas

La app usa una arquitectura **por capas + modular**, con estado manejado con `provider`.

```text
UI (Screens / Widgets)
   ↓ consume
State (Providers / ChangeNotifier)
   ↓ usa
Domain/Data Services (API services, sync managers, DB helpers)
   ↓
Fuentes de datos
  ├── API REST (servidor pruebas / oficial)
  ├── SQLite local (offline)
  └── Almacenamiento local seguro / preferencias (sesión, configuración)
```

### 3.1 Presentación (UI)
- `lib/screens/*`: flujo principal (splash, login/selección, pantallas por rol EDAN).
- `lib/rida/screens/*`: flujo RIDA (descarga, shell con tabs, habilitados, por habilitar, empadronamiento, familia, integrante, necesidades, búsqueda, perfil).
- `lib/widgets/*` y `lib/rida/widgets/*`: componentes reutilizables.

### 3.2 Estado (Providers)
- **App/EDAN:** `AuthProvider`, `ReporteProvider`, `ConnectivityProvider`.
- **RIDA (singletons expuestos en `main.dart`):** `RidaAuthProvider`, `RidaConnectivityProvider`, `RidaSyncProvider`, `RidaProvider`, `EmpadronamientoProvider`.
  - Se exponen a nivel raíz porque hojas/rutas RIDA se abren sobre el `Navigator` raíz.
- **`ShellProvider` (RIDA):** local a la entrada RIDA (por sesión/pantalla).

### 3.3 Servicios / datos
- **API:** clientes HTTP (`http`) para EDAN y RIDA (`lib/services/*`, `lib/rida/services/api_service.dart`).
- **Persistencia local:** `sqflite` (móvil) / `sqflite_common_ffi` (desktop).
- **Sesión:** `flutter_secure_storage` + `shared_preferences`.
- **Conectividad:** `connectivity_plus` + verificación real de red; estado publicado a UI.
- **Sincronización:** motor/gestor de sync (EDAN) y `RidaSyncManager` + cola (RIDA).
- **Soporte:** logging (`AppLogger` / `DebugLog`), asistente IA, ubicación/mapas, cámara/archivos.

## 4. Módulos funcionales

### 4.1 Núcleo EDAN (app)
- Autenticación compartida de la app.
- Gestión de reportes/formularios EDAN (borradores, envío, sincronización).
- Catálogos y datos operativos.
- Funciones de campo: GPS, fotos, mapas, adjuntos, asistente IA.

### 4.2 Módulo RIDA (`lib/rida`)
Integrado en la misma app (misma sesión/servidor), con estructura interna propia:

- **config:** endpoints RIDA (`/rida/...`).
- **models:** catálogos, eventos, formularios, familias, integrantes, necesidades, registros.
- **services:** API, DB local RIDA, sync manager, conectividad, servicio RIDA.
- **providers:** sesión RIDA, listado/eventos, empadronamiento, sync, conectividad.
- **screens:** descarga inicial, shell/tabs, habilitados, por habilitar, empadronamiento, familia, integrante, necesidades, buscar, perfil.
- **utils/widgets:** validaciones, textos, componentes UI.

## 5. Flujo de arranque

1. `main.dart` inicializa binding, SQLite FFI (desktop), logger, asistente IA y manejo global de errores.
2. Inicializa conectividad (servicio + provider).
3. Construye `MultiProvider` con providers de app y singletons RIDA.
4. `runApp(MyApp)` → `SplashScreen`.
5. Al entrar a RIDA (`RidaEntry`): prepara sesión RIDA, inicializa conectividad/sync/auth RIDA y dispara descarga/carga de datos locales.

## 6. Modelo de datos y offline-first (RIDA)

- **DB local RIDA:** SQLite (`rida.db`) con tablas de catálogos, eventos/EDAN aprobados, formularios/localidades, familias, integrantes, ubicaciones, necesidades y metadatos.
- **Identidad offline:** claves `*_off` (UUID/local) para registros creados en dispositivo; el servidor asigna `id_servidor`.
- **Cola de sincronización:** tabla `sync_operacion` (operación, payload, estado, intentos, error).
- **Lectura:** la UI lee principalmente de caché local; se refresca desde red cuando hay conexión.

## 7. Sincronización

### 7.1 RIDA (actual)
- **Automática:** al guardar (debounce ~5 s para agrupar), al recuperar conexión, al volver a primer plano y al reingresar con sesión válida.
- **Manual:** botón de sincronizar en Perfil (respaldo).
- **Condición:** solo se habilita con sesión RIDA autenticada.
- **Envío:** lotes a endpoints de sync (`/empadronamiento/sync`, `/necesidades/sync`); aplica IDs/estado devueltos y limpia operaciones sincronizadas.
- **Tolerancia offline:** si no hay red, queda en cola local y se reintenta luego.

### 7.2 EDAN
- Mantiene su propio flujo de sincronización/pendientes (servicios y stores V2), integrado con el estado de conectividad de la app.

## 8. Integración con backend

- **Entornos conmutables:** Pruebas / Oficial.
  - Pruebas: `https://api.climbat.net/api/v2`
  - Oficial: `https://sinagersat.defensacivil.gob.bo/api/v2`
- **Misma UI para ambos entornos**; cambia la base URL.
- **RIDA endpoints** bajo `/api/v2/rida/...` (eventos, empadronamiento, catálogos, necesidades, sync).
- **Auth:** JWT Bearer compartido con la app.
- **Catálogos RIDA consumidos:** parentesco, tipo de discapacidad, tipo de albergue, tipo de documento de identidad, estado formulario/evento, categorías/artículos de ayuda (según disponibilidad).

## 9. Seguridad y permisos

- Sesión y credenciales en almacenamiento seguro (`flutter_secure_storage`).
- Token JWT en cabecera `Authorization`.
- Alcance geográfico/rol aplicado por backend (y enviado por la app cuando corresponde).
- Manejo de sesión expirada y limpieza de estado local al cerrar sesión.

## 10. Observabilidad y robustez

- Captura global de errores (`FlutterError`, `PlatformDispatcher`).
- Log local de depuración + registro de app (APIs/SQL/acciones/errores) con retención.
- Conectividad con comprobación real (no solo tipo de interfaz).
- Estrategia offline-first para evitar pérdida de captura en campo.

## 11. Despliegue / build

- **Android:** APK (debug/release), firmado release; min/target según config Android.
- **iOS:** IPA/TestFlight/App Store; **mínimo iOS 15.0** (`ios/Podfile`, `IPHONEOS_DEPLOYMENT_TARGET=15.0`).
- **Desktop:** Windows/Linux con SQLite FFI.
- **Configuración sensible:** por `--dart-define` (p. ej. claves IA).

## 12. Dependencias clave

- **Estado:** `provider`
- **Red:** `http`, `connectivity_plus`
- **Persistencia:** `sqflite`, `sqflite_common_ffi`, `shared_preferences`, `flutter_secure_storage`, `path_provider`
- **Ubicación/mapas:** `geolocator`, `geocoding`, `flutter_map`, `latlong2`
- **Medios/archivos:** `image_picker`, `flutter_image_compress`, `file_picker`, `open_filex`
- **Utilitarios:** `intl`, `uuid`, `crypto`, `permission_handler`, `url_launcher`
- **UI:** `google_fonts`, `flutter_svg`, `shimmer`, `flutter_staggered_animations`
- **IA (opcional/configurable):** `cactus`

---

> Documento de arquitectura de alto nivel (visión pragmática por capas/módulos). Para el detalle del cambio de catálogo de tipo de documento ver `REA/docs/CAMBIO_TIPO_DOCUMENTO_IDENTIDAD_WEB.md`.
