/// Validaciones del empadronamiento.
///
/// Reglas tomadas del módulo de la web y ajustadas a la respuesta real de la API.
library;

class ValidadorIntegrante {
  const ValidadorIntegrante._();

  /// Tipos de documento aceptados por la API.
  ///
  /// La fuente de verdad es el catálogo `cat-tipo-documento-identidad`; esta
  /// lista queda como respaldo/validación offline y para compatibilidad con
  /// registros históricos.
  static const List<String> tiposDocumento = [
    'CARNET',
    'CERTIFICADO',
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

  /// Forma canónica para comparar documentos y detectar duplicados.
  ///
  /// Ignora mayúsculas, espacios, guiones y puntos: "1.234.567 LP" y
  /// "1234567lp" se consideran el mismo documento.
  static String normalizarDocumento(String? documento) =>
      (documento ?? '').trim().toUpperCase().replaceAll(RegExp(r'[\s\-.]'), '');

  /// Separa un apellido completo en paterno y materno.
  ///
  /// Se mantiene por compatibilidad con datos antiguos, pero el formulario ya
  /// captura **Nombres** y **Apellidos** en dos campos.
  static ({String paterno, String materno}) separarApellido(String? apellido) {
    final partes = (apellido ?? '').trim().split(RegExp(r'\s+'));
    if (partes.isEmpty || partes.first.isEmpty) {
      return (paterno: '', materno: '');
    }
    return (
      paterno: partes.first,
      materno: partes.length > 1 ? partes.sublist(1).join(' ') : '',
    );
  }

  /// Valida el formulario completo. Devuelve un mapa `campo → mensaje`.
  /// Un mapa vacío significa que todo está correcto.
  static Map<String, String> validar({
    required String? nombre,
    required String? apellido,
    int? idParentesco,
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
    if (idParentesco == null) {
      errores['idParentesco'] = 'Selecciona el parentesco';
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
      final fecha = DateTime.tryParse(fechaNacimiento.trim());
      final edad = _edadDesde(fechaNacimiento);
      if (fecha == null || edad == null || fecha.isAfter(DateTime.now())) {
        errores['fechaNacimiento'] =
            'La fecha de nacimiento no puede ser futura';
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

  /// Valida que la necesidad tenga categoría.
  ///
  /// El flujo RIDA registra **solo la categoría** de la necesidad; la cantidad,
  /// la unidad y la prioridad las calcula el motor E1 en la web.
  static Map<String, String> validar({int? idCategoriaAyuda}) {
    final errores = <String, String>{};
    if (idCategoriaAyuda == null) {
      errores['idCategoriaAyuda'] = 'Selecciona una categoría';
    }
    return errores;
  }
}
