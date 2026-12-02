import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/api_config.dart';
import '../config/app_roles.dart';
import '../config/app_sistemas.dart';
import '../config/role_router.dart';
import '../config/theme.dart';
import '../providers/auth_provider.dart';
import '../rida/rida_entry.dart';
import '../services/sistema_preference.dart';
import 'sistema_selector_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeIn));
    _controller.forward();

    _initializeApp();
  }

  Future<void> _initializeApp() async {
    final authProvider = context.read<AuthProvider>();
    SistemaApp? ultimoSistema;
    try {
      // Restaura el entorno del último sistema usado y su sesión, para que
      // al reabrir la app el usuario siga dentro sin volver a loguearse.
      ultimoSistema = await SistemaPreference.leer();
      await authProvider.initialize();
      // Instalaciones previas sin preferencia: si hay sesión, se adopta el
      // entorno activo como último sistema para no sacar al usuario.
      if (ultimoSistema == null && authProvider.isAuthenticated) {
        ultimoSistema = SistemaPreference.desdeEntorno(
          pruebas: ApiConfig.esPruebas,
        );
        await SistemaPreference.guardar(ultimoSistema);
      }
      if (ultimoSistema != null) {
        final esPruebas = SistemaPreference.esPruebas(ultimoSistema);
        if (ApiConfig.esPruebas != esPruebas) {
          await authProvider.configurarEntorno(pruebas: esPruebas);
        }
      }
    } catch (e) {
      try {
        await authProvider.initialize();
      } catch (_) {}
    }

    await Future.delayed(const Duration(milliseconds: 800));

    if (!mounted) return;

    final autenticado = authProvider.isAuthenticated;
    if (ultimoSistema != null && autenticado) {
      final destino = _destinoSistema(ultimoSistema, authProvider);
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => destino));
      return;
    }

    // Sin sesión (o sin sistema previo) se muestra el selector.
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const SistemaSelectorScreen()),
    );
  }

  Widget _destinoSistema(SistemaApp sistema, AuthProvider authProvider) {
    final puedeRida = authProvider.idRol == AppRoles.ugrMunicipio;
    if (sistema == SistemaApp.rida && puedeRida) {
      return const RidaEntry();
    }
    return homeForRole(authProvider);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palettes.sinager.primary,
      body: Center(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                'assets/images/LOGO_VIDECI_1024.png',
                width: 120,
                height: 120,
              ),
              const SizedBox(height: 32),
              const Text(
                'SINAGER-SAT',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'EDAN',
                style: TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 4,
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  'Evaluación de Daños y Análisis de Necesidades',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white.withValues(alpha: 0.9),
                    letterSpacing: 0.5,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(height: 48),
              SizedBox(
                width: 40,
                height: 40,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    Colors.white.withValues(alpha: 0.8),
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
