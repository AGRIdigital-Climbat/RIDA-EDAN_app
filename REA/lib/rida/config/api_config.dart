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
  // Rutas reales verificadas contra openapi.v2.json (ambos gemelos): viven
  // bajo `/rida/empadronamiento/` y NO tienen sufijo `/all` (el `all` caía en
  // 404 y el catálogo llenaba siempre con el listado provisional).
  static String get catParentescoEndpoint =>
      '$ridaEndpoint/empadronamiento/cat-parentesco';
  static String get catDiscapacidadEndpoint =>
      '$ridaEndpoint/empadronamiento/cat-tipo-discapacidad';
  static String get catAlbergueEndpoint =>
      '$ridaEndpoint/empadronamiento/cat-tipo-albergue';
  static String get catTipoDocumentoIdentidadEndpoint =>
      '$ridaEndpoint/empadronamiento/cat-tipo-documento-identidad';
  static String get catEstadoFormularioEndpoint =>
      '$ridaEndpoint/cat-estado-formulario/all';

  // --- Necesidades (módulo separado) ---
  // Medido con sesión real el 2026-12-08 en AMBOS gemelos (api.climbat.net y
  // sinagersat.defensacivil.gob.bo): el módulo vive bajo `/rida/necesidades`
  // (la base anterior `/necesidades` daba 404), el sufijo `/all` NO existe
  // (422: el servidor lo toma como `/{id_categoria}`), el item individual es
  // `/necesidades/{id}` y la lista por familia `/familias/{id}/necesidades`.
  // La base por entorno (switch Pruebas/Oficial del login) se conserva tal
  // cual: todo se deriva de `baseUrl`.
  static String get necesidadesEndpoint => '$ridaEndpoint/necesidades';
  static String get catCategoriasEndpoint =>
      '$necesidadesEndpoint/cat-categorias';
  static String get catArticulosEndpoint =>
      '$necesidadesEndpoint/cat-articulos';
  static String get necesidadPorIdEndpoint =>
      '$necesidadesEndpoint/necesidades';
  static String get necesidadesSyncEndpoint => '$necesidadesEndpoint/sync';
  static String necesidadesDeFamiliaEndpoint(int idFamilia) =>
      '$necesidadesEndpoint/familias/$idFamilia/necesidades';

  static const Duration timeout = Duration(seconds: 20);
}
