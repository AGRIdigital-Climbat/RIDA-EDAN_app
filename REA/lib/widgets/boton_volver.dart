import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Botón flotante para volver a la pantalla anterior en escritorio.
///
/// En el celular existe el botón/gesto del sistema, pero la ventana de
/// Windows no tiene barra de navegación. Este control se muestra solo cuando
/// la pantalla actual tiene una ruta anterior a la que volver y solo en
/// escritorio, para no duplicar el botón del sistema en Android/iOS.
class BotonVolver extends StatelessWidget {
  /// Texto visible junto a la flecha. `null` muestra solo el ícono.
  final String? etiqueta;

  /// Color del ícono y del texto. Si es `null` usa el primario del tema.
  final Color? color;

  const BotonVolver({super.key, this.etiqueta = 'Volver', this.color});

  /// `true` cuando la app corre en una ventana de escritorio.
  static bool get esEscritorio =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  @override
  Widget build(BuildContext context) {
    if (!esEscritorio) return const SizedBox.shrink();

    final ruta = ModalRoute.of(context);
    if (ruta == null || !ruta.canPop) return const SizedBox.shrink();

    final colorFinal = color ?? Theme.of(context).colorScheme.primary;
    return Tooltip(
      message: 'Volver atrás',
      child: Material(
        color: Colors.white.withValues(alpha: 0.96),
        elevation: 3,
        shadowColor: Colors.black26,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => Navigator.of(context).maybePop(),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: etiqueta == null ? 10 : 14,
              vertical: 8,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.arrow_back_rounded, size: 18, color: colorFinal),
                if (etiqueta != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    etiqueta!,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colorFinal,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
