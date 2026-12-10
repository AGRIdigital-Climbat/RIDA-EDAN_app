import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/theme.dart';
import '../providers/auth_provider.dart';
import '../providers/reporte_provider.dart';
import '../services/api_service.dart';
import '../services/database_helper.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';
import 'sistema_selector_screen.dart';
import '../services/app_logger_ui.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _contrasenaController = TextEditingController();
  final _confirmarController = TextEditingController();
  final _nombreController = TextEditingController();
  final _celularController = TextEditingController();
  final _carnetController = TextEditingController();
  final _comunidadController = TextEditingController();
  final _correoController = TextEditingController();
  final _cargoController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  int? _selectedDepartamento;
  int? _selectedProvincia;
  int? _selectedMunicipio;

  // Lista del censo para Comunidad (v42): replica el selector "Nombre de
  // lugar" del wizard EDAN Local (edan_page01). Solo afecta al registro:
  // al backend sigue viajando `comunidad` como string (POST /auth/register),
  // la lista es solo la referencia para evitar nombres mal escritos.
  List<Map<String, dynamic>> _comunidadesCenso = [];
  bool _cargandoComunidades = false;
  bool _errorComunidades = false;
  bool _mostrarListaComunidad = false;

  /// Invalida respuestas de una corrida anterior (el usuario cambió de
  /// municipio mientras la red respondía): solo la última corrida pinta.
  int _cargaComunidadesSeq = 0;

  @override
  void initState() {
    super.initState();
    for (final controller in [
      _contrasenaController,
      _confirmarController,
      _nombreController,
      _celularController,
      _carnetController,
      _comunidadController,
      _correoController,
      _cargoController,
    ]) {
      controller.addListener(_onFormChanged);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ReporteProvider>().loadGeography();
    });
  }

  void _onFormChanged() {
    if (mounted) setState(() {});
  }

  bool get _isFormComplete {
    if (_nombreController.text.trim().isEmpty) return false;
    if (_carnetController.text.trim().isEmpty) return false;
    if (_contrasenaController.text.length < 6) return false;
    if (_confirmarController.text != _contrasenaController.text) return false;
    if (_celularController.text.trim().isEmpty) return false;
    if (_correoController.text.trim().isEmpty) return false;
    if (_cargoController.text.trim().isEmpty) return false;
    if (_comunidadController.text.trim().isEmpty) return false;
    if (_selectedDepartamento == null) return false;
    if (_selectedProvincia == null) return false;
    if (_selectedMunicipio == null) return false;
    return true;
  }

  String _foldClave(String s) {
    // Clave de comparación insensible a mayúsculas y tildes (nombres del
    // censo boliviano llegan en mayúsculas, con y sin acentos).
    const tabla = {
      'á': 'a',
      'é': 'e',
      'í': 'i',
      'ó': 'o',
      'ú': 'u',
      'ü': 'u',
      'ñ': 'n',
      'à': 'a',
      'è': 'e',
      'ì': 'i',
      'ò': 'o',
      'ù': 'u',
    };
    var out = s.toLowerCase().trim();
    tabla.forEach((k, v) => out = out.replaceAll(k, v));
    return out;
  }

  /// Dedupe por nombre (sin tildes/mayúsculas) y orden alfabético sobre esa
  /// misma clave, como en el panel web (`localeCompare ... sensitivity:
  /// 'base'`). El valor mostrado/exportado conserva la escritura del censo.
  List<Map<String, dynamic>> _normalizarComunidades(
    List<Map<String, dynamic>> items,
  ) {
    final vistos = <String>{};
    final out = <Map<String, dynamic>>[];
    for (final item in items) {
      final nombre = item['nombre']?.toString().trim() ?? '';
      if (nombre.isEmpty) continue;
      if (!vistos.add(_foldClave(nombre))) continue;
      out.add({...item, 'nombre': nombre});
    }
    out.sort((a, b) {
      final ka = _foldClave(a['nombre']?.toString() ?? '');
      final kb = _foldClave(b['nombre']?.toString() ?? '');
      return ka != kb
          ? ka.compareTo(kb)
          : (a['nombre']?.toString() ?? '').compareTo(
              b['nombre']?.toString() ?? '',
            );
    });
    return out;
  }

  /// Carga las comunidades del censo del municipio (1-3 s; funciona sin
  /// token: GET /shared/comunidades es público, igual que departamentos/
  /// provincias/municipios que esta misma pantalla ya usa). Primero pinta
  /// el catalogo local (v42) si existe y luego refresca por red y re-cachea,
  /// con el mismo patron de page01 del wizard.
  ///
  /// [limpiarTexto]=true (cambio de municipio): la comunidad escrita puede
  /// pertenecer al municipio anterior, asi que se borra junto con la lista —
  /// criterio identico al modal "crear" del panel web. Con [limpiarTexto]=
  /// false (boton refrescar) la lista previa queda en pantalla mientras la
  /// red responde y el texto del usuario no se toca.
  Future<void> _cargarComunidades(
    int idMunicipio, {
    bool limpiarTexto = true,
  }) async {
    final seq = ++_cargaComunidadesSeq;
    setState(() {
      if (limpiarTexto) {
        _comunidadesCenso = [];
        _comunidadController.clear();
      }
      _cargandoComunidades = true;
      _errorComunidades = false;
      _mostrarListaComunidad = true;
    });
    try {
      final locales = await DatabaseHelper.instance.getComunidadesLocal(
        idMunicipio,
      );
      if (!mounted || seq != _cargaComunidadesSeq) return;
      if (locales.isNotEmpty) {
        setState(() => _comunidadesCenso = _normalizarComunidades(locales));
      }

      final data = await ApiService.instance.getComunidadesPorMunicipio(
        idMunicipio,
      );
      if (!mounted || seq != _cargaComunidadesSeq) return;
      setState(() => _comunidadesCenso = _normalizarComunidades(data));
      // Re-cacheo silencioso: en el registro (pre-login) la BD puede aun no
      // estar abierta; un fallo aqui no debe producir un error no capturado.
      DatabaseHelper.instance.saveComunidadesLocal(data).catchError((_) {});
    } catch (_) {
      if (!mounted || seq != _cargaComunidadesSeq) return;
      // Sin red y sin cache: el campo queda como texto libre (comportamiento
      // original del registro); solo se avisa si no hay ninguna lista.
      if (_comunidadesCenso.isEmpty) _errorComunidades = true;
    } finally {
      if (mounted && seq == _cargaComunidadesSeq) {
        setState(() => _cargandoComunidades = false);
      }
    }
  }

  /// Deja el campo Comunidad como texto libre puro (municipio/departamento/
  /// provincia cambiados a null): sin lista, sin panel y sin texto previo.
  void _limpiarComunidades() {
    _cargaComunidadesSeq++; // invalida una respuesta en vuelo
    setState(() {
      _comunidadesCenso = [];
      _cargandoComunidades = false;
      _errorComunidades = false;
      _mostrarListaComunidad = false;
      _comunidadController.clear();
    });
  }

  void _seleccionarComunidad(Map<String, dynamic> item) {
    final nombre = item['nombre']?.toString().trim() ?? '';
    setState(() {
      _mostrarListaComunidad = false;
      _comunidadController.text = nombre;
    });
  }

  /// «Otro» sin dialogo: el texto escrito en el campo ES la comunidad
  /// confirmada (asi lo guarda el backend, string libre). Solo cierra el
  /// panel; la validacion de no-vacio sigue en el validator del campo.
  void _confirmarOtroComunidad() {
    setState(() => _mostrarListaComunidad = false);
  }

  // ─── Campo Comunidad (lista del censo + «Otro») ───
  //
  // Mismo patron del selector "Nombre de lugar" del wizard EDAN Local
  // (edan_page01) y del modal "crear" del panel web: se teclea y sugiere;
  // si no hay coincidencia, «Otro» confirma el texto libre. El boton de
  // refrescar sigue el patron de los dropdowns de Departamento/Provincia/
  // Municipio de esta misma pantalla (spinner mientras carga, reintentar
  // ante error), siempre disponible una vez elegido el municipio.

  /// Tope SOLO de lo que se pinta de golpe (no de busqueda): al escribir se
  /// filtra toda la lista cargada y luego se muestran hasta estos items.
  static const int _kMaxItemsComunidad = 50;

  Widget _buildComunidad() {
    final texto = _comunidadController.text.trim();
    final clave = _foldClave(texto);
    final filtrados = clave.isEmpty
        ? _comunidadesCenso
        : _comunidadesCenso
              .where(
                (e) =>
                    _foldClave(e['nombre']?.toString() ?? '').contains(clave),
              )
              .toList();
    final visibles = filtrados.length > _kMaxItemsComunidad
        ? filtrados.sublist(0, _kMaxItemsComunidad)
        : filtrados;
    final hayMunicipio = _selectedMunicipio != null;
    final mostrar =
        _mostrarListaComunidad &&
        hayMunicipio &&
        (_cargandoComunidades ||
            _comunidadesCenso.isNotEmpty ||
            texto.isNotEmpty);

    Widget? sufijo;
    if (_cargandoComunidades) {
      sufijo = const Padding(
        padding: EdgeInsets.all(12),
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    } else if (hayMunicipio) {
      sufijo = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: _errorComunidades
                ? 'Reintentar cargar la lista del censo'
                : 'Refrescar lista del censo',
            icon: const Icon(Icons.refresh, color: AppColors.textSecondary),
            onPressed: () => unawaited(
              _cargarComunidades(_selectedMunicipio!, limpiarTexto: false),
            ),
          ),
          IconButton(
            tooltip: _mostrarListaComunidad
                ? 'Ocultar lista del censo'
                : 'Ver lista del censo',
            icon: Icon(
              _mostrarListaComunidad ? Icons.expand_less : Icons.expand_more,
              color: AppColors.textSecondary,
            ),
            onPressed: () => setState(
              () => _mostrarListaComunidad = !_mostrarListaComunidad,
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomTextField(
          label: 'Comunidad',
          hint: hayMunicipio
              ? 'Buscar comunidad o seleccionar de la lista'
              : 'Ej. San José (elige un municipio para ver la lista)',
          controller: _comunidadController,
          textCapitalization: TextCapitalization.words,
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Ingrese su comunidad';
            }
            return null;
          },
          onTap: hayMunicipio
              ? () => setState(() => _mostrarListaComunidad = true)
              : null,
          onChanged: (_) {
            if (hayMunicipio && !_mostrarListaComunidad) {
              setState(() => _mostrarListaComunidad = true);
            }
          },
          suffixIcon: sufijo,
        ),
        if (_errorComunidades && !_cargandoComunidades)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Icon(Icons.error_outline, size: 14, color: AppColors.error),
                SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Sin respuesta. Toca el ícono para reintentar o escribe '
                    'el nombre manualmente.',
                    style: TextStyle(fontSize: 12, color: AppColors.error),
                  ),
                ),
              ],
            ),
          ),
        if (mostrar) _buildListaComunidad(visibles, filtrados.length),
      ],
    );
  }

  Widget _buildListaComunidad(
    List<Map<String, dynamic>> visibles,
    int totalFiltrados,
  ) {
    final cargandoVacio = _cargandoComunidades && _comunidadesCenso.isEmpty;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      constraints: const BoxConstraints(maxHeight: 220),
      child: Material(
        color: AppColors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: AppColors.divider),
        ),
        child: cargandoVacio
            ? const Padding(
                padding: EdgeInsets.all(16),
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              )
            : ListView.separated(
                shrinkWrap: true,
                itemCount:
                    visibles.length +
                    (totalFiltrados > visibles.length ? 1 : 0) +
                    (totalFiltrados == 0 ? 1 : 0) +
                    1,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (ctx, i) {
                  if (i < visibles.length) {
                    final item = visibles[i];
                    return ListTile(
                      dense: true,
                      title: Text(item['nombre']?.toString() ?? ''),
                      onTap: () => _seleccionarComunidad(item),
                    );
                  }
                  if (totalFiltrados > visibles.length &&
                      i == visibles.length) {
                    return Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        'Mostrando ${visibles.length} de $totalFiltrados. '
                        'Escribe para filtrar…',
                        style: const TextStyle(
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    );
                  }
                  if (totalFiltrados == 0 && i == visibles.length) {
                    return const Padding(
                      padding: EdgeInsets.fromLTRB(10, 8, 10, 0),
                      child: Text(
                        'Sin coincidencias con el censo: usa «Otro» abajo o '
                        'escribe el nombre.',
                        style: TextStyle(
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    );
                  }
                  return ListTile(
                    dense: true,
                    leading: const Icon(Icons.edit_outlined, size: 18),
                    title: Text(
                      _comunidadController.text.trim().isEmpty
                          ? 'Otro (escribe el nombre en el campo)'
                          : 'Otro: usar «${_comunidadController.text.trim()}»',
                    ),
                    onTap: _confirmarOtroComunidad,
                  );
                },
              ),
      ),
    );
  }

  @override
  void dispose() {
    for (final controller in [
      _contrasenaController,
      _confirmarController,
      _nombreController,
      _celularController,
      _carnetController,
      _comunidadController,
      _correoController,
      _cargoController,
    ]) {
      controller.removeListener(_onFormChanged);
    }
    _contrasenaController.dispose();
    _confirmarController.dispose();
    _nombreController.dispose();
    _celularController.dispose();
    _carnetController.dispose();
    _comunidadController.dispose();
    _correoController.dispose();
    _cargoController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;

    final authProvider = context.read<AuthProvider>();
    final reporteProvider = context.read<ReporteProvider>();

    String? depNombre;
    String? provNombre;
    String? munNombre;

    if (_selectedDepartamento != null) {
      final dep = reporteProvider.departamentos.where(
        (d) => d.id == _selectedDepartamento,
      );
      if (dep.isNotEmpty) depNombre = dep.first.nombre;
    }
    if (_selectedProvincia != null) {
      final prov = reporteProvider.provincias.where(
        (p) => p.id == _selectedProvincia,
      );
      if (prov.isNotEmpty) provNombre = prov.first.nombre;
    }
    if (_selectedMunicipio != null) {
      final mun = reporteProvider.municipios.where(
        (m) => m.id == _selectedMunicipio,
      );
      if (mun.isNotEmpty) munNombre = mun.first.nombre;
    }

    final success = await authProvider.register(
      usuario: _carnetController.text.trim(),
      contrasena: _contrasenaController.text.trim(),
      nombre: _nombreController.text.trim(),
      celular: _celularController.text.trim(),
      carnet: _carnetController.text.trim(),
      comunidad: _comunidadController.text.trim(),
      correo: _correoController.text.trim(),
      cargo: _cargoController.text.trim(),
      idDepartamento: _selectedDepartamento,
      departamentoNombre: depNombre,
      idProvincia: _selectedProvincia,
      provinciaNombre: provNombre,
      idMunicipio: _selectedMunicipio,
      municipioNombre: munNombre,
    );

    if (mounted) {
      if (success) {
        showAppSnackBar(
          context,
          const SnackBar(
            content: Text('Usuario registrado exitosamente'),
            backgroundColor: AppColors.completed,
          ),
        );
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const SistemaSelectorScreen()),
          (route) => false,
        );
      } else {
        showAppSnackBar(
          context,
          SnackBar(
            content: Text(authProvider.error ?? 'Error al registrar'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const palette = Palettes.sinager;
    return PaletteScope(
      palette: palette,
      child: Theme(
        data: AppTheme.buildTheme(palette),
        child: Scaffold(
          backgroundColor: palette.background,
          appBar: AppBar(
            title: const Text('Registro'),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 16),
                    const Text(
                      'Crear Cuenta',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Registro de Responsable Local — encargado de reportar el EDAN de su localidad o comunidad',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.4),
                        ),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            color: AppColors.error,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Si es UGR u otro cargo público, solicite su registro por otro canal.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    CustomTextField(
                      label: 'Nombre y apellido completo',
                      hint: 'Ej. Juan Perez',
                      controller: _nombreController,
                      textCapitalization: TextCapitalization.words,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Ingrese su nombre';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      label: 'Carnet de identidad (será tu usuario)',
                      hint: 'Solo número',
                      controller: _carnetController,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Ingrese su carnet';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Este carnet será tu usuario para iniciar sesión',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary.withValues(alpha: 0.8),
                      ),
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      label: 'Contraseña nueva',
                      hint: 'Min. 6 caracteres',
                      controller: _contrasenaController,
                      obscureText: _obscurePassword,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                          color: AppColors.textSecondary,
                        ),
                        onPressed: () {
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Ingrese una contraseña';
                        }
                        if (value.length < 6) {
                          return 'Mínimo 6 caracteres';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      label: 'Confirmar contraseña',
                      hint: 'Repita la contraseña',
                      controller: _confirmarController,
                      obscureText: _obscureConfirm,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirm
                              ? Icons.visibility_off
                              : Icons.visibility,
                          color: AppColors.textSecondary,
                        ),
                        onPressed: () {
                          setState(() => _obscureConfirm = !_obscureConfirm);
                        },
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Confirme la contraseña';
                        }
                        if (value != _contrasenaController.text) {
                          return 'Las contraseñas no coinciden';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      label: 'Número de celular',
                      hint: 'Ej. 76000000',
                      controller: _celularController,
                      keyboardType: TextInputType.phone,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Ingrese su número de celular';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      label: 'Correo electrónico',
                      hint: 'Ej. usuario@correo.com',
                      controller: _correoController,
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Ingrese su correo electrónico';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      label: 'Cargo',
                      hint: 'Ej. Responsable Local',
                      controller: _cargoController,
                      textCapitalization: TextCapitalization.words,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Ingrese su cargo';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    Consumer<ReporteProvider>(
                      builder: (context, reporteProvider, child) {
                        return Column(
                          children: [
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Estos campos no representan tu lugar de residencia o nacimiento, '
                                'sino el lugar que representas: el departamento, provincia y municipio '
                                'donde desempeñarás tus funciones y registrarás la información.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<int>(
                              initialValue: _selectedDepartamento,
                              validator: (value) => value == null
                                  ? 'Seleccione un departamento'
                                  : null,
                              decoration: InputDecoration(
                                labelText: 'Departamento',
                                border: const OutlineInputBorder(),
                                suffixIcon: reporteProvider.isLoadingGeografia
                                    ? const Padding(
                                        padding: EdgeInsets.all(12),
                                        child: SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      )
                                    : (reporteProvider.departamentos.isEmpty &&
                                          reporteProvider.geoError)
                                    ? IconButton(
                                        tooltip:
                                            'Reintentar cargar departamentos',
                                        icon: const Icon(Icons.refresh),
                                        onPressed: () =>
                                            reporteProvider.loadGeography(),
                                      )
                                    : null,
                              ),
                              items: reporteProvider.departamentos.map((dep) {
                                return DropdownMenuItem(
                                  value: dep.id,
                                  child: Text(dep.nombre),
                                );
                              }).toList(),
                              onChanged: reporteProvider.isLoadingGeografia
                                  ? null
                                  : (value) {
                                      setState(() {
                                        _selectedDepartamento = value;
                                        _selectedProvincia = null;
                                        _selectedMunicipio = null;
                                      });
                                      _limpiarComunidades();
                                      if (value != null) {
                                        reporteProvider.loadProvincias(value);
                                      }
                                    },
                            ),
                            if (reporteProvider.geoError &&
                                reporteProvider.departamentos.isEmpty)
                              const Padding(
                                padding: EdgeInsets.only(top: 6),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.error_outline,
                                      size: 14,
                                      color: AppColors.error,
                                    ),
                                    SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        'Sin respuesta. Toca el icono para reintentar.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.error,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            const SizedBox(height: 16),
                            DropdownButtonFormField<int>(
                              initialValue: _selectedProvincia,
                              validator: (value) => value == null
                                  ? 'Seleccione una provincia'
                                  : null,
                              decoration: InputDecoration(
                                labelText: 'Provincia',
                                border: const OutlineInputBorder(),
                                suffixIcon: reporteProvider.isLoadingProvincias
                                    ? const Padding(
                                        padding: EdgeInsets.all(12),
                                        child: SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      )
                                    : (_selectedDepartamento != null &&
                                          reporteProvider.provincias.isEmpty &&
                                          reporteProvider.provinciasError)
                                    ? IconButton(
                                        tooltip: 'Reintentar cargar provincias',
                                        icon: const Icon(Icons.refresh),
                                        onPressed: () =>
                                            reporteProvider.loadProvincias(
                                              _selectedDepartamento!,
                                            ),
                                      )
                                    : null,
                              ),
                              items: reporteProvider.provincias.map((prov) {
                                return DropdownMenuItem(
                                  value: prov.id,
                                  child: Text(prov.nombre),
                                );
                              }).toList(),
                              onChanged:
                                  _selectedDepartamento == null ||
                                      reporteProvider.isLoadingProvincias
                                  ? null
                                  : (value) {
                                      setState(() {
                                        _selectedProvincia = value;
                                        _selectedMunicipio = null;
                                      });
                                      _limpiarComunidades();
                                      if (value != null) {
                                        reporteProvider.loadMunicipios(
                                          value,
                                          _selectedDepartamento!,
                                        );
                                      }
                                    },
                            ),
                            if (_selectedDepartamento != null &&
                                reporteProvider.provinciasError &&
                                reporteProvider.provincias.isEmpty)
                              const Padding(
                                padding: EdgeInsets.only(top: 6),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.error_outline,
                                      size: 14,
                                      color: AppColors.error,
                                    ),
                                    SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        'Sin respuesta. Toca el icono para reintentar.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.error,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            const SizedBox(height: 16),
                            DropdownButtonFormField<int>(
                              initialValue: _selectedMunicipio,
                              validator: (value) => value == null
                                  ? 'Seleccione un municipio'
                                  : null,
                              decoration: InputDecoration(
                                labelText: 'Municipio',
                                border: const OutlineInputBorder(),
                                suffixIcon: reporteProvider.isLoadingMunicipios
                                    ? const Padding(
                                        padding: EdgeInsets.all(12),
                                        child: SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      )
                                    : (_selectedProvincia != null &&
                                          _selectedDepartamento != null &&
                                          reporteProvider.municipios.isEmpty &&
                                          reporteProvider.municipiosError)
                                    ? IconButton(
                                        tooltip: 'Reintentar cargar municipios',
                                        icon: const Icon(Icons.refresh),
                                        onPressed: () =>
                                            reporteProvider.loadMunicipios(
                                              _selectedProvincia!,
                                              _selectedDepartamento!,
                                            ),
                                      )
                                    : null,
                              ),
                              items: reporteProvider.municipios.map((mun) {
                                return DropdownMenuItem(
                                  value: mun.id,
                                  child: Text(mun.nombre),
                                );
                              }).toList(),
                              onChanged:
                                  _selectedProvincia == null ||
                                      reporteProvider.isLoadingMunicipios
                                  ? null
                                  : (value) {
                                      setState(() {
                                        _selectedMunicipio = value;
                                      });
                                      if (value != null) {
                                        unawaited(_cargarComunidades(value));
                                      } else {
                                        _limpiarComunidades();
                                      }
                                    },
                            ),
                            if (_selectedProvincia != null &&
                                _selectedDepartamento != null &&
                                reporteProvider.municipiosError &&
                                reporteProvider.municipios.isEmpty)
                              const Padding(
                                padding: EdgeInsets.only(top: 6),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.error_outline,
                                      size: 14,
                                      color: AppColors.error,
                                    ),
                                    SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        'Sin respuesta. Toca el icono para reintentar.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.error,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    _buildComunidad(),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.pending.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.pending.withValues(alpha: 0.4),
                        ),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: AppColors.pending,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Importante: El reporte será validado por la Unidad de Gestión de Riesgos (UGR) antes de su envio oficial con los documentos de respaldo.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    Consumer<AuthProvider>(
                      builder: (context, auth, child) {
                        return CustomButton(
                          text: 'Registrarse',
                          onPressed: _isFormComplete ? _handleRegister : null,
                          isLoading: auth.isLoading,
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        '¿Ya tiene cuenta? Inicie sesión',
                        style: TextStyle(
                          color: palette.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
