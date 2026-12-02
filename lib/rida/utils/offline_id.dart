import 'dart:math';

import 'package:uuid/uuid.dart';

/// Identidad offline del módulo RIDA.
///
/// Cada registro empadronado lleva un UUID v4 que **se genera una sola vez en el
/// alta** y **nunca cambia**. Es la clave de deduplicación del sync y la que
/// permite reenlazar vínculos offline → ids del servidor.
///
/// | Registro    | Campo                |
/// |-------------|----------------------|
/// | Familia     | `id_familia_off`     |
/// | Integrante  | `id_integrante_off`  |
/// | Ubicación   | `id_ubicacion_off`   |
/// | Necesidad   | `id_necesidad_off`   |
///
/// El **formulario raíz no tiene id offline**: se ancla a `id_edan_localidad`,
/// que es UNIQUE en el servidor. La cadena offline arranca en la familia.
///
/// Formato: UUID v4 plano de 36 caracteres, cabe en `VARCHAR(64)`.
class OfflineId {
  const OfflineId._();

  static const Uuid _uuid = Uuid();

  static final RegExp _uuidV4 = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  /// Genera un UUID v4 nuevo.
  static String generar() => _uuid.v4();

  /// `true` si el valor es un UUID v4 válido.
  static bool esValido(Object? valor) =>
      valor is String && _uuidV4.hasMatch(valor);

  /// Reutiliza el id existente si es válido; si no, genera uno.
  ///
  /// Se usa **únicamente en altas**. En ediciones el id ya fue asignado y debe
  /// viajar tal cual para no romper el deduplicado del sync.
  static String resolver(String? existente) {
    if (existente != null && existente.trim().isNotEmpty) return existente;
    return generar();
  }

  /// Abreviatura para mostrar en la UI: `a1b2c3d4`.
  static String corto(String? id) {
    if (id == null || id.isEmpty) return '—';
    if (id.length <= 8) return id;
    return id.substring(0, 8);
  }
}

/// Sufijo aleatorio para casos donde no se quiere depender del paquete uuid
/// (mantiene el mismo formato de 36 caracteres).
String generarUuidFallback() {
  final rnd = Random.secure();
  final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // variante 10xx
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-'
      '${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-'
      '${hex.substring(16, 20)}-'
      '${hex.substring(20)}';
}
