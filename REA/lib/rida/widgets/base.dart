import 'package:flutter/material.dart';

import '../config/theme.dart';
import 'custom_button.dart';
import 'custom_text_field.dart';

/// Altura mínima táctil: 48 px es el mínimo de Material, 56 px el cómodo.
/// La app se usa con una mano y al sol, así que los controles
/// principales se dimensionan a 56 px.
const double kAlturaBoton = 56;

/// Envuelve una pantalla u hoja emergente con la identidad visual de RIDA.
///
/// Las rutas y hojas de RIDA se abren sobre el `Navigator` raíz, por encima del
/// `PaletteScope` y el `Theme` que define `RidaEntry`. Sin este envoltorio
/// heredaban la paleta naranja de EDAN: `PaletteScope.of` cae en `Palettes.edan`
/// cuando no encuentra un scope. Se usa en cada `builder:` de ruta y de hoja.
Widget envolverRida(Widget child) {
  return PaletteScope(
    palette: Palettes.rida,
    child: Theme(data: AppTheme.buildTheme(Palettes.rida), child: child),
  );
}

/// Acción principal de una pantalla.
///
/// Envuelve a [RidaCustomButton] —el botón estándar compartido con la app de
/// referencia— y solo añade el color propio cuando la pantalla lo necesita
/// (por ejemplo, una acción destructiva).
class AccionPrincipal extends StatelessWidget {
  const AccionPrincipal({
    super.key,
    required this.texto,
    this.onPressed,
    this.icono,
    this.cargando = false,
    this.color,
    this.expandir = true,
  });

  final String texto;
  final VoidCallback? onPressed;
  final IconData? icono;
  final bool cargando;
  final Color? color;
  final bool expandir;

  @override
  Widget build(BuildContext context) {
    final boton = RidaCustomButton(
      text: texto,
      onPressed: onPressed,
      isLoading: cargando,
      icon: icono,
      expandir: expandir,
    );

    if (color == null) return boton;

    return Theme(
      data: Theme.of(context).copyWith(
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            disabledBackgroundColor: color!.withValues(alpha: 0.5),
          ),
        ),
      ),
      child: boton,
    );
  }
}

/// Acción secundaria: mismo tamaño y posición, pero sin llenar fondo.
class AccionSecundaria extends StatelessWidget {
  const AccionSecundaria({
    super.key,
    required this.texto,
    this.onPressed,
    this.icono,
    this.cargando = false,
  });

  final String texto;
  final VoidCallback? onPressed;
  final IconData? icono;
  final bool cargando;

  @override
  Widget build(BuildContext context) {
    return RidaCustomButton(
      text: texto,
      onPressed: onPressed,
      isLoading: cargando,
      icon: icono,
      isOutlined: true,
    );
  }
}

/// Ancla una acción al fondo de la pantalla, por encima del teclado.
class PieDeAccion extends StatelessWidget {
  const PieDeAccion({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding:
          padding ??
          EdgeInsets.fromLTRB(
            16,
            12,
            16,
            12 + MediaQuery.of(context).viewInsets.bottom,
          ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(top: BorderSide(color: AppColors.divider)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(top: false, child: child),
    );
  }
}

/// Campo de texto con etiqueta siempre visible.
///
/// La etiqueta no desaparece al escribir: con luz fuerte y sin revisar, un
/// campo con solo *hint* resulta ambiguo. Delega en [RidaCustomTextField] para que
/// todos los campos de la app compartan el mismo estilo.
class CampoRida extends StatelessWidget {
  const CampoRida({
    super.key,
    required this.controller,
    required this.etiqueta,
    this.pista,
    this.error,
    this.teclado,
    this.accion,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
    this.sufijo,
    this.sufijoIcono,
    this.maxLines = 1,
    this.autofocus = false,
    this.conPrefijo = true,
    this.obscure = false,
  });

  final TextEditingController controller;
  final String etiqueta;
  final String? pista;
  final String? error;
  final TextInputType? teclado;
  final TextInputAction? accion;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? sufijo;

  /// Icono a la derecha del campo (por ejemplo, mostrar/ocultar contraseña).
  final Widget? sufijoIcono;
  final int maxLines;
  final bool autofocus;
  final bool conPrefijo;

  /// Oculta el contenido (contraseñas).
  final bool obscure;

  @override
  Widget build(BuildContext context) {
    return RidaCustomTextField(
      label: etiqueta,
      hint: pista,
      controller: controller,
      keyboardType: teclado,
      textInputAction: accion,
      enabled: enabled,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      suffixText: sufijo,
      suffixIcon: sufijoIcono,
      maxLines: maxLines,
      autofocus: autofocus,
      obscureText: obscure,
      errorText: error,
      prefixIcon: conPrefijo ? _widgetIcono() : null,
    );
  }

  IconData? _icono() => switch (teclado) {
    TextInputType.number => Icons.numbers,
    TextInputType.phone => Icons.phone,
    TextInputType.emailAddress => Icons.alternate_email,
    TextInputType.datetime => Icons.event,
    TextInputType.visiblePassword => Icons.lock_outline,
    TextInputType.text => Icons.short_text,
    _ => null,
  };

  Widget? _widgetIcono() {
    final i = _icono();
    return i == null ? null : Icon(i);
  }
}

/// Selector desplegable con el mismo lenguaje visual que [CampoRida].
class SelectorRida<T> extends StatelessWidget {
  const SelectorRida({
    super.key,
    required this.etiqueta,
    required this.valor,
    required this.items,
    required this.onChanged,
    this.pista,
    this.error,
    this.icono,
    this.enabled = true,
  });

  final String etiqueta;
  final T? valor;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final String? pista;
  final String? error;
  final IconData? icono;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    // Aserción de DropdownButton: debe existir EXACTAMENTE un item por value.
    // `ItemCatalogo.desdeJson` pone id=0 por defecto cuando el JSON no trae la
    // clave esperada, así que el catálogo puede venir con varios items en 0 o
    // duplicados. Se limpian aquí (fuente única) para no romper NINGUN
    // selector: se descarta el centinela 0 y los values repetidos, y el valor
    // pasado se anula si no queda un item coincidente.
    final itemsLimpios = <DropdownMenuItem<T>>[];
    final vistos = <Object?>[];
    for (final item in items) {
      final v = item.value;
      if (v is int && v == 0) continue; // centinela de catálogo sin id real
      if (vistos.contains(v)) continue; // duplicado
      vistos.add(v);
      itemsLimpios.add(item);
    }
    final valorValido = (valor == null || (valor is int && valor == 0))
        ? null
        : (itemsLimpios.any((e) => e.value == valor) ? valor : null);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            etiqueta,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<T>(
            initialValue: valorValido,
            items: itemsLimpios,
            onChanged: enabled ? onChanged : null,
            isExpanded: true,
            style: const TextStyle(fontSize: 16, color: AppColors.textPrimary),
            icon: const Icon(Icons.arrow_drop_down),
            decoration: InputDecoration(
              hintText: pista,
              errorText: error,
              prefixIcon: icono == null ? null : Icon(icono),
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

/// Estado vacío con icono, título, explicación y llamada a la acción.
///
/// Nunca se muestra solo texto: siempre explica por qué está vacío y qué hacer
/// a continuación.
class EstadoVacio extends StatelessWidget {
  const EstadoVacio({
    super.key,
    required this.icono,
    required this.titulo,
    required this.mensaje,
    this.accionTexto,
    this.onAccion,
    this.accionIcono,
  });

  final IconData icono;
  final String titulo;
  final String mensaje;
  final String? accionTexto;
  final VoidCallback? onAccion;
  final IconData? accionIcono;

  @override
  Widget build(BuildContext context) {
    final paleta = PaletteScope.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: paleta.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(icono, size: 42, color: paleta.primary),
            ),
            const SizedBox(height: 20),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              mensaje,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
            if (accionTexto != null && onAccion != null) ...[
              const SizedBox(height: 24),
              AccionPrincipal(
                texto: accionTexto!,
                icono: accionIcono,
                onPressed: onAccion,
                expandir: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Banner de trabajo sin conexión.
///
/// No bloquea la app: informa que se puede seguir y que los cambios se suben
/// después. Es el mensaje clave para que el usuario no dude en empadronar.
class BannerSinConexion extends StatelessWidget {
  const BannerSinConexion({super.key, this.pendientes = 0});

  final int pendientes;

  @override
  Widget build(BuildContext context) {
    final paleta = PaletteScope.of(context);
    return Material(
      color: paleta.primary.withValues(alpha: 0.12),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            children: [
              Icon(Icons.cloud_off, size: 18, color: paleta.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  pendientes > 0
                      ? 'Sin conexión · $pendientes cambios guardados en el equipo'
                      : 'Sin conexión · puedes seguir trabajando',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opción de un filtro segmentado.
class SegmentoRida<T> {
  const SegmentoRida(this.valor, this.etiqueta);
  final T valor;
  final String etiqueta;
}

/// Filtro segmentado horizontal (Todos / Por habilitar / Habilitados).
///
/// Se usa en lugar de un menú porque el filtro es la decisión más frecuente de
/// la lista y debe estar siempre visible.
class FiltrosSegmentados<T> extends StatelessWidget {
  const FiltrosSegmentados({
    super.key,
    required this.opciones,
    required this.seleccionado,
    required this.onChanged,
  });

  final List<SegmentoRida<T>> opciones;
  final T seleccionado;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final paleta = PaletteScope.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: opciones.map((o) {
          final activo = o.valor == seleccionado;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(o.etiqueta),
              selected: activo,
              onSelected: (_) => onChanged(o.valor),
              backgroundColor: AppColors.surface,
              selectedColor: paleta.primary,
              labelStyle: TextStyle(
                color: activo ? Colors.white : AppColors.textSecondary,
                fontWeight: activo ? FontWeight.w600 : FontWeight.w500,
              ),
              side: BorderSide(
                color: activo ? paleta.primary : AppColors.divider,
              ),
              showCheckmark: false,
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Tarjeta de métrica para la pantalla de Inicio.
class TarjetaResumen extends StatelessWidget {
  const TarjetaResumen({
    super.key,
    required this.icono,
    required this.valor,
    required this.etiqueta,
    this.color,
    this.onTap,
  });

  final IconData icono;
  final String valor;
  final String etiqueta;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final paleta = PaletteScope.of(context);
    final tono = color ?? paleta.primary;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tono.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icono, color: tono, size: 22),
              ),
              const SizedBox(height: 12),
              Text(
                valor,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: tono,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                etiqueta,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Etiqueta de estado con color semántico.
///
/// Mismo estilo que [RidaStatusBadge] de la app de referencia: fondo al 10 % del
/// color, radio 20 y texto `w500`.
class ChipEstado extends StatelessWidget {
  const ChipEstado({
    super.key,
    required this.texto,
    required this.color,
    this.icono,
    this.compacto = true,
  });

  final String texto;
  final Color color;
  final IconData? icono;
  final bool compacto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compacto ? 8 : 12,
        vertical: compacto ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icono != null) ...[
            Icon(icono, size: compacto ? 12 : 16, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            texto,
            style: TextStyle(
              fontSize: compacto ? 11.5 : 13,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Fila etiqueta/valor de las fichas de detalle.
class DatoFila extends StatelessWidget {
  const DatoFila({
    super.key,
    required this.etiqueta,
    required this.valor,
    this.icono,
    this.destacado = false,
  });

  final String etiqueta;
  final String valor;
  final IconData? icono;
  final bool destacado;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icono != null) ...[
            const Icon(Icons.circle, size: 6, color: AppColors.divider),
            const SizedBox(width: 8),
          ],
          SizedBox(
            width: 116,
            child: Text(
              etiqueta,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              valor,
              style: TextStyle(
                fontSize: 14,
                fontWeight: destacado ? FontWeight.w600 : FontWeight.w400,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Diálogo de confirmación para acciones irreversibles.
///
/// Devuelve `true` solo si el usuario confirma explícitamente.
Future<bool> confirmarAccion(
  BuildContext context, {
  required String titulo,
  required String mensaje,
  String textoConfirmar = 'Confirmar',
  String textoCancelar = 'Cancelar',
  bool destructivo = false,
  IconData icono = Icons.help_outline,
}) async {
  final resultado = await showDialog<bool>(
    context: context,
    builder: (ctx) => envolverRida(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(
              icono,
              color: destructivo ? AppColors.error : AppColors.textPrimary,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(titulo)),
          ],
        ),
        content: Text(mensaje, style: const TextStyle(height: 1.4)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(textoCancelar),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: destructivo
                  ? AppColors.error
                  : PaletteScope.of(ctx).primary,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            child: Text(textoConfirmar),
          ),
        ],
      ),
    ),
  );
  return resultado ?? false;
}

/// Aviso breve de resultado. `esError` invierte los colores.
void mostrarAviso(
  BuildContext context,
  String mensaje, {
  bool esError = false,
  String? accionTexto,
  VoidCallback? onAccion,
}) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(mensaje, style: const TextStyle(fontSize: 14)),
        backgroundColor: esError ? AppColors.error : AppColors.aprobado,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
        margin: const EdgeInsets.all(12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        action: accionTexto == null
            ? null
            : SnackBarAction(
                label: accionTexto,
                textColor: Colors.white,
                onPressed: onAccion ?? () {},
              ),
        // El aviso no debe quedar en un color sin contraste con la paleta.
        elevation: 2,
      ),
    );
}
