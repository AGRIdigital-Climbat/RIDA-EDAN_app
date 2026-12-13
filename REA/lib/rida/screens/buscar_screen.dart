import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/volver_al_menu.dart';
import '../config/theme.dart';
import '../models/catalogos.dart';
import '../models/rida_evento.dart';
import '../models/rida_registro.dart';
import '../providers/auth_provider.dart';
import '../providers/connectivity_provider.dart';
import '../providers/empadronamiento_provider.dart';
import '../services/database_helper.dart';
import '../utils/offline_id.dart';
import '../widgets/base.dart';
import '../widgets/tarjetas.dart';
import 'empadronamiento_screen.dart';

/// Origen de la búsqueda.
enum OrigenBusqueda {
  plataforma('En la plataforma'),
  equipo('En este equipo');

  const OrigenBusqueda(this.etiqueta);
  final String etiqueta;
}

/// Búsqueda de personas empadronadas.
///
/// Sirve para **no duplicar**: antes de registrar, el usuario comprueba si la
/// persona ya existe. Por eso hay dos orígenes y no uno:
/// - **En la plataforma** (requiere red): todo lo ya subido. Es la fuente de
///   verdad para saber si alguien está empadronado.
/// - **En este equipo** (sin red): solo lo descargado o creado localmente.
///   Sirve para revisar y corregir el trabajo del día, no para afirmar que la
///   persona no existe en el servidor.
class BuscarScreen extends StatefulWidget {
  const BuscarScreen({super.key});

  @override
  State<BuscarScreen> createState() => _BuscarScreenState();
}

class _BuscarScreenState extends State<BuscarScreen> {
  final TextEditingController _control = TextEditingController();
  Timer? _debounce;

  OrigenBusqueda _origen = OrigenBusqueda.plataforma;
  List<PersonaEncontrada> _remotos = const [];
  List<ResultadoLocal> _locales = const [];
  bool _buscando = false;
  String? _error;
  String _ultimoTermino = '';

  @override
  void initState() {
    super.initState();
    // Sin conexión se ofrece de entrada la búsqueda local: es la única útil.
    if (!context.read<RidaConnectivityProvider>().enLinea) {
      _origen = OrigenBusqueda.equipo;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _control.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enLinea = context.select<RidaConnectivityProvider, bool>(
      (c) => c.enLinea,
    );
    final paleta = PaletteScope.of(context);

    return Scaffold(
      backgroundColor: paleta.background,
      appBar: AppBar(
        leading: menuLeadingEnEscritorio(),
        title: const Text('Buscar persona', style: TextStyle(fontSize: 17)),
      ),
      body: Column(
        children: [
          // --- Búsqueda ---
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _control,
              textInputAction: TextInputAction.search,
              autofocus: false,
              onChanged: _alEscribir,
              onSubmitted: (_) => _buscar(_control.text),
              decoration: InputDecoration(
                hintText: 'Nombre, apellido o documento',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _control.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: _limpiar,
                        icon: const Icon(Icons.close),
                        tooltip: 'Limpiar',
                      ),
              ),
            ),
          ),

          // --- Origen ---
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: FiltrosSegmentados<OrigenBusqueda>(
              opciones: [
                for (final o in OrigenBusqueda.values)
                  SegmentoRida(o, o.etiqueta),
              ],
              seleccionado: _origen,
              onChanged: (o) => setState(() => _origen = o),
            ),
          ),

          Expanded(child: _cuerpo(enLinea)),
        ],
      ),
    );
  }

  Widget _cuerpo(bool enLinea) {
    if (_control.text.trim().isEmpty) return _instrucciones(enLinea);
    if (_buscando) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return EstadoVacio(
        icono: Icons.cloud_off,
        titulo: 'No se pudo buscar',
        mensaje: _error!,
        accionTexto: 'Reintentar',
        accionIcono: Icons.refresh,
        onAccion: () => _buscar(_ultimoTermino),
      );
    }

    if (_origen == OrigenBusqueda.plataforma) {
      if (_remotos.isEmpty) {
        return EstadoVacio(
          icono: Icons.person_off_outlined,
          titulo: 'Sin coincidencias',
          mensaje:
              'Nadie empadronado en la plataforma coincide con '
              '"$_ultimoTermino" dentro de tu municipio.',
          accionTexto: 'Revisar en este equipo',
          accionIcono: Icons.phone_android,
          onAccion: () => setState(() => _origen = OrigenBusqueda.equipo),
        );
      }
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        itemCount: _remotos.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return _AvisoFuente(
              texto: '${_remotos.length} resultado(s) en la plataforma.',
            );
          }
          return TarjetaPersona(persona: _remotos[i - 1]);
        },
      );
    }

    if (_locales.isEmpty) {
      return EstadoVacio(
        icono: Icons.person_off_outlined,
        titulo: 'Sin coincidencias locales',
        mensaje:
            'No hay nadie con "$_ultimoTermino" entre los datos que '
            'están en este equipo.',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: _locales.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return const _AvisoFuente(
            texto:
                'Datos guardados en este equipo. Revisa el formulario antes '
                'de registrar de nuevo.',
          );
        }
        return _TarjetaLocal(
          resultado: _locales[i - 1],
          onAbrir: () => _abrirFormulario(_locales[i - 1]),
        );
      },
    );
  }

  /// Estado inicial: explica para qué sirve cada búsqueda antes de escribir.
  Widget _instrucciones(bool enLinea) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Card(
          elevation: 1,
          margin: const EdgeInsets.only(bottom: 14),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.tips_and_updates_outlined,
                      size: 18,
                      color: PaletteScope.of(context).primary,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Para qué sirve',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'Antes de registrar una familia, busca a la persona para '
                  'comprobar que no esté ya empadronada. Así se evitan '
                  'duplicados.',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.4,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (!enLinea)
          const EstadoVacio(
            icono: Icons.wifi_off,
            titulo: 'Sin conexión',
            mensaje:
                'Puedes buscar en los datos de este equipo, pero no en '
                'la plataforma. La búsqueda en la plataforma necesita internet.',
          ),
      ],
    );
  }

  void _alEscribir(String valor) {
    setState(() {}); // para mostrar/ocultar la "X"
    _debounce?.cancel();
    if (valor.trim().isEmpty) {
      setState(() {
        _remotos = const [];
        _locales = const [];
        _error = null;
        _buscando = false;
      });
      return;
    }
    // 400 ms: evita una petición por cada tecla escrita, sin que se pierda la
    // sensación de respuesta inmediata.
    _debounce = Timer(const Duration(milliseconds: 400), () => _buscar(valor));
  }

  void _limpiar() {
    _control.clear();
    setState(() {
      _remotos = const [];
      _locales = const [];
      _error = null;
      _buscando = false;
    });
  }

  Future<void> _buscar(String termino) async {
    final t = termino.trim();
    if (t.isEmpty) return;

    // Ignora pulsaciones que ya no aplican al texto actual.
    if (t != _control.text.trim()) return;

    setState(() {
      _buscando = true;
      _error = null;
      _ultimoTermino = t;
    });

    if (_origen == OrigenBusqueda.equipo) {
      final locales = await RidaDatabaseHelper.instance.buscarIntegrantesLocales(t);
      if (!mounted || t != _control.text.trim()) return;
      setState(() {
        _locales = locales;
        _buscando = false;
      });
      return;
    }

    try {
      final remotos = await EmpadronamientoProvider.instance.buscarPersonas(
        t,
        RidaAuthProvider.instance.scope,
      );
      if (!mounted || t != _control.text.trim()) return;
      setState(() {
        _remotos = remotos;
        _buscando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('RidaApiException: ', '');
        _buscando = false;
      });
    }
  }

  /// Abre el formulario donde ya está empadronada, desde la caché local.
  Future<void> _abrirFormulario(ResultadoLocal r) async {
    final idFormulario = r.idFormulario;
    if (idFormulario == null) {
      mostrarAviso(
        context,
        'Esta persona pertenece a una familia sin formulario asociado.',
        esError: true,
      );
      return;
    }

    final formulario = await RidaDatabaseHelper.instance.leerFormulario(
      idFormulario,
    );
    if (!mounted) return;

    if (formulario == null) {
      mostrarAviso(
        context,
        'El detalle de esa localidad no está descargado. Abre el evento RIDA '
        'para cargarlo.',
        esError: true,
      );
      return;
    }

    final localidad = LocalidadFormulario(
      idFormulario: formulario.idFormulario,
      idEdanLocalidad: formulario.idEdanLocalidad,
      idEdan: formulario.idEdan,
      idEventoRida: formulario.idEventoRida,
      localidad: formulario.localidadNombre,
      idDepartamento: formulario.idDepartamento,
      idMunicipio: formulario.idMunicipio,
      departamentoNombre: formulario.departamentoNombre,
      municipioNombre: formulario.municipioNombre,
      estado: EstadoRef.desdeCampos(formulario.estado, formulario.estado),
      codigoEdan: formulario.codigoEdan,
      nFamilias: formulario.nFamilias,
      nIntegrantes: formulario.nIntegrantes,
      nNecesidades: formulario.nNecesidades,
    );

    // La búsqueda abre el empadronamiento con la localidad de esa persona ya
    // seleccionada, sin pasar por la antigua pantalla intermedia.
    await abrirEmpadronamiento(
      context,
      formulario.idEventoRida,
      localidadInicial: localidad,
    );

    if (mounted) _buscar(_control.text);
  }
}

class _AvisoFuente extends StatelessWidget {
  const _AvisoFuente({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.inProgress.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.info_outline,
              size: 16,
              color: AppColors.inProgress,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                texto,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.3,
                  color: AppColors.inProgress,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Resultado local: persona + familia + localidad, con acceso directo al
/// formulario. Distingue lo que ya se subió de lo que sigue en el equipo.
class _TarjetaLocal extends StatelessWidget {
  const _TarjetaLocal({required this.resultado, required this.onAbrir});

  final ResultadoLocal resultado;
  final VoidCallback onAbrir;

  @override
  Widget build(BuildContext context) {
    final p = resultado.persona;
    final nombre = '${p.nombre} ${p.apellido}'.trim();

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    nombre,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                if (resultado.sincronizado)
                  const ChipEstado(
                    texto: 'Subido',
                    color: AppColors.aprobado,
                    icono: Icons.cloud_done,
                  )
                else
                  const ChipEstado(
                    texto: 'Por subir',
                    color: AppColors.pending,
                    icono: Icons.cloud_upload_outlined,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            DatoFila(
              etiqueta: 'Documento',
              valor: (p.numeroDocumento ?? '').isEmpty
                  ? 'Sin registro'
                  : '${p.tipoDocumento} ${p.numeroDocumento}',
              icono: Icons.badge,
            ),
            DatoFila(
              etiqueta: 'Familia',
              valor: OfflineId.corto(resultado.idFamiliaOff),
              icono: Icons.family_restroom,
            ),
            DatoFila(
              etiqueta: 'Localidad',
              valor: resultado.localidadNombre.isEmpty
                  ? '—'
                  : resultado.localidadNombre,
              icono: Icons.location_city,
            ),
            const SizedBox(height: 12),
            AccionSecundaria(
              texto: 'Abrir formulario',
              icono: Icons.open_in_new,
              onPressed: onAbrir,
            ),
          ],
        ),
      ),
    );
  }
}
