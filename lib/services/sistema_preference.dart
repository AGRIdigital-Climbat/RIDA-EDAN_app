import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_sistemas.dart';

/// Persiste el último sistema usado para poder restaurar su sesión al
/// arrancar la app (mantener la sesión abierta).
class SistemaPreference {
  SistemaPreference._();

  static const String _kUltimoSistema = 'ultimo_sistema_app';

  /// Entorno de servidor que corresponde a cada sistema.
  static bool esPruebas(SistemaApp sistema) =>
      sistema == SistemaApp.edanPruebas;

  static SistemaApp desdeEntorno({required bool pruebas}) =>
      pruebas ? SistemaApp.edanPruebas : SistemaApp.edan;

  static Future<void> guardar(SistemaApp sistema) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kUltimoSistema, sistema.name);
    } catch (_) {
      // No bloquear la navegación si falla el guardado de la preferencia.
    }
  }

  /// Devuelve el último sistema guardado, o `null` si nunca se guardó.
  static Future<SistemaApp?> leer() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = prefs.getString(_kUltimoSistema);
      if (value == null) return null;
      for (final sistema in SistemaApp.values) {
        if (sistema.name == value) return sistema;
      }
    } catch (_) {}
    return null;
  }

  static Future<void> limpiar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kUltimoSistema);
    } catch (_) {}
  }
}
