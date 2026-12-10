import 'package:flutter/foundation.dart';

/// Estado de la navegación inferior.
///
/// Vive como provider para que cualquier pantalla pida un cambio de pestaña
/// sin conocer el `State` del shell ni pasar callbacks por el árbol.
class ShellProvider extends ChangeNotifier {
  int _indice = 0;

  /// Índice de la pestaña visible.
  int get indice => _indice;

  void irA(int indice) {
    if (indice == _indice || indice < 0 || indice > 3) return;
    _indice = indice;
    notifyListeners();
  }

  static const int inicio = 0;
  static const int rida = 1;
  static const int buscar = 2;
  static const int perfil = 3;
}
