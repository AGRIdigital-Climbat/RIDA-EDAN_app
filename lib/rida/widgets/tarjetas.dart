import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config/theme.dart';
import '../models/familia.dart';
import '../models/integrante.dart';
import '../models/rida_evento.dart';
import '../models/rida_registro.dart';
import '../utils/offline_id.dart';
import 'base.dart';

final DateFormat _fechaCorta = DateFormat('dd/MM/yyyy');

String _fecha(String? iso) {
  if (iso == null || iso.isEmpty) return '—';
  final d = DateTime.tryParse(iso);
  if (d == null) return '—';
  return _fechaCorta.format(d);
}

/// Tarjeta de un EDAN aprobado en la lista del tab RIDA.
///
/// La tarjeta **no** expone un botón dentro: toda la tarjeta es pulsable y el
/// destino depende del estado. Un solo blanco, una sola decisión, sin
/// adivinar cuál de los dos botones hay que apretar.
class TarjetaEdan extends StatelessWidget {
  const TarjetaEdan({
    super.key,
    required this.edan,
    required this.onTap,
    this.ocupado = false,
    this.nFamiliasRida,
    this.nIntegrantesRida,
    this.nNecesidadesRida,
  });

  final EdanAprobado edan;
  final VoidCallback onTap;
  final bool ocupado;

  /// Métricas del RIDA (empadronamiento), si ya se cargaron. Si son `null`,
  /// se muestran las del EDAN (afectados).
  final int? nFamiliasRida;
  final int? nIntegrantesRida;
  final int? nNecesidadesRida;

  @override
  Widget build(BuildContext context) {
    final paleta = PaletteScope.of(context);
    final porHabilitar = edan.puedeHabilitar;
    final habilitado = edan.ridaHabilitado;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: porHabilitar
            ? BorderSide(
                color: paleta.primary.withValues(alpha: 0.5),
                width: 1.5,
              )
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: ocupado ? null : onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      edan.codigoEdan.isEmpty
                          ? 'EDAN #${edan.idEdan}'
                          : edan.codigoEdan,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (ocupado)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else if (porHabilitar)
                    ChipEstado(
                      texto: 'Por habilitar',
                      color: paleta.accent,
                      icono: Icons.add_circle_outline,
                    )
                  else if (habilitado)
                    ChipEstado(
                      texto: edan.eventoEstadoNombre.isNotEmpty ? edan.eventoEstadoNombre : (edan.abierto ? 'Habilitado' : 'Cerrado'),
                      color: edan.abierto
                          ? AppColors.aprobado
                          : AppColors.cerrado,
                      icono: edan.abierto ? Icons.check_circle : Icons.lock,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    Icons.place,
                    size: 15,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      edan.municipioNombre,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(
                    Icons.event,
                    size: 15,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      [
                        edan.tipoEventoNombre,
                        _fecha(edan.fechaEvento),
                      ].where((e) => e.isNotEmpty && e != '—').join(' · '),
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (nFamiliasRida != null) ...[
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    _MiniDato(icono: Icons.groups, valor: '$nFamiliasRida', texto: 'familias'),
                    _MiniDato(icono: Icons.people, valor: '$nIntegrantesRida', texto: 'personas'),
                    _MiniDato(icono: Icons.list_alt, valor: '$nNecesidadesRida', texto: 'necesidades'),
                  ],
                ),
              ] else
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    _MiniDato(icono: Icons.groups, valor: '${edan.totalFamiliasAfectadas ?? 0}', texto: 'familias'),
                    _MiniDato(icono: Icons.people, valor: '${edan.totalPoblacionAfectada ?? 0}', texto: 'personas'),
                  ],
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                    porHabilitar
                        ? 'Toca para habilitar el RIDA'
                        : habilitado
                        ? 'Toca para ver las localidades'
                        : 'Toca para ver el detalle',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: porHabilitar
                          ? paleta.accent
                          : AppColors.textSecondary,
                    ),
                  ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniDato extends StatelessWidget {
  const _MiniDato({
    required this.icono,
    required this.valor,
    required this.texto,
  });

  final IconData icono;
  final String valor;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, size: 15, color: AppColors.textSecondary),
        const SizedBox(width: 5),
        Text(
          valor,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(width: 3),
        Text(
          texto,
          style: const TextStyle(
            fontSize: 12.5,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

/// Tarjeta de una localidad dentro del detalle del evento.
class TarjetaLocalidad extends StatelessWidget {
  const TarjetaLocalidad({
    super.key,
    required this.localidad,
    required this.onTap,
  });

  final LocalidadFormulario localidad;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final paleta = PaletteScope.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: paleta.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.location_city,
                  color: paleta.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      localidad.localidad.isEmpty
                          ? 'Localidad #${localidad.idFormulario}'
                          : localidad.localidad,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${localidad.nFamilias} familias · '
                      '${localidad.nIntegrantes} personas',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (localidad.estado.codigo.isNotEmpty)
                ChipEstado(
                  texto: localidad.estado.etiqueta,
                  color: AppColors.inProgress,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tarjeta de una familia en la lista del formulario.
class TarjetaFamilia extends StatelessWidget {
  const TarjetaFamilia({
    super.key,
    required this.familia,
    required this.onTap,
    this.onEliminar,
  });

  final Familia familia;
  final VoidCallback onTap;
  final VoidCallback? onEliminar;

  @override
  Widget build(BuildContext context) {
    final jefe = familia.jefe;
    final nombre = jefe == null
        ? 'Familia ${OfflineId.corto(familia.idFamiliaOff)}'
        : '${jefe.nombre} ${jefe.apellido}'.trim();

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      nombre,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (!familia.sincronizada)
                    const ChipEstado(
                      texto: 'Pendiente',
                      color: AppColors.pending,
                      icono: Icons.cloud_upload_outlined,
                    )
                  else if (onEliminar != null)
                    IconButton(
                      onPressed: onEliminar,
                      icon: const Icon(Icons.delete_outline),
                      color: AppColors.error,
                      tooltip: 'Eliminar familia',
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${familia.totalIntegrantes} '
                '${familia.totalIntegrantes == 1 ? 'integrante' : 'integrantes'}'
                '${jefe == null ? ' · sin jefe/a de hogar' : ''}',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              if (jefe?.numeroDocumento != null &&
                  jefe!.numeroDocumento!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.badge,
                      size: 14,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      jefe.numeroDocumento!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
              if ((familia.observacion ?? '').isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.pending.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.notes,
                        size: 14,
                        color: AppColors.pending,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          familia.observacion!,
                          style: const TextStyle(fontSize: 12.5, height: 1.3),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Fila de un integrante dentro de la familia.
class TarjetaIntegrante extends StatelessWidget {
  const TarjetaIntegrante({
    super.key,
    required this.integrante,
    required this.onTap,
    this.onEliminar,
  });

  final Integrante integrante;
  final VoidCallback onTap;
  final VoidCallback? onEliminar;

  @override
  Widget build(BuildContext context) {
    final iniciales = _iniciales(integrante);
    final etiquetas = <Widget>[
      if (integrante.esJefe)
        const ChipEstado(
          texto: 'Jefe/a',
          color: AppColors.aprobado,
          icono: Icons.star,
        ),
      if (integrante.parentescoNombre.isNotEmpty)
        ChipEstado(
          texto: integrante.parentescoNombre,
          color: AppColors.inProgress,
        ),
      if (integrante.discapacidadNombre.isNotEmpty)
        ChipEstado(
          texto: integrante.discapacidadNombre,
          color: AppColors.enRevision,
        ),
      if (integrante.gestanteSemanas != null && integrante.gestanteSemanas! > 0)
        ChipEstado(
          texto: 'Gestante ${integrante.gestanteSemanas} sem',
          color: AppColors.pending,
        ),
      if (!integrante.sincronizado)
        const ChipEstado(
          texto: 'Pendiente',
          color: AppColors.pending,
          icono: Icons.cloud_upload_outlined,
        ),
    ];

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: PaletteScope.of(
                  context,
                ).primary.withValues(alpha: 0.12),
                child: Text(
                  iniciales,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: PaletteScope.of(context).primary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${integrante.nombre} ${integrante.apellido}'.trim(),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (integrante.edad != null) '${integrante.edad} años',
                        if ((integrante.numeroDocumento ?? '').isNotEmpty)
                          integrante.numeroDocumento!,
                      ].join(' · '),
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (etiquetas.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: etiquetas),
                    ],
                  ],
                ),
              ),
              if (onEliminar != null)
                IconButton(
                  onPressed: onEliminar,
                  icon: const Icon(Icons.delete_outline),
                  color: AppColors.error,
                  tooltip: 'Eliminar integrante',
                  visualDensity: VisualDensity.compact,
                )
              else
                const Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  static String _iniciales(Integrante i) {
    final n = i.nombre.trim();
    final a = i.apellido.trim();
    final partes = <String>[];
    if (n.isNotEmpty) partes.add(n[0]);
    if (a.isNotEmpty) partes.add(a[0]);
    return partes.isEmpty ? '?' : partes.join().toUpperCase();
  }
}

/// Fila de una necesidad dentro de la familia, con check de entrega.
class TarjetaNecesidad extends StatelessWidget {
  const TarjetaNecesidad({
    super.key,
    required this.necesidad,
    required this.onAlternar,
    this.onEliminar,
  });

  final Necesidad necesidad;
  final VoidCallback onAlternar;
  final VoidCallback? onEliminar;

  @override
  Widget build(BuildContext context) {
    final entregada = necesidad.entregada;
    final prioridad = necesidad.prioridad;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 1,
      color: entregada ? AppColors.aprobado.withValues(alpha: 0.05) : null,
      child: InkWell(
        onTap: onAlternar,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Checkbox(
                value: entregada,
                onChanged: (_) => onAlternar(),
                activeColor: AppColors.aprobado,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      necesidad.articuloNombre.isEmpty
                          ? 'Artículo #${necesidad.idArticulo}'
                          : necesidad.articuloNombre,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        decoration: entregada
                            ? TextDecoration.lineThrough
                            : null,
                        color: entregada
                            ? AppColors.textSecondary
                            : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${necesidad.cantidad} '
                      '${necesidad.unidadDeMedida ?? "unidad(es)"}'
                      ' · ${ValidadorNecesidadLabel.prioridad(prioridad)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (prioridad == 1 && !entregada)
                const ChipEstado(texto: 'Alta', color: AppColors.error),
              if (onEliminar != null)
                IconButton(
                  onPressed: onEliminar,
                  icon: const Icon(Icons.delete_outline),
                  color: AppColors.error,
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Etiquetas de prioridad, aisladas para no arrastrar el validador a la vista.
class ValidadorNecesidadLabel {
  const ValidadorNecesidadLabel._();

  static String prioridad(int valor) => switch (valor) {
    1 => 'Prioridad alta',
    2 => 'Prioridad media',
    _ => 'Prioridad baja',
  };
}

/// Resultado de búsqueda global de personas.
class TarjetaPersona extends StatelessWidget {
  const TarjetaPersona({super.key, required this.persona, this.onRegistrar});

  final PersonaEncontrada persona;
  final VoidCallback? onRegistrar;

  @override
  Widget build(BuildContext context) {
    final nombreCompleto = '${persona.nombre} ${persona.apellido}'.trim();

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    nombreCompleto,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                if (persona.esJefe)
                  const ChipEstado(
                    texto: 'Jefe/a',
                    color: AppColors.aprobado,
                    icono: Icons.star,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            DatoFila(
              etiqueta: 'Documento',
              valor: persona.numeroDocumento?.isNotEmpty == true
                  ? '${persona.tipoDocumento} ${persona.numeroDocumento}'
                  : 'Sin registro',
              icono: Icons.badge,
            ),
            if (persona.parentescoNombre.isNotEmpty)
              DatoFila(
                etiqueta: 'Parentesco',
                valor: persona.parentescoNombre,
                icono: Icons.account_tree,
              ),
            DatoFila(
              etiqueta: 'Localidad',
              valor: persona.localidadNombre.isEmpty
                  ? '—'
                  : persona.localidadNombre,
              icono: Icons.location_city,
            ),
            DatoFila(
              etiqueta: 'Municipio',
              valor: persona.municipioNombre.isEmpty
                  ? '—'
                  : persona.municipioNombre,
              icono: Icons.place,
            ),
            // Aviso clave: evita empadronar dos veces a la misma persona.
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.inProgress.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.inProgress.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 15,
                    color: AppColors.inProgress,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Ya está empadronada. Verifica antes de volver a '
                      'registrar en otra familia.',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.3,
                        color: AppColors.inProgress,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (onRegistrar != null) ...[
              const SizedBox(height: 12),
              AccionSecundaria(
                texto: 'Usar estos datos',
                icono: Icons.person_add_alt,
                onPressed: onRegistrar,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
