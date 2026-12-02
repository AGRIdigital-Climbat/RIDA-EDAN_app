import 'package:flutter/material.dart';

import '../config/theme.dart';

/// Menú lateral de RIDA.
///
/// Misma estructura y mismo lenguaje visual que el menú de la app de
/// referencia: cabecera institucional, secciones en versalitas, ítems con icono
/// en cuadro de 40 px y pie de menú en una tarjeta blanca con las acciones
/// generales (perfil y salida).
///
/// RIDA solo tiene un módulo, así que la lista de herramientas muestra
/// únicamente RIDA, siempre marcado como activo.
class RidaDrawer extends StatelessWidget {
  const RidaDrawer({
    super.key,
    required this.nombreUsuario,
    required this.ambito,
    this.onCerrar,
    this.onPerfil,
    this.onSalir,
  });

  final String nombreUsuario;

  /// Ámbito geográfico del usuario (UGR y municipio). Se muestra bajo el nombre
  /// porque en un equipo compartido es la duda más frecuente: ¿de quién es esta
  /// sesión?
  final String ambito;

  final VoidCallback? onCerrar;
  final VoidCallback? onPerfil;
  final VoidCallback? onSalir;

  static const Color _neutro400 = Color(0xFF9CA3AF);
  static const Color _neutro500 = Color(0xFF6B7280);
  static const Color _salida = Color(0xFFEF4444);

  @override
  Widget build(BuildContext context) {
    final primary = PaletteScope.of(context).primary;
    final inicial = _iniciales(nombreUsuario);

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFFAFAFA), Color(0xFFF5F5F5)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            _cabecera(primary, inicial),
            _divisor(),
            _bloqueUsuario(primary),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                children: [
                  const _EtiquetaSeccion('HERRAMIENTAS'),
                  const SizedBox(height: 4),
                  _itemHerramienta(
                    icono: Icons.fact_check_outlined,
                     primary: primary,
                    titulo: 'RIDA',
                    subtitulo: 'Registro de Información de Daños',
                  ),
                ],
              ),
            ),
            _pie(),
          ],
        ),
      ),
    );
  }

  Widget _cabecera(Color primary, String inicial) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: primary.withValues(alpha: 0.15),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(Icons.shield_rounded, size: 20, color: primary),
          ),
          const SizedBox(width: 10),
          const Text(
            'SINAGER-SAT',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              letterSpacing: 0.5,
            ),
          ),
          const Spacer(),
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                inicial.toUpperCase(),
                style: TextStyle(
                  color: primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _divisor() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Container(height: 1, color: AppColors.divider),
  );

  Widget _bloqueUsuario(Color primary) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            nombreUsuario.isEmpty ? 'Usuario' : nombreUsuario,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Icon(Icons.place_outlined, size: 13, color: primary),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  ambito.isEmpty ? 'Sin ámbito asignado' : ambito,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _itemHerramienta({
    required IconData icono,
    required String titulo,
    required String subtitulo,
    required Color primary,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icono, size: 20, color: primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitulo,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: primary, shape: BoxShape.circle),
          ),
        ],
      ),
    );
  }

  Widget _pie() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          _itemPie(
            icono: Icons.person_rounded,
            titulo: 'Mi perfil',
            onTap: () {
              onCerrar?.call();
              onPerfil?.call();
            },
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            height: 1,
            color: AppColors.divider,
          ),
          _itemPie(
            icono: Icons.logout_rounded,
            titulo: 'Cerrar sesión',
            color: _salida,
            onTap: () {
              onCerrar?.call();
              onSalir?.call();
            },
          ),
        ],
      ),
    );
  }

  Widget _itemPie({
    required IconData icono,
    required String titulo,
    required VoidCallback onTap,
    Color? color,
  }) {
    final colorFinal = color ?? _neutro500;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(icono, size: 20, color: colorFinal),
              const SizedBox(width: 12),
              Text(
                titulo,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: colorFinal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _iniciales(String nombre) {
    if (nombre.trim().isEmpty) return 'U';
    return nombre
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0])
        .join();
  }
}

/// Etiqueta de sección del menú (HERRAMIENTAS, GENERAL...).
class _EtiquetaSeccion extends StatelessWidget {
  const _EtiquetaSeccion(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 12, top: 4),
      child: Text(
        texto,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: RidaDrawer._neutro400,
          letterSpacing: 1.5,
        ),
      ),
    );
  }
}
