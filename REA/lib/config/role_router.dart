import 'package:flutter/material.dart';
import '../providers/auth_provider.dart';
import '../screens/home_with_drawer.dart';
import '../screens/role_screens/ugr_screen.dart';
import '../screens/role_screens/resp_screen.dart';
import '../widgets/volver_al_menu.dart';

/// Raíz del sistema EDAN según rol. Envolvente [VolverAlMenu]: el "atrás"
/// (gesto iOS, tecla Android, botón de escritorio) regresa al selector de
/// sistemas SIN cerrar sesión (si hay pantalla debajo, regresa a ella).
Widget homeForRole(AuthProvider auth) {
  switch (auth.idRol) {
    case 6:
      return const VolverAlMenu(child: UgrScreen());
    case 7:
      return const VolverAlMenu(child: RespScreen());
    default:
      return const VolverAlMenu(child: HomeWithDrawer());
  }
}
