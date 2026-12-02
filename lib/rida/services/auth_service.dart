import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../config/app_roles.dart';
import '../utils/rida_texto.dart';
import 'api_service.dart';

/// Resultado de `POST /auth/login`.
class TokenResponse {
  const TokenResponse({
    required this.accessToken,
    required this.userId,
    required this.usuario,
    required this.nombre,
    this.idRol,
    this.rol = '',
    this.cargo = '',
    this.celular = '',
    this.carnet = '',
    this.comunidad = '',
    this.correo,
    this.activo = true,
    this.permisos = const {},
    this.idDepartamento,
    this.idProvincia,
    this.idMunicipio,
    this.departamentoNombre = '',
    this.provinciaNombre = '',
    this.municipioNombre = '',
  });

  final String accessToken;
  final int? userId;
  final String usuario;
  final String nombre;
  final int? idRol;
  final String rol;
  final String cargo;
  final String celular;
  final String carnet;
  final String comunidad;
  final String? correo;
  final bool activo;

  /// La API devuelve un **Map** de módulo → lista de permisos.
  /// Verificado: `{EDAN:[…], REA:[…], RIDA:[CREATE,READ,UPDATE,DELETE], …}`
  final Map<String, dynamic> permisos;

  final int? idDepartamento;
  final int? idProvincia;
  final int? idMunicipio;
  final String departamentoNombre;
  final String provinciaNombre;
  final String municipioNombre;

  /// Alcance geográfico del rol 6.
  ScopeGeo get scope => ScopeGeo(
    idDepartamento: idDepartamento,
    idProvincia: idProvincia,
    idMunicipio: idMunicipio,
  );

  /// `true` si el usuario tiene el permiso indicado sobre el módulo RIDA.
  ///
  /// Acepta las tres formas que puede venir: `null`, la cadena `full_access`
  /// y el mapa `{RIDA: [...]}`.
  bool tienePermiso(String accion) {
    if (permisos.isEmpty) return false;
    {
      final rida = permisos['RIDA'] ?? permisos['rida'];
      if (rida == null) return false;
      if (rida is String) return rida == 'full_access' || rida == accion;
      if (rida is List) return rida.contains(accion);
    }
    return false;
  }

  factory TokenResponse.desdeJson(Map<String, dynamic> d) {
    // El spec declara `permisos` como string; la API real devuelve un objeto.
    Map<String, dynamic> perms = const {};
    final p = d['permisos'];
    if (p is Map) perms = p.cast<String, dynamic>();

    int? asInt(dynamic v) {
      if (v is int) return v;
      if (v == null) return null;
      return int.tryParse(v.toString());
    }

    final depto = d['departamento'];
    final prov = d['provincia'];
    final muni = d['municipio'];

    return TokenResponse(
      accessToken: (d['access_token'] ?? d['token'] ?? '').toString(),
      userId: asInt(d['user_id'] ?? d['id_usuario']),
      usuario: (d['usuario'] ?? '').toString(),
      nombre: (d['nombre'] ?? '').toString(),
      idRol: asInt(d['id_rol'] ?? d['idRol'] ?? d['rol_id']),
      rol: (d['rol'] ?? '').toString(),
      cargo: (d['cargo'] ?? '').toString(),
      celular: (d['celular'] ?? '').toString(),
      carnet: (d['carnet'] ?? '').toString(),
      comunidad: (d['comunidad'] ?? '').toString(),
      correo: d['correo']?.toString(),
      activo: d['activo'] is bool ? d['activo'] as bool : true,
      permisos: perms,
      idDepartamento: depto is Map
          ? asInt(depto['id'])
          : asInt(d['id_departamento']),
      idProvincia: prov is Map ? asInt(prov['id']) : asInt(d['id_provincia']),
      idMunicipio: muni is Map ? asInt(muni['id']) : asInt(d['id_municipio']),
      departamentoNombre: nombreDe(depto),
      provinciaNombre: nombreDe(prov),
      municipioNombre: nombreDe(muni),
    );
  }

  Map<String, dynamic> toJson() => {
    'access_token': accessToken,
    'user_id': userId,
    'usuario': usuario,
    'nombre': nombre,
    'id_rol': idRol,
    'rol': rol,
    'cargo': cargo,
    'celular': celular,
    'carnet': carnet,
    'comunidad': comunidad,
    'correo': correo,
    'activo': activo,
    'permisos': permisos,
    'id_departamento': idDepartamento,
    'id_provincia': idProvincia,
    'id_municipio': idMunicipio,
  };

  static TokenResponse desdeString(String s) =>
      TokenResponse.desdeJson(jsonDecode(s) as Map<String, dynamic>);
}

/// Sesión persistente del rol 6.
///
/// El token y los datos sensibles van a `FlutterSecureStorage`; las banderas
///(profileo, `has_logged_in`) a `SharedPreferences`.
class RidaAuthService {
  RidaAuthService._();

  static final RidaAuthService instance = RidaAuthService._();

  static const _kToken = 'auth_token';
  static const _kUsuario = 'usuario';
  static const _kNombre = 'nombre';
  static const _kIdRol = 'id_rol';
  static const _kRolNombre = 'rol_name';
  static const _kUserId = 'user_id';
  static const _kScope = 'scope_geo';
  static const _kPermisos = 'permisos';
  static const _kUltimoLogin = 'last_login';
  static const _kHasLoggedIn = 'has_logged_in';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  SharedPreferences? _prefs;

  TokenResponse? _actual;
  String? _error;
  bool _ultimoErrorRol = false;

  TokenResponse? get actual => _actual;
  String? get error => _error;
  bool get ultimoErrorRolNoPermitido => _ultimoErrorRol;
  bool get isAuthenticated => _actual != null;
  int? get idRol => _actual?.idRol;
  int? get userId => _actual?.userId;
  String get userName => _actual?.nombre ?? '';
  String get rolName => _actual?.rol ?? '';
  String get municipioNombre => _actual?.municipioNombre ?? '';
  String get provinciaNombre => _actual?.provinciaNombre ?? '';
  String get departamentoNombre => _actual?.departamentoNombre ?? '';
  ScopeGeo get scope => _actual?.scope ?? ScopeGeo.vacio;

  bool get puedeEmpadronar => _actual?.tienePermiso('CREATE') ?? false;

  Future<void> _initPrefs() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  /// Restaura la sesión guardada al arrancar la app.
  Future<void> initialize() async {
    await _initPrefs();
    RidaApiService.instance.onSesionExpirada = () {
      _actual = null;
      unawaitedLogout();
    };

    if (!(_prefs!.getBool(_kHasLoggedIn) ?? false)) {
      _actual = null;
      return;
    }

    try {
      final token = await _storage.read(key: _kToken);
      final raw = await _storage.read(key: _kScope);
      if (token == null || token.isEmpty || raw == null) {
        _actual = null;
        return;
      }
      final guardada = TokenResponse.desdeString(raw);

      // Reconstituye el token y aplica el filtro de rol.
      if (!AppRoles.puedeIngresar(guardada.idRol)) {
        await logout();
        return;
      }
      _actual = guardada;
      RidaApiService.instance.setToken(token);
    } catch (_) {
      _actual = null;
    }
  }

  void unawaitedLogout() {
    logout();
  }

  /// Autentica y valida el rol.
  ///
  /// Lanza [RolNoPermitidoException] si el usuario no es rol 6.
  Future<bool> login(String usuario, String contrasena) async {
    await _initPrefs();
    _error = null;
    _ultimoErrorRol = false;

    try {
      final body = await RidaApiService.instance.postJson(
        ApiConfig.loginEndpoint,
        body: {'usuario': usuario, 'contrasena': contrasena},
      );

      final data = body['data'];
      if (data is! Map) {
        _error = 'El servidor devolvió una respuesta inesperada.';
        return false;
      }
      final token = TokenResponse.desdeJson(data.cast<String, dynamic>());

      if (token.accessToken.isEmpty) {
        _error = 'No se recibió un token de sesión.';
        return false;
      }
      if (!AppRoles.puedeIngresar(token.idRol)) {
        _ultimoErrorRol = true;
        _error = AppRoles.mensajeSinAcceso;
        return false;
      }

      _actual = token;
      RidaApiService.instance.setToken(token.accessToken);
      await _persistir(token);
      return true;
    } on RolNoPermitidoException {
      _ultimoErrorRol = true;
      _error = AppRoles.mensajeSinAcceso;
      return false;
    } catch (e) {
      _error = e is RidaApiException ? e.message : 'Error al iniciar sesión: $e';
      return false;
    }
  }

  Future<void> _persistir(TokenResponse t) async {
    await _storage.write(key: _kToken, value: t.accessToken);
    await _storage.write(key: _kUsuario, value: t.usuario);
    await _storage.write(key: _kNombre, value: t.nombre);
    await _storage.write(key: _kRolNombre, value: t.rol);
    await _storage.write(key: _kScope, value: jsonEncode(t.toJson()));
    await _storage.write(key: _kPermisos, value: jsonEncode(t.permisos));
    await _storage.write(key: _kIdRol, value: t.idRol?.toString() ?? '');
    if (t.userId != null) {
      await _storage.write(key: _kUserId, value: t.userId.toString());
    }
    await _storage.write(
      key: _kUltimoLogin,
      value: DateTime.now().toIso8601String(),
    );
    await _prefs!.setBool(_kHasLoggedIn, true);
  }

  /// Cierra sesión y borra todo el estado seguro.
  Future<void> logout() async {
    _actual = null;
    _error = null;
    _ultimoErrorRol = false;
    RidaApiService.instance.setToken(null);

    try {
      await _storage.delete(key: _kToken);
      await _storage.delete(key: _kUsuario);
      await _storage.delete(key: _kNombre);
      await _storage.delete(key: _kIdRol);
      await _storage.delete(key: _kRolNombre);
      await _storage.delete(key: _kUserId);
      await _storage.delete(key: _kScope);
      await _storage.delete(key: _kPermisos);
      await _storage.delete(key: _kUltimoLogin);
    } catch (_) {
      // Si el almacén seguro falla, el logout local igual procede.
    }
    if (_prefs != null) await _prefs!.setBool(_kHasLoggedIn, false);
  }
}
