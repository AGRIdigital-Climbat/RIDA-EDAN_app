import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import '../config/app_roles.dart';
import 'app_logger.dart';
import '../models/usuario.dart';
import '../services/api_service.dart';
import 'database_helper.dart';

class AuthService {
  static final AuthService _instance = AuthService._();
  static AuthService get instance => _instance;
  AuthService._();

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final ApiService _api = ApiService.instance;
  SharedPreferences? _prefs;

  TokenResponse? _currentToken;
  String? _lastError;
  bool _ultimoErrorRolNoPermitido = false;
  int? _idRol;
  String? _rolName;
  dynamic _permisos;

  TokenResponse? get currentToken => _currentToken;
  String? get lastError => _lastError;

  /// `true` cuando el ultimo fallo fue un rol sin acceso a la app movil
  /// (credenciales correctas). Permite no mostrar "usuario o contrasena
  /// incorrectos" a un usuario que si se autentico bien.
  bool get ultimoErrorRolNoPermitido => _ultimoErrorRolNoPermitido;

  bool get isAuthenticated => _currentToken != null;
  int? get userId => _currentToken?.userId;
  int? get idRol => _idRol;
  String? get rolName => _rolName;
  dynamic get permisos => _permisos;
  String? get userName {
    final nombre = _prefs?.getString('profile_nombre');
    return nombre;
  }

  String? get correo => _prefs?.getString('profile_correo');
  String? get cargo => _prefs?.getString('profile_cargo');

  Future<void> initialize() async {
    _prefs = await SharedPreferences.getInstance();
    await _migrarClavesLegacy();
    await _cargarEnvGuardado();
    // Cambio de esquema (DatabaseHelper._onUpgrade escribe db_migrated=true
    // al hacer DROP+CREATE): la BD local queda vacia, pero la SESION no
    // depende de ella. Antes se forzaba logout y por eso cada actualizacion
    // con migracion devolvia la app al login. Ahora solo se reinician los
    // flags informativos de sync: AuthProvider.initialize() detecta la
    // sesion restaurada y dispara el sync completo, rellenando la BD vacia.
    final migrado = _prefs!.getBool('db_migrated') ?? false;
    if (migrado) {
      debugPrint('DB migrada: sesion conservada, flags de sync reiniciados');
      AppLogger.instance.auth(
        titulo: 'Migración BD: sesión conservada',
        detalle:
            'first_sync_done_* reiniciados; la recarga completa la '
            'dispara AuthProvider.initialize() con la sesion activa',
      );
      for (final key in _prefs!.getKeys().toList()) {
        if (key.startsWith('first_sync_done_')) {
          _prefs!.remove(key);
        }
      }
      await _prefs!.remove('db_migrated');
    }
    await _autoLogin();
  }

  Future<void> _cargarEnvGuardado() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      // Respeta el último entorno usado (principal/pruebas) para que la
      // sesión de EDAN PRUEBAS también se restaure al reabrir la app.
      final pruebas = _prefs!.getBool('selected_env_pruebas') ?? false;
      ApiConfig.configurarServidor(pruebas: pruebas);
    } catch (_) {}
  }

  Future<void> _migrarClavesLegacy() async {
    // Migra sesión antigua (sin sufijo) al entorno pruebas, que era el único.
    try {
      final legacyToken = await _storage.read(key: 'auth_token');
      final nuevoToken = await _storage.read(
        key: _sk('auth_token', pruebas: true),
      );
      if (legacyToken != null &&
          legacyToken.isNotEmpty &&
          (nuevoToken == null || nuevoToken.isEmpty)) {
        const keys = [
          'auth_token',
          'user_id',
          'usuario',
          'nombre',
          'contrasena',
          'id_rol',
          'rol_name',
          'permisos',
          'last_login',
        ];
        for (final k in keys) {
          final v = await _storage.read(key: k);
          if (v != null) {
            await _storage.write(key: _sk(k, pruebas: true), value: v);
          }
        }
        for (final k in keys) {
          await _storage.delete(key: k);
        }
        await _storage.delete(key: 'auth_env_pruebas');
        _prefs ??= await SharedPreferences.getInstance();
        if (!_prefs!.containsKey('selected_env_pruebas')) {
          await _prefs!.setBool('selected_env_pruebas', true);
        }
      }
      // Migra prefs legacy (profile_*, has_logged_in) a pruebas
      _prefs ??= await SharedPreferences.getInstance();
      final legacyLogged = _prefs!.getBool('has_logged_in');
      final newLogged = _prefs!.getBool(_pk('has_logged_in', pruebas: true));
      if (legacyLogged != null && newLogged == null) {
        _prefs!.setBool(_pk('has_logged_in', pruebas: true), legacyLogged);
        _prefs!.remove('has_logged_in');
        const pkeys = [
          'profile_nombre',
          'profile_celular',
          'profile_carnet',
          'profile_comunidad',
          'profile_usuario',
          'profile_id_departamento',
          'profile_departamento_nombre',
          'profile_id_provincia',
          'profile_provincia_nombre',
          'profile_id_municipio',
          'profile_municipio_nombre',
          'profile_correo',
          'profile_cargo',
        ];
        for (final k in pkeys) {
          final sv = _prefs!.getString(k);
          final iv = _prefs!.getInt(k);
          if (sv != null) {
            _prefs!.setString(_pk(k, pruebas: true), sv);
            _prefs!.remove(k);
          }
          if (iv != null) {
            _prefs!.setInt(_pk(k, pruebas: true), iv);
            _prefs!.remove(k);
          }
        }
      }
      // No se migra una sesión de pruebas a principal: cada entorno conserva
      // su propia sesión y solo se restaura la del entorno seleccionado.
    } catch (_) {}
  }

  bool? get authEnvPruebas {
    // null means unknown/legacy
    return _authEnvPruebas;
  }

  /// Entorno (servidor) activo en este momento. Es la fuente de verdad para
  /// saber si el selector Pruebas/Oficial cambió el entorno o no.
  bool get entornoActivoEsPruebas => ApiConfig.esPruebas;

  bool? _authEnvPruebas;

  String _envTag([bool? pruebas]) =>
      (pruebas ?? ApiConfig.esPruebas) ? 'pruebas' : 'principal';
  String _sk(String base, {bool? pruebas}) => '${base}_${_envTag(pruebas)}';
  String _pk(String base, {bool? pruebas}) => '${base}_${_envTag(pruebas)}';

  void _clearInMemorySession() {
    _currentToken = null;
    _idRol = null;
    _rolName = null;
    _permisos = null;
    _authEnvPruebas = null;
    _api.setToken(null);
  }

  /// Configura el servidor (principal/pruebas).
  ///
  /// - Cambio de entorno (`cambio=true`, el usuario movió el switch
  ///   Pruebas/Capacitación): se cierra la BD del entorno anterior y se BORRA
  ///   la sesión/credenciales guardadas del entorno destino. Entrar a
  ///   Pruebas o volver a Oficial SIEMPRE pide usuario y contraseña: nunca
  ///   auto-ingresa con credenciales de la otra instalación/entorno.
  /// - Mismo entorno (`cambio=false`): si [restaurarSesion] es `true`
  ///   (comportamiento de sesiones persistentes al reabrir la app o volver a
  ///   entrar al mismo sistema), restaura la sesión guardada del entorno.
  ///   Con `false` no restaura nada y deja la app sin sesión activa.
  Future<bool> configurarEntorno({
    required bool pruebas,
    bool restaurarSesion = true,
  }) async {
    final cambio = ApiConfig.esPruebas != pruebas;
    ApiConfig.configurarServidor(pruebas: pruebas);
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs!.setBool('selected_env_pruebas', pruebas);
    if (cambio) {
      try {
        await DatabaseHelper.instance.resetForEnvChange();
      } catch (_) {}
      _clearInMemorySession();
      // Limpia la sesión guardada del entorno destino (token, credenciales y
      // perfil): tras un cambio de entorno el login es obligatorio.
      try {
        await logout();
      } catch (_) {}
      return false;
    }
    if (!restaurarSesion) {
      _clearInMemorySession();
      return false;
    }

    final token = await _storage.read(key: _sk('auth_token', pruebas: pruebas));
    if (token != null && token.isNotEmpty) {
      await _loadUserProfile();
      if (isAuthenticated) {
        _authEnvPruebas = pruebas;
        return true;
      }
    }

    final usuario = await _storage.read(key: _sk('usuario', pruebas: pruebas));
    final contrasena = await _storage.read(
      key: _sk('contrasena', pruebas: pruebas),
    );
    if (usuario != null &&
        usuario.isNotEmpty &&
        contrasena != null &&
        contrasena.isNotEmpty) {
      final ok = await login(usuario, contrasena);
      if (ok) return true;
    }

    _clearInMemorySession();
    return false;
  }

  Future<void> _autoLogin() async {
    final hasLoggedIn = _prefs!.getBool(_pk('has_logged_in')) ?? false;
    if (!hasLoggedIn) {
      _currentToken = null;
      // En iOS el Keychain SOBREVIVE al desinstalado pero SharedPreferences no:
      // si el flag de sesion desaparecio y aun hay token/contrasena guardados,
      // son residuo de una instalacion anterior y se limpian para que un
      // reinstalo no herede credenciales ni perfil viejo. En Android el
      // storage privado se borra junto con la app: aqui no habra nada que
      // borrar y esto es un no-op.
      try {
        final token = await _storage.read(key: _sk('auth_token'));
        final contrasena = await _storage.read(key: _sk('contrasena'));
        final tieneResiduo =
            (token != null && token.isNotEmpty) ||
            (contrasena != null && contrasena.isNotEmpty);
        if (tieneResiduo) {
          debugPrint('Credenciales huerfanas de otra instalacion: limpiando');
          await logout();
        }
      } catch (_) {}
      return;
    }

    try {
      final token = await _storage.read(key: _sk('auth_token'));
      final usuario = await _storage.read(key: _sk('usuario'));
      final contrasena = await _storage.read(key: _sk('contrasena'));
      final idRolStr = await _storage.read(key: _sk('id_rol'));
      final lastLoginStr = await _storage.read(key: _sk('last_login'));

      if (token != null && token.isNotEmpty) {
        final idRol = idRolStr != null ? int.tryParse(idRolStr) : null;
        if (!AppRoles.puedeIngresar(idRol)) {
          debugPrint('Sesion de rol $idRol sin acceso a la app, cerrando');
          await logout();
          return;
        }

        DateTime? lastLogin;
        if (lastLoginStr != null) {
          lastLogin = DateTime.tryParse(lastLoginStr);
        }

        // Con token guardado la sesion SIEMPRE se restaura: el JWT del
        // servidor no expira, y una ventana de vigencia vencida o un
        // arranque sin red no deben obligar a escribir la contrasena de
        // nuevo tras una actualizacion.
        await _loadUserProfile();
        AppLogger.instance.auth(
          titulo: 'Sesión restaurada (auto-login)',
          detalle:
              'usuario=${_currentToken?.usuario ?? usuario ?? '?'} '
              'rol=$_idRol',
        );

        final vigente = await _verificarToken(token, idRol, lastLogin);
        if (!vigente &&
            usuario != null &&
            usuario.isNotEmpty &&
            contrasena != null &&
            contrasena.isNotEmpty) {
          // Ventana vencida (p. ej. rol 6 con mas de 3 dias): re-login
          // silencioso en segundo plano para refrescar token y last_login.
          // Si falla (offline), la sesion restaurada sigue viva.
          unawaited(_reloginSilencioso(usuario, contrasena));
        }
        return;
      }

      if (usuario != null &&
          usuario.isNotEmpty &&
          contrasena != null &&
          contrasena.isNotEmpty) {
        final loginExitoso = await login(usuario, contrasena);
        if (loginExitoso) {
          debugPrint('Auto-login exitoso con credenciales guardadas');
          return;
        }
      }

      final hayCredenciales =
          (usuario != null && usuario.isNotEmpty) &&
          (contrasena != null && contrasena.isNotEmpty);
      if (!hayCredenciales) {
        // Nada recuperable guardado: arranque limpio (pantalla de login).
        await logout();
        return;
      }
      if (_ultimoErrorRolNoPermitido) {
        // El servidor revoco el rol: unica razon para borrar lo guardado.
        await logout();
        return;
      }
      // El login con credenciales fallo por otra causa (sin red, servidor
      // caido): se CONSERVAN credenciales y has_logged_in para reintentar
      // en el proximo arranque. Antes terminaba en logout() y borraba todo,
      // dejando la app en login permanente tras actualizar sin cobertura.
      _currentToken = null;
      AppLogger.instance.auth(
        titulo: 'Auto-login fallido: credenciales conservadas',
        detalle: 'se reintenta en el próximo arranque',
        nivel: AppLogLevel.warn,
      );
    } catch (e, s) {
      debugPrint('Error en auto-login: $e');
      _currentToken = null;
      AppLogger.instance.error(
        titulo: 'Error en auto-login: $e',
        exception: e,
        stack: s,
      );
    }
  }

  /// Refresco silencioso del token cuando la ventana de vigencia vencio
  /// (p. ej. rol 6 tras 3 dias): corre en segundo plano y NUNCA tumba la
  /// sesion restaurada. Solo un "rol sin acceso" explicito del servidor la
  /// cierra; cualquier otro fallo (offline incluido) se ignora y se
  /// reintentara en el proximo arranque.
  Future<void> _reloginSilencioso(String usuario, String contrasena) async {
    final ok = await login(usuario, contrasena);
    if (ok) {
      AppLogger.instance.auth(
        titulo: 'Re-login silencioso: ventana de vigencia renovada',
      );
    } else if (_ultimoErrorRolNoPermitido) {
      AppLogger.instance.auth(
        titulo: 'Re-login silencioso: rol revocado, sesión cerrada',
        nivel: AppLogLevel.warn,
      );
      await logout();
    } else {
      AppLogger.instance.auth(
        titulo: 'Re-login silencioso fallido: sesión conservada',
        detalle: 'se reintenta en el próximo arranque',
        nivel: AppLogLevel.warn,
      );
    }
  }

  Future<bool> _verificarToken(
    String token,
    int? idRol,
    DateTime? lastLogin,
  ) async {
    if (token.isEmpty) return false;

    if (lastLogin == null) return false;

    final ahora = DateTime.now();
    final diasDesdeLogin = ahora.difference(lastLogin).inDays;

    if (idRol == 7) {
      return true;
    }

    if (diasDesdeLogin > 3) {
      debugPrint('Token expirado: $diasDesdeLogin días desde último login');
      return false;
    }

    return true;
  }

  Future<void> _loadUserProfile() async {
    try {
      final token = await _storage.read(key: _sk('auth_token'));
      if (token == null) return;

      final userId = await _storage.read(key: _sk('user_id'));
      final usuario = await _storage.read(key: _sk('usuario'));
      final nombre = await _storage.read(key: _sk('nombre'));
      final idRolStr = await _storage.read(key: _sk('id_rol'));
      final rolName = await _storage.read(key: _sk('rol_name'));
      final permisosStr = await _storage.read(key: _sk('permisos'));
      _authEnvPruebas = ApiConfig.esPruebas;

      if (userId != null) {
        _idRol = idRolStr != null ? int.tryParse(idRolStr) : null;
        _rolName = rolName;
        if (permisosStr != null) {
          final decoded = _decodePermisos(permisosStr);
          _permisos = decoded;
        }
        final idMunicipio = _prefs!.getInt(_pk('profile_id_municipio'));
        final municipioNombre = _prefs!.getString(
          _pk('profile_municipio_nombre'),
        );
        final idDepartamento = _prefs!.getInt(_pk('profile_id_departamento'));
        final departamentoNombre = _prefs!.getString(
          _pk('profile_departamento_nombre'),
        );
        final idProvincia = _prefs!.getInt(_pk('profile_id_provincia'));
        final provinciaNombre = _prefs!.getString(
          _pk('profile_provincia_nombre'),
        );
        final celular = _prefs!.getString(_pk('profile_celular'));
        final carnet = _prefs!.getString(_pk('profile_carnet'));
        final comunidad = _prefs!.getString(_pk('profile_comunidad'));
        final correo = _prefs!.getString(_pk('profile_correo'));
        final cargo = _prefs!.getString(_pk('profile_cargo'));

        _currentToken = TokenResponse(
          accessToken: token,
          tokenType: 'bearer',
          userId: int.parse(userId),
          usuario: usuario ?? '',
          nombre: nombre ?? '',
          idMunicipio: idMunicipio,
          municipioNombre: municipioNombre,
          idDepartamento: idDepartamento,
          departamentoNombre: departamentoNombre,
          idProvincia: idProvincia,
          provinciaNombre: provinciaNombre,
          celular: celular,
          carnet: carnet,
          comunidad: comunidad,
          correo: correo,
          cargo: cargo,
          idRol: _idRol,
          rol: _rolName,
          permisos: _permisos,
        );

        ApiService.instance.setToken(token);
      }
    } catch (e) {
      debugPrint('Error cargando perfil: $e');
    }
  }

  Map<String, dynamic> getSavedProfile() {
    final data = <String, dynamic>{};
    if (_prefs == null) return data;
    data['nombre'] = _prefs!.getString(_pk('profile_nombre')) ?? '';
    data['celular'] = _prefs!.getString(_pk('profile_celular')) ?? '';
    data['carnet'] = _prefs!.getString(_pk('profile_carnet')) ?? '';
    data['comunidad'] = _prefs!.getString(_pk('profile_comunidad')) ?? '';
    data['usuario'] = _prefs!.getString(_pk('profile_usuario')) ?? '';
    data['id_departamento'] = _prefs!.getInt(_pk('profile_id_departamento'));
    data['departamento_nombre'] = _prefs!.getString(
      _pk('profile_departamento_nombre'),
    );
    data['id_provincia'] = _prefs!.getInt(_pk('profile_id_provincia'));
    data['provincia_nombre'] = _prefs!.getString(
      _pk('profile_provincia_nombre'),
    );
    data['id_municipio'] = _prefs!.getInt(_pk('profile_id_municipio'));
    data['municipio_nombre'] = _prefs!.getString(
      _pk('profile_municipio_nombre'),
    );
    data['correo'] = _prefs!.getString(_pk('profile_correo')) ?? '';
    data['cargo'] = _prefs!.getString(_pk('profile_cargo')) ?? '';
    return data;
  }

  Future<void> saveProfileLocally(Map<String, dynamic> profile) async {
    _prefs ??= await SharedPreferences.getInstance();
    if (profile['nombre'] != null)
      _prefs!.setString(_pk('profile_nombre'), profile['nombre'] as String);
    if (profile['celular'] != null)
      _prefs!.setString(_pk('profile_celular'), profile['celular'] as String);
    if (profile['carnet'] != null)
      _prefs!.setString(_pk('profile_carnet'), profile['carnet'] as String);
    if (profile['comunidad'] != null)
      _prefs!.setString(
        _pk('profile_comunidad'),
        profile['comunidad'] as String,
      );
    if (profile['usuario'] != null)
      _prefs!.setString(_pk('profile_usuario'), profile['usuario'] as String);
    if (profile['id_departamento'] != null)
      _prefs!.setInt(
        _pk('profile_id_departamento'),
        profile['id_departamento'] as int,
      );
    if (profile['departamento_nombre'] != null)
      _prefs!.setString(
        _pk('profile_departamento_nombre'),
        profile['departamento_nombre'] as String,
      );
    if (profile['id_provincia'] != null)
      _prefs!.setInt(
        _pk('profile_id_provincia'),
        profile['id_provincia'] as int,
      );
    if (profile['provincia_nombre'] != null)
      _prefs!.setString(
        _pk('profile_provincia_nombre'),
        profile['provincia_nombre'] as String,
      );
    if (profile['id_municipio'] != null)
      _prefs!.setInt(
        _pk('profile_id_municipio'),
        profile['id_municipio'] as int,
      );
    if (profile['municipio_nombre'] != null)
      _prefs!.setString(
        _pk('profile_municipio_nombre'),
        profile['municipio_nombre'] as String,
      );
    if (profile['correo'] != null)
      _prefs!.setString(_pk('profile_correo'), profile['correo'] as String);
    if (profile['cargo'] != null)
      _prefs!.setString(_pk('profile_cargo'), profile['cargo'] as String);
  }

  Future<bool> login(String usuario, String contrasena) async {
    _ultimoErrorRolNoPermitido = false;
    try {
      final token = await _api.login(usuario, contrasena);
      // Las credenciales son validas, pero el rol no tiene acceso a la app.
      // Se corta aqui para no persistir una sesion no autorizada.
      if (!AppRoles.puedeIngresar(token.idRol)) {
        throw RolNoPermitidoException(token.idRol);
      }
      _currentToken = token;
      _api.setToken(token.accessToken);

      await _storage.write(key: _sk('auth_token'), value: token.accessToken);
      await _storage.write(key: _sk('user_id'), value: token.userId.toString());
      await _storage.write(key: _sk('usuario'), value: token.usuario);
      await _storage.write(key: _sk('nombre'), value: token.nombre);
      await _storage.write(key: _sk('contrasena'), value: contrasena);
      await _storage.write(
        key: _sk('id_rol'),
        value: token.idRol?.toString() ?? '',
      );
      await _storage.write(key: _sk('rol_name'), value: token.rol ?? '');
      await _storage.write(
        key: _sk('last_login'),
        value: DateTime.now().toIso8601String(),
      );

      _idRol = token.idRol;
      _rolName = token.rol;
      _permisos = token.permisos;
      _authEnvPruebas = ApiConfig.esPruebas;

      _prefs ??= await SharedPreferences.getInstance();
      await _prefs!.setBool(_pk('has_logged_in'), true);

      final permisosJson = jsonEncode(token.permisos);
      await _storage.write(key: _sk('permisos'), value: permisosJson);

      await saveProfileLocally({
        'nombre': token.nombre,
        'celular': token.celular ?? '',
        'carnet': token.carnet ?? token.usuario,
        'comunidad': token.comunidad ?? '',
        'correo': token.correo ?? '',
        'cargo': token.cargo ?? '',
        'usuario': token.usuario,
        'id_departamento': token.idDepartamento,
        'departamento_nombre': token.departamentoNombre,
        'id_provincia': token.idProvincia,
        'provincia_nombre': token.provinciaNombre,
        'id_municipio': token.idMunicipio,
        'municipio_nombre': token.municipioNombre,
      });

      return true;
    } on RolNoPermitidoException {
      _ultimoErrorRolNoPermitido = true;
      _lastError = AppRoles.mensajeSinAcceso;
      return false;
    } catch (e) {
      _lastError = e.toString();
      return false;
    }
  }

  Future<bool> register({
    required String usuario,
    required String contrasena,
    required String nombre,
    String? celular,
    String? carnet,
    String? comunidad,
    String? correo,
    String? cargo,
    int? idDepartamento,
    String? departamentoNombre,
    int? idProvincia,
    String? provinciaNombre,
    int? idMunicipio,
    String? municipioNombre,
  }) async {
    try {
      await _api.register(
        usuario: usuario,
        contrasena: contrasena,
        nombre: nombre,
        celular: celular,
        carnet: carnet,
        comunidad: comunidad,
        correo: correo,
        cargo: cargo,
        idDepartamento: idDepartamento,
        idProvincia: idProvincia,
        idMunicipio: idMunicipio,
      );

      await saveProfileLocally({
        'nombre': nombre,
        'celular': celular ?? '',
        'carnet': carnet ?? usuario,
        'comunidad': comunidad ?? '',
        'correo': correo ?? '',
        'cargo': cargo ?? '',
        'usuario': usuario,
        'id_departamento': idDepartamento,
        'departamento_nombre': departamentoNombre,
        'id_provincia': idProvincia,
        'provincia_nombre': provinciaNombre,
        'id_municipio': idMunicipio,
        'municipio_nombre': municipioNombre,
      });

      final loginSuccess = await login(usuario, contrasena);

      return loginSuccess;
    } catch (e) {
      _lastError = e.toString();
      return false;
    }
  }

  Future<void> logout() async {
    _currentToken = null;
    _idRol = null;
    _rolName = null;
    _permisos = null;
    _authEnvPruebas = null;
    _api.setToken(null);

    await _storage.delete(key: _sk('auth_token'));
    await _storage.delete(key: _sk('user_id'));
    await _storage.delete(key: _sk('usuario'));
    await _storage.delete(key: _sk('nombre'));
    await _storage.delete(key: _sk('contrasena'));
    await _storage.delete(key: _sk('id_rol'));
    await _storage.delete(key: _sk('rol_name'));
    await _storage.delete(key: _sk('permisos'));
    await _storage.delete(key: _sk('last_login'));

    _prefs?.remove(_pk('has_logged_in'));
    _prefs?.remove(_pk('profile_nombre'));
    _prefs?.remove(_pk('profile_celular'));
    _prefs?.remove(_pk('profile_carnet'));
    _prefs?.remove(_pk('profile_comunidad'));
    _prefs?.remove(_pk('profile_usuario'));
    _prefs?.remove(_pk('profile_id_departamento'));
    _prefs?.remove(_pk('profile_departamento_nombre'));
    _prefs?.remove(_pk('profile_id_provincia'));
    _prefs?.remove(_pk('profile_provincia_nombre'));
    _prefs?.remove(_pk('profile_id_municipio'));
    _prefs?.remove(_pk('profile_municipio_nombre'));
    _prefs?.remove(_pk('profile_correo'));
    _prefs?.remove(_pk('profile_cargo'));
  }

  Future<Map<String, dynamic>> cargarCatalogos() async {
    try {
      final catalogos = <String, dynamic>{};

      final departamentos = await _api.getDepartamentos();
      catalogos['departamentos'] = departamentos;

      final provincias = await _api.getProvincias();
      catalogos['provincias'] = provincias;

      final municipios = await _api.getMunicipios();
      catalogos['municipios'] = municipios;

      final tiposEvento = await _api.getTiposEvento();
      catalogos['tiposEvento'] = tiposEvento;

      final estadosEdan = await _api.getEstadosEdan();
      catalogos['estadosEdan'] = estadosEdan;

      return catalogos;
    } catch (e) {
      debugPrint('Error cargando catálogos: $e');
      return <String, dynamic>{};
    }
  }

  dynamic _decodePermisos(String encoded) {
    try {
      return jsonDecode(encoded);
    } catch (_) {
      return null;
    }
  }
}
