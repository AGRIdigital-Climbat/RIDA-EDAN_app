import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../config/theme.dart';
import '../models/catalogos.dart';
import '../models/familia.dart';
import '../providers/auth_provider.dart';
import '../utils/offline_id.dart';
import '../widgets/base.dart';

/// Datos capturados al crear una familia.
class NuevaFamiliaDatos {
  const NuevaFamiliaDatos({
    this.idEdanLocalidad,
    this.observacion,
    this.ubicacion,
  });

  final int? idEdanLocalidad;
  final String? observacion;
  final UbicacionFamilia? ubicacion;
}

/// Alta de familia.
///
/// Formulario mínimo a propósito: la identidad de la familia **no** se pide
/// aquí, la genera la app. El bloque de ubicación está **colapsado** porque en
/// Windows no aplica y porque casi siempre se rellena igual para todos; el
/// GPS se captura solo si el usuario lo acepta.
Future<NuevaFamiliaDatos?> mostrarNuevaFamilia(
  BuildContext context, {
  int? idEdanLocalidad,
}) {
  return showModalBottomSheet<NuevaFamiliaDatos>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: PaletteScope.of(context).background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) =>
        envolverRida(_SheetNuevaFamilia(idEdanLocalidad: idEdanLocalidad)),
  );
}

class _SheetNuevaFamilia extends StatefulWidget {
  const _SheetNuevaFamilia({this.idEdanLocalidad});

  final int? idEdanLocalidad;

  @override
  State<_SheetNuevaFamilia> createState() => _SheetNuevaFamiliaState();
}

class _SheetNuevaFamiliaState extends State<_SheetNuevaFamilia> {
  final _observacion = TextEditingController();

  int? _idAlbergue;
  bool _abiertaUbicacion = false;
  bool _capturando = false;
  Position? _posicion;

  /// En Windows no hay GPS: el bloque se limita al tipo de albergue.
  bool get _soportaGps => !Platform.isWindows;

  @override
  void dispose() {
    _observacion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final albergues = RidaAuthProvider.instance.catalogos.albergues;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Registrar familia',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'La familia queda guardada en este equipo. Podrás agregar '
              'integrantes y necesidades en el siguiente paso.',
              style: TextStyle(
                fontSize: 13,
                height: 1.35,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 22),

            CampoRida(
              controller: _observacion,
              etiqueta: 'Observación',
              pista: 'Opcional. Ej: familia shelter en escuela',
              maxLines: 2,
            ),

            // --- Bloque de ubicación, colapsado ---
            _BloqueUbicacion(
              abierto: _abiertaUbicacion,
              soportaGps: _soportaGps,
              idAlbergue: _idAlbergue,
              albergues: albergues,
              posicion: _posicion,
              capturando: _capturando,
              onToggle: () =>
                  setState(() => _abiertaUbicacion = !_abiertaUbicacion),
              onAlbergue: (v) => setState(() => _idAlbergue = v),
              onCapturar: _capturarPosicion,
            ),

            const SizedBox(height: 8),
            AccionPrincipal(
              texto: 'Registrar y continuar',
              icono: Icons.arrow_forward,
              onPressed: _guardar,
            ),
            const SizedBox(height: 8),
            AccionSecundaria(
              texto: 'Cancelar',
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _capturarPosicion() async {
    setState(() => _capturando = true);
    try {
      final pos = await _obtenerPosicion();
      if (!mounted) return;
      setState(() {
        _posicion = pos;
        _capturando = false;
      });
      if (pos == null) {
        mostrarAviso(
          context,
          'No se pudo obtener la ubicación. Puedes registrarla a mano.',
          esError: true,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _capturando = false);
      mostrarAviso(context, 'Ubicación no disponible: $e', esError: true);
    }
  }

  /// Pide permiso y devuelve la posición, o `null` si se rechaza.
  Future<Position?> _obtenerPosicion() async {
    if (!await Geolocator.isLocationServiceEnabled()) return null;

    var permiso = await Geolocator.checkPermission();
    if (permiso == LocationPermission.denied) {
      permiso = await Geolocator.requestPermission();
    }
    if (permiso == LocationPermission.denied ||
        permiso == LocationPermission.deniedForever) {
      return null;
    }

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );
  }

  void _guardar() {
    final observacion = _observacion.text.trim();

    final ubicacion = (_idAlbergue == null && _posicion == null)
        ? null
        : UbicacionFamilia(
            idUbicacionOff: OfflineId.generar(),
            uuidUbicacion: OfflineId.generar(),
            coordenadaLat: _posicion?.latitude,
            coordenadaLon: _posicion?.longitude,
            idCatTipoAlbergue: _idAlbergue,
          );

    Navigator.pop(
      context,
      NuevaFamiliaDatos(
        idEdanLocalidad: widget.idEdanLocalidad,
        observacion: observacion.isEmpty ? null : observacion,
        ubicacion: ubicacion,
      ),
    );
  }
}

/// Bloque colapsable de ubicación y tipo de albergue.
class _BloqueUbicacion extends StatelessWidget {
  const _BloqueUbicacion({
    required this.abierto,
    required this.soportaGps,
    required this.idAlbergue,
    required this.albergues,
    required this.posicion,
    required this.capturando,
    required this.onToggle,
    required this.onAlbergue,
    required this.onCapturar,
  });

  final bool abierto;
  final bool soportaGps;
  final int? idAlbergue;
  final List<ItemCatalogo> albergues;
  final Position? posicion;
  final bool capturando;
  final VoidCallback onToggle;
  final ValueChanged<int?> onAlbergue;
  final VoidCallback onCapturar;

  @override
  Widget build(BuildContext context) {
    final paleta = PaletteScope.of(context);
    final tieneAlbergue = idAlbergue != null || posicion != null;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Icon(Icons.place_outlined, size: 20, color: paleta.primary),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Ubicación y albergue',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (tieneAlbergue)
                    const Icon(
                      Icons.check_circle,
                      size: 18,
                      color: AppColors.aprobado,
                    ),
                  Icon(
                    abierto ? Icons.expand_less : Icons.expand_more,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (abierto) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SelectorRida<int>(
                    etiqueta: 'Tipo de albergue',
                    valor: idAlbergue,
                    icono: Icons.home_work_outlined,
                    pista: 'Selecciona una opción',
                    items: [
                      const DropdownMenuItem<int>(
                        value: null,
                        child: Text('Sin especificar'),
                      ),
                      for (final a in albergues)
                        DropdownMenuItem<int>(
                          value: a.id,
                          child: Text(
                            a.nombre,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: onAlbergue,
                  ),
                  if (soportaGps) ...[
                    const SizedBox(height: 4),
                    OutlinedButton.icon(
                      onPressed: capturando ? null : onCapturar,
                      icon: capturando
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location),
                      label: Text(
                        posicion == null
                            ? 'Capturar mi ubicación'
                            : 'Ubicación capturada · rehacer',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: paleta.primary,
                        side: BorderSide(color: paleta.primary),
                        minimumSize: const Size.fromHeight(kAlturaBoton),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.info_outline,
                          size: 15,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'En computadora la ubicación se registra solo '
                            'con el tipo de albergue.',
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.3,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
