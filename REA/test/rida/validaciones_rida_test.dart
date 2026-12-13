import 'package:flutter_test/flutter_test.dart';
import 'package:rea/rida/utils/rida_validacion.dart';

void main() {
  group('ValidadorIntegrante', () {
    test('normaliza documentos para comparar duplicados', () {
      expect(
        ValidadorIntegrante.normalizarDocumento(' 1.234.567-LP '),
        '1234567LP',
      );
      expect(
        ValidadorIntegrante.normalizarDocumento('1 234 567 lp'),
        '1234567LP',
      );
      expect(ValidadorIntegrante.normalizarDocumento(null), isEmpty);
    });

    test('separa apellido completo en paterno y materno', () {
      final a = ValidadorIntegrante.separarApellido('Chávez Rojas');
      expect(a.paterno, 'Chávez');
      expect(a.materno, 'Rojas');

      final b = ValidadorIntegrante.separarApellido('Chávez');
      expect(b.paterno, 'Chávez');
      expect(b.materno, isEmpty);

      final c = ValidadorIntegrante.separarApellido('  ');
      expect(c.paterno, isEmpty);
      expect(c.materno, isEmpty);
    });

    test('exige nombres, apellidos y parentesco', () {
      final errores = ValidadorIntegrante.validar(
        nombre: ' ',
        apellido: '',
        idParentesco: null,
      );
      expect(errores.containsKey('nombre'), isTrue);
      expect(errores.containsKey('apellido'), isTrue);
      expect(errores.containsKey('idParentesco'), isTrue);
    });

    test('rechaza fecha de nacimiento futura', () {
      final futura = DateTime.now().add(const Duration(days: 2));
      final errores = ValidadorIntegrante.validar(
        nombre: 'Ana',
        apellido: 'Pérez',
        idParentesco: 1,
        fechaNacimiento: futura.toIso8601String(),
      );
      expect(errores['fechaNacimiento'], contains('futura'));
    });

    test('acepta una fecha pasada válida', () {
      final errores = ValidadorIntegrante.validar(
        nombre: 'Ana',
        apellido: 'Pérez',
        idParentesco: 1,
        fechaNacimiento: '1990-05-20',
      );
      expect(errores, isEmpty);
    });

    test('gestación no aplica en sexo masculino', () {
      final errores = ValidadorIntegrante.validar(
        nombre: 'Luis',
        apellido: 'Gómez',
        idParentesco: 1,
        sexo: 'M',
        gestanteSemanas: 12,
      );
      expect(errores['gestanteSemanas'], isNotNull);
    });

    test('rechaza tipo de documento fuera de la lista local', () {
      final errores = ValidadorIntegrante.validar(
        nombre: 'Ana',
        apellido: 'Pérez',
        idParentesco: 1,
        tipoDocumento: 'OTRO',
      );
      expect(errores['tipoDocumento'], isNotNull);
    });
  });

  group('ValidadorNecesidad', () {
    test('acepta una necesidad con categoría', () {
      final errores = ValidadorNecesidad.validar(idCategoriaAyuda: 1);
      expect(errores, isEmpty);
    });

    test('exige la categoría', () {
      final errores = ValidadorNecesidad.validar(idCategoriaAyuda: null);
      expect(errores['idCategoriaAyuda'], isNotNull);

      final vacio = ValidadorNecesidad.validar();
      expect(vacio['idCategoriaAyuda'], isNotNull);
    });
  });
}
