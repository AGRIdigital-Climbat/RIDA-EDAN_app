import 'dart:convert';

import '../config/api_config.dart';
import '../models/catalogos.dart';
import '../models/familia.dart';
import '../models/rida_evento.dart';
import '../models/rida_registro.dart';
import '../utils/rida_texto.dart';
import 'api_service.dart';
import 'connectivity_service.dart';
import 'database_helper.dart';

/// Progreso de la descarga inicial, para la pantalla de espera.
class ProgresoDescarga {
  const ProgresoDescarga(this.actual, this.total, this.pendiente);

  final int actual;
  final int total;
  final String pendiente;

  double get fraccion => total == 0 ? 0 : actual / total;
}

/// Repositorio del módulo RIDA.
///
/// Combina red y caché local: la UI siempre lee de SQLite y pide refresh
/// explícito cuando hay red.
class RidaService {
  RidaService._();

  static final RidaService instance = RidaService._();

  RidaDatabaseHelper get _db => RidaDatabaseHelper.instance;
  RidaApiService get _api => RidaApiService.instance;
  RidaConnectivityService get _conn => RidaConnectivityService.instance;

  // --- catálogo --------------------------------------------------------------

  /// Descarga los catálogos y los persiste.
  ///
  /// Los que vuelven vacíos usan el fallback de [catalogos.dart] para no dejar
  /// selects sin opciones: verificado que `cat-tipo-albergue` responde `total: 0`.
  Future<Catalogos> descargarCatalogos() async {
    final provisionales = <String>{};

    Future<List<ItemCatalogo>> cargar(
      String kind,
      String endpoint,
      List<ItemCatalogo> fallback,
    ) async {
      try {
        final lista = ordenarAlfabetico(
          (await _api.getItems(endpoint)).map(ItemCatalogo.desdeJson).toList(),
          (i) => i.nombre,
        );
        if (lista.isEmpty) {
          provisionales.add(kind);
          await _db.guardarCatalogo(kind, fallback);
          return fallback;
        }
        await _db.guardarCatalogo(kind, lista);
        return lista;
      } on RidaApiException {
        provisionales.add(kind);
        await _db.guardarCatalogo(kind, fallback);
        return fallback;
      }
    }

    final parentescos = await cargar(
      'parentescos',
      ApiConfig.catParentescoEndpoint,
      parentescosProvisional,
    );
    final discapacidades = await cargar(
      'discapacidades',
      ApiConfig.catDiscapacidadEndpoint,
      discapacidadesProvisional,
    );
    final albergues = await cargar(
      'albergues',
      ApiConfig.catAlbergueEndpoint,
      alberguesProvisional,
    );
    final tiposDocumentoIdentidad = await cargar(
      'tiposDocumentoIdentidad',
      ApiConfig.catTipoDocumentoIdentidadEndpoint,
      tiposDocumentoIdentidadProvisional,
    );
    final estadosFormulario = await cargar(
      'estadosFormulario',
      ApiConfig.catEstadoFormularioEndpoint,
      const [],
    );
    final estadosEvento = await cargar(
      'estadosEvento',
      ApiConfig.eventoCatalogoEstadoEndpoint,
      const [],
    );

    // Necesidades viven en otro módulo.
    final (categorias, articulos) = await descargarCatalogosNecesidades();
    if (categorias.isEmpty) provisionales.add('categoriasAyuda');
    if (articulos.isEmpty) provisionales.add('articulosAyuda');

    return Catalogos(
      parentescos: parentescos,
      discapacidades: discapacidades,
      albergues: albergues,
      tiposDocumentoIdentidad: tiposDocumentoIdentidad,
      estadosFormulario: estadosFormulario,
      estadosEvento: estadosEvento,
      categoriasAyuda: categorias,
      articulosAyuda: articulos,
      provisionales: provisionales,
    );
  }

  /// Baja y cachea los catálogos del módulo Necesidades con los parámetros que
  /// el servidor define (openapi v2: `cat-categorias?solo_activos=true` y
  /// `cat-articulos?activo=true`). Nunca lanza: sin red o módulo caído
  /// devuelve lo que pudo bajar (listas vacías) y persista solo lo obtenido.
  /// Lo usa la descarga de entrada y la auto-recuperación de la hoja.
  Future<(List<ItemCatalogo>, List<ItemCatalogo>)>
  descargarCatalogosNecesidades() async {
    List<ItemCatalogo> categorias = const [];
    List<ItemCatalogo> articulos = const [];
    try {
      categorias = ordenarAlfabetico(
        (await _api.getItems(
          ApiConfig.catCategoriasEndpoint,
          params: const {'solo_activos': true},
        )).map(ItemCatalogo.desdeJson).toList(),
        (i) => i.nombre,
      );
    } on RidaApiException {
      // Sin respuesta: queda vacío; el llamador decide el aviso.
    }
    try {
      articulos = ordenarAlfabetico(
        (await _api.getItems(
          ApiConfig.catArticulosEndpoint,
          params: const {'activo': true},
        )).map(ItemCatalogo.desdeJson).toList(),
        (i) => i.nombre,
      );
    } on RidaApiException {
      // Ídem.
    }
    if (categorias.isNotEmpty) {
      await _db.guardarCatalogo('categoriasAyuda', categorias);
    }
    if (articulos.isNotEmpty) {
      await _db.guardarCatalogo('articulosAyuda', articulos);
    }
    return (categorias, articulos);
  }

  /// Catálogos desde la caché local.
  Future<Catalogos> leerCatalogosLocales() async => Catalogos(
    parentescos: await _db.leerCatalogo('parentescos'),
    discapacidades: await _db.leerCatalogo('discapacidades'),
    albergues: await _db.leerCatalogo('albergues'),
    tiposDocumentoIdentidad: await _db.leerCatalogo('tiposDocumentoIdentidad'),
    estadosFormulario: await _db.leerCatalogo('estadosFormulario'),
    estadosEvento: await _db.leerCatalogo('estadosEvento'),
    categoriasAyuda: await _db.leerCatalogo('categoriasAyuda'),
    articulosAyuda: await _db.leerCatalogo('articulosAyuda'),
  );

  // --- EDAN aprobados --------------------------------------------------------

  /// Descarga la lista de EDAN aprobados del alcance del usuario y la cachea.
  ///
  /// El backend ya aplica el scope del rol 6, pero se envían los parámetros
  /// explícitamente por defensividad.
  Future<List<EdanAprobado>> descargarEdan(ScopeGeo scope) async {
    if (!_conn.enLinea) return _db.leerEdan();
    try {
      final items = (await _api.getItems(
        ApiConfig.edanAprobadosEndpoint,
        params: scope.toQuery(),
      )).map(EdanAprobado.desdeJson).toList();
      _conn.reportarExito();
      await _db.guardarEdan(items);
      return items;
    } on RidaApiException catch (e) {
      if (e.esSinConexion) _conn.reportarErrorDeRed();
      rethrow;
    }
  }

  Future<List<EdanAprobado>> leerEdanLocales() => _db.leerEdan();

  // --- eventos ---------------------------------------------------------------

  /// Habilita un RIDA sobre un EDAN aprobado.
  Future<EventoRida> habilitar(int idEdan) async {
    final body = await _api.postJson(
      '${ApiConfig.eventoPorIdEndpoint}/$idEdan/habilitar',
    );
    final evento = _eventoDe(body);
    await _db.guardarEvento(evento);
    // Refresca el EDAN para que el botón cambie a "habilitado".
    return evento;
  }

  /// Cierra el evento RIDA.
  Future<EventoRida> cerrar(int idEventoRida, {String? motivo}) async {
    final body = await _api.postJson(
      '${ApiConfig.eventoPorIdEndpoint}/$idEventoRida/cerrar',
      body: {if (motivo != null && motivo.isNotEmpty) 'motivo': motivo},
    );
    final evento = _eventoDe(body);
    await _db.guardarEvento(evento);
    return evento;
  }

  /// Detalle del evento con sus localidades.
  ///
  /// ⚠️ No existe un endpoint de localidades confiable:
  /// `GET /rida/evento/{id}/localidades` responde HTTP 500. Se usan las
  /// localidades embebidas, filtrando por `id_evento_rida` porque el backend las
  /// devuelve mezcladas con las de otros eventos del mismo municipio.
  Future<EventoRida> obtenerEvento(
    int idEventoRida, {
    bool forzarRed = false,
  }) async {
    if (!forzarRed && !_conn.enLinea) {
      final local = await _db.leerEvento(idEventoRida);
      if (local != null) return local;
    }
    if (_conn.enLinea) {
      try {
        final data = await _api.getObjeto(
          '${ApiConfig.eventoPorIdEndpoint}/$idEventoRida',
        );
        final evento = EventoRida.desdeJson(data);
        _conn.reportarExito();
        await _db.guardarEvento(evento);
        for (final l in evento.localidadesDelEvento()) {
          await _db.guardarFormulario(_formularioDeLocalidad(evento, l));
        }
        return evento;
      } on RidaApiException catch (e) {
        if (e.esSinConexion) _conn.reportarErrorDeRed();
        final local = await _db.leerEvento(idEventoRida);
        if (local != null) return local;
        rethrow;
      }
    }
    final local = await _db.leerEvento(idEventoRida);
    if (local != null) return local;
    throw RidaApiException('No hay datos locales de este evento.');
  }

  /// Localidades que pertenecen realmente al evento.
  Future<List<LocalidadFormulario>> localidadesDeEvento(
    EventoRida evento,
  ) async => evento.localidadesDelEvento();

  /// Traduce una localidad embebida a formulario cacheable.
  FormularioRida _formularioDeLocalidad(
    EventoRida evento,
    LocalidadFormulario l,
  ) => FormularioRida(
    idFormulario: l.idFormulario,
    idEdanLocalidad: l.idEdanLocalidad,
    idEdan: l.idEdan ?? evento.idEdan,
    idEventoRida: evento.idEventoRida,
    localidadNombre: l.localidad,
    idMunicipio: l.idMunicipio,
    idDepartamento: l.idDepartamento,
    municipioNombre: l.municipioNombre.isEmpty
        ? evento.municipioNombre
        : l.municipioNombre,
    departamentoNombre: evento.departamentoNombre,
    codigoEdan: l.codigoEdan.isEmpty ? evento.codigoEdan : l.codigoEdan,
    estado: l.estado.codigo,
    nFamilias: l.nFamilias,
    nIntegrantes: l.nIntegrantes,
    nNecesidades: l.nNecesidades,
  );

  EventoRida _eventoDe(Map<String, dynamic> body) {
    final data = body['data'];
    if (data is Map) return EventoRida.desdeJson(data.cast<String, dynamic>());
    throw RidaApiException('El servidor no devolvió el evento esperado.');
  }

  // --- formularios -----------------------------------------------------------

  /// Formulario con su árbol de familias, combinando caché local y red.
  ///
  /// Con red se consulta el servidor cuando se pide el refresh o cuando **no hay
  /// nada en caché**: sin esto, una localidad nunca abierta antes se vería vacía
  /// aun teniendo internet. Sin red, se trabaja con lo guardado.
  Future<FormularioRida?> obtenerFormulario(
    int idFormulario, {
    bool forzarRed = false,
  }) async {
    final local = await _db.leerFormulario(idFormulario);

    if (_conn.enLinea && (forzarRed || local == null)) {
      try {
        final data = await _api.getObjeto(
          '${ApiConfig.formulariosEndpoint}/$idFormulario',
        );
        final formulario = FormularioRida.desdeJson(data);
        _conn.reportarExito();
        await _db.guardarFormulario(formulario);
        for (final fj in formulario.familias) {
          await _persistirFamiliaServidor(Familia.desdeJson(fj), idFormulario);
        }
        return formulario;
      } on RidaApiException catch (e) {
        if (e.esSinConexion) _conn.reportarErrorDeRed();
        // Si hay caché, se trabaja con ella: el empadronamiento no se detiene.
        if (local != null) return local;
        rethrow;
      }
    }

    return local;
  }

  /// Familias de un formulario: red + caché local unidas.
  Future<List<Familia>> familiasDe(
    int idFormulario, {
    bool forzarRed = false,
  }) async {
    if (forzarRed) {
      await obtenerFormulario(idFormulario, forzarRed: true);
    }
    return _db.leerFamilias(idFormulario);
  }

  /// Guarda en caché una familia que ya existe en el servidor.
  Future<void> _persistirFamiliaServidor(Familia f, int idFormulario) async {
    final off = f.idFamiliaOff;
    if (off == null || f.idFamilia == null) return;
    await _db.persistirFamiliaRemota(f.copyWith(idFormulario: idFormulario));
  }

  // --- búsqueda global -------------------------------------------------------

  /// Busca personas en el alcance del rol 6.
  ///
  /// El endpoint **no** aplica scope en el backend (verificado), por eso se
  /// envían siempre `id_departamento`, `id_provincia` e `id_municipio`.
  Future<List<PersonaEncontrada>> buscarPersonas(
    String termino,
    ScopeGeo scope,
  ) async {
    final items = await _api.getItems(
      ApiConfig.personasBuscarEndpoint,
      params: {
        ...scope.toQuery(),
        'q': termino,
        'buscar': termino,
        'search': termino,
      },
    );
    return items.map(PersonaEncontrada.desdeJson).toList();
  }

  // --- Necesidades -----------------------------------------------------------

  /// Necesidades registradas para una familia.
  ///
  /// GET → SQLite → vista local (la misma regla que familias e integrantes):
  /// el servidor responde por `id_familia` y **no siempre trae identidad
  /// offline** (las filas del motor E1 vienen con `id_necesidad_off: null` y
  /// nunca traen `id_familia_off`), pero el `uuid_necesidad` SIEMPRE viene y
  /// es la clave de idempotencia que el propio backend usa en
  /// `POST /rida/necesidades/sync`. Por eso al cachear se normaliza:
  /// PK = off ?? **uuid** ?? 'srv-<id>' y `id_familia_off` = la familia local
  /// abierta. Así lo recuperado en un celular nuevo se ve idéntico a lo
  /// creado en el dispositivo, y el re-GET hace REPLACE sin duplicar.
  Future<List<Necesidad>> necesidadesDeFamilia(
    int idFamilia, {
    bool forzarRed = false,
    String? idFamiliaOff,
  }) async {
    if (forzarRed && _conn.enLinea) {
      try {
        final items = await _api.getItems(
          ApiConfig.necesidadesDeFamiliaEndpoint(idFamilia),
        );
        _conn.reportarExito();
        for (final j in items) {
          final n = Necesidad.desdeJson(j);
          final off =
              n.idNecesidadOff ?? n.uuidNecesidad ?? 'srv-${n.idNecesidad}';
          final enlace = n.idFamiliaOff ?? idFamiliaOff;
          // Sin enlace a una familia local no hay dónde listarla.
          if (off.isEmpty || enlace == null) continue;
          await _db.persistirNecesidadRemota(
            n.copyWith(idNecesidadOff: off, idFamiliaOff: enlace),
          );
        }
      } on RidaApiException catch (e) {
        if (e.esSinConexion) _conn.reportarErrorDeRed();
      }
    }
    return _db.leerNecesidadesPorServidor(idFamilia);
  }

  /// artículos de ayuda por categoría.
  List<ItemCatalogo> articulosDe(Catalogos catalogos, int idCategoria) =>
      catalogos.articulosDeCategoria(idCategoria);

  // --- descarga inicial ------------------------------------------------------

  /// Descarga todo lo necesario para trabajar offline.
  ///
  /// El usuario puede cancelarla: lo que se descargó queda en caché y el resto
  /// se completa al reintentar.
  Future<void> descargarTodo(
    ScopeGeo scope, {
    void Function(ProgresoDescarga)? onProgreso,
    bool Function()? cancelar,
  }) async {
    const pasos = ['Catálogos', 'EDAN aprobados', 'Listo'];
    var i = 0;
    void avance(String nombre) =>
        onProgreso?.call(ProgresoDescarga(i, pasos.length - 1, nombre));

    if (cancelar?.call() ?? false) return;

    avance(pasos[0]);
    await descargarCatalogos();
    i = 1;

    if (cancelar?.call() ?? false) return;

    avance(pasos[1]);
    await descargarEdan(scope);
    i = 2;

    avance(pasos[2]);
    await _db.escribirMeta('ultima_descarga', DateTime.now().toIso8601String());
    await _db.escribirMeta('descarga_completa', '1');
  }

  Future<String?> ultimaDescarga() => _db.leerMeta('ultima_descarga');

  Future<bool> descargaCompleta() async =>
      (await _db.leerMeta('descarga_completa')) == '1';

  /// Marca la descarga como incompleta (logout o cambio de cuenta).
  Future<void> marcarDescargaIncompleta() =>
      _db.escribirMeta('descarga_completa', '0');

  /// Decodifica un catálogo suelto (usado en tests).
  static List<ItemCatalogo> decodificarCatalogo(String json) {
    final d = jsonDecode(json);
    if (d is! List) return const [];
    return d
        .whereType<Map>()
        .map((e) => ItemCatalogo.desdeJson(e.cast<String, dynamic>()))
        .toList();
  }
}
