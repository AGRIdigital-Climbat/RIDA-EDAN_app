import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/api_service.dart';
import '../services/connectivity_service.dart';
import '../services/sync_manager.dart';

/// Provider del estado de sincronización.
///
/// La cola se sube **automáticamente**: cada guardado, la recuperación de la
/// conexión y el regreso a primer plano programan una subida cuando hay sesión
/// e internet. El botón de Perfil se conserva como respaldo manual.
class RidaSyncProvider extends ChangeNotifier {
  RidaSyncProvider._();

  static final RidaSyncProvider instance = RidaSyncProvider._();

  /// Espera antes de subir para agrupar varios guardados seguidos (familia +
  /// integrantes + necesidades) en una sola sincronización.
  static const Duration esperaAuto = Duration(seconds: 5);

  int _pendientes = 0;
  bool _sincronizando = false;
  SyncResultado? _ultimoResultado;

  Timer? _temporizadorAuto;
  StreamSubscription<bool>? _suscripcionRed;

  /// La subida automática solo se permite con la sesión RIDA lista. Mientras
  /// la descarga inicial, el logout o la salida del módulo estén en curso no
  /// se dispara ninguna subida.
  bool _autoHabilitado = false;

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

  bool get autoHabilitado => _autoHabilitado;

  /// Activa o pausa la subida automática (lo controla el ciclo de sesión).
  set autoHabilitado(bool valor) {
    if (_autoHabilitado == valor) return;
    _autoHabilitado = valor;
    if (valor) {
      _programarAutoSync();
    } else {
      _temporizadorAuto?.cancel();
    }
  }

  /// Carga el contador y arranca la escucha de conectividad al abrir la app.
  Future<void> inicializar() async {
    _escucharRed();
    await refrescarContador();
    _programarAutoSync();
  }

  Future<void> refrescarContador() async {
    final n = await RidaSyncManager.instance.pendientes();
    if (n == _pendientes) return;
    _pendientes = n;
    notifyListeners();
  }

  /// Ejecuta la subida de la cola. La llama el botón de Perfil o la subida
  /// automática.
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
  /// local: actualiza el badge y, si hay conexión, programa la subida.
  Future<void> registrarOperacion() async {
    await refrescarContador();
    if (_pendientes > 0) _programarAutoSync();
  }

  /// Adelanta una subida automática (por ejemplo al volver a primer plano).
  void programarAutoSync() => _programarAutoSync();

  void _escucharRed() {
    _suscripcionRed ??= RidaConnectivityService.instance.cambios.listen((
      enLinea,
    ) {
      if (enLinea) _programarAutoSync();
    });
  }

  void _programarAutoSync() {
    if (!_autoHabilitado) return;
    if (!RidaApiService.instance.tieneToken) return;
    _temporizadorAuto?.cancel();
    _temporizadorAuto = Timer(esperaAuto, () => unawaited(_autoSincronizar()));
  }

  Future<void> _autoSincronizar() async {
    if (!_autoHabilitado || _sincronizando) return;
    if (!RidaApiService.instance.tieneToken) return;
    if (!RidaConnectivityService.instance.enLinea) return;

    // Si no queda nada en cola, solo se sincroniza el contador del badge.
    if (await RidaSyncManager.instance.pendientes() == 0) {
      await refrescarContador();
      return;
    }
    await sincronizar();
  }

  @override
  void dispose() {
    _temporizadorAuto?.cancel();
    _suscripcionRed?.cancel();
    super.dispose();
  }
}
