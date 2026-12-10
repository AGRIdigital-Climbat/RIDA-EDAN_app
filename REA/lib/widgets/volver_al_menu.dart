/// Navegación de VUELTA AL MENÚ (selector de sistema) desde la raíz de un
/// sistema (EDAN o RIDA), SIN cerrar sesión.
///
/// Al entrar a un sistema, `login_screen` hace `pushAndRemoveUntil(..., (_)=>false)`,
/// así que el selector ya no está en la pila. Estos helpers lo reponen como
/// raíz. Como el `AuthService`/`RidaAuthProvider` son singletons, la sesión
/// sigue vigente: volver a tocar una tarjeta re-entra directo (auto-login).
library;

import 'package:flutter/material.dart';

import '../screens/sistema_selector_screen.dart';
import 'boton_volver.dart';

/// Repone el selector de sistema como única ruta. No hace logout.
void irAlMenuDelSistema(BuildContext context) {
  Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const SistemaSelectorScreen()),
    (_) => false,
  );
}

/// "Atrás" desde la raíz de un sistema:
/// - Si hay otra pantalla debajo (p. ej. RIDA se abrió con `push` desde EDAN
///   vía "Ir a RIDA" del perfil), se regresa a esa pantalla: comportamiento
///   que ya existía y no debe perderse.
/// - Si NO hay nada debajo (se entró directo desde el menú), se va al menú.
/// Nunca cierra la sesión.
void volverDelSistema(BuildContext context) {
  final nav = Navigator.of(context, rootNavigator: true);
  if (nav.canPop()) {
    nav.pop();
  } else {
    irAlMenuDelSistema(context);
  }
}

/// Envolvente para la raíz de un sistema: intercepta el "atrás" (gesto iOS,
/// tecla/hardware Android y `maybePop()` del botón de escritorio) y lo lleva
/// al menú (o a la pantalla anterior si la hay) en vez de salir de la app o
/// quedarse sin efecto.
///
/// Solo actúa cuando la pantalla raíz está al frente: sub-rutas, diálogos y
/// hojas (wizard, formularios, bottom-sheets) conservan su propio atrás.
class VolverAlMenu extends StatelessWidget {
  const VolverAlMenu({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        volverDelSistema(context);
      },
      child: child,
    );
  }
}

/// Botón de AppBar que repite el "atrás" del sistema (EDAN/RIDA): a EDAN si
/// RIDA se abrió desde él, o al menú de sistemas si no. Solo tiene sentido en
/// escritorio, donde no hay tecla ni gesto de atrás.
class BotonVolverAlMenu extends StatelessWidget {
  const BotonVolverAlMenu({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: () => volverDelSistema(context),
      icon: const Icon(Icons.apps_rounded),
      color: color,
      tooltip: 'Volver al menú',
    );
  }
}

/// `leading` para la AppBar de la raíz de un sistema: el botón de cuadrícula
/// se muestra **solo en escritorio (Windows)**; en Android/iOS devuelve `null`
/// para no llenar la barra (allí el atrás físico/gesto ya lleva al menú vía
/// [VolverAlMenu]).
Widget? menuLeadingEnEscritorio() =>
    BotonVolver.esEscritorio ? const BotonVolverAlMenu() : null;
