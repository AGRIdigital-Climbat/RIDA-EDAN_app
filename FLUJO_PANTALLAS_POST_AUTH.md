# Flujo detallado de pantallas — AppREA (EDAN + RIDA)

> Versión detallada. Fuente: `AppREA-feat-ajustes-finales-2026-11-15`.
> Alcance: todo lo que ocurre **después** de autenticarse (o al reabrir la app con sesión activa), incluyendo pantallas, estados, servicios y sincronización.
>
> **Estado de implementación (selector):** `SistemaSelectorScreen` se muestra **antes del login**. **EDAN (principal)** usa `https://sinagersat.defensacivil.gob.bo/api/v2`. **EDAN PRUEBAS** usa `https://api.climbat.net/api/v2`. **RIDA** integrado con el mismo login y la URL principal; disponible solo para rol 6 (UGR Municipio).

---

## 0. Glosario rápido

| Término | Significado |
|---|---|
| Rol 6 | UGR Municipio (Unidad de Gestión de Recurso) |
| Rol 7 | RESP (Responsable Local) |
| V2 | Motor de sincronización V2 (`EdanSyncEngineV2`) |
| Legacy | Servicio antiguo `EdanSyncService` (histórico del municipio) |
| Store V2 | `EdanStoreV2` (SQLite `formularios`, `filas_seccion`, `fotografias`) |
| Watermark | Marcador incremental para pull (`ultima_sync`) |

---

## 1. Arranque de la aplicación

**Archivo:** `lib/main.dart`

1. `runZonedGuarded` inicializa:
   - `WidgetsFlutterBinding.ensureInitialized()`.
   - SQLite FFI en Windows/Linux.
   - `DebugLog` y `AppLogger` (registro 24 h).
   - `AsistenteIAService.init()`.
   - `ConnectivityService().initialize()` (primer chequeo de red, idempotente).
   - `ConnectivityProvider.initialize()`.
2. `runApp(MultiProvider(...))` con:
   - `AuthProvider`
   - `ReporteProvider`
   - `ConnectivityProvider` (value)
3. `MaterialApp` con `home: SplashScreen()`, locale `es_BO`.

**Archivo:** `lib/screens/splash_screen.dart`

- Animación de entrada (2 s).
- `_initializeApp()`:
  1. Lee `SistemaPreference` (último sistema usado).
  2. `authProvider.initialize()` → `AuthService.initialize()` (restaura token/datos desde `FlutterSecureStorage`, respetando el entorno guardado).
  3. Si el último sistema pertenece a otro entorno, `configurarEntorno()` carga la sesión de ese entorno.
  4. Si hay sesión → `pushReplacement` directo al sistema (EDAN/RIDA). Si no → `SistemaSelectorScreen`.
  5. `await Future.delayed(800 ms)`.

> **Auto-login:** al reabrir la app con una sesión guardada se entra directo al último sistema usado, sin pasar por el selector. Si no hay sesión, se muestra el selector y al elegir un sistema se abre el `LoginScreen` correspondiente. La sesión se conserva por entorno: EDAN/RIDA usan la sesión principal y EDAN PRUEBAS la de pruebas.

---

## 2. Servicio de autenticación (`AuthService`)

**Archivo:** `lib/services/auth_service.dart`

- Singleton. Token + datos en `FlutterSecureStorage`; flags en `SharedPreferences`.
- `TokenResponse` contiene: `accessToken`, `userId`, `usuario`, `nombre`, `idRol`, `rol`, `cargo`, `celular`, `carnet`, `comunidad`, `correo`, `activo`, `permisos` (Map o String), scope geo (`idDepartamento`, `idProvincia`, `idMunicipio` y nombres).
- `initialize()`: restaura sesión; valida rol con `AppRoles.puedeIngresar`.
- `login(usuario, contrasena)`: POST `/auth/login`; valida token y rol.
- `logout()`: limpia storage y estado.
- `puedeEmpadronar` = permiso CREATE en RIDA.
- `ultimoErrorRolNoPermitido` para distinguir "credenciales incorrectas" de "rol sin acceso".

**Roles permitidos en app:** `{6, 7}` (`AppRoles.permitidosEnApp`).

---

## 3. `AuthProvider` — estados y permisos

**Archivo:** `lib/providers/auth_provider.dart`

- `isLoading`, `error`, `isAuthenticated`, `userName`, `userId`, `idRol`, `rolName`.
- Permisos por módulo:
  - `canAccessPreEdan` → permiso `REA`.
  - `canAccessEdan` → permiso `EDAN`.
  - `canAccessRida` → permiso `RIDA` o `full_access`.
  - `canAccessSinb` → permiso `SIN-B` o `full_access`.

### 3.1 `initialize()`
1. `AuthService.initialize()`.
2. Si autenticado → `unawaited(_dispararCargaEdansMunicipio())`.
3. `notifyListeners()`.

### 3.2 `login()`
1. `AuthService.login()`.
2. Si éxito → `unawaited(_dispararCargaEdansMunicipio())`.
3. Si falla → `_error` = mensaje de error (credenciales o rol no permitido).

### 3.3 `register()` (solo rol 7 en app)
1. `AuthService.register(...)`.
2. Si éxito:
   - **No descarga** reportes (arranque limpio).
   - Marca `first_sync_done_<userId>` en `SharedPreferences` para que no se dispare descarga en el primer inicio posterior.
3. Si falla → error.

---

## 4. Carga de datos post-autenticación (`_dispararCargaEdansMunicipio`)

**Archivo:** `lib/providers/auth_provider.dart` (líneas 146-185)

### Rol 6 (UGR Municipio)
```
1. Obtener idMunicipio del token.
2. EdanSyncService.recargarEdansMunicipio(idMunicipio, usuarioId)
   → descarga histórico de EDANs del municipio (legacy, vía /formularios).
3. _recuperarReportesPropiosV2() (fire-and-forget)
   → pull V2 de formularios/secciones/fotos propios (cubre "perdió el celular").
```

### Rol 7 (RESP)
```
1. _recuperarReportesPropiosV2() (await)
   → pull incremental (watermark) de sus reportes propios.
2. Si éxito → _marcarSyncInicialHecha(userId) (solo indicador).
```

### `_recuperarReportesPropiosV2()` (líneas 196-229)
1. Si ya hay sync en curso → retorna `true`.
2. Marca `sincronizandoNotifier = true`.
3. Crea carpeta `report_photos/` (documentos app).
4. Ejecuta `EdanSyncEngineV2.sincronizar()` (pull + descarga de bytes de fotos).
5. `ok = resumen.exito`.
6. `store.ultimoErrorPrimeraDescarga = ok ? null : error`.
7. `finally`: `sincronizandoNotifier = false`, `refrescarPendientes()`, `primeraDescarga.value++`.
8. Retorna `ok`.

> **Fire-and-forget en rol 6:** no bloquea el login; la UI se refresca cuando termina vía `primeraDescarga` listener (RESP) o manualmente.

---

## 5. Routing por rol

**Archivo:** `lib/config/role_router.dart`

```dart
Widget homeForRole(AuthProvider auth) {
  switch (auth.idRol) {
    case 6: return const UgrScreen();
    case 7: return const RespScreen();
    default: return const HomeWithDrawer();
  }
}
```

---

## 5.1 Pantalla de selección de sistema (pre-login)

**Objetivo:** elegir el sistema antes de autenticarse:
- **EDAN** → login principal; tras autenticarse muestra `UgrScreen` (rol 6) o `RespScreen` (rol 7).
- **RIDA** → login compartido; tras autenticarse muestra el módulo RIDA (solo rol 6).
- **EDAN PRUEBAS** → login contra `https://api.climbat.net/api/v2`.

### Comportamiento
1. Si hay sesión, `SplashScreen` restaura el último sistema y entra directo; si no, muestra `SistemaSelectorScreen`.
2. Antes del login no se conoce el rol, por lo que se muestran EDAN, RIDA y EDAN PRUEBAS.
3. Al elegir un sistema se abre `LoginScreen(sistema: ...)`, que:
   - Configura el entorno (principal o pruebas).
   - Si hay sesión/credenciales guardadas para ese entorno, entra directo.
   - Si no, muestra el formulario de login.
4. El login es el mismo para los tres sistemas (misma cuenta/token); solo cambia el servidor.
5. Tras login exitoso se guarda el último sistema y se limpia la pila de navegación (`pushAndRemoveUntil`), por lo que **Atrás no vuelve al selector**.
6. Con sesión activa, el selector solo muestra RIDA para rol 6 (UGR Municipio) y etiqueta EDAN como `EDAN LOCALIDAD` para rol 7.
7. Si un usuario sin acceso elige RIDA antes de iniciar sesión, tras el login se le avisa y se le lleva a EDAN LOCALIDAD.

### Sesiones persistentes
- `SistemaPreference` guarda el último sistema (`ultimo_sistema_app`).
- `AuthService` respeta `selected_env_pruebas` al arrancar (ya no fuerza el entorno principal).
- No hay migración cruzada de sesión prueba → principal: cada entorno conserva la suya.
- Cerrar sesión limpia solo la sesión del entorno activo; las demás se conservan.

### Validaciones
- RIDA: solo rol 6 (UGR Municipio); el permiso se valida después del login y también en el selector con sesión activa.
- EDAN PRUEBAS: entorno aislado (`api.climbat.net`), con BD y sesión separadas de producción.
- Cierre de sesión (EDAN, RIDA y perfil): vuelve a `SistemaSelectorScreen`.

### Archivos (estado)
- [x] `lib/config/app_sistemas.dart`: enum `SistemaApp` (EDAN/RIDA/EDAN PRUEBAS).
- [x] `lib/services/sistema_preference.dart`: guarda/lee el último sistema.
- [x] `lib/screens/sistema_selector_screen.dart`: selector pre-login.
- [x] `lib/screens/splash_screen.dart`: restaura el último sistema/sesión o muestra el selector.
- [x] `lib/screens/login_screen.dart`: recibe el sistema elegido y abre EDAN/RIDA tras autenticar.
- [x] `lib/screens/register_screen.dart`: tras registro vuelve al selector (ya autenticado).
- [x] `lib/rida/rida_entry.dart`: sesión expirada → selector.
- [x] `lib/services/auth_service.dart`: respeta `selected_env_pruebas` y conserva la sesión de cada entorno.
- [x] EDAN y RIDA usan `https://sinagersat.defensacivil.gob.bo/api/v2`.
- [x] EDAN PRUEBAS usa `https://api.climbat.net/api/v2`.
- [x] BD local separada por entorno: `rea_database_principal.db` (principal), `rea_database.db` (pruebas) y RIDA en `rida.db`.

## 6. Pantalla UGR (Rol 6)

**Archivo:** `lib/screens/role_screens/ugr_screen.dart`

### 6.1 Estado
- `_selectedIndex` (0-4).
- `_isProfileEditing`, `_wasOnline`, `_sincronizandoAuto`.
- `_autoSyncTimer` (debounce 3 s).
- `_descargaMapaMunicipio` (guard de descarga única).
- Keys: `_edanTabKey`, `_perfilTabKey`, `_localidadesTabKey`, `_mapaTabKey`.

### 6.2 `initState`
1. `WidgetsBinding.instance.addObserver(this)` (lifecycle).
2. `addPostFrameCallback`:
   - Lee `ConnectivityProvider`.
   - `_wasOnline = chequeoCompletado && isConnected`.
   - `connectivity.addListener(_onConnectivityChanged)`.
   - `EdanStoreV2.refrescarPendientes()`.
   - `EdanStoreV2.pendientesNotifier.addListener(_onPendientesChanged)`.
   - `ReporteProvider.initializeUgr()`.

### 6.3 `didChangeAppLifecycleState(resumed)`
- `EdanStoreV2.refrescarPendientes()`.
- `unawaited(_sincronizarSiHayPendientes())`.

### 6.4 Conectividad (`_onConnectivityChanged`)
- Lee `isConnected`.
- Si `volvio = online && !_wasOnline` → auto-sync.
- Siempre `refrescarPendientes()`.

### 6.5 Auto-sync (`_sincronizarSiHayPendientes`)
- Guard `_sincronizandoAuto`.
- Si hay sync en curso → retorna.
- Si `pendientes <= 0` → retorna.
- Llama `_sincronizar(auto: true)`.

### 6.6 Debounce de pendientes (`_onPendientesChanged`)
- Si `pendientes <= 0` → cancela timer.
- Si `pendientes > 0` → programa timer 3 s → auto-sync.

### 6.7 Tabs (IndexedStack)
| Índice | Tab | Widget |
|---|---|---|
| 0 | Localidades | `UgrLocalidadesTab` |
| 1 | EDAN | `UgrEdanTab` |
| 2 | Mapa | `RespMapaTab` |
| 3 | Guía | `UgrGuiaTab` |
| 4 | Perfil | `PerfilTab` |

### 6.8 Mapa — descarga de municipio (`_refrescarMapaMunicipio`)
- Guard `_descargaMapaMunicipio`.
- Si no hay red → retorna (offline-first: usa SQLite local).
- Si hay red → `EdanSyncEngineV2.descargarMunicipio(idMunicipio)` (paginado, incremental).
- Si `descargados > 0` → refresca mapa.

### 6.9 Sync manual (`_sincronizar`)
1. Chequeo real de red (`ConnectivityService.checkNow()`).
2. Si offline → retorna (no error; chip informa).
3. Marca `sincronizandoNotifier = true`.
4. Crea carpeta `report_photos/`.
5. Ejecuta `EdanSyncEngineV2.sincronizar()`.
6. `finally`: `sincronizandoNotifier = false`.
7. Refresca tabs (localidades, EDAN, mapa) y pendientes.
8. Auto-sync silencioso si no hubo cambios.
9. Muestra SnackBar con resumen (enviados/errores/fotos) salvo "Sin conexión".

### 6.10 FAB contextual (`_buildTabFab`)
- Tab 0 (Localidades): FAB "Crear EDAN localidad" + "Consolidar" (si visible). Se ocultan en vista Galería o modo consolidación.
- Tabs 1-4: FAB del asistente IA (siempre).

---

## 7. Pantalla RESP (Rol 7)

**Archivo:** `lib/screens/role_screens/resp_screen.dart`

### 7.1 Estado
- `_selectedIndex` (0-4).
- `_wasOnline`, `_sincronizandoAuto`, `_autoSyncPausado`, `_autoSyncTimer`.
- Keys: `_dashboardTabKey`, `_galeriaTabKey`, `_mapaTabKey`.

### 7.2 `initState`
1. `addObserver(this)`.
2. `addPostFrameCallback`:
   - Lee `ConnectivityProvider`, `_wasOnline`.
   - `connectivity.addListener(_onConnectivityChanged)`.
   - `_refrescarContadores()`.
   - `EdanStoreV2.pendientesNotifier.addListener(_onPendientesChanged)`.
   - `EdanStoreV2.formularioAbiertoNotifier.addListener(_onFormularioAbiertoChanged)`.
   - `_autoSyncPausado = formularioAbiertoNotifier.value`.
   - `ReporteProvider.initializeResp()`.
   - `unawaited(EdanStoreV2.migrarLegadoV1())`.
   - `unawaited(EdanStoreV2.repararGruposLegacy())`.
   - `EdanStoreV2.primeraDescarga.addListener(_onPrimeraDescarga)`.

### 7.3 `didChangeAppLifecycleState(resumed)`
- `_refrescarContadores()`.
- `unawaited(_sincronizarSiHayPendientes())`.

### 7.4 Conectividad (`_onConnectivityChanged`)
- Igual que UGR: si volvió online → auto-sync; siempre refresca pendientes.

### 7.5 Auto-sync pausado por formulario abierto
- `_onFormularioAbiertoChanged`: si un wizard está abierto, `_autoSyncPausado = true` (evita sync mientras se edita).
- Al cerrar el formulario, se reanuda.

### 7.6 Migración legacy (una vez)
- `migrarLegadoV1()`: convierte borradores legacy sin contraparte a `formularios` (V2).
- `repararGruposLegacy()`: backfill de grupos para filas legacy.

### 7.7 Descarga inicial (login en equipo nuevo)
- `primeraDescarga` listener → refresca pestañas cuando termina la descarga en segundo plano (para que la lista no quede vacía).

### 7.8 Tabs
| Índice | Tab | Widget |
|---|---|---|
| 0 | Dashboard | `RespDashboardTab` |
| 1 | Galería | `RespGaleriaTab` |
| 2 | Mapa | `RespMapaTab` |
| 3 | Guía | `RespGuiaTab` |
| 4 | Perfil | `PerfilTab` |

### 7.9 Sync manual
- Igual que UGR (§6.9), con la diferencia de que RESP también muestra contadores en Dashboard.

---

## 8. ReporteProvider — inicialización por rol

**Archivo:** `lib/providers/reporte_provider.dart` (referenciado)

- `initializeUgr()`: descarga/actualiza datos para UGR (histórico del municipio).
- `initializeResp()`: descarga/actualiza datos para RESP.
- Ambos muestran overlay de descarga (`isInitializing`, `downloadPhase`) hasta terminar.

---

## 9. Conectividad (detalle)

**Archivos:** `lib/services/connectivity_service.dart`, `lib/providers/connectivity_provider.dart`

- `ConnectivityService` singleton:
  - `initialize()` (idempotente, primer chequeo).
  - `isConnected`, `chequeoCompletado`.
  - `checkNow()` → chequeo real (usado antes de sync).
  - `cambios` stream.
  - `reportarErrorDeRed()` / `reportarExito()` (histeresis).
- `ConnectivityProvider` envuelve y notifica a la UI.

**Histeresis:** el estado cacheado puede tener hasta 45 s de retraso; por eso antes de sync se llama `checkNow()`.

---

## 10. Auto-sync — reglas

1. **Nunca automático en RIDA** (sync manual); en EDAN sí automático.
2. Auto-sync se dispara cuando:
   - Conectividad pasa de offline → online.
   - App pasa a `resumed` y hay pendientes.
   - Hay pendientes y timer de debounce (3 s) se dispara.
3. **Pausado** si un formulario (wizard) está abierto (RESP).
4. **Guard** `_sincronizandoAuto` evita apilar llamadas.
5. Si no hay red → no se intenta (evita errores).

---

## 11. Sincronización manual y reintentos

- Botón en AppBar (rol 6/7) y Dashboard (RESP).
- Proceso (§6.9 / §7.9):
  1. Chequeo real de red.
  2. Si offline → retorna sin error.
  3. Marca `sincronizandoNotifier = true`.
  4. Crea carpeta `report_photos/`.
  5. Ejecuta `EdanSyncEngineV2.sincronizar()`.
  6. Refresca tabs y pendientes.
  7. Muestra SnackBar con resumen.
- **Reintentos:** hasta 3 automáticos; luego queda para reintento manual.
- **Conflictos puntuales** por ítem no tumban la corrida completa.

---

## 12. Migración legacy (solo RESP)

**Archivo:** `lib/screens/role_screens/resp_screen.dart` (initState)

1. `EdanStoreV2.migrarLegadoV1()`:
   - Convierte borradores legacy sin contraparte a `formularios` (V2).
   - Idempotente.
2. `EdanStoreV2.repararGruposLegacy()`:
   - Backfill de grupos para filas legacy sin info de grupos.
   - Idempotente.

> Razón: el listado V2 ya no re-deriva `grup_*` de filas; los borradores viejos necesitan sus grupos una vez.

---

## 13. Perfil (`PerfilTab`)

**Archivo:** `lib/widgets/perfil_tab.dart`

- Visualización de datos personales.
- Edición de nombre, celular, comunidad, ubicación (cascada Depto → Provincia → Municipio).
- Carnet de identidad visible pero no editable.
- Cierre de sesión con confirmación → `AuthProvider.logout()` → limpia storage → navega explícitamente a `SistemaSelectorScreen`.

---

## 14. Errores y casos borde

| Caso | Comportamiento |
|---|---|
| Rol no permitido (1,2,5,8,9) | `RolNoPermitidoException` → mensaje de acceso denegado en login. |
| Sin red al sync | Retorna sin error; chip muestra "Sin conexión"; reintento automático al volver red. |
| Sync en curso | Guard evita apilar; segundo intento se ignora. |
| Formulario abierto (RESP) | Auto-sync pausado hasta cerrar. |
| Pérdida de celular | Pull V2 recupera reportes propios + fotos en nuevo dispositivo. |
| Token expirado (401) | `ApiService` dispara `onSesionExpirada` → `AuthProvider.sesionExpirada()` → logout. |
| Primera descarga incompleta | `ultimoErrorPrimeraDescarga` se muestra; próximo login reintenta. |

---

## 15. Diagrama de flujo (texto)

```
Abrir app
  │
  ▼
SplashScreen (2s)
  │
  └─ AuthProvider.initialize()
        │
        ▼
SistemaSelectorScreen (pre-login)
  │
  ├─ EDAN → LoginScreen (principal)
  ├─ RIDA → LoginScreen (principal)
  └─ EDAN PRUEBAS → LoginScreen (api.climbat.net)
        │
        └─ login OK (rol 6/7)
              ├─ rol 6: recargarEdansMunicipio + recuperarReportesPropiosV2
              └─ rol 7: recuperarReportesPropiosV2 → marcar first_sync
              └─ pushAndRemoveUntil → sistema elegido
        │
        ├─ EDAN → (según rol) UgrScreen / RespScreen
        │     ├─ rol 6 → UgrScreen (tabs Localidades/EDAN/Mapa/Guía/Perfil)
        │     └─ rol 7 → RespScreen (tabs Dashboard/Galería/Mapa/Guía/Perfil)
        │
        ├─ EDAN PRUEBAS → mismas pantallas contra api.climbat.net
        │
        └─ RIDA → módulo RIDA (solo rol 6; Shell: Inicio/RIDA/Buscar/Perfil)
              │
              └─ Pantalla principal (rol / sistema seleccionado)
                    │
                    ├─ initState: conectividad + store + reporte provider + listeners
                    │
                    ├─ resumed: refrescar pendientes + auto-sync si hay pendientes
                    │
                    ├─ offline→online: auto-sync (si pendientes, no pausado)
                    │
                    ├─ pendientes > 0 (debounce 3s): auto-sync
                    │
                    └─ Sync manual (botón): checkNow → sync → refrescar tabs → SnackBar
```

---

## 16. Archivos clave de referencia

| Archivo | Rol |
|---|---|
| `lib/main.dart` | Bootstrap, providers, splash |
| `lib/screens/splash_screen.dart` | Splash → selector |
| `lib/config/app_sistemas.dart` | Enum de sistemas (EDAN/RIDA) |
| `lib/screens/sistema_selector_screen.dart` | Selector pre-login |
| `lib/screens/login_screen.dart` | Login compartido por sistema |
| `lib/rida/rida_entry.dart` | Entrada al módulo RIDA |
| `lib/config/role_router.dart` | Routing por rol |
| `lib/providers/auth_provider.dart` | Auth, carga post-login |
| `lib/services/auth_service.dart` | Token, storage, login |
| `lib/services/api/edan_api_v2.dart` | API V2 |
| `lib/services/sync/edan_sync_engine_v2.dart` | Motor sync V2 |
| `lib/services/edan/edan_store_v2.dart` | Store SQLite V2 |
| `lib/services/edan_sync_service.dart` | Legacy (histórico municipio) |
| `lib/screens/role_screens/ugr_screen.dart` | UGR (rol 6) |
| `lib/screens/role_screens/resp_screen.dart` | RESP (rol 7) |
| `lib/providers/connectivity_provider.dart` | Conectividad |
| `lib/services/connectivity_service.dart` | Servicio de red |
| `lib/widgets/perfil_tab.dart` | Perfil / logout |

---

## 17. Notas finales

- **Offline-first:** los reportes se guardan en SQLite local y se sincronizan cuando hay red.
- **Conservación:** los reportes se mantienen permanentemente en el dispositivo.
- **Permisos de módulo:** se leen de `permisos` del token (Map o `full_access`).
- **Asistente IA:** FAB disponible en ambas pantallas principales.
- **Debug:** icono de bug visible solo para roles 6/7 (kSyncDebugMode).

---

*Documento generado en modo planificación. Para integrarlo al repositorio (carpeta `docs/`), cambia a un agente con permisos de escritura.*
