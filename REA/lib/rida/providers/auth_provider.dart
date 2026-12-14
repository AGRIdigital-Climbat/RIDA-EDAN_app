import 'package:flutter/foundation.dart';

import '../../services/auth_service.dart' as app_auth;
import '../config/app_roles.dart';
import '../models/catalogos.dart';
import '../services/api_service.dart';
import '../services/database_helper.dart';
import '../services/rida_service.dart';
import '../utils/rida_texto.dart';
import 'rida_provider.dart';

/// Estado global de sesión RIDA (integrado en AppREA, usa sesión compartida).
enum EstadoSesion {
  /// Restaurando/preparando al entrar a RIDA.
  inicializando,

  /// Sin sesión AppREA (no debería ocurrir en flujo normal).
  sinSesion,

  /// Descarga inicial pendiente o en curso.
  descargando,

  /// Listo para trabajar.
  autenticado,
}

/// Provider de autenticación y ciclo de vida de sesión RIDA.
/// Adaptado para usar la sesión de AppREA (mismo login/URL).
class RidaAuthProvider extends ChangeNotifier {
  RidaAuthProvider._();

  static final RidaAuthProvider instance = RidaAuthProvider._();

  EstadoSesion _estado = EstadoSesion.inicializando;
  bool _ocupado = false;
  String? _error;
  Catalogos _catalogos = Catalogos.vacio;
  ProgresoDescarga? _progreso;
  bool _descargaCancelada = false;

  EstadoSesion get estado => _estado;
  bool get ocupado => _ocupado;
  String? get error => _error;
  Catalogos get catalogos => _catalogos;
  ProgresoDescarga? get progreso => _progreso;
  bool get descargaCancelada => _descargaCancelada;

  /// Sin login propio; siempre false.
  bool get ultimoErrorRol => false;

  bool get autenticado => _estado == EstadoSesion.autenticado;

  app_auth.AuthService get _app => app_auth.AuthService.instance;

  String get nombreUsuario => _app.userName ?? _app.currentToken?.nombre ?? '';
  String get rol => _app.rolName ?? '';
  int? get idRol => _app.idRol;

  String get departamentoNombre =>
      _app.currentToken?.departamentoNombre ??
      _app.getSavedProfile()['departamento_nombre']?.toString() ??
      '';
  String get provinciaNombre =>
      _app.currentToken?.provinciaNombre ??
      _app.getSavedProfile()['provincia_nombre']?.toString() ??
      '';
  String get municipioNombre =>
      _app.currentToken?.municipioNombre ??
      _app.getSavedProfile()['municipio_nombre']?.toString() ??
      '';

  String get ambitoNombre {
    if (municipioNombre.isNotEmpty) return municipioNombre;
    if (provinciaNombre.isNotEmpty) return provinciaNombre;
    if (departamentoNombre.isNotEmpty) return departamentoNombre;
    return '';
  }

  bool get esUgrMunicipio => idRol == AppRoles.ugrMunicipio;

  ScopeGeo get scope {
    final t = _app.currentToken;
    final p = _app.getSavedProfile();
    return ScopeGeo(
      idDepartamento: t?.idDepartamento ?? p['id_departamento'] as int?,
      idProvincia: t?.idProvincia ?? p['id_provincia'] as int?,
      idMunicipio: t?.idMunicipio ?? p['id_municipio'] as int?,
    );
  }

  void _syncToken() {
    RidaApiService.instance.setToken(_app.currentToken?.accessToken);
  }

  /// Descarta el estado que quedó de una entrada anterior al módulo
  /// (por ejemplo `sinSesion` tras un logout o una sesión expirada).
  ///
  /// Se llama desde `RidaEntry.initState`, ANTES del primer build: si el
  /// router leyera ese estado viejo interpretaría que no hay sesión y
  /// rebotaría al selector de sistema aunque la sesión compartida de AppREA
  /// siga activa.
  void prepararEntrada() {
    _estado = EstadoSesion.inicializando;
    _error = null;
  }

  /// Inicializa RIDA usando la sesión ya autenticada de AppREA.
  Future<void> inicializar() async {
    _estado = EstadoSesion.inicializando;
    _error = null;
    notifyListeners();

    if (!_app.isAuthenticated) {
      _estado = EstadoSesion.sinSesion;
      notifyListeners();
      return;
    }

    _syncToken();
    RidaApiService.instance.onSesionExpirada = sesionExpirada;

    await RidaDatabaseHelper.instance.abrir();

    _estado = EstadoSesion.descargando;
    notifyListeners();
    await _descargar();
  }

  /// No usado en integración; se mantiene por compatibilidad.
  Future<bool> login(String usuario, String contrasena) async {
    await inicializar();
    return autenticado;
  }

  Future<void> _descargar() async {
    _ocupado = true;
    _descargaCancelada = false;
    notifyListeners();

    try {
      _syncToken();
      await RidaService.instance.descargarTodo(
        scope,
        onProgreso: (p) {
          _progreso = p;
          notifyListeners();
        },
        cancelar: () => _descargaCancelada,
      );

      _catalogos = await RidaService.instance.descargarCatalogos();
      _estado = EstadoSesion.autenticado;
      _error = null;
    } catch (e) {
      _catalogos = await RidaService.instance.leerCatalogosLocales();
      final edan = await RidaService.instance.leerEdanLocales();
      if (edan.isNotEmpty || !(await RidaService.instance.descargaCompleta())) {
        _estado = EstadoSesion.autenticado;
        _error = 'Sin conexión: se cargaron los datos guardados en el equipo.';
      } else {
        _estado = EstadoSesion.autenticado;
      }
    } finally {
      // La descarga de entrada (o su fallback offline) ya dejó los EDAN
      // aprobados en SQLite: reflejarlos en la lista en memoria para que las
      // tarjetas de Inicio/RIDA aparezcan SIN tener que pulsar «Actualizar».
      try {
        await RidaProvider.instance.cargarDesdeLocal();
      } catch (_) {}
      _ocupado = false;
      _progreso = null;
      notifyListeners();
    }
  }

  void cancelarDescarga() {
    _descargaCancelada = true;
  }

  void continuarSinDescarga() {
    if (_estado == EstadoSesion.descargando) {
      _estado = EstadoSesion.autenticado;
      notifyListeners();
    }
  }

  Future<void> reintentarDescarga() => _descargar();

  /// Auto-recuperación de los catálogos de NECESIDADES (categorías/artículos):
  /// los vuelve a bajar y cachea sin pedir red en todo lo demás. Lo llama la
  /// hoja de necesidades si al abrir están vacíos (p. ej. instalaciones que
  /// entraron con la ruta antigua 404 y guardaron el catálogo vacío).
  /// Silencioso: sin red, no cambia nada. Devuelve `true` si trajeron datos.
  Future<bool> refrescarCatalogosNecesidades() async {
    final (categorias, articulos) = await RidaService.instance
        .descargarCatalogosNecesidades();
    if (categorias.isEmpty && articulos.isEmpty) return false;
    _catalogos = Catalogos(
      parentescos: _catalogos.parentescos,
      discapacidades: _catalogos.discapacidades,
      albergues: _catalogos.albergues,
      tiposDocumentoIdentidad: _catalogos.tiposDocumentoIdentidad,
      estadosFormulario: _catalogos.estadosFormulario,
      estadosEvento: _catalogos.estadosEvento,
      categoriasAyuda: categorias.isNotEmpty
          ? categorias
          : _catalogos.categoriasAyuda,
      articulosAyuda: articulos.isNotEmpty
          ? articulos
          : _catalogos.articulosAyuda,
      provisionales: _catalogos.provisionales.difference({
        'categoriasAyuda',
        'articulosAyuda',
      }),
    );
    notifyListeners();
    return true;
  }

  /// Cierra sesión RIDA local y la sesión compartida de AppREA.
  Future<void> logout() async {
    await RidaDatabaseHelper.instance.limpiarTodo();
    _catalogos = Catalogos.vacio;
    _error = null;
    _estado = EstadoSesion.sinSesion;
    RidaApiService.instance.setToken(null);
    try {
      await _app.logout();
    } catch (_) {}
    notifyListeners();
  }

  void sesionExpirada() {
    _estado = EstadoSesion.sinSesion;
    _error = 'Tu sesión expiró. Vuelve a iniciar sesión.';
    notifyListeners();
  }
}
