import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../utils/rida_texto.dart';

/// Error de negocio devuelto por la API en formato `{success:false, message}`.
class RidaApiException implements Exception {
  RidaApiException(this.message, {this.statusCode, this.data});

  final String message;
  final int? statusCode;
  final dynamic data;

  bool get esSinConexion => statusCode == null;

  @override
  String toString() => message;
}

/// Error de sesión expirada: dispara el logout.
class RidaSesionExpiradaException extends RidaApiException {
  RidaSesionExpiradaException()
    : super('Tu sesión expiró. Vuelve a iniciar sesión.', statusCode: 401);
}

/// Cliente HTTP único de la app.
///
/// - Inyecta `Authorization: Bearer <token>`.
/// - Decodifica **siempre** como UTF-8 explícito: la API responde
///   `application/json` sin `charset`, y dejarlo al criterio del cliente rompe
///   los acentos.
/// - Envuelve `{success, message, data, total}` y normaliza a listas.
class RidaApiService {
  RidaApiService._();

  static final RidaApiService instance = RidaApiService._();

  final http.Client _client = http.Client();
  String? _token;

  /// Se invoca cuando el servidor responde 401, para propagar el logout.
  void Function()? onSesionExpirada;

  void setToken(String? token) => _token = token;

  String? get token => _token;

  bool get tieneToken => _token != null && _token!.isNotEmpty;

  void dispose() => _client.close();

  // --- helpers de payload ---------------------------------------------------

  /// Desenvuelve `data`. La API devuelve lista u objeto según el endpoint.
  dynamic _unwrap(Map<String, dynamic> body) {
    final data = body['data'];
    return data ?? body;
  }

  /// Normaliza a `List<Map<String, dynamic>>`.
  List<Map<String, dynamic>> _asLista(dynamic data) {
    if (data is List) {
      return data
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .toList();
    }
    if (data is Map) return [data.cast<String, dynamic>()];
    return const [];
  }

  /// Elimina `null` y cadenas vacías de un mapa de query.
  Map<String, dynamic> limpiar(Map<String, dynamic> params) {
    final out = <String, dynamic>{};
    params.forEach((k, v) {
      if (v == null) return;
      if (v is String && v.trim().isEmpty) return;
      out[k] = v;
    });
    return out;
  }

  Map<String, String> _queryHeaders(Map<String, dynamic> params) {
    final limpios = limpiar(params);
    return limpios.map((k, v) => MapEntry(k, v.toString()));
  }

  Map<String, String> _headers({bool json = true}) => {
    'accept': 'application/json',
    if (json) 'Content-Type': 'application/json',
    if (tieneToken) 'Authorization': 'Bearer $_token',
  };

  /// Decodifica UTF-8 explícito y valida el envoltorio de la API.
  Map<String, dynamic> _decode(http.Response res) {
    final texto = utf8.decode(res.bodyBytes);
    Map<String, dynamic> body;
    try {
      final parsed = jsonDecode(texto);
      body = parsed is Map
          ? parsed.cast<String, dynamic>()
          : <String, dynamic>{'data': parsed};
    } on FormatException {
      throw RidaApiException(
        'Respuesta inválida del servidor.',
        statusCode: res.statusCode,
      );
    }

    if (res.statusCode >= 400) {
      if (res.statusCode == 401) {
        onSesionExpirada?.call();
        throw RidaSesionExpiradaException();
      }
      final msg =
          (body['message'] ??
                  body['detail'] ??
                  body['error'] ??
                  'Error ${res.statusCode}')
              .toString();
      throw RidaApiException(msg, statusCode: res.statusCode, data: body['data']);
    }

    if (body['success'] == false) {
      throw RidaApiException(
        (body['message'] ?? 'La operación no se pudo completar').toString(),
        statusCode: res.statusCode,
        data: body['data'],
      );
    }

    return (repararJson(body) as Map).cast<String, dynamic>();
  }

  /// Convierte errores de red en mensajes legibles para el usuario.
  RidaApiException _redError(Object e) {
    if (e is RidaApiException) return e;
    if (e is SocketException ||
        e is http.ClientException ||
        e is TimeoutException) {
      return RidaApiException('Sin conexión al servidor. Verifica tu red.');
    }
    return RidaApiException('Ocurrió un error inesperado: $e');
  }

  // --- verbos ---------------------------------------------------------------

  Future<Map<String, dynamic>> getJson(
    String url, {
    Map<String, dynamic>? params,
  }) async {
    try {
      final uri = Uri.parse(
        url,
      ).replace(queryParameters: params == null ? null : _queryHeaders(params));
      final res = await _client
          .get(uri, headers: _headers(json: false))
          .timeout(ApiConfig.timeout);
      return _decode(res);
    } catch (e) {
      throw _redError(e);
    }
  }

  Future<Map<String, dynamic>> postJson(
    String url, {
    Map<String, dynamic>? body,
    Map<String, dynamic>? params,
  }) async {
    try {
      final uri = Uri.parse(
        url,
      ).replace(queryParameters: params == null ? null : _queryHeaders(params));
      final res = await _client
          .post(uri, headers: _headers(), body: jsonEncode(body ?? const {}))
          .timeout(ApiConfig.timeout);
      return _decode(res);
    } catch (e) {
      throw _redError(e);
    }
  }

  Future<Map<String, dynamic>> putJson(
    String url, {
    Map<String, dynamic>? body,
    Map<String, dynamic>? params,
  }) async {
    try {
      final uri = Uri.parse(
        url,
      ).replace(queryParameters: params == null ? null : _queryHeaders(params));
      final res = await _client
          .put(uri, headers: _headers(), body: jsonEncode(body ?? const {}))
          .timeout(ApiConfig.timeout);
      return _decode(res);
    } catch (e) {
      throw _redError(e);
    }
  }

  Future<Map<String, dynamic>> deleteJson(
    String url, {
    Map<String, dynamic>? body,
    Map<String, dynamic>? params,
  }) async {
    try {
      final uri = Uri.parse(
        url,
      ).replace(queryParameters: params == null ? null : _queryHeaders(params));
      final res = await _client
          .delete(uri, headers: _headers(), body: jsonEncode(body ?? const {}))
          .timeout(ApiConfig.timeout);
      return _decode(res);
    } catch (e) {
      throw _redError(e);
    }
  }

  // --- verbos de conveniencia ----------------------------------------------

  /// Devuelve el envoltorio completo (para leer `total`).
  Future<(List<Map<String, dynamic>>, int?)> getLista(
    String url, {
    Map<String, dynamic>? params,
  }) async {
    final body = await getJson(url, params: params);
    final total = body['total'];
    return (_asLista(_unwrap(body)), total is int ? total : null);
  }

  /// Devuelve solo la lista.
  Future<List<Map<String, dynamic>>> getItems(
    String url, {
    Map<String, dynamic>? params,
  }) async => (await getLista(url, params: params)).$1;

  /// Devuelve solo el objeto `data`.
  Future<Map<String, dynamic>> getObjeto(
    String url, {
    Map<String, dynamic>? params,
  }) async {
    final body = await getJson(url, params: params);
    final data = _unwrap(body);
    if (data is Map) return data.cast<String, dynamic>();
    return const {};
  }
}
