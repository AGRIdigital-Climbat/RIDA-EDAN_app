import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Estado de conectividad de la app.
///
/// `connectivity_plus` reporta el **tipo de interfaz** disponible, no si hay
/// internet real. Se combina con el resultado de la última petición a la API
/// para no mostrar "En línea" cuando el servidor no responde.
class RidaConnectivityService {
  RidaConnectivityService._();

  static final RidaConnectivityService instance = RidaConnectivityService._();

  final Connectivity _connectivity = Connectivity();

  final _controller = StreamController<bool>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _sub;

  /// Interfaz activa según el sistema.
  List<ConnectivityResult> _actual = const [ConnectivityResult.none];

  bool _tieneInterfaz() => _actual.any((r) => r != ConnectivityResult.none);

  /// Último error de red observado talking con la API.
  bool? _ultimoErrorDeRed;

  /// Reporta si hubo un fallo de red recently, para no confiar solo en la interfaz.
  bool get enLinea => _tieneInterfaz() && _ultimoErrorDeRed != true;

  Stream<bool> get cambios => _controller.stream;

  bool get estadoActual => enLinea;

  /// `true` cuando el sistema ya respondió al menos una vez.
  ///
  /// Distingue "estamos sin conexión" de "todavía no sabemos": son estados
  /// distintos y la UI debe mostrarlos distinto.
  bool get chequeoCompletado => _chequeoCompletado;
  bool _chequeoCompletado = false;

  Future<void> initialize() async {
    _actual = await _connectivity.checkConnectivity();
    _chequeoCompletado = true;
    _controller.add(enLinea);
    _sub = _connectivity.onConnectivityChanged.listen((resultados) {
      _actual = resultados;
      if (_tieneInterfaz()) _ultimoErrorDeRed = null;
      _controller.add(enLinea);
    });
  }

  /// Marca que la última petición falló por red.
  void reportarErrorDeRed() {
    _ultimoErrorDeRed = true;
    _controller.add(enLinea);
  }

  /// Marca que la última petición fue exitosa: hay internet.
  void reportarExito() {
    if (_ultimoErrorDeRed == true) {
      _ultimoErrorDeRed = null;
      _controller.add(enLinea);
    }
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    await _controller.close();
  }
}
