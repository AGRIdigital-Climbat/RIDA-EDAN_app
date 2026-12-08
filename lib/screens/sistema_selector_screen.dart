import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../config/app_roles.dart';
import '../config/app_sistemas.dart';
import '../config/api_config.dart';
import '../config/theme.dart';
import '../providers/auth_provider.dart';
import '../providers/reporte_provider.dart';
import '../services/database_helper.dart';
import '../rida/services/database_helper.dart';
import 'login_screen.dart';

/// Pantalla de entrada para elegir a qué sistema ingresar.
///
/// Se muestra después del splash. El switch "Pruebas" cambia el servidor base
/// (SINAGER-SAT / api.climbat.net) para pruebas y capacitación.
class SistemaSelectorScreen extends StatefulWidget {
  const SistemaSelectorScreen({super.key});

  @override
  State<SistemaSelectorScreen> createState() => _SistemaSelectorScreenState();
}

class _SistemaSelectorScreenState extends State<SistemaSelectorScreen> {
  late bool _modoPruebas;

  /// Momento del último "atrás" en el menú: el segundo dentro de 2 s sale de
  /// la app (el primero solo avisa). Evita salidas accidentales.
  DateTime? _ultimoIntentoSalida;

  /// El atrás EN EL MENÚ no sale de la app de inmediato: hay que presionarlo
  /// dos veces seguidas (doble-press).
  void _atrasEnMenu() {
    final ahora = DateTime.now();
    final doble =
        _ultimoIntentoSalida != null &&
        ahora.difference(_ultimoIntentoSalida!) < const Duration(seconds: 2);
    if (doble) {
      SystemNavigator.pop();
      return;
    }
    _ultimoIntentoSalida = ahora;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Presioná de nuevo para salir de la app'),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    // El switch refleja el entorno ACTIVO (si la app se cerró en modo
    // pruebas, al reabrirla el switch debe aparecer encendido).
    _modoPruebas = ApiConfig.esPruebas;
  }

  Future<void> _cambiarModoPruebas(bool activar) async {
    if (!activar) {
      await _confirmarYAplicarCambio(false);
      return;
    }

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Modo de pruebas'),
          content: const Text(
            '¿Está seguro de ingresar al modo de pruebas?\n\n'
            'Se limpiará la caché local y deberá iniciar sesión con las '
            'credenciales del servidor de pruebas.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Aceptar'),
            ),
          ],
        );
      },
    );

    if (!mounted) return;
    if (confirmar == true) {
      await _aplicarCambioEntorno(true);
    }
  }

  /// Volver al entorno OFICIAL también limpia la caché y pide login.
  Future<void> _confirmarYAplicarCambio(bool pruebas) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Volver al entorno oficial'),
          content: const Text(
            '¿Salir del modo de pruebas?\n\n'
            'Se limpiará la caché local y deberá iniciar sesión con sus '
            'credenciales del servidor oficial.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Aceptar'),
            ),
          ],
        );
      },
    );

    if (!mounted) return;
    if (confirmar == true) {
      await _aplicarCambioEntorno(pruebas);
    }
  }

  /// Aplica el cambio de servidor de inmediato: limpia la caché local (BD
  /// cerrada y sesión/credenciales del entorno destino borradas), vacía los
  /// catálogos en memoria y VERIFICA que la BD apunta al archivo del entorno
  /// elegido. El resultado se muestra al usuario y queda en el registro.
  Future<void> _aplicarCambioEntorno(bool pruebas) async {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    final bdOk = await auth.cambiarEntornoActivo(pruebas: pruebas);
    if (!mounted) return;
    // Vacía catálogos/geografía en memoria y los recarga desde la BD del
    // entorno activo (ya reabierta por cambiarEntornoActivo).
    await context.read<ReporteProvider>().limpiarCatalogosMemoria();
    if (!mounted) return;
    setState(() => _modoPruebas = ApiConfig.esPruebas);

    final nombreBd = DatabaseHelper.nombreArchivoDbParaEnv(pruebas);
    final nombreBdRida = RidaDatabaseHelper.nombreDbParaEnv(pruebas);
    final entorno = pruebas
        ? 'PRUEBAS y Capacitación (api.climbat.net)'
        : 'OFICIAL (sinagersat.defensacivil.gob.bo)';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          bdOk
              ? 'Entorno $entorno activo · caché limpiada · BD: $nombreBd + $nombreBdRida'
              : 'Entorno $entorno activo, pero NO se pudo verificar la base '
                  'de datos local ($nombreBd + $nombreBdRida). Revise el registro.',
        ),
        backgroundColor: bdOk ? const Color(0xFF2E7D32) : AppColors.error,
        duration: const Duration(seconds: 5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const palette = Palettes.sinager;
    final auth = context.watch<AuthProvider>();
    final autenticado = auth.isAuthenticated;
    final esUgr = auth.idRol == AppRoles.ugrMunicipio;
    // El selector muestra SIEMPRE ambos sistemas (EDAN y RIDA) en los dos
    // entornos. Antes RIDA se ocultaba cuando había sesión activa de un rol
    // que no es UGR Municipio (`!autenticado || esUgr`), así que al abrir con
    // auto-login solo se veía el botón de EDAN. El control de acceso por rol
    // NO se pierde: `login_screen._irAlSistema` ya redirige a EDAN LOCALIDAD
    // si un rol sin permiso intenta entrar a RIDA.
    const mostrarRida = true;
    final tituloEdan = autenticado && !esUgr ? 'EDAN LOCALIDAD' : 'EDAN';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _atrasEnMenu();
      },
      child: PaletteScope(
        palette: palette,
        child: Theme(
          data: AppTheme.buildTheme(palette),
          child: Scaffold(
            backgroundColor: palette.background,
            body: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Align(
                      alignment: Alignment.topRight,
                      child: _SwitchPruebas(
                        value: _modoPruebas,
                        onChanged: (v) => _cambiarModoPruebas(v),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Image.asset(
                              'assets/images/LOGO_VIDECI_foreground.png',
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
                            if (_modoPruebas) ...[
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF3CD),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: const Color(0xFFFFEEBA),
                                  ),
                                ),
                                child: const Text(
                                  'Modo pruebas y capacitación activo: servidor api.climbat.net',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF856404),
                                    height: 1.3,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 32),
                            _SistemaCard(
                              icon: Icons.assessment_rounded,
                              title: tituloEdan,
                              subtitle:
                                  'Evaluación de Daños y Análisis de Necesidades',
                              color: Palettes.edan.primary,
                              enabled: true,
                              onTap: () => _abrirLogin(context, SistemaApp.edan),
                            ),
                            if (mostrarRida) ...[
                              const SizedBox(height: 14),
                              _SistemaCard(
                                icon: Icons.bar_chart_rounded,
                                title: 'RIDA',
                                subtitle: 'Registro de Información de Daños',
                                color: Palettes.rida.primary,
                                enabled: true,
                                onTap: () =>
                                    _abrirLogin(context, SistemaApp.rida),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  }

  /// El login configura el entorno del sistema y, si ya hay sesión guardada,
  /// entra directo; si no, muestra el formulario.
  void _abrirLogin(BuildContext context, SistemaApp sistema) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LoginScreen(
          sistema: sistema,
          esPruebas: _modoPruebas,
        ),
      ),
    );
  }
}

class _SwitchPruebas extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchPruebas({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    const activeColor = Color(0xFFB45309);
    return Container(
      padding: const EdgeInsets.only(left: 12, right: 4, top: 2, bottom: 2),
      decoration: BoxDecoration(
        color: value ? const Color(0xFFFFF7ED) : Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: value ? const Color(0xFFFED7AA) : AppColors.divider,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Pruebas',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: value ? activeColor : AppColors.textSecondary,
                ),
              ),
              Text(
                'Capacitación',
                style: TextStyle(
                  fontSize: 10,
                  color: value ? activeColor : AppColors.textSecondary,
                ),
              ),
            ],
          ),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeTrackColor: activeColor,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      ),
    );
  }
}

class _SistemaCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final bool enabled;
  final VoidCallback onTap;

  const _SistemaCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.enabled,
    required this.onTap,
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
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: enabled
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                      ),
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
