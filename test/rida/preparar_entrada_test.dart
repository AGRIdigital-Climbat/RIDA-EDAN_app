import 'package:flutter_test/flutter_test.dart';
import 'package:rea/rida/providers/auth_provider.dart';

void main() {
  test('prepararEntrada descarta el estado sinSesion de una entrada anterior', () {
    final auth = RidaAuthProvider.instance;

    // Simula una sesión anterior que terminó (logout/expirada): el singleton
    // conserva sinSesion entre entradas al módulo.
    auth.sesionExpirada();
    expect(auth.estado, EstadoSesion.sinSesion);

    // Al entrar de nuevo a RIDA se descarta ese estado ANTES del primer build,
    // para que el router no rebote al selector cuando la sesión AppREA sigue
    // activa.
    auth.prepararEntrada();
    expect(auth.estado, EstadoSesion.inicializando);
    expect(auth.error, isNull);
  });
}
