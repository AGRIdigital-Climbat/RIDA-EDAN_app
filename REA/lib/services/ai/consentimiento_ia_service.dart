import 'package:shared_preferences/shared_preferences.dart';

/// Consentimiento informado para el uso del asistente de IA (requisito App Store
/// Guideline 5.1.2(i) / privacidad). Se solicita antes del primer uso y se puede
/// revocar desde Ajustes.
class ConsentimientoIAService {
  ConsentimientoIAService._();
  static final ConsentimientoIAService instance = ConsentimientoIAService._();

  static const String _kAceptado = 'ia_consent_aceptado_v1';
  static const String _kFecha = 'ia_consent_fecha_v1';
  static const String version = 'v1';

  Future<bool> estaAceptado() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kAceptado) ?? false;
  }

  Future<void> aceptar() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAceptado, true);
    await prefs.setString(_kFecha, DateTime.now().toIso8601String());
  }

  Future<void> revocar() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kAceptado);
    await prefs.remove(_kFecha);
  }
}
