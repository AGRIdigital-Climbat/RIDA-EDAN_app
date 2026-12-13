import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/sync_manager.dart';

/// Provider de la sincronización manual.
///
/// El contador es lo que alimenta el badge del botón de sincronizar. Nunca
/// dispara subidas por su cuenta.
class RidaSyncProvider extends ChangeNotifier {
  RidaSyncProvider._();

  static final RidaSyncProvider instance = RidaSyncProvider._();

  int _pendientes = 0;
  bool _sincronizando = false;
  SyncResultado? _ultimoResultado;

  /// Se ejecuta al terminar una sincronización para que el listado se refresque
  /// solo, sin que el usuario tenga que recargar la pestaña.
  ///
  /// Es un callback y no una dependencia directa de [RidaProvider] para no
  /// acoplar el motor de subida con la pantalla que lo muestra.
  Future<void> Function()? alTerminar;

  /// Operaciones en cola esperando subir.
  int get pendientes => _pendientes;

  bool get hayPendientes => _pendientes > 0;

  bool get sincronizando => _sincronizando;

  SyncResultado? get ultimoResultado => _ultimoResultado;

  /// Carga el contador al abrir la app.
  Future<void> inicializar() async {
    await refrescarContador();
  }

  Future<void> refrescarContador() async {
    final n = await RidaSyncManager.instance.pendientes();
    if (n == _pendientes) return;
    _pendientes = n;
    notifyListeners();
  }

  /// Ejecuta la subida manual de la cola.
  Future<SyncResultado> sincronizar() async {
    if (_sincronizando) {
      return const SyncResultado(
        exito: false,
        mensaje: 'Ya hay una sincronización en curso.',
      );
    }
    _sincronizando = true;
    _ultimoResultado = null;
    notifyListeners();

    try {
      final resultado = await RidaSyncManager.instance.sincronizar();
      _ultimoResultado = resultado;
      return resultado;
    } finally {
      _sincronizando = false;
      await refrescarContador();
      notifyListeners();
      // Tras subir los cambios, el listado se refresca solo: el servidor pudo
      // cambiar el estado de los RIDA y no queremos obligar a recargar.
      // Se lanza sin esperar para no retrasar el resumen de la sincronización.
      final aviso = alTerminar;
      if (aviso != null) {
        unawaited(aviso().catchError((_) {}));
      }
    }
  }

  /// Registra una operación nueva sin tocar la red.
  ///
  /// Se llama desde los providers de empadronamiento después de cada guardado
  /// local, para que el badge suba al instante.
  Future<void> registrarOperacion() => refrescarContador();
}
