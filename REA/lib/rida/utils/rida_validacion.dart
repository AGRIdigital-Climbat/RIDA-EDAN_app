/// Validaciones del empadronamiento.
///
/// Reglas tomadas del módulo de la web y ajustadas a la respuesta real de la API.
library;

class ValidadorIntegrante {
  const ValidadorIntegrante._();

  /// Tipos de documento aceptados por la API.
  static const List<String> tiposDocumento = [
    'CARNET',
    'CI',
    'DNI',
    'PASAPORTE',
    'LIBRO',
    'PARTIDA',
  ];

  static const int minDocumento = 4;
  static const int maxDocumento = 20;
  static final RegExp _documento = RegExp(r'^[0-9A-Za-zÀ-ÿ/\- .]{4,20}$');
  static final RegExp _soloDocumento = RegExp(r'[^0-9A-Za-zÀ-ÿ/\- .]');

  /// Deja solo los caracteres válidos de un número de documento.
  static String sanearDocumento(String entrada) =>
      entrada.replaceAll(_soloDocumento, '').trim();

  /// Valida el formulario completo. Devuelve un mapa `campo → mensaje`.
  /// Un mapa vacío significa que todo está correcto.
  static Map<String, String> validar({
    required String? nombre,
    required String? apellido,
    String? numeroDocumento,
    String? tipoDocumento,
    String? fechaNacimiento,
    String? sexo,
    int? gestanteSemanas,
    int? lactanteMeses,
    bool esJefeYaRegistrado = false,
  }) {
    final errores = <String, String>{};

    if (nombre == null || nombre.trim().isEmpty) {
      errores['nombre'] = 'El nombre es obligatorio';
    }
    if (apellido == null || apellido.trim().isEmpty) {
      errores['apellido'] = 'El apellido es obligatorio';
    }

    final doc = (numeroDocumento ?? '').trim();
    if (doc.isNotEmpty) {
      if (doc.length < minDocumento || doc.length > maxDocumento) {
        errores['numeroDocumento'] =
            'El número de documento debe tener entre $minDocumento y $maxDocumento caracteres';
      } else if (!_documento.hasMatch(doc)) {
        errores['numeroDocumento'] =
            'El número de documento contiene caracteres no válidos';
      }
    }

    if (tipoDocumento != null &&
        !tiposDocumento.contains(tipoDocumento.toUpperCase())) {
      errores['tipoDocumento'] = 'El tipo de documento no es válido';
    }

    if (sexo != null && sexo.isNotEmpty) {
      final s = sexo.toUpperCase();
      if (s != 'M' && s != 'F') {
        errores['sexo'] = 'El sexo no es válido';
      } else if (s == 'M') {
        // Gestación y lactancia solo aplican a sexo femenino.
        if (gestanteSemanas != null && gestanteSemanas > 0) {
          errores['gestanteSemanas'] =
              'Solo se puede marcar gestación en sexo femenino';
        }
        if (lactanteMeses != null && lactanteMeses > 0) {
          errores['lactanteMeses'] =
              'Solo se puede marcar lactancia en sexo femenino';
        }
      }
    }

    if (fechaNacimiento != null && fechaNacimiento.trim().isNotEmpty) {
      final edad = _edadDesde(fechaNacimiento);
      if (edad == null) {
        errores['fechaNacimiento'] = 'La fecha de nacimiento no es válida';
      } else if (edad > 120) {
        errores['fechaNacimiento'] = 'La fecha de nacimiento no es válida';
      }
    }

    if (gestanteSemanas != null &&
        (gestanteSemanas < 1 || gestanteSemanas > 42)) {
      errores['gestanteSemanas'] =
          'Las semanas de gestación deben estar entre 1 y 42';
    }
    if (lactanteMeses != null && (lactanteMeses < 0 || lactanteMeses > 60)) {
      errores['lactanteMeses'] =
          'Los meses de lactancia deben estar entre 0 y 60';
    }

    if (esJefeYaRegistrado) {
      errores['esJefe'] = 'La familia ya tiene un jefe/a de hogar registrado';
    }

    return errores;
  }

  static int? _edadDesde(String fechaNacimiento) {
    final fecha = DateTime.tryParse(fechaNacimiento.trim());
    if (fecha == null) return null;
    final hoy = DateTime.now();
    var edad = hoy.year - fecha.year;
    if (fecha.month > hoy.month ||
        (fecha.month == hoy.month && fecha.day > hoy.day)) {
      edad--;
    }
    return edad;
  }
}

class ValidadorNecesidad {
  const ValidadorNecesidad._();

  /// `prioridad`: 1 Alta, 2 Media, 3 Baja.
  static const Map<int, String> prioridadLabel = {
    1: 'Alta',
    2: 'Media',
    3: 'Baja',
  };

  static Map<String, String> validar({
    int? idCategoriaAyuda,
    int? idArticulo,
    double? cantidad,
    int? prioridad,
  }) {
    final errores = <String, String>{};
    if (idCategoriaAyuda == null) {
      errores['idCategoriaAyuda'] = 'Selecciona una categoría';
    }
    if (idArticulo == null) {
      errores['idArticulo'] = 'Selecciona un artículo';
    }
    if (cantidad == null || cantidad <= 0) {
      errores['cantidad'] = 'La cantidad debe ser mayor a 0';
    }
    if (prioridad == null || prioridad < 1 || prioridad > 3) {
      errores['prioridad'] = 'La prioridad no es válida';
    }
    return errores;
  }
}
