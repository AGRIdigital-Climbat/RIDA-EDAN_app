import 'package:flutter/foundation.dart';

import '../models/rida_evento.dart';
import '../providers/auth_provider.dart';
import '../providers/connectivity_provider.dart';
import '../providers/sync_provider.dart';
import '../services/api_service.dart';
import '../services/rida_service.dart';
import '../utils/rida_texto.dart';

/// Filtro de la lista de EDAN.
enum FiltroEdan {
  todos('Todos'),
  porHabilitar('Por habilitar'),
  habilitados('Habilitados');

  const FiltroEdan(this.etiqueta);
  final String etiqueta;
}

/// Provider de la lista de EDAN y del detalle de evento.
class RidaProvider extends ChangeNotifier {
  RidaProvider._();

  static final RidaProvider instance = RidaProvider._();

  RidaService get _service => RidaService.instance;
  RidaSyncProvider get _sync => RidaSyncProvider.instance;

  List<EdanAprobado> _edan = const [];
  bool _cargando = false;
  bool _refrescando = false;
  String? _error;

  /// La pestaña RIDA es la cola de habilitación: arranca en «Por habilitar».
  FiltroEdan _filtro = FiltroEdan.porHabilitar;

  /// Refresco automático en vuelo. Evita que abrir la pestaña, recuperar la
  /// conexión y reanudar la app disparen descargas simultáneas.
  Future<void>? _auto;

  /// Último refresco automático exitoso, para no repetir la descarga en cada
  /// cambio de pestaña seguido.
  DateTime? _ultimoAutoRefresco;

  /// Detalle del evento abierto.
  EventoRida? _evento;
  bool _cargandoEvento = false;
  int? _habilitandoEdan;

  List<EdanAprobado> get edan => _edan;
  bool get cargando => _cargando;
  bool get refrescando => _refrescando;
  String? get error => _error;
  FiltroEdan get filtro => _filtro;
  EventoRida? get evento => _evento;
  bool get cargandoEvento => _cargandoEvento;

  /// EDAN del que se está mostrando la pantalla de habilitación.
  int? get habilitandoEdan => _habilitandoEdan;

  ScopeGeo get _scope => RidaAuthProvider.instance.scope;

  bool get enLinea => RidaConnectivityProvider.instance.enLinea;

  /// EDAN visibles según el filtro activo.
  List<EdanAprobado> get edanFiltrados => switch (_filtro) {
    FiltroEdan.todos => _edan,
    FiltroEdan.porHabilitar => _edan.where((e) => e.puedeHabilitar).toList(),
    FiltroEdan.habilitados => _edan.where((e) => e.ridaHabilitado).toList(),
  };

  /// Resumen para la pantalla principal.
  int get totalPorHabilitar => _edan.where((e) => e.puedeHabilitar).length;
  int get totalHabilitados => _edan.where((e) => e.ridaHabilitado).length;

  /// Eventos abiertos del usuario.
  List<EdanAprobado> get eventosAbiertos =>
      _edan.where((e) => e.ridaHabilitado && e.abierto).toList();

  /// RIDA ya habilitados, con los abiertos primero.
  ///
  /// Es el contenido de la pestaña principal: se listan todos (también los
  /// cerrados, como historial), pero lo que aún se puede empadronar queda
  /// arriba.
  List<EdanAprobado> get eventosHabilitados {
    final lista = _edan.where((e) => e.ridaHabilitado).toList();
    lista.sort((a, b) {
      if (a.abierto == b.abierto) return 0;
      return a.abierto ? -1 : 1;
    });
    return lista;
  }

  Future<void> cargar({bool forzarRed = false}) async {
    _cargando = true;
    _error = null;
    notifyListeners();

    try {
      _edan = forzarRed
          ? await _service.descargarEdan(_scope)
          : _edan.isEmpty
          ? await _service.descargarEdan(_scope)
          : await _service.leerEdanLocales();
    } on RidaApiException catch (e) {
      _error = e.message;
      if (_edan.isEmpty) _edan = await _service.leerEdanLocales();
    } finally {
      _cargando = false;
      notifyListeners();
    }
  }

  /// Llena la lista desde SQLite SIN tocar la red. Se llama al terminar la
  /// descarga de entrada (`RidaAuthProvider._descargar`), cuya `descargarEdan`
  /// ya dejó los EDAN aprobados persistidos: sin esto la lista en memoria
  /// quedaba vacía y las tarjetas no aparecían hasta pulsar «Actualizar».
  /// Si hay una carga o refresco en vuelo, se salta: esa llamada ya pondrá
  /// datos más frescos.
  Future<void> cargarDesdeLocal() async {
    if (_cargando || _refrescando) return;
    _cargando = true;
    _error = null;
    notifyListeners();
    try {
      _edan = await _service.leerEdanLocales();
    } finally {
      _cargando = false;
      notifyListeners();
    }
  }

  /// Pull-to-refresh.
  Future<void> refrescar() async {
    _refrescando = true;
    notifyListeners();
    await cargar(forzarRed: true);
    _refrescando = false;
    _ultimoAutoRefresco = DateTime.now();
    notifyListeners();
  }

  /// Refresco automático del listado: pinta primero lo guardado en SQLite y,
  /// si hay red, trae la versión del servidor.
  ///
  /// Es el que hace que la pestaña RIDA se actualice sola: al abrirla, al
  /// recuperar la conexión, al volver la app a primer plano y después de
  /// sincronizar. No muestra el spinner de "Actualizar" para no tapar la lista
  /// que el usuario ya está viendo.
  Future<void> autoRefrescar({bool force = false}) {
    final enCurso = _auto;
    if (enCurso != null) return enCurso;

    if (!force &&
        _ultimoAutoRefresco != null &&
        DateTime.now().difference(_ultimoAutoRefresco!) <
            const Duration(seconds: 20)) {
      return Future<void>.value();
    }

    final future = _autoRefrescar().whenComplete(() => _auto = null);
    _auto = future;
    return future;
  }

  Future<void> _autoRefrescar() async {
    // Otra carga manual ya está en vuelo: dejará los datos frescos.
    if (_cargando || _refrescando) return;

    try {
      await cargarDesdeLocal();
      if (!enLinea) return;

      await cargar(forzarRed: true);
      if (_error == null) _ultimoAutoRefresco = DateTime.now();
    } catch (_) {
      // Un refresco en segundo plano nunca debe romper la pantalla: si algo
      // falla se conserva el listado que ya estaba visible.
    }
  }

  void setFiltro(FiltroEdan filtro) {
    if (filtro == _filtro) return;
    _filtro = filtro;
    notifyListeners();
  }

  void marcarHabilitando(int? idEdan) {
    _habilitandoEdan = idEdan;
    notifyListeners();
  }

  /// Habilita el RIDA de un EDAN. Requiere red.
  ///
  /// Devuelve el evento creado. Lanza [RidaApiException] si falla.
  Future<EventoRida> habilitar(int idEdan) async {
    _habilitandoEdan = idEdan;
    _error = null;
    notifyListeners();

    try {
      final evento = await _service.habilitar(idEdan);
      // Refresca la lista para que la tarjeta cambie a "habilitado".
      await cargar(forzarRed: true).catchError((_) {});
      return evento;
    } finally {
      _habilitandoEdan = null;
      notifyListeners();
    }
  }

  /// Abre el detalle de un evento.
  Future<EventoRida?> abrirEvento(
    int idEventoRida, {
    bool forzarRed = false,
  }) async {
    _cargandoEvento = true;
    _error = null;
    notifyListeners();

    try {
      _evento = await _service.obtenerEvento(
        idEventoRida,
        forzarRed: forzarRed,
      );
      return _evento;
    } on RidaApiException catch (e) {
      _error = e.message;
      return null;
    } finally {
      _cargandoEvento = false;
      notifyListeners();
    }
  }

  void cerrarDetalle() {
    if (_evento == null) return;
    _evento = null;
    notifyListeners();
  }

  /// Cierra el evento RIDA. Requiere red.
  ///
  /// Se pide confirmación en la UI antes de llamar; el motivo es opcional.
  Future<EventoRida?> cerrarEvento(int idEventoRida, {String? motivo}) async {
    _error = null;
    try {
      final evento = await _service.cerrar(idEventoRida, motivo: motivo);
      _evento = evento;
      await cargar(forzarRed: true).catchError((_) {});
      return evento;
    } on RidaApiException catch (e) {
      _error = e.message;
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  /// Localidades del evento abierto, ya filtradas por `id_evento_rida`.
  List<LocalidadFormulario> get localidades =>
      _evento?.localidadesDelEvento() ?? const [];

  /// Refresca el contador de pendientes tras un guardado local.
  Future<void> refrescarSync() => _sync.registrarOperacion();

  void limpiarError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }
}
