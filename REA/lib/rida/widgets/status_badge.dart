import 'package:flutter/material.dart';

import '../config/theme.dart';

/// Etiqueta de estado con color semántico.
///
/// Mismo lenguaje que la app de referencia: fondo del color al 10 % de opacidad,
/// radio 20 y texto de 12 px `w500`.
class RidaStatusBadge extends StatelessWidget {
  const RidaStatusBadge({super.key, required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: color,
        ),
      ),
    );
  }
}

/// Icono del estado de sincronización en el menú/appbar.
///
/// Tres estados y solo tres: al día, con errores repetidos o pendiente de subir.
class SyncIndicator extends StatelessWidget {
  const SyncIndicator({super.key, required this.isSynced, this.errorCount});

  final bool isSynced;
  final int? errorCount;

  @override
  Widget build(BuildContext context) {
    if (isSynced) {
      return const Icon(Icons.cloud_done, size: 20, color: AppColors.completed);
    }
    if (errorCount != null && errorCount! >= 3) {
      return const Icon(Icons.cloud_off, size: 20, color: AppColors.error);
    }
    return const Icon(Icons.cloud_upload, size: 20, color: AppColors.pending);
  }
}

/// Chip de conectividad para el appbar.
///
/// Es el indicador de siempre visible: en verde "En línea", en rojo
/// "Sin conexión". El aviso largo de trabajo sin conexión va aparte, en el
/// cuerpo, para no comerse el alto del appbar.
class ConnectionChip extends StatelessWidget {
  const ConnectionChip({super.key, required this.enLinea, this.chequeado = true});

  final bool enLinea;

  /// `false` mientras el sistema todavía no respondió: se muestra neutro.
  final bool chequeado;

  @override
  Widget build(BuildContext context) {
    final color = !chequeado
        ? AppColors.textSecondary
        : (enLinea ? AppColors.completed : AppColors.error);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: enLinea && chequeado ? color : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            !chequeado
                ? Icons.wifi_find
                : (enLinea ? Icons.wifi : Icons.wifi_off),
            size: 12,
            color: enLinea && chequeado ? Colors.white : color,
          ),
          const SizedBox(width: 4),
          Text(
            !chequeado
                ? 'Comprobando'
                : (enLinea ? 'En línea' : 'Sin conexión'),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: enLinea && chequeado ? Colors.white : color,
            ),
          ),
        ],
      ),
    );
  }
}
