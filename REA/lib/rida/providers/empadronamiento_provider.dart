import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/catalogos.dart';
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
import '../utils/rida_validacion.dart';
import 'connectivity_provider.dart';

/// Provider del empadronamiento: formulario → familias → integrantes/necesidades.
///
/// **Ninguna escritura toca la red.** Todo se guarda en SQLite y se encola para
/// el siguiente sync manual; solo piden red las lecturas: la inicial del
/// formulario (si no hay caché), el refresco de fondo al abrir una localidad y
/// el pull-to-refresh explícito.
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
    // Al cambiar de localidad no se debe mostrar ni un frame con las familias
    // de la anterior. El pull-to-refresh de la misma localidad conserva la
    // lista visible mientras llega la respuesta.
    if (_idFormulario != localidad.idFormulario) {
      _familias = const [];
    }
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
      // Apertura instantánea con caché lograda: si HAY red, consultar además
      // el servidor en segundo plano para ver si hay familias nuevas, sin
      // obligar al usuario a deslizar para refrescar. (Pull-to-refresh con
      // forzarRed=true ya hace la misma consulta de forma bloqueante.)
      if (!forzarRed && RidaConnectivityProvider.instance.enLinea) {
        unawaited(_refrescarFormularioRemoto(localidad.idFormulario));
      }
    }
  }

  /// Consulta el formulario al servidor en segundo plano y refleja en pantalla
  /// las familias que existan allí (el servicio persiste lo remoto en SQLite).
  /// Silencioso: sin red o con fallo, se queda lo cacheado ya mostrado.
  Future<void> _refrescarFormularioRemoto(int idFormulario) async {
    try {
      await _service.obtenerFormulario(idFormulario, forzarRed: true);
      // Si el usuario salió de esta localidad, no pisar otra pantalla.
      if (_idFormulario != idFormulario) return;
      _formulario = await _db.leerFormulario(idFormulario);
      _familias = await _db.leerFamilias(idFormulario);
      notifyListeners();
    } on RidaApiException {
      // Offline/sin respuesta: se conserva lo local.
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
  ///
  /// La lectura local de necesidades es SIEMPRE (no depende de que la familia
  /// ya tenga `id_familia` del servidor): una familia recién creada offline
  /// con necesidades encoladas debe volver a mostrarlas al reentrar. El
  /// refresco remoto solo aplica cuando la familia ya existe en el servidor.
  Future<void> abrirFamilia(String idFamiliaOff) async {
    _idFamiliaAbierta = idFamiliaOff;
    _familiaAbierta = null;
    _necesidades = const [];
    _cargando = true;
    notifyListeners();

    _familiaAbierta = await _db.leerFamilia(idFamiliaOff);
    _necesidades = await _db.leerNecesidades(idFamiliaOff);
    if (_familiaAbierta != null && _familiaAbierta!.idFamilia != null) {
      // Intenta refrescar del servidor si hay red, sin bloquear la pantalla.
      unawaited(_refrescarNecesidadesRemotas(_familiaAbierta!.idFamilia!));
    }
    _cargando = false;
    notifyListeners();
  }

  /// Refresco remoto de la lista de la familia abierta. Pasa el
  /// `id_familia_off` local para que el servicio normalice el enlace (el
  /// servidor no lo devuelve) y relee por esa clave: recuperadas y locales
  /// quedan en la misma lista visible.
  Future<void> _refrescarNecesidadesRemotas(int idFamiliaServidor) async {
    final idFamiliaOff = _idFamiliaAbierta;
    if (idFamiliaOff == null) return;
    try {
      final remotas = await _service.necesidadesDeFamilia(
        idFamiliaServidor,
        forzarRed: true,
        idFamiliaOff: idFamiliaOff,
      );
      if (remotas.isEmpty) return;
      if (_idFamiliaAbierta != idFamiliaOff) return;
      _necesidades = await _db.leerNecesidades(idFamiliaOff);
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
      final actualizada = actual.copyWith(
        observacion: observacion,
        fechaModificacion: DateTime.now().toIso8601String(),
      );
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
  ///
  /// Regla dura: solo se elimina si no queda ningún integrante además del
  /// jefe/a (recién creada o con todos menos el jefe). Devuelve `false` si se
  /// rechaza (la UI puede haber cambiado entre el render y el toque).
  Future<bool> eliminarFamilia(String idFamiliaOff) async {
    final actual = await _db.leerFamilia(idFamiliaOff);
    if (actual != null && !actual.puedeEliminar) {
      _error =
          'La familia no puede eliminarse mientras tenga integrantes: '
          'primero borra a todos menos al/la jefe/a.';
      notifyListeners();
      return false;
    }
    await _db.marcarEliminacionFamilia(idFamiliaOff);
    await _trasGuardar();
    if (_idFamiliaAbierta == idFamiliaOff) cerrarFamilia();
    return true;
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

    final duplicado = await _documentoDuplicado(idFamiliaOff, numeroDocumento);
    if (duplicado) {
      _error = 'Ese número de documento ya está registrado en esta familia.';
      notifyListeners();
      return null;
    }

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

    final duplicado = await _documentoDuplicado(
      idFamiliaOff,
      numeroDocumento,
      excluirIdIntegranteOff: idIntegranteOff,
    );
    if (duplicado) {
      _error = 'Ese número de documento ya está registrado en esta familia.';
      notifyListeners();
      return;
    }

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
        fechaModificacion: DateTime.now().toIso8601String(),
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
  ///
  /// [idArticulo] es opcional: el modal web registra la necesidad por
  /// **categoría** (la cantidad la calcula el motor E1 con el kit municipal);
  /// el carrito clásico del app sigue pasando su artículo. Regla de negocio:
  /// **una necesidad por categoría por familia** — si ya existe, devuelve
  /// `false` sin tocar nada (la UI también la bloquea; esto es la segunda
  /// validación, como hace `agregar()` en la web).
  Future<bool> agregarNecesidad({
    required String idFamiliaOff,
    int? idArticulo,
    required int idCategoriaAyuda,
    String cantidad = '0',
    int prioridad = 3,
    String articuloNombre = '',
    String articuloCodigo = '',
    String categoriaNombre = '',
    String? unidadMedida,
  }) async {
    final familia = await _db.leerFamilia(idFamiliaOff);
    if (familia == null) return false;

    // Doble validación anti-duplicado (la lista pudo cambiar desde el render).
    final actuales = await _db.leerNecesidades(idFamiliaOff);
    if (actuales.any((n) => n.idCategoriaAyuda == idCategoriaAyuda)) {
      _error = 'Esa categoría ya está registrada para esta familia.';
      notifyListeners();
      return false;
    }

    _guardando = true;
    notifyListeners();

    try {
      final necesidad = Necesidad(
        idNecesidadOff: OfflineId.generar(),
        // El uuid se genera UNA sola vez aquí: si el sync reintenta, viaja el
        // mismo y el servidor lo toma como upsert idempotente (no duplica).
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
      return true;
    } finally {
      _guardando = false;
      notifyListeners();
    }
  }

  /// Agrega varias categorías de necesidad en un solo guardado.
  ///
  /// La hoja de necesidades permite seleccionar varias categorías; esta método
  /// evita repetir la lectura de la familia y el refresco de la pantalla por
  /// cada una. Mantiene la regla de negocio: una necesidad por categoría por
  /// familia, descartando las ya registradas y los duplicados de la selección.
  /// Devuelve cuántas se guardaron (0 si no quedó ninguna nueva).
  Future<int> agregarNecesidadesLote({
    required String idFamiliaOff,
    required List<ItemCatalogo> categorias,
  }) async {
    final familia = await _db.leerFamilia(idFamiliaOff);
    if (familia == null) return 0;

    final actuales = await _db.leerNecesidades(idFamiliaOff);
    final usadas = actuales
        .map((n) => n.idCategoriaAyuda)
        .whereType<int>()
        .toSet();

    final nuevas = <ItemCatalogo>[];
    for (final categoria in categorias) {
      if (usadas.contains(categoria.id)) continue;
      usadas.add(categoria.id);
      nuevas.add(categoria);
    }

    if (nuevas.isEmpty) {
      _error = 'Las categorías seleccionadas ya están registradas.';
      notifyListeners();
      return 0;
    }

    _error = null;
    _guardando = true;
    notifyListeners();

    try {
      final ahora = DateTime.now().toIso8601String();
      for (final categoria in nuevas) {
        final necesidad = Necesidad(
          idNecesidadOff: OfflineId.generar(),
          // El uuid se genera UNA sola vez por necesidad: el sync lo reutiliza
          // como upsert idempotente si tiene que reintentar.
          uuidNecesidad: OfflineId.generar(),
          idFamilia: familia.idFamilia,
          idFormulario: _idFormulario,
          idFamiliaOff: idFamiliaOff,
          uuidFamilia: familia.uuidFamilia,
          idCategoriaAyuda: categoria.id,
          categoriaNombre: categoria.nombre,
          cantidad: '0',
          prioridad: 3,
          fechaCreacion: ahora,
        );
        await _db.guardarNecesidad(
          necesidad,
          idFamiliaOff: idFamiliaOff,
          op: SyncOp.crear,
          idFormulario: _idFormulario,
        );
      }
      await _trasGuardar();
      return nuevas.length;
    } finally {
      _guardando = false;
      notifyListeners();
    }
  }

  /// Cambia la categoría de una necesidad existente. La identidad
  /// (`uuid_necesidad`, `id_necesidad_off`) es inmutable: solo viaja el campo
  /// editable, igual que el PUT de la web. Respeta la regla de una necesidad
  /// por categoría (excluyendo la fila que se edita).
  Future<bool> editarNecesidadCategoria(
    Necesidad necesidad, {
    required int idCategoriaAyuda,
    required String categoriaNombre,
  }) async {
    final idFamiliaOff = necesidad.idFamiliaOff;
    if (idFamiliaOff == null) return false;

    final actuales = await _db.leerNecesidades(idFamiliaOff);
    if (actuales.any(
      (n) =>
          n.idCategoriaAyuda == idCategoriaAyuda &&
          n.idNecesidadOff != necesidad.idNecesidadOff,
    )) {
      _error = 'Esa categoría ya está registrada para esta familia.';
      notifyListeners();
      return false;
    }

    _guardando = true;
    notifyListeners();
    try {
      await _db.guardarNecesidad(
        necesidad.copyWith(
          idCategoriaAyuda: idCategoriaAyuda,
          categoriaNombre: categoriaNombre,
        ),
        idFamiliaOff: idFamiliaOff,
        op: necesidad.sincronizada ? SyncOp.actualizar : SyncOp.crear,
        idFormulario: _idFormulario,
      );
      await _trasGuardar();
      return true;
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

  /// `true` si otra persona de la familia ya usa el mismo documento.
  ///
  /// Se expone para que el formulario marque el error antes de guardar; el
  /// provider vuelve a comprobarlo como segunda validación.
  Future<bool> documentoDuplicadoEnFamilia(
    String idFamiliaOff,
    String? documento, {
    String? excluirIdIntegranteOff,
  }) => _documentoDuplicado(
    idFamiliaOff,
    documento,
    excluirIdIntegranteOff: excluirIdIntegranteOff,
  );

  // --- interno ---

  Future<bool> _documentoDuplicado(
    String idFamiliaOff,
    String? documento, {
    String? excluirIdIntegranteOff,
  }) async {
    final doc = ValidadorIntegrante.normalizarDocumento(documento);
    if (doc.isEmpty) return false;
    final integrantes = await _db.leerIntegrantes(idFamiliaOff);
    return integrantes.any(
      (i) =>
          i.idIntegranteOff != excluirIdIntegranteOff &&
          ValidadorIntegrante.normalizarDocumento(i.numeroDocumento) == doc,
    );
  }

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
