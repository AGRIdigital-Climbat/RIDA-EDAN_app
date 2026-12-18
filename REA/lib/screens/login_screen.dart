import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_roles.dart';
import '../config/app_sistemas.dart';
import '../config/role_router.dart';
import '../config/theme.dart';
import '../providers/auth_provider.dart';
import '../rida/rida_entry.dart';
import '../services/sistema_preference.dart';
import '../widgets/boton_volver.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';
import '../services/app_logger_ui.dart';

class LoginScreen extends StatefulWidget {
  /// Sistema elegido en el selector previo al login.
  final SistemaApp sistema;

  /// Cuando es `true`, la app usa el servidor de pruebas (api.climbat.net)
  /// para pruebas y capacitación.
  final bool esPruebas;

  const LoginScreen({
    super.key,
    this.sistema = SistemaApp.edan,
    this.esPruebas = false,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usuarioController = TextEditingController();
  final _contrasenaController = TextEditingController();
  bool _obscurePassword = true;
  bool _preparando = true;

  @override
  void initState() {
    super.initState();
    // Configura el servidor según el sistema elegido y, si ya existe una
    // sesión/credenciales guardadas para ese entorno, entra directo.
    WidgetsBinding.instance.addPostFrameCallback((_) => _prepararSistema());
  }

  Future<void> _prepararSistema() async {
    final authProvider = context.read<AuthProvider>();
    final ok = await authProvider.configurarEntorno(pruebas: widget.esPruebas);
    if (!mounted) return;
    if (ok) {
      _irAlSistema(authProvider);
      return;
    }
    setState(() => _preparando = false);
  }

  @override
  void dispose() {
    _usuarioController.dispose();
    _contrasenaController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    final authProvider = context.read<AuthProvider>();
    final success = await authProvider.login(
      _usuarioController.text.trim(),
      _contrasenaController.text,
    );

    if (mounted) {
      if (success) {
        _irAlSistema(authProvider);
      } else {
        showAppSnackBar(
          context,
          SnackBar(
            content: Text(authProvider.error ?? 'Error al iniciar sesión'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  /// Abre el sistema elegido. Si se eligió RIDA con un rol sin acceso,
  /// se avisa y se ingresa a EDAN (LOCALIDAD) para no dejar al usuario
  /// en un callejón sin salida.
  Future<void> _irAlSistema(AuthProvider authProvider) async {
    final esRida = widget.sistema == SistemaApp.rida;
    final puedeRida = authProvider.idRol == AppRoles.ugrMunicipio;

    if (esRida && !puedeRida) {
      showAppSnackBar(
        context,
        const SnackBar(
          content: Text(
            'RIDA solo está disponible para UGR Municipio. '
            'Ingresando a EDAN LOCALIDAD.',
          ),
          backgroundColor: AppColors.enRevision,
        ),
      );
    }

    // Recuerda el sistema efectivo para restaurar su sesión al reabrir.
    final sistemaEfectivo = esRida && puedeRida
        ? SistemaApp.rida
        : SistemaApp.edan;
    await SistemaPreference.guardar(sistemaEfectivo);
    if (!mounted) return;

    final Widget destino = esRida && puedeRida
        ? const RidaEntry()
        : homeForRole(authProvider);

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => destino),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    const palette = Palettes.sinager;
    final esRida = widget.sistema == SistemaApp.rida;
    final esPruebas = widget.esPruebas;

    if (_preparando) {
      return Scaffold(
        backgroundColor: palette.background,
        appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return PaletteScope(
      palette: palette,
      child: Theme(
        data: AppTheme.buildTheme(palette),
        child: Scaffold(
          backgroundColor: palette.background,
          body: SafeArea(
            child: Stack(
              children: [
                Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: ConstrainedBox(
                        // En Windows la ventana es ancha: el formulario se
                        // mantiene en un ancho cómodo en lugar de estirarse.
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Image.asset(
                                'assets/images/LOGO_VIDECI_foreground.png',
                                width: 100,
                                height: 100,
                                fit: BoxFit.contain,
                              ),
                              const SizedBox(height: 32),
                              Text(
                                'SINAGER-SAT',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: palette.primary,
                                  letterSpacing: 2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                esRida ? 'RIDA' : 'EDAN',
                                style: TextStyle(
                                  fontSize: 36,
                                  fontWeight: FontWeight.bold,
                                  color: palette.primary,
                                  letterSpacing: 2,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                esRida
                                    ? 'Registro de Información de Daños'
                                    : 'Evaluación de Daños y Análisis de Necesidades',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                  height: 1.3,
                                ),
                              ),
                              if (esPruebas) ...[
                                const SizedBox(height: 12),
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
                                    'Modo pruebas y capacitación: los datos se guardan '
                                    'en api.climbat.net',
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
                              const SizedBox(height: 48),
                              CustomTextField(
                                label: 'Carnet de identidad o usuario',
                                hint: 'Ingrese su carnet o usuario',
                                controller: _usuarioController,
                                keyboardType: TextInputType.text,
                                prefixIcon: const Icon(Icons.person_outline),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Ingrese su carnet o usuario';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 16),
                              CustomTextField(
                                label: 'Contraseña',
                                hint: 'Ingrese su contraseña',
                                controller: _contrasenaController,
                                obscureText: _obscurePassword,
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_off
                                        : Icons.visibility,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscurePassword = !_obscurePassword;
                                    });
                                  },
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Ingrese su contraseña';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: () async {
                                    final result = await Navigator.of(context)
                                        .push(
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                const ForgotPasswordScreen(),
                                          ),
                                        );
                                    if (result != null &&
                                        result is Map<String, String>) {
                                      setState(() {
                                        _usuarioController.text =
                                            result['carnet']!;
                                        _contrasenaController.text =
                                            result['contrasena']!;
                                      });
                                    }
                                  },
                                  child: const Text(
                                    '¿Olvidó su contraseña?',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Consumer<AuthProvider>(
                                builder: (context, auth, child) {
                                  return CustomButton(
                                    text: 'Iniciar Sesión',
                                    onPressed: _handleLogin,
                                    isLoading: auth.isLoading,
                                  );
                                },
                              ),
                              // Auto-registro deshabilitado en iOS (publicación App Store / cuenta administrada).
                              if (kIsWeb ||
                                  defaultTargetPlatform !=
                                      TargetPlatform.iOS) ...[
                                const SizedBox(height: 16),
                                TextButton(
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => const RegisterScreen(),
                                      ),
                                    );
                                  },
                                  child: Text(
                                    '¿No tiene cuenta? Regístrese',
                                    style: TextStyle(
                                      color: palette.primary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const Positioned(top: 8, left: 8, child: BotonVolver()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
