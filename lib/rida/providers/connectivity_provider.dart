import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/connectivity_service.dart';

/// Provider de conectividad.
///
/// La UI lo usa para el banner "Sin conexión" y para deshabilitar acciones que
/// requieren red.
class RidaConnectivityProvider extends ChangeNotifier {
  RidaConnectivityProvider._();

  static final RidaConnectivityProvider instance = RidaConnectivityProvider._();

  bool _enLinea = true;
  bool _chequeado = false;
  StreamSubscription<bool>? _sub;

  bool get enLinea => _enLinea;

  /// `false` mientras el sistema todavía no respondió: la UI muestra "Comprobando"
  /// en vez de "Sin conexión", que sería una afirmación falsa.
  bool get chequeado => _chequeado;

  Future<void> inicializar() async {
    final servicio = RidaConnectivityService.instance;
    await servicio.initialize();
    _enLinea = servicio.enLinea;
    _chequeado = servicio.chequeoCompletado;
    _sub = servicio.cambios.listen((valor) {
      _chequeado = true;
      if (valor == _enLinea) return;
      _enLinea = valor;
      notifyListeners();
    });
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
