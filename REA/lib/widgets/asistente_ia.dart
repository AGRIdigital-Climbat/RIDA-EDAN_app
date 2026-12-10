import 'package:flutter/material.dart';
import '../config/api_config.dart';
import '../config/theme.dart';
import '../providers/asistente_ia_provider.dart';
import 'asistente_ia/asistente_ia_bottom_sheet.dart';

/// FAB pequeño de acceso al asistente IA. Pensado para apilarse sobre el FAB
/// principal (u ocupar su lugar cuando no lo hay): siempre visible y abierto
/// desde cualquier pantalla sin depender del AppBar.
class AsistenteIaFab extends StatelessWidget {
  final Color? fabColor;

  /// `heroTag` configurable: si el mismo FAB vive en el shell Y en pantallas
  /// pusheadas, dos instancias comparten tag durante la transición y el
  /// HeroController lanza "multiple heroes share the same tag". Cada pantalla
  /// de RIDA usa uno único; el default mantiene el comportamiento en EDAN.
  final String heroTag;

  const AsistenteIaFab({
    super.key,
    this.fabColor,
    this.heroTag = 'asistente_ia_fab',
  });

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.small(
      // heroTag único: en resp_screen convive con el FAB «Nuevo reporte»
      // (sin él, ambos heredan el tag default y el HeroController revienta
      // al empujar cualquier ruta).
      heroTag: heroTag,
      tooltip: 'Asistente con IA',
      backgroundColor: fabColor ?? PaletteScope.of(context).primary,
      foregroundColor: Colors.white,
      onPressed: () => _abrirAsistente(context),
      child: const Icon(Icons.smart_toy),
    );
  }

  Future<void> _abrirAsistente(BuildContext context) async {
    // Sin pedir micro al abrir: ahora el chat arranca en MODO TEXTO por
    // defecto, y `AsistenteVozService.initStt()` solicita el micro solo
    // cuando el usuario activa el modo voz. Antes, negar el micro cerraba
    // también el chat escrito.
    if (!context.mounted) return;

    final provider = AsistenteIAProvider();

    if (context.mounted) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => AsistenteIABottomSheet(provider: provider),
      );
    }
  }
}

/// FAB pequeño contextual para el wizard EDAN. Muestra el asistente con
/// contexto de la página/sección actual y filtra por grupo documental.
class AsistenteIaFormFab extends StatelessWidget {
  final String pageTitle;
  final String pageKey;
  final Color? fabColor;

  /// Único lugar de la app que menciona el grupo: el asistente del wizard.
  /// Apunta al grupo 1 (aún vacío en el servidor; se llena después). Si el
  /// chat responde 400/404 por el grupo, el servicio reintenta sin grupo.
  static const int _grupoId = ApiConfig.grupoIdAsistenteWizard;

  const AsistenteIaFormFab({
    super.key,
    required this.pageTitle,
    required this.pageKey,
    this.fabColor,
  });

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.small(
      heroTag: 'asistente_ia_form_fab',
      tooltip: 'Ayuda con esta sección',
      backgroundColor: fabColor ?? PaletteScope.of(context).primary,
      foregroundColor: Colors.white,
      onPressed: () => _abrirAsistente(context),
      child: const Icon(Icons.smart_toy),
    );
  }

  Future<void> _abrirAsistente(BuildContext context) async {
    // Igual que el FAB global: sin micro por adelantado (modo texto es el
    // default; el permiso se pide solo al activar la voz).
    if (!context.mounted) return;

    final provider = AsistenteIAProvider(
      grupoId: _grupoId,
      contextoPantalla: pageTitle,
    );

    if (context.mounted) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => AsistenteIABottomSheet(provider: provider),
      );
    }
  }
}
