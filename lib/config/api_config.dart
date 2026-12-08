class ApiConfig {
  /// Servidor de pruebas (actual).
  static const String baseUrlPruebas = 'https://api.climbat.net/api/v2';

  /// Servidor principal (producción).
  static const String baseUrlPrincipal =
      'https://sinagersat.defensacivil.gob.bo/api/v2';

  static bool _esPruebas = false;

  /// `true` cuando la app apunta al servidor de pruebas.
  static bool get esPruebas => _esPruebas;

  /// Configura el servidor activo. [pruebas]=true usa api.climbat.net,
  /// [pruebas]=false usa sinagersat.defensacivil.gob.bo.
  static void configurarServidor({required bool pruebas}) {
    _esPruebas = pruebas;
  }

  static String get baseUrl => _esPruebas ? baseUrlPruebas : baseUrlPrincipal;

  static String get authEndpoint => '$baseUrl/auth';
  static String get sharedEndpoint => '$baseUrl/shared';
  static String get edanEndpoint => '$baseUrl/edan';
  static String get edanLocalidadesEndpoint => '$baseUrl/edan/localidades';

  static String get usuariosEndpoint => '$baseUrl/usuarios';
  static String get repositorioEndpoint => '$baseUrl/repositorio';
  static String get firmaDigitalEndpoint => '$baseUrl/firma-digital';

  // MotorIA - Asistente Jurídico (RAG). Respetan el modo pruebas:
  //   esPruebas=true  -> api.climbat.net/api/v2/motor-ia
  //   esPruebas=false -> sinagersat.defensacivil.gob.bo/api/v2/motor-ia
  static String get motorIaBaseUrl => '$baseUrl/motor-ia';
  static String get puenteBaseUrl => baseUrl;

  /// Grupo documental del asistente del wizard EDAN: se envía como
  /// `grupo_id` en `POST /motor-ia/chat` para acotar el RAG a ese grupo,
  /// en AMBOS entornos (cada servidor tiene su propio grupo 1, las rutas
  /// gemelas solo cambian de host). Mientras el grupo esté vacío el
  /// servidor responde 400 y el servicio reintenta sin `grupo_id`
  /// (chat global), para que el asistente funcione desde ya.
  static const int grupoIdAsistenteWizard = 1;
  // Clave inyectada en build:
  //   flutter build apk --dart-define=RAG_API_KEY=...
  static const String ragApiKey = String.fromEnvironment('RAG_API_KEY');
  static const String puenteApiKey = ragApiKey;
  static const int puenteMaxTokens = 4096;
  static const double puenteTemperatura = 0.3;

  // Asistente de llenado IA (Groq)
  static const String groqBaseUrl = 'https://api.groq.com/openai/v1';
  static const String groqModel = 'openai/gpt-oss-20b';
  static const int groqMaxTokens = 4096;
  static const double groqTemperature = 0.3;
  // Clave inyectada en build:
  //   flutter build apk --dart-define=GROQ_API_KEY=...
  static const String groqApiKey = String.fromEnvironment('GROQ_API_KEY');
}
