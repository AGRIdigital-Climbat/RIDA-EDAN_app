import '../../config/api_config.dart' as app;

/// Configuración de la API RIDA - usa el mismo servidor que AppREA (EDAN).
class ApiConfig {
  const ApiConfig._();

  static String get host => app.ApiConfig.baseUrl.replaceAll('/api/v2', '');
  static String get baseUrl => app.ApiConfig.baseUrl;

  // --- Auth ---
  static String get authEndpoint => '$baseUrl/auth';
  static String get loginEndpoint => '$authEndpoint/login';
  static String get misPermisosEndpoint => '$authEndpoint/mis-permisos';

  // --- RIDA: padres (eventos) ---
  static String get ridaEndpoint => '$baseUrl/rida';
  static String get edanAprobadosEndpoint => '$ridaEndpoint/edan-aprobados';
  static String get eventoCatalogoEstadoEndpoint =>
      '$ridaEndpoint/evento/cat-estado-evento';
  static String get eventoPorIdEndpoint => '$ridaEndpoint/evento';

  // --- RIDA: empadronamiento ---
  static String get empadronamientoEndpoint => '$ridaEndpoint/empadronamiento';
  static String get formulariosEndpoint =>
      '$empadronamientoEndpoint/formularios';
  static String get familiasEndpoint => '$empadronamientoEndpoint/familias';
  static String get integrantesEndpoint =>
      '$empadronamientoEndpoint/integrantes';
  static String get ubicacionesEndpoint =>
      '$empadronamientoEndpoint/ubicaciones';
  static String get personasBuscarEndpoint =>
      '$empadronamientoEndpoint/personas/buscar';
  static String get empadronamientoSyncEndpoint =>
      '$empadronamientoEndpoint/sync';

  // --- RIDA: catálogos ---
  static String get catParentescoEndpoint =>
      '$ridaEndpoint/cat-parentesco/all';
  static String get catDiscapacidadEndpoint =>
      '$ridaEndpoint/cat-discapacidad/all';
  static String get catAlbergueEndpoint => '$ridaEndpoint/cat-albergue/all';
  static String get catEstadoFormularioEndpoint =>
      '$ridaEndpoint/cat-estado-formulario/all';

  // --- Necesidades (módulo separado) ---
  static String get necesidadesEndpoint => '$baseUrl/necesidades';
  static String get catCategoriasEndpoint =>
      '$necesidadesEndpoint/cat-categorias/all';
  static String get catArticulosEndpoint =>
      '$necesidadesEndpoint/cat-articulos/all';
  static String get necesidadPorIdEndpoint =>
      '$necesidadesEndpoint/necesidad';
  static String get necesidadesSyncEndpoint =>
      '$necesidadesEndpoint/sync';

  static const Duration timeout = Duration(seconds: 20);
}
