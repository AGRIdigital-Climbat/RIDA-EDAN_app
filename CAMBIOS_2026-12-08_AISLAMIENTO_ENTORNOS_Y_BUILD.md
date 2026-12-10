# Cambios 2026-12-08 — Aislamiento de entornos (Pruebas/Oficial), selector con 2 botones y arreglo del build

> **GUÍA PARA LA APP (Flutter) + setup de máquina.** Documenta dos grupos de
> cambios hechos sobre la base `RIDA-EDAN_app @ v1.0.2`:
> 1. **Aislamiento real** entre el entorno **Pruebas/Capacitación**
>    (`api.climbat.net`) y el **OFICIAL** (`sinagersat.defensacivil.gob.bo`).
> 2. **Selector**: muestra **siempre los 2 botones** (EDAN y RIDA) en ambos entornos.
> 3. **Setup de build** que hubo que reparar en esta máquina (JDK, Gradle,
>    caché de pub, `jni`).
>
> Cada sección dice **qué archivo** cambió, **antes → después** y **por qué**,
> para que otra persona pueda reproducirlo.

---

## 0. Concepto de "entorno" (no confundir con "sistema")

- **Sistema** = `EDAN` o `RIDA` (la tarjeta que eliges). Una **misma sesión**
  sirve para ambos sistemas dentro del entorno activo.
- **Entorno** = el servidor al que apunta la app, controlado por el switch
  "Pruebas/Capacitación" del selector. **Cambiar de entorno = otro login, otras
  BDs y otras carpetas** (esto es lo que se reforzó aquí).

---

## 1. Aislamiento de entornos (Pruebas ↔ Oficial)

Antes de estos cambios, EDAN sí estaba aislado (BD, claves de sesión y
SharedPreferences con sufijo `_pruebas`/`_principal`), pero había **fugas**: el
RIDA usaba UNA sola base y UNA sola carpeta de fotos para ambos servidores.

### 1.1 BD del RIDA por entorno
**Archivo:** `lib/rida/services/database_helper.dart`

- **Antes:** una constante fija `dbName = 'rida.db'` → el mismo archivo para
  Pruebas y Oficial.
- **Después:** el nombre depende del entorno activo, igual que EDAN:
  ```dart
  static String nombreDbParaEnv(bool esPruebas) =>
      esPruebas ? 'rida.db' : 'rida_principal.db';   // Pruebas conserva el nombre histórico
  static String nombreArchivoDb() => nombreDbParaEnv(ApiConfig.esPruebas);
  ```
  `_ruta()` ahora usa `nombreArchivoDb()`. Se agregó `resetForEnvChange()` para
  cerrar el handle y que la próxima apertura use el archivo del entorno nuevo.
- **Migración de datos:** Pruebas se queda con `rida.db` (no pierde lo ya
  empadronado). Oficial arranca con su propio `rida_principal.db`.

### 1.2 Cambio de entorno cierra y VERIFICA ambas BDs
**Archivo:** `lib/providers/auth_provider.dart` → `cambiarEntornoActivo()`

- Cierra también la BD del RIDA del entorno saliente:
  ```dart
  await rida_db.RidaDatabaseHelper.instance.resetForEnvChange();
  ```
- Abre y comprueba que **las dos** bases apuntan al archivo del entorno elegido
  (`rea_database[_principal].db` **y** `rida[_principal].db`). Devuelve `true`
  solo si ambas coinciden; lo registra en el log y lo muestra en el SnackBar.

### 1.3 Carpetas de archivos por entorno (fotos, docs, motor IA)
**Archivo nuevo de soporte:** `lib/services/local_paths.dart`

Se centralizó la resolución de rutas locales y cada carpeta de trabajo queda
sub-clasificada por entorno:
```
report_photos/pruebas   |   report_photos/principal     (motor V2)
edan_fotos/pruebas      |   edan_fotos/principal        (canal legacy/respo)
motor_ia/pruebas        |   motor_ia/principal
documentos_edan/pruebas |   documentos_edan/principal
```
- `resolverRutaLocal()` busca primero el entorno activo, luego el otro, luego la
  carpeta legacy (sin subcarpeta) y por último la raíz de Documents. **Las
  rutas absolutas antiguas siguen resolviéndose**, así que fotos ya guardadas no
  se "pierden" (importante en iOS, donde el contenedor cambia en cada update).
- Uso multiplataforma: se arma con `Platform.pathSeparator` (Windows) / `/`
  (Android/iOS) según `dart:io`.

**Call-sites actualizados a `LocalPaths.carpetaFotos()/carpetaEdanFotos()/...`:**
- `lib/services/image_service.dart` (`savePhotoLocally`)
- `lib/providers/auth_provider.dart` (`_recuperarReportesPropiosV2`)
- `lib/screens/role_screens/ugr_screen.dart` y `resp_screen.dart`
- `lib/services/edan/edan_envio_v2.dart`
- `lib/services/edan/edan_sync_respo_service.dart`
- `lib/widgets/edan_galeria_view.dart`
- `lib/screens/role_screens/ugr/ugr_dashboard_tab.dart`
- `lib/screens/role_screens/resp/edan/edan_form_wizard.dart`

### 1.4 "Cerrar sesión" limpia solo el entorno activo (EDAN **y** RIDA)
**Archivos:** `lib/widgets/perfil_tab.dart`, `lib/screens/home_with_drawer.dart`

La sesión es del entorno y sirve para EDAN y RIDA, así que al cerrarla:
- `ImageService().clearAllImages()` → ahora solo borra fotos del entorno ACTIVO
  (`report_photos/<entorno>`). **No toca** las del otro servidor.
- `DatabaseHelper.instance.clearAll()` (BD EDAN del entorno).
- **Nuevo:** `RidaDatabaseHelper.instance.limpiarTodo()` → limpia la BD del RIDA
  de ESE entorno.

### 1.5 Otras claves namespaced por entorno
- `lib/services/motor_ia_service.dart`: `motor_ia/…` por entorno.
- `lib/screens/role_screens/ugr/ugr_guia_tab.dart`: prefs
  `motor_ia_descargados_<entorno>`.
- `lib/screens/role_screens/ugr/ugr_recurso_tab.dart` y
  `ugr/ugr_edan_preview_screen.dart`: docs en `documentos_edan/<entorno>`.
- `lib/services/ai/asistente_ia_service.dart`: clave RAG por entorno
  (`rag_api_key_pruebas` / `rag_api_key_principal`), con migración de la clave
  antigua (sin sufijo) al bucket de Pruebas. **OFICIAL nunca hereda la clave de
  Pruebas.**
- `first_sync_done_…` pasa a `first_sync_done_<entorno>_<userId>`.

---

## 2. Selector con SIEMPRE 2 botones (EDAN y RIDA) en ambos entornos

**Archivo:** `lib/screens/sistema_selector_screen.dart`

- **Antes:**
  ```dart
  final mostrarRida = !autenticado || esUgr;   // oculta RIDA si hay sesión y el rol no es UGR Municipio
  ```
  Como el **splash hace auto-login** (`splash_screen.dart` → `authProvider.initialize()`),
  al abrir el selector ya estás autenticado; si el usuario guardado no es rol 6
  (`UGR Municipio`), se ocultaba el botón de RIDA → "solo aparece EDAN la primera vez".
- **Después:**
  ```dart
  const mostrarRida = true;   // dos botones siempre, en ambos entornos
  ```
- **No se pierde control de acceso:** el filtro por rol sigue en
  `lib/screens/login_screen.dart` → `_irAlSistema()`. Si un rol sin permiso toca
  RIDA, se avisa y entra a **EDAN LOCALIDAD** (mismo comportamiento que ya había).

---

## 3. Setup de build (qué hubo que reparar en esta máquina y cómo replicarlo)

> Estos puntos son **específicos del equipo**, pero son los pasos que hay que
> repetir al pasar el proyecto a otra persona/máquina.

### 3.1 JDK / JAVA_HOME (fallo de Gradle al arrancar)
- `android/gradle.properties` traía un `org.gradle.java.home` de **otro PC**
  (`.../Eclipse Adoptium/jdk-17...`, inexistente) → `Build failed`.
- **Fix:** apuntarlo al JBR real de este equipo:
  ```
  org.gradle.java.home=C:/Program Files/Android/Android Studio1/jbr
  ```
- La variable de entorno de usuario `JAVA_HOME` también estaba rota
  (apuntaba a `Android Studio\jbr`, sin el `1`). Se corrigió a
  `C:\Program Files\Android\Android Studio1\jbr` (JBR 21).
- **En otra máquina:** usar la JDK de **su** Android Studio
  (`<AndroidStudio>\jbr`) en ambos sitios, o quitar `org.gradle.java.home` y
  dejar que Gradle use `JAVA_HOME` del sistema.
- Verificación:
  ```
  cd android && gradlew.bat -v      # debe imprimir Gradle 9.3.1 y el Daemon JVM correcto
  gradlew.bat help                  # BUILD SUCCESSFUL = toolchain OK
  ```

### 3.2 Archivos de build ignorados por git (no venían del repo)
`.gitignore` excluye el wrapper y las firmas; tras espejar el repo faltaban y
hubo que **restaurarlos**:
- `android/gradlew`, `android/gradlew.bat`, `android/gradle/wrapper/gradle-wrapper.jar`
- `android/key.properties` y `android/app/edan-release-key.jks` (**necesarios
  para el APK firmado `--release`**; sin ellos solo compila debug).

### 3.3 Caché de pub con paquetes VACÍOS (causa #1 de `compileFlutterBuildDebug`)
Síntoma: `Error: Error when reading '.../package_info_plus.dart'` y similares;
el build Dart no encuentra archivos de paquetes ya "instalados".
- **Diagnóstico:** paquetes en
  `%LOCALAPPDATA%\Pub\Cache\hosted\pub.dev` **descargados como carpeta vacía**
  (0 archivos). En este equipo hubo **13** (varios `*_windows`,
  `package_info_plus`, `device_info_plus`…).
- **Fix:** borrar las carpetas vacías y re-descargar:
  ```powershell
  # lista los paquetes vacíos
  $c="$env:LOCALAPPDATA\Pub\Cache\hosted\pub.dev"
  Get-ChildItem $c -Directory | Where-Object { @(Get-ChildItem "$($_.FullName)" -Recurse -File).Count -eq 0 } | Select Name
  # alternativa directa:
  dart pub cache repair
  flutter pub get
  ```
- **Nota:** `geolocator_windows`, `permission_handler_windows`, etc. **no tienen
  `lib/`** por diseño (son plugins nativos con código C++ en `windows/`). Que no
  tengan `lib` NO es corrupción.

### 3.4 `jni` demasiado viejo (causa #2: `Undefined name 'JString'` / `'JObject' isn't a type`)
- El `pubspec.lock` de `v1.0.2` fijaba **jni 1.0.3**, incompatible con el código
  FFI generado por `path_provider_android 2.3.1` (usa `JString`, `jNullReference`,
  `JObject` → solo existen en `jni >= 1.1`).
- El proyecto de referencia (`RIDAAPP\rida`) ya venía con jni 1.1.0.
- **Fix:**
  ```
  flutter pub upgrade jni jni_flutter
  ```
  → dejó **jni 1.2.1** y **jni_flutter 1.1.0** (satisface `path_provider_android`
  que pide `jni ^1.0.0`). `jni` es dependencia **transitiva**, no va en el
  `pubspec.yaml`.

### 3.5 Advertencias INOFENSIVAS (no rompen el build de Android)
- `Package <x>:windows references <y> as the default plugin, but the package does
  not exist...` → ruido de `flutter pub get` sobre los plugins de Windows desktop.
  En target **Android** se ignoran.
- `WARNING: plugins that apply Kotlin Gradle Plugin (KGP): flutter_image_compress_common, flutter_tts`
  → aviso a futuro de Flutter 3.44; hoy compila.

### 3.6 Si además quieren compilar para Windows desktop
`flutter build windows` falla con `nuget.exe not found` (lo pide el CMake de
`flutter_tts` para Windows). **Falta para Android**, solo hace si sacan el .exe:
descargar `nuget.exe` oficial de Microsoft y ponerlo en el `PATH`.

---

## 4. Resumen de archivos tocados

**Aislamiento (Sección 1):**
- `lib/services/local_paths.dart` (nuevas rutas por entorno + helpers)
- `lib/rida/services/database_helper.dart` (BD por entorno + `resetForEnvChange` + `nombreDbParaEnv`)
- `lib/providers/auth_provider.dart` (`cambiarEntornoActivo` cierra/verifica ambas BDs; rutas de fotos)
- `lib/services/image_service.dart` (`savePhotoLocally`, `clearAllImages` solo entorno activo)
- `lib/widgets/perfil_tab.dart`, `lib/screens/home_with_drawer.dart` (logout limpia RIDA del entorno)
- `lib/screens/role_screens/ugr_screen.dart`, `resp_screen.dart`, `ugr/ugr_dashboard_tab.dart`, `ugr/ugr_guia_tab.dart`, `ugr/ugr_recurso_tab.dart`, `ugr/ugr_edan_preview_screen.dart`, `resp/edan/edan_form_wizard.dart`
- `lib/services/edan/edan_envio_v2.dart`, `lib/services/edan/edan_sync_respo_service.dart`
- `lib/services/motor_ia_service.dart`, `lib/services/ai/asistente_ia_service.dart`
- `lib/widgets/edan_galeria_view.dart`
- `lib/screens/sistema_selector_screen.dart` (SnackBar informa ambas BDs)

**Selector 2 botones (Sección 2):**
- `lib/screens/sistema_selector_screen.dart` (`mostrarRida = true`)

**Build (Sección 3):**
- `android/gradle.properties` (`org.gradle.java.home`)
- `pubspec.lock` (`jni` → 1.2.1, `jni_flutter` → 1.1.0)
- Restaurados: `android/gradlew`, `android/gradlew.bat`, `android/gradle/wrapper/gradle-wrapper.jar`, `android/key.properties`, `android/app/edan-release-key.jks`

---

## 5. Checklist para otra máquina

1. Clonar / espejar `RIDA-EDAN_app @ v1.0.2` y **aplicar estos cambios** (o tomar
   esta rama ya con los cambios).
2. `flutter --version` (se validó con **Flutter 3.44.6 / Dart 3.12.2**).
3. Señalar `android/gradle.properties → org.gradle.java.home` al JBR del Android
   Studio **de esa máquina** (y/o arreglar `JAVA_HOME` de usuario).
4. Asegurar presentes (no vienen por git): `gradlew`, `gradlew.bat`,
   `gradle-wrapper.jar`, `key.properties` y `edan-release-key.jks` (para release).
5. `flutter pub upgrade jni jni_flutter` (debe quedar `jni >= 1.1`).
6. Si `compileFlutterBuildDebug` falla leyendo archivos de paquetes:
   `dart pub cache repair` y revisar paquetes vacíos en la caché (ver 3.3).
7. `flutter build apk --debug` (o `--release` con la keystore) → debe compilar.
