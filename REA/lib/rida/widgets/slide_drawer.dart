import 'package:flutter/material.dart';

/// Controlador del menú lateral deslizante.
///
/// Se mantiene separado del widget para que el mismo controlador abra y cierre
/// el menú desde el botón del appbar y desde el toque en el contenido.
class SlideDrawerController extends ChangeNotifier {
  SlideDrawerController({required TickerProvider vsync}) {
    _controlador = AnimationController(
      vsync: vsync,
      duration: const Duration(milliseconds: 300),
    );
    _animacion = CurvedAnimation(
      parent: _controlador,
      curve: Curves.easeInOutCubic,
    );
    _controlador.addListener(notifyListeners);
  }

  late final AnimationController _controlador;
  late final Animation<double> _animacion;

  Animation<double> get animation => _animacion;

  bool get estaAbierto => _controlador.value == 1.0;
  bool get estaCerrado => _controlador.value == 0.0;

  void abrir() => _controlador.forward();

  void cerrar() => _controlador.reverse();

  void alternar() => estaAbierto ? cerrar() : abrir();

  @override
  void dispose() {
    _controlador.removeListener(notifyListeners);
    _controlador.dispose();
    super.dispose();
  }
}

/// Menú lateral que empuja el contenido en lugar de cubrirlo.
///
/// El contenido se desplaza y se redondea mientras el menú entra: se ve de un
/// vistazo que la app sigue ahí detrás, en vez de quedar cegada por un cajón
/// opaco.
class RidaSlideDrawer extends StatelessWidget {
  const RidaSlideDrawer({
    super.key,
    required this.controller,
    required this.menuContent,
    required this.mainContent,
    this.slideFraction = 0.65,
    this.borderRadius = 16.0,
    this.rotationAngle = 0.0,
  });

  final SlideDrawerController controller;
  final Widget menuContent;
  final Widget mainContent;
  final double slideFraction;
  final double borderRadius;
  final double rotationAngle;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final ancho = MediaQuery.of(context).size.width;
        final desplazamiento = ancho * slideFraction * controller.animation.value;
        final radioActual = borderRadius * controller.animation.value;

        return Stack(
          children: [
            SizedBox(width: ancho, child: menuContent),
            GestureDetector(
              onTap: controller.estaAbierto ? controller.cerrar : null,
              child: Transform.translate(
                offset: Offset(desplazamiento, 0),
                child: Transform.rotate(
                  angle: rotationAngle * controller.animation.value,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(radioActual),
                    child: Container(
                      width: ancho,
                      height: double.infinity,
                      decoration: BoxDecoration(
                        boxShadow: controller.animation.value > 0
                            ? [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.15),
                                  blurRadius: 20,
                                  offset: const Offset(-4, 0),
                                ),
                              ]
                            : null,
                      ),
                      child: mainContent,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
