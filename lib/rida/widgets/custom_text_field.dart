import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/theme.dart';

/// Campo de texto con etiqueta siempre visible.
///
/// Misma lógica que en la app de referencia: el título del campo es texto
/// estático **arriba** y el input va debajo. Nunca se usa `labelText`, porque
/// con luz fuerte y sin revisar un campo con solo *hint* resulta ambiguo.
///
/// El `hintText` es solo ejemplo (siempre con prefijo `'Ej: '`) y hereda el
/// estilo global del tema: gris `textSecondary` en cursiva. Nunca se sobrescribe
/// por campo.
class RidaCustomTextField extends StatelessWidget {
  const RidaCustomTextField({
    super.key,
    required this.label,
    this.hint,
    this.initial,
    this.controller,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction,
    this.obscureText = false,
    this.prefixIcon,
    this.suffixIcon,
    this.suffixText,
    this.validator,
    this.errorText,
    this.maxLines = 1,
    this.enabled = true,
    this.readOnly = false,
    this.onTap,
    this.onChanged,
    this.onSubmitted,
    this.inputFormatters,
    this.autofocus = false,
    this.padding,
  });

  final String label;
  final String? hint;
  final String? initial;
  final TextEditingController? controller;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final TextInputAction? textInputAction;
  final bool obscureText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final String? suffixText;
  final String? Function(String?)? validator;

  /// Error mostrado bajo el input cuando la validación no vive en un `Form`.
  final String? errorText;

  final int maxLines;
  final bool enabled;
  final bool readOnly;
  final VoidCallback? onTap;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final List<TextInputFormatter>? inputFormatters;
  final bool autofocus;

  /// Espacio extra debajo del campo (por defecto 16 px, como en la referencia).
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final primary = PaletteScope.of(context).primary;

    return Padding(
      padding: padding ?? const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (label.isNotEmpty) ...[
            Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
          ],
          TextField(
            controller: controller,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            keyboardType: keyboardType,
            textInputAction: textInputAction,
            textCapitalization: textCapitalization,
            obscureText: obscureText,
            maxLines: obscureText ? 1 : maxLines,
            enabled: enabled,
            readOnly: readOnly,
            onTap: onTap,
            autofocus: autofocus,
            inputFormatters: inputFormatters,
            style: const TextStyle(
              fontSize: 16,
              color: AppColors.textPrimary,
            ),
            decoration: InputDecoration(
              hintText: hint,
              errorText: errorText,
              suffixText: suffixText,
              suffixStyle: const TextStyle(color: AppColors.textSecondary),
              prefixIcon: prefixIcon,
              suffixIcon: suffixIcon,
              fillColor: enabled
                  ? AppColors.surface
                  : AppColors.surface.withValues(alpha: 0.5),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.divider),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: primary, width: 2),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.error),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.error, width: 2),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
