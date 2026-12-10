import 'package:flutter/material.dart';

import '../config/theme.dart';

/// Botón estándar de la app.
///
/// Mismo lenguaje visual que la app de referencia (EDAN/AppREA): alto completo
/// de 56 px, radio 12, texto de 16 px `w600` y el color primario de la paleta
/// vigente. El color nunca se pasa por parámetro: se lee de [PaletteScope], así
/// que RIDA mantiene su identidad sin duplicar valores en cada pantalla.
class RidaCustomButton extends StatelessWidget {
  const RidaCustomButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.isLoading = false,
    this.isOutlined = false,
    this.icon,
    this.expandir = true,
  });

  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isOutlined;
  final IconData? icon;

  /// `true` (por defecto) ocupa todo el ancho disponible.
  final bool expandir;

  @override
  Widget build(BuildContext context) {
    final primary = PaletteScope.of(context).primary;
    final bloqueado = onPressed == null || isLoading;

    final contenido = isLoading
        ? SizedBox(
            height: 24,
            width: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(
                isOutlined ? primary : Colors.white,
              ),
            ),
          )
        : Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  text,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          );

    if (isOutlined) {
      return _envolver(
        OutlinedButton(
          onPressed: bloqueado ? null : onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: primary,
            side: BorderSide(color: primary, width: 2),
            padding: const EdgeInsets.symmetric(horizontal: 24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: contenido,
        ),
      );
    }

    return _envolver(
      ElevatedButton(
        onPressed: bloqueado ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: primary.withValues(alpha: 0.5),
          disabledForegroundColor: Colors.white.withValues(alpha: 0.9),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 2,
        ),
        child: contenido,
      ),
    );
  }

  Widget _envolver(Widget hijo) => SizedBox(
    width: expandir ? double.infinity : null,
    height: 56,
    child: hijo,
  );
}
