import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../../config/api_config.dart';
import '../../models/ai/asistente_chat_message.dart';

class RagChatResponse {
  final String texto;

  const RagChatResponse({required this.texto});
}

class AsistenteIAService {
  static final AsistenteIAService instance = AsistenteIAService._();
  AsistenteIAService._();

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  String? _apiKey;

  /// Clave del entorno activo: la API key de MotorIA/RAG es por servidor, así
  /// que Pruebas y Oficial quedan aisladas (`rag_api_key_pruebas` /
  /// `rag_api_key_principal`).
  String get _claveKey =>
      'rag_api_key_${ApiConfig.esPruebas ? 'pruebas' : 'principal'}';

  Future<void> init() async {
    _apiKey = await _storage.read(key: _claveKey);
    if ((_apiKey == null || _apiKey!.isEmpty) && ApiConfig.esPruebas) {
      // Migra la clave antigua (sin sufijo): antes solo existía el entorno
      // de pruebas, así que ese es su bucket. OFICIAL nunca hereda la clave
      // de pruebas: si no hay `rag_api_key_principal`, usa la compilada.
      final legacy = await _storage.read(key: 'rag_api_key');
      if (legacy != null && legacy.isNotEmpty) {
        _apiKey = legacy;
        await _storage.write(key: _claveKey, value: legacy);
        await _storage.delete(key: 'rag_api_key');
      }
    }
    _apiKey ??= ApiConfig.ragApiKey;
  }

  Future<void> setApiKey(String key) async {
    _apiKey = key;
    await _storage.write(key: _claveKey, value: key);
  }

  String? get apiKey => _apiKey;
  bool get hasApiKey => _apiKey != null && _apiKey!.isNotEmpty;

  Map<String, String> _buildHeaders() {
    // Las lecturas de Motor IA (chat, búsqueda, voz, health, documentos) se
    // consumen sin token de autenticación en el cliente. Solo las escrituras
    // de administración usan Bearer JWT.
    return {'Content-Type': 'application/json'};
  }

  Map<String, dynamic> _buildBody(
    String pregunta,
    int? grupoId,
    String? termino,
  ) {
    return <String, dynamic>{
      'pregunta': pregunta,
      'limite': 15,
      'umbral': 0.3,
      // `grupo_id` solo cuando hay grupo (wizard EDAN →
      // ApiConfig.grupoIdAsistenteWizard). Sin grupo = chat global,
      // como abre el asistente fuera del wizard.
      'grupo_id': ?grupoId,
      if (termino != null && termino.trim().isNotEmpty) 'termino': termino.trim(),
      'tipo_id': null,
    };
  }

  /// El chat con `grupo_id` responde 404 (grupo inexistente) o 400 (grupo
  /// vacío). En esos casos el asistente NO se rompe: reintenta una vez SIN
  /// grupo ni termino (RAG global). Así funciona aunque el grupo 1 todavía
  /// esté vacío en el servidor que se use (pruebas u oficial).
  static bool _esFalloDeGrupo(int status, int? grupoId) =>
      grupoId != null && (status == 404 || status == 400);

  Stream<String> chatStream({
    required String pregunta,
    int? grupoId,
    String? termino,
    void Function(List<AsistenteFuente> fuentes)? onFuentes,
    void Function(Map<String, AsistenteCita> citas)? onCitas,
  }) async* {
    final body = jsonEncode(_buildBody(pregunta, grupoId, termino));

    final request =
        http.Request('POST', Uri.parse('${ApiConfig.motorIaBaseUrl}/chat'))
          ..headers.addAll({
            ..._buildHeaders(),
            'Accept': 'text/event-stream',
          })
          ..body = body;

    final streamed = await request.send().timeout(
      const Duration(seconds: 60),
      onTimeout: () =>
          throw Exception('Timeout conectando con el motor IA (60s)'),
    );

    if (streamed.statusCode >= 300) {
      final resp = await streamed.stream.bytesToString();
      if (_esFalloDeGrupo(streamed.statusCode, grupoId)) {
        // El grupo no está disponible en ESTE servidor (inexistente o vacío):
        // reintenta UNA vez como chat global para que el asistente no se
        // corte mientras se llena el grupo 1.
        yield* chatStream(
          pregunta: pregunta,
          onFuentes: onFuentes,
          onCitas: onCitas,
        );
        return;
      }
      throw Exception(
        'Error MotorIA ${streamed.statusCode}: ${_extraerDetail(resp)}',
      );
    }

    var buffer = '';
    await for (final chunk in streamed.stream.transform(utf8.decoder)) {
      buffer += chunk;
      while (true) {
        final idx = buffer.indexOf('\n');
        if (idx < 0) break;
        final linea = buffer.substring(0, idx).trim();
        buffer = buffer.substring(idx + 1);
        if (!linea.startsWith('data:')) continue;
        final payload = linea.substring(5).trim();
        if (payload.isEmpty) continue;
        String? errorDelMotor;
        try {
          final json = jsonDecode(payload) as Map<String, dynamic>;
          final type = json['type'] as String?;
          if (type == 'token') {
            final content = json['content'] as String?;
            if (content != null && content.isNotEmpty) {
              yield content;
            }
          } else if (type == 'error') {
            // El motor manda el fallo DENTRO del stream (p. ej. "todos los
            // proveedores LLM están deshabilitados"). Sin esto la app se
            // quedaba en silencio y mostraba "no se obtuvo respuesta".
            final msg = json['content'] as String?;
            errorDelMotor = (msg != null && msg.isNotEmpty)
                ? msg
                : 'El motor IA reportó un error.';
          } else if (type == 'done') {
            final fuentes = (json['fuentes'] as List<dynamic>? ?? [])
                .map((e) =>
                    AsistenteFuente.fromJson(Map<String, dynamic>.from(e)))
                .toList();
            final citas = (json['citas'] as Map<String, dynamic>? ?? {})
                .map(
                  (k, v) => MapEntry(
                    k,
                    AsistenteCita.fromJson(Map<String, dynamic>.from(v)),
                  ),
                );
            onFuentes?.call(fuentes);
            onCitas?.call(citas);
            return;
          }
        } catch (_) {}
        // Fuera del try/catch de parseo: si no, el `catch (_)` se comería el
        // error del motor y el chat quedaría mudo.
        if (errorDelMotor != null) {
          throw Exception(errorDelMotor);
        }
      }
    }
  }

  Future<RagChatResponse> chat({
    required String pregunta,
    int? grupoId,
    String? termino,
  }) async {
    final body = jsonEncode(_buildBody(pregunta, grupoId, termino));

    final response = await http
        .post(
          Uri.parse('${ApiConfig.motorIaBaseUrl}/chat'),
          headers: _buildHeaders(),
          body: body,
        )
        .timeout(
          const Duration(seconds: 60),
          onTimeout: () => throw Exception('Timeout MotorIA (60s)'),
        );

    if (response.statusCode >= 300) {
      if (_esFalloDeGrupo(response.statusCode, grupoId)) {
        // Mismo criterio que el stream: grupo caído/vacío → reintento global.
        return chat(pregunta: pregunta);
      }
      throw Exception(
        'Error MotorIA ${response.statusCode}: ${_extraerDetail(response.body)}',
      );
    }

    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final texto =
        json['respuesta'] as String? ?? json['content'] as String? ?? '';
    return RagChatResponse(texto: texto);
  }

  String _extraerDetail(String resp) {
    try {
      final json = jsonDecode(resp);
      if (json is Map<String, dynamic>) {
        final detail = json['detail'];
        if (detail is String && detail.isNotEmpty) return detail;
      }
    } catch (_) {}
    return resp.isEmpty ? 'Sin detalle' : resp;
  }
}