/// Cálculos de dominio del empadronamiento: edad, vulnerabilidades y estados.
library;

import 'package:intl/intl.dart';

import '../models/catalogos.dart';
import '../models/integrante.dart';

/// Calcula la edad en años a partir de la fecha de nacimiento.
///
/// Ajusta por cumpleaños no alcanzado. Devuelve `null` si la fecha no es válida o
/// si resulta mayor a 120 años.
int? calcularEdad(String? fechaNacimiento) {
  if (fechaNacimiento == null || fechaNacimiento.trim().isEmpty) return null;
  final fecha = DateTime.tryParse(fechaNacimiento.trim());
  if (fecha == null) return null;

  final hoy = DateTime.now();
  var edad = hoy.year - fecha.year;
  final cumpleEsteAnio =
      fecha.month > hoy.month ||
      (fecha.month == hoy.month && fecha.day > hoy.day);
  if (cumpleEsteAnio) edad--;

  if (edad < 0 || edad > 120) return null;
  return edad;
}

/// Etiqueta de edad para la UI.
String edadLabel(int? edad) {
  if (edad == null) return '—';
  if (edad == 0) return 'Menos de 1 año';
  if (edad == 1) return '1 año';
  return '$edad años';
}

/// Formatea una fecha ISO a `dd/mm/yyyy`. Devuelve el original si no parsea.
String formatearFecha(String? iso) {
  if (iso == null || iso.isEmpty) return '—';
  final fecha = DateTime.tryParse(iso);
  if (fecha == null) return iso;
  return DateFormat('dd/MM/yyyy', 'es_BO').format(fecha);
}

/// Formatea fecha + hora a `dd/mm/yyyy hh:mm`.
String formatearFechaHora(String? iso) {
  if (iso == null || iso.isEmpty) return '—';
  final fecha = DateTime.tryParse(iso);
  if (fecha == null) return iso;
  return DateFormat('dd/MM/yyyy HH:mm', 'es_BO').format(fecha);
}

/// Claves de estado del evento RIDA (padre).
///
/// La API devuelve `estado: {id_estado_evento, codigo, nombre}`. En el spec el
/// campo aparece como `id_estado`; en el cable es `id_estado_evento`. Se leen
/// ambos.
enum ClaveEstadoEvento { habilitado, cerrado, anulado }

ClaveEstadoEvento claveEstadoEvento(EstadoRef? estado, {bool anulado = false}) {
  if (anulado) return ClaveEstadoEvento.anulado;
  final codigo = normalizarEstado(estado);
  if (codigo.contains('cerrad')) return ClaveEstadoEvento.cerrado;
  return ClaveEstadoEvento.habilitado;
}

/// Claves de estado del formulario (hijo / localidad).
enum ClaveEstadoFormulario { pendiente, proceso, cerrado }

ClaveEstadoFormulario claveEstadoFormulario(EstadoRef? estado) {
  final codigo = normalizarEstado(estado);
  if (codigo.contains('cerrad')) return ClaveEstadoFormulario.cerrado;
  if (codigo.contains('proceso')) return ClaveEstadoFormulario.proceso;
  return ClaveEstadoFormulario.pendiente;
}

/// Normaliza el código de estado a minúsculas sin acentos.
String normalizarEstado(EstadoRef? estado) {
  if (estado == null) return '';
  final fuente = estado.codigo.isNotEmpty ? estado.codigo : estado.nombre;
  final base = fuente.toLowerCase();
  const desde = 'áàäâãéèëêíìïîóòöôõúùüûñç';
  const hasta = 'aaaaaeeeeiiiiooooouuuunc';
  final buffer = StringBuffer();
  for (final ch in base.split('')) {
    final idx = desde.indexOf(ch);
    buffer.write(idx >= 0 ? hasta[idx] : ch);
  }
  return buffer.toString();
}

/// Etiqueta legible del estado del evento.
String etiquetaEstadoEvento(ClaveEstadoEvento clave) => switch (clave) {
  ClaveEstadoEvento.habilitado => 'Habilitado',
  ClaveEstadoEvento.cerrado => 'Cerrado',
  ClaveEstadoEvento.anulado => 'Anulado',
};

String etiquetaEstadoFormulario(ClaveEstadoFormulario clave) => switch (clave) {
  ClaveEstadoFormulario.pendiente => 'Pendiente',
  ClaveEstadoFormulario.proceso => 'En proceso',
  ClaveEstadoFormulario.cerrado => 'Cerrada',
};

/// Resumen de grupos vulnerables de una familia.
///
/// Alimenta los chips de la tarjeta de familia.
class ResumenVulnerabilidades {
  const ResumenVulnerabilidades({
    required this.jefes,
    required this.gestantes,
    required this.lactantes,
    required this.discapacidad,
    required this.menores,
    required this.adultosMayores,
  });

  final int jefes;
  final int gestantes;
  final int lactantes;
  final int discapacidad;
  final int menores;
  final int adultosMayores;

  static const ResumenVulnerabilidades vacio = ResumenVulnerabilidades(
    jefes: 0,
    gestantes: 0,
    lactantes: 0,
    discapacidad: 0,
    menores: 0,
    adultosMayores: 0,
  );

  bool get hayAlguno =>
      jefes > 0 ||
      gestantes > 0 ||
      lactantes > 0 ||
      discapacidad > 0 ||
      menores > 0 ||
      adultosMayores > 0;

  /// Chips a mostrar: solo los que tienen valor > 0.
  List<(String, int)> toChips() => [
    ('Jefes de hogar', jefes),
    ('Gestantes', gestantes),
    ('Lactantes', lactantes),
    ('Con discapacidad', discapacidad),
    ('Menores de 12', menores),
    ('Adultos mayores', adultosMayores),
  ].where((c) => c.$2 > 0).toList();
}

/// Calcula el resumen de vulnerabilidades de una lista de integrantes.
ResumenVulnerabilidades resumirVulnerabilidades(List<Integrante> integrantes) {
  var jefes = 0;
  var gestantes = 0;
  var lactantes = 0;
  var discapacidad = 0;
  var menores = 0;
  var adultosMayores = 0;

  for (final i in integrantes) {
    if (i.esJefe == true) jefes++;
    if (i.gestanteSemanas != null && i.gestanteSemanas! > 0) gestantes++;
    if (i.lactanteMeses != null && i.lactanteMeses! > 0) lactantes++;
    if (i.idDiscapacidad != null) discapacidad++;

    final edad = calcularEdad(i.fechaNacimiento);
    if (edad != null) {
      if (edad < 12) menores++;
      if (edad >= 60) adultosMayores++;
    }
  }

  return ResumenVulnerabilidades(
    jefes: jefes,
    gestantes: gestantes,
    lactantes: lactantes,
    discapacidad: discapacidad,
    menores: menores,
    adultosMayores: adultosMayores,
  );
}

/// Iniciales para el avatar de un integrante (máx. 2 letras).
String iniciales(String? nombre, String? apellido) {
  final n = (nombre ?? '').trim();
  final a = (apellido ?? '').trim();
  if (n.isEmpty && a.isEmpty) return '?';
  if (a.isEmpty) return n[0].toUpperCase();
  if (n.isEmpty) return a[0].toUpperCase();
  return (n[0] + a[0]).toUpperCase();
}

/// Etiqueta legible del sexo.
String etiquetaSexo(String? sexo) => switch (sexo?.toUpperCase()) {
  'M' => 'Masculino',
  'F' => 'Femenino',
  _ => '—',
};

/// El único tipo de documento de la web era `CARNET` por defecto; se mantiene.
const List<String> tiposDocumento = ['CARNET', 'CERTIFICADO'];

String etiquetaTipoDocumento(String? tipo) => switch (tipo?.toUpperCase()) {
  'CARNET' => 'Cédula de identidad',
  'CERTIFICADO' => 'Certificado de nacimiento',
  _ => 'Documento',
};
