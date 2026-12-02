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

  // MotorIA - Asistente Jurídico (RAG, túnel TryCloudflare).
  static const String ragBaseUrl =
      'https://sci-supporting-vienna-skins.trycloudflare.com';
  // Clave inyectada en build:
  //   flutter build apk --dart-define=RAG_API_KEY=...
  static const String ragApiKey = String.fromEnvironment('RAG_API_KEY');

  // Puente de IA (EDAN). Comparte el túnel y la clave (`API_AUTH_TOKEN`) con el
  // RAG de arriba: `/puente` es el proxy genérico, `/chat` hace RAG. El túnel
  // cambia en cada reinicio del servidor.
  static const String puenteBaseUrl = ragBaseUrl;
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
