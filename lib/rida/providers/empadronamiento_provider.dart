import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/familia.dart';
import '../models/integrante.dart';
import '../models/rida_evento.dart';
import '../models/rida_registro.dart';
import '../providers/sync_provider.dart';
import '../services/api_service.dart';
import '../services/database_helper.dart';
import '../services/rida_service.dart';
import '../utils/offline_id.dart';
import '../utils/rida_texto.dart';

/// Provider del empadronamiento: formulario → familias → integrantes/necesidades.
///
/// **Ninguna acción toca la red.** Todo se guarda en SQLite y se encola para el
/// siguiente sync manual; solo la lectura inicial del formulario pide red.
class EmpadronamientoProvider extends ChangeNotifier {
  EmpadronamientoProvider._();

  static final EmpadronamientoProvider instance = EmpadronamientoProvider._();

  RidaDatabaseHelper get _db => RidaDatabaseHelper.instance;
  RidaService get _service => RidaService.instance;
  RidaSyncProvider get _sync => RidaSyncProvider.instance;

  // --- estado de la pantalla de formulario ---
  int? _idFormulario;
  LocalidadFormulario? _localidad;
  FormularioRida? _formulario;
  List<Familia> _familias = const [];
  bool _cargando = false;
  String? _error;

  // --- estado de la pantalla de familia ---
  String? _idFamiliaAbierta;
  Familia? _familiaAbierta;
  List<Necesidad> _necesidades = const [];
  bool _guardando = false;

  // --- getters ---
  int? get idFormulario => _idFormulario;
  LocalidadFormulario? get localidad => _localidad;
  FormularioRida? get formulario => _formulario;
  List<Familia> get familias => _familias;
  bool get cargando => _cargando;
  bool get guardando => _guardando;
  String? get error => _error;
  String? get idFamiliaAbierta => _idFamiliaAbierta;
  Familia? get familiaAbierta => _familiaAbierta;
  List<Necesidad> get necesidades => _necesidades;

  int get totalIntegrantes =>
      _familias.fold(0, (suma, f) => suma + f.totalIntegrantes);

  bool get hayFamilias => _familias.isNotEmpty;

  // --- navegación interna ---

  /// Abre el formulario de una localidad.
  ///
  /// [forzarRed] recarga desde el servidor (pull-to-refresh con internet); sin
  /// ese flag solo se lee la caché, para que la pantalla abra al instante.
  Future<void> abrirFormulario(
    LocalidadFormulario localidad, {
    bool forzarRed = false,
  }) async {
    _idFormulario = localidad.idFormulario;
    _localidad = localidad;
    _familiaAbierta = null;
    _idFamiliaAbierta = null;
    _necesidades = const [];
    _cargando = true;
    _error = null;
    notifyListeners();

    try {
      _formulario = await _service.obtenerFormulario(
        localidad.idFormulario,
        forzarRed: forzarRed,
      );
      _familias = await _service.familiasDe(
        localidad.idFormulario,
        forzarRed: forzarRed,
      );
    } on RidaApiException catch (e) {
      _error = e.message;
    } finally {
      _cargando = false;
      notifyListeners();
    }
  }

  void cerrarFormulario() {
    _idFormulario = null;
    _localidad = null;
    _formulario = null;
    _familias = const [];
    _familiaAbierta = null;
    _idFamiliaAbierta = null;
    _necesidades = const [];
    notifyListeners();
  }

  /// Abre el detalle de una familia y carga sus necesidades.
  Future<void> abrirFamilia(String idFamiliaOff) async {
    _idFamiliaAbierta = idFamiliaOff;
    _familiaAbierta = null;
    _necesidades = const [];
    _cargando = true;
    notifyListeners();

    _familiaAbierta = await _db.leerFamilia(idFamiliaOff);
    if (_familiaAbierta != null && _familiaAbierta!.idFamilia != null) {
      _necesidades = await _db.leerNecesidades(idFamiliaOff);
      // Intenta refrescar del servidor si hay red, sin bloquear la pantalla.
      unawaited(_refrescarNecesidadesRemotas(_familiaAbierta!.idFamilia!));
    }
    _cargando = false;
    notifyListeners();
  }

  Future<void> _refrescarNecesidadesRemotas(int idFamiliaServidor) async {
    try {
      final remotas = await _service.necesidadesDeFamilia(
        idFamiliaServidor,
        forzarRed: true,
      );
      if (remotas.isEmpty || _idFamiliaAbierta == null) return;
      _necesidades = await _db.leerNecesidades(_idFamiliaAbierta!);
      notifyListeners();
    } on RidaApiException {
      // Offline: se conserva lo local.
    }
  }

  void cerrarFamilia() {
    _idFamiliaAbierta = null;
    _familiaAbierta = null;
    _necesidades = const [];
    notifyListeners();
  }

  // --- escritura local: familia ---

  /// Crea una familia nueva en el formulario abierto.
  ///
  /// Genera el UUID de familia y de ubicación: ambos viajan al sync.
  Future<String?> agregarFamilia({
    int? idEdanLocalidad,
    String? observacion,
    UbicacionFamilia? ubicacion,
  }) async {
    final formulario = _idFormulario;
    if (formulario == null) return null;
    _guardando = true;
    notifyListeners();

    try {
      final ahora = DateTime.now();
      final familia = Familia(
        idFamiliaOff: OfflineId.generar(),
        uuidFamilia: OfflineId.generar(),
        idFormulario: formulario,
        idEdanLocalidad: idEdanLocalidad ?? _formulario?.idEdanLocalidad,
        observacion: observacion,
        localidadNombre: _localidad?.localidad ?? '',
        fechaCreacion: ahora.toIso8601String(),
      );

      await _db.guardarFamilia(
        familia,
        op: SyncOp.crear,
        ubicacion:
            ubicacion ??
            UbicacionFamilia(
              idUbicacionOff: OfflineId.generar(),
              uuidUbicacion: OfflineId.generar(),
            ),
      );

      await _trasGuardar();
      return familia.idFamiliaOff;
    } finally {
      _guardando = false;
      notifyListeners();
    }
  }

  /// Actualiza datos de una familia (observación / ubicación).
  Future<void> actualizarFamilia(
    String idFamiliaOff, {
    String? observacion,
    UbicacionFamilia? ubicacion,
  }) async {
    final actual = await _db.leerFamilia(idFamiliaOff);
    if (actual == null) return;
    _guardando = true;
    notifyListeners();

    try {
      final actualizada = actual.copyWith(observacion: observacion);
      await _db.guardarFamilia(
        actualizada,
        op: actual.sincronizada ? SyncOp.actualizar : SyncOp.crear,
        ubicacion: ubicacion,
      );
      await _trasGuardar();
    } finally {
      _guardando = false;
      notifyListeners();
    }
  }

  /// Elimina una familia y todo su contenido. Requiere confirmación en la UI.
  Future<void> eliminarFamilia(String idFamiliaOff) async {
    await _db.marcarEliminacionFamilia(idFamiliaOff);
    await _trasGuardar();
    if (_idFamiliaAbierta == idFamiliaOff) cerrarFamilia();
  }

  // --- escritura local: integrantes ---

  /// Agrega un integrante a una familia.
  Future<String?> agregarIntegrante({
    required String idFamiliaOff,
    required String nombre,
    required String apellido,
    String? numeroDocumento,
    String tipoDocumento = 'CARNET',
    String? fechaNacimiento,
    String? sexo,
    int? idParentesco,
    bool esJefe = false,
    int? idDiscapacidad,
    int? gestanteSemanas,
    int? lactanteMeses,
    String? telefono,
  }) async {
    final familia = await _db.leerFamilia(idFamiliaOff);
    if (familia == null) return null;
    _guardando = true;
    notifyListeners();

    try {
      final integrante = Integrante(
        idIntegranteOff: OfflineId.generar(),
        uuidIntegrante: OfflineId.generar(),
        uuidFamilia: familia.uuidFamilia,
        idFamilia: familia.idFamilia,
        nombre: nombre,
        apellido: apellido,
        numeroDocumento: numeroDocumento,
        tipoDocumento: tipoDocumento,
        fechaNacimiento: fechaNacimiento,
        sexo: sexo,
        idParentesco: idParentesco,
        esJefe: esJefe,
        idDiscapacidad: idDiscapacidad,
        gestanteSemanas: gestanteSemanas,
        lactanteMeses: lactanteMeses,
        telefono: telefono,
        fechaCreacion: DateTime.now().toIso8601String(),
      );
      await _db.guardarIntegrante(
        integrante,
        idFamiliaOff: idFamiliaOff,
        op: SyncOp.crear,
        idFormulario: _idFormulario,
      );
      await _trasGuardar();
      return integrante.idIntegranteOff;
    } finally {
      _guardando = false;
      notifyListeners();
    }
  }

  /// Actualiza un integrante existente.
  ///
  /// Los campos que llegan en `null` se **limpian**: si el usuario quita una
  /// discapacidad o una gestación, no debe quedar el valor anterior.
  Future<void> actualizarIntegrante(
    String idIntegranteOff,
    String idFamiliaOff, {
    String? nombre,
    String? apellido,
    String? numeroDocumento,
    String? tipoDocumento,
    String? fechaNacimiento,
    String? sexo,
    int? idParentesco,
    bool? esJefe,
    int? idDiscapacidad,
    int? gestanteSemanas,
    int? lactanteMeses,
    String? telefono,
  }) async {
    final familia = await _db.leerFamilia(idFamiliaOff);
    final actuales = await _db.leerIntegrantes(idFamiliaOff);
    final actual = actuales
        .where((i) => i.idIntegranteOff == idIntegranteOff)
        .firstOrNull;
    if (actual == null || familia == null) return;
    _guardando = true;
    notifyListeners();

    try {
      final actualizado = actual.copyWith(
        nombre: nombre,
        apellido: apellido,
        numeroDocumento: numeroDocumento,
        tipoDocumento: tipoDocumento,
        fechaNacimiento: fechaNacimiento,
        sexo: sexo,
        idParentesco: idParentesco,
        esJefe: esJefe,
        idDiscapacidad: idDiscapacidad,
        limpiarDiscapacidad: idDiscapacidad == null,
        gestanteSemanas: gestanteSemanas,
        lactanteMeses: lactanteMeses,
        limpiarGestacion: gestanteSemanas == null && lactanteMeses == null,
        telefono: telefono,
      );
      await _db.guardarIntegrante(
        actualizado,
        idFamiliaOff: idFamiliaOff,
        op: actual.sincronizado ? SyncOp.actualizar : SyncOp.crear,
        idFormulario: _idFormulario,
      );
      await _trasGuardar();
    } finally {
      _guardando = false;
      notifyListeners();
    }
  }

  /// Elimina un integrante y su operación de sync.
  Future<void> eliminarIntegrante(
    String idIntegranteOff,
    String idFamiliaOff,
  ) async {
    final actuales = await _db.leerIntegrantes(idFamiliaOff);
    final actual = actuales
        .where((i) => i.idIntegranteOff == idIntegranteOff)
        .firstOrNull;
    if (actual == null) return;
    if (actual.sincronizado) {
      await _db.marcarEliminacion(
        tablaIntegrante,
        idIntegranteOff,
        idFamiliaOff: idFamiliaOff,
        idFormulario: _idFormulario,
      );
    } else {
      // Nunca llegó al servidor: se borra limpio.
      await _db.eliminarIntegrante(idIntegranteOff);
    }
    await _trasGuardar();
  }

  // --- escritura local: necesidades ---

  /// Agrega una necesidad a una familia.
  Future<void> agregarNecesidad({
    required String idFamiliaOff,
    required int idArticulo,
    required int idCategoriaAyuda,
    required String cantidad,
    int prioridad = 3,
    String articuloNombre = '',
    String articuloCodigo = '',
    String categoriaNombre = '',
    String? unidadMedida,
  }) async {
    final familia = await _db.leerFamilia(idFamiliaOff);
    if (familia == null) return;
    _guardando = true;
    notifyListeners();

    try {
      final necesidad = Necesidad(
        idNecesidadOff: OfflineId.generar(),
        uuidNecesidad: OfflineId.generar(),
        idFamilia: familia.idFamilia,
        idFormulario: _idFormulario,
        idFamiliaOff: idFamiliaOff,
        uuidFamilia: familia.uuidFamilia,
        idArticulo: idArticulo,
        idCategoriaAyuda: idCategoriaAyuda,
        articuloNombre: articuloNombre,
        articuloCodigo: articuloCodigo,
        categoriaNombre: categoriaNombre,
        unidadDeMedida: unidadMedida,
        cantidad: cantidad,
        prioridad: prioridad,
        fechaCreacion: DateTime.now().toIso8601String(),
      );
      await _db.guardarNecesidad(
        necesidad,
        idFamiliaOff: idFamiliaOff,
        op: SyncOp.crear,
        idFormulario: _idFormulario,
      );
      await _trasGuardar();
    } finally {
      _guardando = false;
      notifyListeners();
    }
  }

  /// Marca una necesidad como entregada o pendiente.
  Future<void> alternarNecesidad(Necesidad necesidad) async {
    final idFamiliaOff = necesidad.idFamiliaOff;
    if (idFamiliaOff == null) return;
    _guardando = true;
    notifyListeners();

    try {
      await _db.guardarNecesidad(
        necesidad.copyWith(estado: !necesidad.estado),
        idFamiliaOff: idFamiliaOff,
        op: necesidad.sincronizada ? SyncOp.actualizar : SyncOp.crear,
        idFormulario: _idFormulario,
      );
      await _trasGuardar();
    } finally {
      _guardando = false;
      notifyListeners();
    }
  }

  Future<void> eliminarNecesidad(Necesidad necesidad) async {
    final idFamiliaOff = necesidad.idFamiliaOff;
    if (idFamiliaOff == null) return;
    if (necesidad.sincronizada) {
      await _db.marcarEliminacion(
        tablaNecesidad,
        necesidad.idNecesidadOff!,
        idFamiliaOff: idFamiliaOff,
        idFormulario: _idFormulario,
      );
    } else {
      await _db.eliminarNecesidad(necesidad.idNecesidadOff!);
    }
    await _trasGuardar();
  }

  // --- búsqueda global ---

  /// Busca personas en el alcance del usuario. Requiere red.
  Future<List<PersonaEncontrada>> buscarPersonas(
    String termino,
    ScopeGeo scope,
  ) => _service.buscarPersonas(termino, scope);

  // --- interno ---

  /// Recarga lo visible y actualiza el badge de sync.
  Future<void> _trasGuardar() async {
    final formulario = _idFormulario;
    if (formulario != null) {
      _familias = await _db.leerFamilias(formulario);
    }
    final idFam = _idFamiliaAbierta;
    if (idFam != null) {
      _familiaAbierta = await _db.leerFamilia(idFam);
      _necesidades = await _db.leerNecesidades(idFam);
    }
    await _sync.registrarOperacion();
    notifyListeners();
  }

  void limpiarError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }
}
