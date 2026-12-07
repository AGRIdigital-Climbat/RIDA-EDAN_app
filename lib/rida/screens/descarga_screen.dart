import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/theme.dart';
import '../providers/auth_provider.dart';
import '../widgets/base.dart';
import '../../widgets/boton_volver.dart';

/// Descarga inicial de catálogos y EDAN.
///
/// Muestra **qué** se está descargando, no un spinner genérico, y permite
/// cancelar: lo ya descargado queda guardado y el resto se completa al
/// reintentar. Es la pantalla que decide si la app queda usable sin red.
class DescargaScreen extends StatelessWidget {
  const DescargaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<RidaAuthProvider>();
    final progreso = auth.progreso;
    final paleta = PaletteScope.of(context);

    return Scaffold(
      backgroundColor: paleta.background,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.06),
                                blurRadius: 14,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          padding: const EdgeInsets.all(10),
                          child: Image.asset('assets/images/RIDA_ICO.png'),
                        ),
                      ),
                      const SizedBox(height: 28),
                      const Text(
                        'Preparando la app',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Descargando la información para que puedas trabajar '
                        'sin conexión.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: AppColors.textSecondary.withValues(
                            alpha: 0.95,
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progreso?.fraccion ?? 0.02,
                          minHeight: 8,
                          backgroundColor: AppColors.divider,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const Icon(
                            Icons.downloading,
                            size: 16,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              progreso?.pendiente ?? 'Iniciando…',
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (auth.error != null) ...[
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.pending.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.info_outline,
                                size: 17,
                                color: AppColors.pending,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  auth.error!,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 28),
                      AccionSecundaria(
                        texto: 'Trabajar con lo descargado',
                        icono: Icons.arrow_forward,
                        onPressed: auth.ocupado
                            ? null
                            : () => context
                                  .read<RidaAuthProvider>()
                                  .continuarSinDescarga(),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Podrás terminar la descarga después desde Perfil.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary.withValues(
                            alpha: 0.85,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Positioned(top: 8, left: 8, child: BotonVolver()),
          ],
        ),
      ),
    );
  }
}
