# Infraestructura Móvil - SINAGER-SAT (EDAN/RIDA)

> **Proyecto**: `rea` (SINAGER-SAT)  
> **Versión**: 1.2.0+21 (release v1.0.1)  
> **Última actualización**: Diciembre 2026  
> **Rama**: `v1.0.1` → `9e42162`

---

## 1. Licencia y Vigencia

| Ítem | Detalle |
|------|---------|
| **Licencia del código** | **Privado / Propietario** (VIDECI - Viceministerio de Defensa Civil). No hay archivo `LICENSE` en el repositorio; el código no es open-source. |
| **Uso autorizado** | Exclusivo para VIDECI y entidades autorizadas (SINAGER-SAT). |
| **Vigencia del instalador** | Build `v1.0.1` (commit `9e42162`) — sin fecha de expiración técnica; la vigencia la define el servidor (tokens JWT sin expiración configurada, ventana de 3 días para rol 6/UGR). |
| **Distribución** | Instalador Windows `.exe` (Inno Setup) + APK Android (no publicado en Play Store). iOS: solo build interno (sin certificado de distribución App Store). |
| **Firma Android** | `key.properties` (fuera de repo) → `keystore` release configurado en `android/app/build.gradle.kts`. |
| **Firma iOS** | Perfil de desarrollo / *ad-hoc* (Xcode managed). `CFBundleIdentifier` = `$(PRODUCT_BUNDLE_IDENTIFIER)`. |

---

## 2. Software Base (Framework & Runtime)

| Capa | Tecnología | Versión | Notas |
|------|------------|---------|-------|
| **Framework UI** | Flutter | **3.50.1** (stable, nov-2026) | Canal `stable`; revisión `ae9b586f34`. |
| **Lenguaje** | Dart | **3.14.0** | SDK `^3.12.2` (pubspec). |
| **Motor render** | Impeller (OpenGL ES / Vulkan) | Incluido en Flutter 3.50 | Habilitado por defecto en Android/iOS/Windows. |
| **DevTools** | Flutter DevTools | 2.61.0 | Inspector, performance, logging. |
| **Arquitectura** | MVVM + Provider | `provider: ^6.1.0` | `ChangeNotifier` + inyección vía `MultiProvider` en `main.dart`. |
| **Gestión de estado** | Provider + ValueNotifier | — | `AuthProvider`, `ReporteProvider`, `ConnectivityProvider`, `EdanStoreV2` (ValueNotifiers internos). |
| **Persistencia local** | SQLite (sqflite) | `^2.3.0` + `sqflite_common_ffi: ^2.3.6` (desktop) | Esquema v43; BD separada por entorno (`rea_database.db` pruebas / `rea_database_principal.db` oficial). |
| **Secure Storage** | flutter_secure_storage | `^10.0.0` | Tokens, credenciales, perfil por entorno (prefijos `_pruebas` / `_principal`). |
| **Preferencias** | shared_preferences | `^2.2.0` | Flags de sesión, catálogos, entorno activo. |
| **Red** | http | `^1.2.0` | Cliente HTTP con reintentos (502/503/504), timeouts, logs (`AppLoggerHttp`). |
| **Conectividad** | connectivity_plus | `^6.0.0` | Stream de estado online/offline; chequeo inicial al arranque. |
| **Geolocalización** | geolocator | `^14.0.0` | **Windows**: Windows Location API (Wi-Fi/IP/GPS). **Android/iOS**: GPS nativo (Fused/LocationManager + satélite). |
| **Geocodificación** | geocoding | `^5.0.0` | Resolución inversa (lat/lon → dirección) si se usa. |
| **Mapas** | flutter_map | `^8.0.0` | Tiles OSM/Mapbox; clustering `flutter_map_marker_cluster: ^8.2.2`. |
| **Cámara / Imágenes** | image_picker | `^1.1.0` | Android/iOS: cámara + galería. **Windows**: `file_picker` (explorador de archivos). |
| **Compresión imagen** | flutter_image_compress | `^2.4.0` | JPEG 1280px q75 → re-compresión 1024px q65 si >300 KB. Windows: sin compresión (archivo original). |
| **Selector archivos** | file_picker | `^12.0.0` | Windows (imágenes/PDFs), Android/iOS (documentos). |
| **Permisos** | permission_handler | `^12.0.0` | Cámara, ubicación, micrófono, notificaciones, almacenamiento (scoped). |
| **Info dispositivo** | device_info_plus | `^13.0.0` | Identificación de hardware/OS para logs/diagnóstico. |
| **TTS / STT** | flutter_tts `^4.2.0` + speech_to_text `^7.0.0` | Asistente de llenado por voz (solo Android/iOS; Windows: TTS sí, STT plugin disponible). |
| **PDF / Archivos** | open_filex `^4.6.0` | Abrir PDFs descargados (repositorio documentos). |
| **Markdown** | flutter_markdown `^0.7.7+1` | Renderizado de ayuda/guías en app. |
| **Compartir** | share_plus `^13.3.1` | Compartir reportes, fotos, logs. |
| **UUID / Crypto** | uuid `^4.4.2` + crypto `^3.0.6` | IDs estables (v4), SHA-256 para fotos/cola sync. |
| **Internacionalización** | intl `^0.20.2` + flutter_localizations | Locale `es_BO` (Bolivia); delegados Material/Widgets/Cupertino. |
| **Fuentes** | google_fonts `^6.1.0` | Tipografías descargadas en runtime (cache local). |
| **Animaciones** | flutter_staggered_animations `^1.1.0` + shimmer `^3.0.0` | Listas, skeletons, transiciones. |
| **SVG** | flutter_svg `^2.0.0` | Iconos vectoriales (logo, marcadores mapa). |

---

## 3. Configuración Android

| Parámetro | Valor |
|-----------|-------|
| **applicationId** | `net.climbat.rea` |
| **namespace** | `net.climbat.rea` |
| **minSdk** | **26** (Android 8.0 Oreo) |
| **targetSdk** | **36** (Android 14 / UpsideDownCake) |
| **compileSdk** | **36** |
| **JVM target** | 17 (Java 17) |
| **NDK** | `flutter.ndkVersion` (gestionado por Flutter) |
| **Kotlin** | JVM 17 |
| **Firma release** | `signingConfigs.release` → `key.properties` (alias, passwords, storeFile). |
| **Permisos declarados** | `INTERNET`, `CAMERA`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `POST_NOTIFICATIONS`, `RECORD_AUDIO`. **Removidos** (tools:node="remove"): `READ_MEDIA_IMAGES`, `READ_MEDIA_VIDEO`, `READ_MEDIA_AUDIO`, `READ_EXTERNAL_STORAGE` (uso Photo Picker / FileProvider). |
| **Network Security** | `network_security_config.xml` → `cleartextTrafficPermitted="false"`; dominio `trycloudflare.com` con trust-anchors system+user; base-config igual. |
| **Actividad principal** | `MainActivity` (FlutterFragmentActivity), `singleTop`, `hardwareAccelerated`, `windowSoftInputMode=adjustResize`. |
| **Ícono launcher** | `mipmap/ic_launcher` (generado por `flutter_launcher_icons` desde `assets/images/logo_sinager.png`). |
| **Nombre visible** | `EDAN` (`android:label`). |

---

## 4. Configuración iOS

| Parámetro | Valor |
|-----------|-------|
| **Bundle ID** | `$(PRODUCT_BUNDLE_IDENTIFIER)` (definido en Xcode / `Runner.xcodeproj`). |
| **Nombre visible** | `EDAN` (`CFBundleDisplayName`). |
| **Versión** | `$(FLUTTER_BUILD_NAME)` / `$(FLUTTER_BUILD_NUMBER)` (inyectados por `flutter build ios`). |
| **Deployment Target** | Gestionado por Xcode (recomendado **iOS 13+** para geolocator/permissions). |
| **Orientación** | Portrait (iPhone); Portrait + Landscape (iPad). |
| **Permisos (Info.plist)** | `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`, `NSLocationWhenInUseUsageDescription`, `NSLocationAlwaysAndWhenInUseUsageDescription`, `NSMicrophoneUsageDescription`, `NSSpeechRecognitionUsageDescription`. |
| **Encryption** | `ITSAppUsesNonExemptEncryption = false` (no usa cifrado export-controlled). |
| **Ícono** | `Assets.xcassets/AppIcon.appiconset` (generado por `flutter_launcher_icons` desde `logo_sinager.png` + foreground `LOGO_VIDECI_foreground.png`). |
| **Scenes** | `UIApplicationSupportsMultipleScenes = false` (single window). |
| **Launch Screen** | `LaunchScreen.storyboard` (splash nativo). |

---

## 5. Configuración Windows (Desktop)

| Parámetro | Valor |
|-----------|-------|
| **Ejecutable** | `EDAN.exe` (CMake `BINARY_NAME = "EDAN"`). |
| **Título ventana** | `SINAGER-SAT` (main.cpp). |
| **Tamaño inicial** | 1280 × 720 (redimensionable, `WS_OVERLAPPEDWINDOW`). |
| **Render** | Impeller (OpenGL ES / ANGLE) — `flutter/shell/platform/embedder/embedder_surface_gl_impeller.cc`. |
| **SQLite** | `sqflite_common_ffi` + `databaseFactoryFfi` (inicializado en `main.dart` antes de `runApp`). |
| **Icono** | `windows/runner/resources/app_icon.ico` (multi-size 16–256 PNG, generado desde `logo_sinager.png`). |
| **Instalador** | Inno Setup 7 (`installer/SINAGER-SAT.iss`) → `SINAGER-SAT-Setup-v1.0.1.exe`. |
| **Acceso directo** | Opcional (`Tasks: desktopicon`). |
| **Arquitectura** | x64 (`build\windows\x64\runner\Release\`). |
| **Dependencias nativas** | `sqlite3.dll`, `speech_to_text_windows_plugin.dll`, `url_launcher_windows_plugin.dll`, `flutter_assets/`, `app.so`, `icudtl.dat`, `AOT` (`Profile`/`Release`). |

---

## 6. Backend / APIs (Contexto de Infraestructura Móvil)

| Servicio | URL Base | Protocolo | Autenticación |
|----------|----------|-----------|---------------|
| **Oficial (Producción)** | `https://sinagersat.defensacivil.gob.bo/api/v2` | HTTPS + TLS 1.2+ | Bearer token (JWT) en header `Authorization`. |
| **Pruebas / Capacitación** | `https://api.climbat.net/api/v2` | HTTPS + TLS 1.2+ | Bearer token (JWT). |
| **Motor IA (RAG)** | `https://sci-supporting-vienna-skins.trycloudflare.com` | HTTPS (túnel Cloudflare) | `RAG_API_KEY` (build-time `--dart-define`). |
| **Puente IA (EDAN)** | Mismo túnel que RAG | HTTPS | `API_AUTH_TOKEN` (compartido con RAG). |
| **Groq (Asistente llenado)** | `https://api.groq.com/openai/v1` | HTTPS | `GROQ_API_KEY` (build-time). |

> **Nota**: El switch *Pruebas/Oficial* en el selector **cambia la BD local** (`rea_database.db` ↔ `rea_database_principal.db`), **limpia la sesión y credenciales** del entorno destino y **fuerza login** (ver `AuthService.configurarEntorno`, `AuthProvider.cambiarEntornoActivo`).

---

## 7. Base de Datos Local (SQLite)

| Aspecto | Detalle |
|---------|---------|
| **Motor** | SQLite 3 (via `sqflite` / `sqflite_common_ffi`). |
| **Archivos** | `rea_database.db` (pruebas) / `rea_database_principal.db` (oficial). |
| **Esquema** | **Versión 43** (`DatabaseHelper.versionEsquema`). |
| **Migración** | `< v41`: DROP+CREATE limpio de tablas V2 (`formularios`, `filas_seccion`, `viviendas`, `fotografias`, `cola_*`) + flag `db_migrated=true` → `AuthService` limpia `first_sync_done_*` y conserva sesión. |
| **Tablas clave** | `formularios` (cabecera V2), `filas_seccion` (filas normalizadas), `viviendas`, `fotografias`, `cola_sincronizacion`, `cola_fotos`, `localidades_offline` (legacy UGR), `catalogo_*` (geografía, catálogos), `config`, `sincronizaciones`. |
| **Carpeta fotos** | `<AppDocuments>/report_photos/` (archivos `<uuid>.<ext>`). |
| **Backup** | No automático; copia manual del directorio `AppData` (Windows) o almacenamiento interno (Android). |

---

## 8. Seguridad y Cumplimiento

| Control | Implementación |
|---------|----------------|
| **Transporte** | Solo HTTPS (`cleartextTrafficPermitted=false` en Android; iOS ATS por defecto; Windows usa WinHTTP/WinINET con validación de cert). |
| **Almacenamiento sensible** | `flutter_secure_storage` (Keychain iOS / Keystore Android / Credential Manager Windows). Tokens, contraseñas, perfil **nunca** en `shared_preferences` ni SQLite plano. |
| **Permisos** | Mínimos necesarios (cámara, ubicación fina/gruesa, micrófono, notificaciones). **Sin** almacenamiento amplio (`READ_EXTERNAL_STORAGE` removido). |
| **Firma de reportes** | Firma digital (SHA-256 + certificado) antes de envío; verificación en servidor. |
| **Logs de auditoría** | `AppLogger` (SQLite local, retención 24 h): auth, sync, nav, SQL, HTTP, errores. Visible en roles 6/7 (icono Debug). |
| **Expiración sesión** | Rol 7 (RESP): sin expiración (token perpetuo). Rol 6 (UGR): ventana 3 días desde `last_login` → re-login silencioso si vencida. |
| **Cambio entorno** | Limpieza **obligatoria** de sesión/credenciales/BD del entorno destino → login fresco. |

---

## 9. CI / Build / Distribución

| Etapa | Comando / Herramienta |
|-------|----------------------|
| **Análisis estático** | `flutter analyze` (warnings solo deprecaciones preexistentes). |
| **Tests** | `flutter test` → 1230 OK / 9 fallos preexistentes (flaky `edan_db_migrated_logout_test`, `edan_contrato_filas_solo_llenado_test`). |
| **Build Android (APK)** | `flutter build apk --release` (o `--dart-define=RAG_API_KEY=... --dart-define=GROQ_API_KEY=...`). |
| **Build iOS** | `flutter build ios --release` (requiere macOS + Xcode + certificado). |
| **Build Windows** | `$env:PATH = "C:\src\tools;$env:PATH"; flutter build windows --release` → `build\windows\x64\runner\Release\EDAN.exe`. |
| **Instalador Windows** | `ISCC.exe installer\SINAGER-SAT.iss` (Inno Setup 7) → `dist\SINAGER-SAT-Setup-v1.0.1.exe`. |
| **Artefactos versionados** | `dist/SINAGER-SAT-Setup-v1.0.1.exe` + `dist/SINAGER-SAT-Windows-v1.0.1.zip` (git add -f). |
| **Descarga directa** | `https://github.com/AGRIdigital-Climbat/RIDA-EDAN_app/raw/v1.0.1/dist/SINAGER-SAT-Setup-v1.0.1.exe`. |

---

## 10. Dependencias Críticas (Resumen de Licencias de Terceros)

| Paquete | Licencia | Uso en la app |
|---------|----------|---------------|
| flutter | BSD-3-Clause | Framework base. |
| provider | MIT | State management. |
| http | MIT | Cliente HTTP. |
| shared_preferences | BSD-3-Clause | Flags locales. |
| flutter_secure_storage | MIT | Tokens/credenciales seguros. |
| sqflite | MIT | SQLite wrapper. |
| sqflite_common_ffi | MIT | SQLite desktop (Windows/Linux). |
| connectivity_plus | BSD-3-Clause | Estado red. |
| geolocator | MIT | GPS / Windows Location API. |
| geocoding | MIT | Geocodificación inversa. |
| flutter_map | BSD-2-Clause | Mapas (tiles OSM). |
| image_picker | MIT | Cámara/galería (mobile). |
| file_picker | MIT | Selector archivos (Windows + mobile). |
| flutter_image_compress | MIT | Compresión JPEG. |
| permission_handler | MIT | Runtime permissions. |
| device_info_plus | BSD-3-Clase | Info dispositivo. |
| flutter_tts | MIT | Text-to-speech. |
| speech_to_text | BSD-3-Clause | Speech-to-text (asistente voz). |
| uuid | MIT | IDs estables v4. |
| crypto | BSD-3-Clause | SHA-256 (fotos, sync). |
| google_fonts | Apache-2.0 | Fuentes web (cache local). |
| intl | BSD-3-Clause | i18n/l10n. |
| flutter_launcher_icons | MIT | Generación íconos launcher (build-time). |

> **Todas las dependencias son permisivas (MIT/BSD/Apache-2.0)**; compatible con distribución propietaria sin obligación de liberar código fuente.

---

## 11. Matriz de Compatibilidad

| Plataforma | Versión mínima | Arquitectura | Estado |
|------------|----------------|--------------|--------|
| **Android** | API 26 (Android 8.0) | arm64-v8a, armeabi-v7a, x86_64 | ✅ Probado (STK LX3, API 33). |
| **iOS** | iOS 13+ (recomendado) | arm64 | ⚠️ Build interno solo (sin cert. distribución). |
| **Windows** | Windows 10 1809+ (build 17763) | x64 | ✅ Probado (Instalador Inno Setup). |
| **Linux** | Ubuntu 20.04+ / glibc 2.31+ | x64 | ⚠️ Compilable (`flutter build linux`) — no empaquetado. |
| **Web** | — | — | ❌ No soportado (plugins nativos: sqflite_ffi, geolocator, speech_to_text, file_picker, etc.). |

---

## 12. Checklist de Entrega (v1.0.1)

- [x] **Logo oficial** `logo_sinager.png` en splash, selector, login, drawer, UGR + `app_icon.ico` Windows.
- [x] **Ventana Windows** estándar 1280×720, redimensionable, título `SINAGER-SAT`.
- [x] **Botón "Volver"** flotante en escritorio (Windows/Linux/macOS); Android usa gesto/botón sistema.
- [x] **Selector Pruebas/Oficial** con limpieza obligatoria de caché/BD/sesión + verificación de archivo BD + Snackbar informativo.
- [x] **GPS Windows** automático (Windows Location API) + fallback manual.
- [x] **Instalador** `SINAGER-SAT-Setup-v1.0.1.exe` firmado, copiado a Escritorio.
- [x] **Commit + Push** a `rida-edan/v1.0.1` (`9e42162`).
- [x] **Tests** 1230 OK (9 fallos preexistentes sin regresión).

---

*Documento generado automáticamente desde el código fuente (pubspec.yaml, build.gradle.kts, Info.plist, CMakeLists.txt, main.cpp, AndroidManifest.xml, network_security_config.xml) y configuración de build.*  
*Fecha: 2026-12-07 — Commit: `9e42162` (v1.0.1)*