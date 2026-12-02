import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_roles.dart';
import '../config/app_sistemas.dart';
import '../config/theme.dart';
import '../providers/auth_provider.dart';
import 'login_screen.dart';

/// Pantalla de entrada para elegir a qué sistema ingresar.
///
/// Se muestra ANTES del login. Si ya hay una sesión activa, entra directo
/// al sistema elegido; si no, abre el login del sistema seleccionado.
class SistemaSelectorScreen extends StatelessWidget {
  const SistemaSelectorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const palette = Palettes.sinager;
    final auth = context.watch<AuthProvider>();
    final autenticado = auth.isAuthenticated;
    final esUgr = auth.idRol == AppRoles.ugrMunicipio;
    // Antes del login no se conoce el rol: se muestran ambos sistemas.
    // Con sesión activa, RIDA solo aparece para UGR Municipio.
    final mostrarRida = !autenticado || esUgr;
    final tituloEdan = autenticado && !esUgr ? 'EDAN LOCALIDAD' : 'EDAN';
    return PaletteScope(
      palette: palette,
      child: Theme(
        data: AppTheme.buildTheme(palette),
        child: Scaffold(
          backgroundColor: palette.background,
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Image.asset(
                        'assets/images/LOGO_VIDECI_1024.png',
                        width: 88,
                        height: 88,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'SINAGER-SAT',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: palette.primary,
                          letterSpacing: 2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Seleccione el sistema al que desea ingresar',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 32),
                      _SistemaCard(
                        icon: Icons.assessment_rounded,
                        title: tituloEdan,
                        subtitle: 'Evaluación de Daños y Análisis de Necesidades',
                        color: Palettes.edan.primary,
                        enabled: true,
                        onTap: () => _abrirEdan(context),
                      ),
                      if (mostrarRida) ...[
                        const SizedBox(height: 14),
                        _SistemaCard(
                          icon: Icons.bar_chart_rounded,
                          title: 'RIDA',
                          subtitle: 'Registro de Información de Daños',
                          color: Palettes.rida.primary,
                          enabled: true,
                          onTap: () => _abrirRida(context),
                        ),
                      ],
                      const SizedBox(height: 14),
                      _SistemaCard(
                        icon: Icons.science_outlined,
                        title: 'EDAN',
                        badge: 'PRUEBAS',
                        subtitle: 'Servidor de pruebas · api.climbat.net',
                        color: const Color(0xFF6B7280),
                        enabled: true,
                        onTap: () => _abrirEdanPruebas(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _abrirEdan(BuildContext context) =>
      _abrirLogin(context, SistemaApp.edan);

  void _abrirRida(BuildContext context) =>
      _abrirLogin(context, SistemaApp.rida);

  void _abrirEdanPruebas(BuildContext context) =>
      _abrirLogin(context, SistemaApp.edanPruebas);

  /// El login configura el entorno del sistema y, si ya hay sesión guardada,
  /// entra directo; si no, muestra el formulario.
  void _abrirLogin(BuildContext context, SistemaApp sistema) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => LoginScreen(sistema: sistema)),
    );
  }
}

class _SistemaCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final bool enabled;
  final String? badge;
  final VoidCallback onTap;

  const _SistemaCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.enabled,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = enabled ? color : AppColors.textSecondary;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      elevation: enabled ? 1.5 : 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: enabled
                  ? color.withValues(alpha: 0.25)
                  : AppColors.divider,
              width: 1.2,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: effectiveColor.withValues(alpha: enabled ? 0.12 : 0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: effectiveColor, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: enabled
                                  ? AppColors.textPrimary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF3CD),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: const Color(0xFFFFEEBA),
                              ),
                            ),
                            child: Text(
                              badge!,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF856404),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        color: enabled
                            ? AppColors.textSecondary
                            : AppColors.textSecondary.withValues(alpha: 0.8),
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                enabled ? Icons.arrow_forward_ios_rounded : Icons.lock_outline,
                size: enabled ? 16 : 20,
                color: enabled ? effectiveColor : AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}