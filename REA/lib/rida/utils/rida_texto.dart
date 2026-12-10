/// Normalización de texto y scope geográfico del rol 6.
library;

import 'dart:convert';

/// Normaliza texto para comparaciones: minúsculas y sin acentos.
///
/// Se usa para derivar claves de estado tolerantes (`CERRADO`, `Cerrado`,
/// `cerrada` → `cerrado`).
String normalizar(String? valor) {
  if (valor == null) return '';
  const desde = 'áàäâãéèëêíìïîóòöôõúùüûñç';
  const hasta = 'aaaaaeeeeiiiiooooouuuunc';
  final base = valor.toLowerCase();
  final buffer = StringBuffer();
  for (final ch in base.split('')) {
    final idx = desde.indexOf(ch);
    buffer.write(idx >= 0 ? hasta[idx] : ch);
  }
  return buffer.toString();
}

/// Ordena una lista por nombre, sin distinguir mayúsculas ni acentos.
///
/// Es el orden que espera el usuario en cualquier selector: el `ORDER BY` de
/// SQLite ordena por byte (`Z` antes que `a`, `Á` al final), así que el
/// ordenamiento se hace en Dart con [normalizar].
List<T> ordenarAlfabetico<T>(Iterable<T> items, String Function(T) nombre) {
  final lista = [...items];
  lista.sort((a, b) {
    final na = normalizar(nombre(a));
    final nb = normalizar(nombre(b));
    final cmp = na.compareTo(nb);
    return cmp != 0 ? cmp : nombre(a).compareTo(nombre(b));
  });
  return lista;
}

/// Extrae un nombre legible de una referencia que puede venir como String plano
/// o como objeto `{id, nombre}`.
///
/// Verificado en la API: `tipo_evento` y `departamento` vienen como objeto,
/// mientras `estado` en localidades viene como `estado_codigo` plano.
String nombreDe(dynamic ref) {
  if (ref == null) return '';
  if (ref is String) return ref;
  if (ref is Map) {
    final nombre = ref['nombre'] ?? ref['name'];
    if (nombre != null) return nombre.toString();
    final codigo = ref['codigo'];
    if (codigo != null) return codigo.toString();
    return '';
  }
  return ref.toString();
}

/// Los tres niveles geográficos del alcance del rol 6.
///
/// El backend **ya aplica** scope a `edan-aprobados`, pero **no** a
/// `personas/buscar` (verificado: un UGR de Santa Cruz recibió un integrante de
/// La Paz). Por eso estos valores se envían explícitamente en toda búsqueda.
class ScopeGeo {
  const ScopeGeo({this.idDepartamento, this.idProvincia, this.idMunicipio});

  final int? idDepartamento;
  final int? idProvincia;
  final int? idMunicipio;

  static const ScopeGeo vacio = ScopeGeo();

  bool get tieneAlcance => idMunicipio != null || idProvincia != null;

  /// Parámetros de query para forzar el alcance en el servidor.
  Map<String, dynamic> toQuery() => <String, dynamic>{
    if (idDepartamento != null) 'id_departamento': idDepartamento,
    if (idProvincia != null) 'id_provincia': idProvincia,
    if (idMunicipio != null) 'id_municipio': idMunicipio,
  };
}

/// Formatea una cantidad numérica del backend.
///
/// `cantidad` llega como **string** con patrón decimal (verificado en el spec).
/// Se conservan hasta 3 decimales: en ayuda de emergencia una cantidad como
/// 0.333 kg no debe perder precisión al mostrarse.
String formatCantidad(dynamic valor) {
  if (valor == null) return '0';
  final n = double.tryParse(valor.toString());
  if (n == null) return valor.toString();
  if (n == n.truncateToDouble()) return n.toInt().toString();
  return n
      .toStringAsFixed(3)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

/// Capitaliza la primera letra.
String capitalizar(String? texto) {
  if (texto == null || texto.isEmpty) return '';
  return texto[0].toUpperCase() + texto.substring(1);
}

/// Repara texto con mojibake (UTF-8 leído como Windows-1252/CP1252).
///
/// La API a veces responde cadenas donde los bytes UTF-8 originales fueron
/// interpretados como CP1252. Si el texto no es doble codificación, se devuelve
/// tal cual. Es segura de aplicar a cualquier cadena.
String repararTexto(String texto) {
  if (texto.isEmpty) return texto;
  const cp1252 = <int, int>{
    0x80: 0x20AC, 0x82: 0x201A, 0x83: 0x0192, 0x84: 0x201E, 0x85: 0x2026,
    0x86: 0x2020, 0x87: 0x2021, 0x88: 0x02C6, 0x89: 0x2030, 0x8A: 0x0160,
    0x8B: 0x2039, 0x8C: 0x0152, 0x8E: 0x017D, 0x91: 0x2018, 0x92: 0x2019,
    0x93: 0x201C, 0x94: 0x201D, 0x95: 0x2022, 0x96: 0x2013, 0x97: 0x2014,
    0x98: 0x02DC, 0x99: 0x2122, 0x9A: 0x0161, 0x9B: 0x203A, 0x9C: 0x0153,
    0x9E: 0x017E, 0x9F: 0x0178,
  };
  try {
    final bytes = <int>[];
    for (final u in texto.codeUnits) {
      if (u < 0x80) {
        bytes.add(u);
      } else if (u <= 0xFF) {
        bytes.add(u);
      } else {
        // Carácter fuera de Latin-1: intentar mapeo CP1252 inverso.
        var encontrado = false;
        cp1252.forEach((k, v) {
          if (v == u && !encontrado) {
            bytes.add(k);
            encontrado = true;
          }
        });
        if (!encontrado) return texto; // no es doble codificación
      }
    }
    return utf8.decode(bytes, allowMalformed: false);
  } catch (_) {
    return texto;
  }
}

/// Aplica [repararTexto] recursivamente a un valor JSON.
dynamic repararJson(dynamic valor) {
  if (valor is String) return repararTexto(valor);
  if (valor is Map) {
    return valor.map((k, v) => MapEntry(k.toString(), repararJson(v)));
  }
  if (valor is List) return valor.map(repararJson).toList();
  return valor;
}
