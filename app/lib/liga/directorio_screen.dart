import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ajustes/componentes.dart';
import '../core/api.dart';
import '../core/campo_busqueda.dart';
import '../core/config_liga.dart';
import '../core/encabezado_seccion.dart' show EncabezadoSeccion, TarjetaCrear;
import '../core/esqueleto.dart';
import '../core/espacio_barra.dart';
import '../core/paises.dart';
import '../core/tema.dart';
import '../core/vidrio.dart';
import '../equipo/comunidad_screen.dart' show ComunidadRepo, ComunidadScreen, EnlaceComunidad, abrirEnlace;
import '../finanzas/tesoreria_screen.dart' show elegirPersona;
import '../sesion/sesion.dart';
import '../core/movimiento.dart';
import '../core/hoja_vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/asistente.dart' show EstiloBoton;

/// "Ligas en Pivot" (Victor, 2026-11-17): directorio para Pivots con la
/// información básica de cada liga y lo que cada una decide mostrar
/// (contacto, comunidad). Desde aquí se invitará a partidos y torneos.

BarraPivot _barra(String t) => BarraPivot(
  title: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
);

String _err(Object e) => e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.';

class DirectorioLigasScreen extends StatefulWidget {
  const DirectorioLigasScreen({super.key, required this.sesion});
  final Sesion sesion;
  @override
  State<DirectorioLigasScreen> createState() => _DirectorioLigasScreenState();
}

class _DirectorioLigasScreenState extends State<DirectorioLigasScreen> {
  List<Map<String, dynamic>>? _l;
  String? _error;
  final _buscar = TextEditingController();
  final _focoBusqueda = FocusNode();
  String _q = '';
  bool _buscando = false;

  @override
  void dispose() {
    _buscar.dispose();
    _focoBusqueda.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final r = await widget.sesion.api.get('getDirectorioLigas', {'adminToken': ?widget.sesion.adminToken});
      if (r['exito'] == false) throw ApiException('${r['error']}');
      if (mounted) {
        setState(() {
          _l = [for (final x in (r['ligas'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = _err(e));
    }
  }

  void _abrirBusqueda() {
    setState(() => _buscando = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focoBusqueda.requestFocus();
    });
  }

  void _cerrarBusqueda() {
    _focoBusqueda.unfocus();
    setState(() {
      _buscando = false;
      _buscar.clear();
      _q = '';
    });
  }

  Future<void> _editarMiLiga() async {
    await SubAjustes.abrir<void>(context, MiLigaDirectorioScreen(sesion: widget.sesion));
    if (mounted) await _cargar();
  }

  void _ver(Map<String, dynamic> l) {
    final contacto = Map<String, dynamic>.from(l['contacto'] as Map? ?? const {});
    final nombreContacto = '${contacto['nombre'] ?? ''}'.trim();
    final comunidad = [for (final c in (l['comunidad'] as List? ?? const [])) Map<String, dynamic>.from(c as Map)];
    abrirHoja<void>(
      context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${l['nombre']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              Text([l['ciudad'], l['pais']].where((x) => '${x ?? ''}'.isNotEmpty).join(', '), style: TextStyle(color: c.pivot.textoSecundario)),
              const SizedBox(height: 10),
              if (contacto.isEmpty && comunidad.isEmpty) Text('Esta liga todavía no compartió su contacto.', style: TextStyle(color: c.pivot.textoSecundario)),
              if (nombreContacto.isNotEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Symbols.person_rounded),
                  title: Text(nombreContacto),
                  subtitle: const Text('Contacto de la liga'),
                ),
              for (final e in contacto.entries)
                if (e.key != 'nombre' && e.key != 'persona')
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(switch (e.key) {
                      'correo' => Symbols.mail_outline_rounded,
                      'telefono' => Symbols.phone_rounded,
                      'instagram' => Symbols.camera_alt_rounded,
                      _ => Symbols.public_rounded,
                    }),
                    title: Text('${e.value}'),
                    onTap: () {
                      final v = '${e.value}';
                      final u = switch (e.key) {
                        'correo' => 'mailto:$v',
                        'telefono' => 'tel:$v',
                        'instagram' => 'https://instagram.com/${v.replaceAll('@', '')}',
                        _ => v.startsWith('http') ? v : 'https://$v',
                      };
                      launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
                    },
                  ),
              for (final x in comunidad)
                Builder(
                  builder: (context) {
                    final enlace = EnlaceComunidad('${x['red'] ?? 'otro'}', '${x['nombre'] ?? ''}', '${x['url'] ?? ''}');
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(enlace.icono),
                      title: Text(enlace.nombreVisible),
                      subtitle: enlace.nombreVisible == enlace.nombreRed ? null : Text(enlace.nombreRed),
                      onTap: () => abrirEnlace(context, enlace.url),
                    );
                  },
                ),
              // Pedir entrar (varias ligas, 2026-12-04): un mensaje listo para que
              // un Pivot de esa liga te mande su enlace de inscripción.
              if (l['mia'] != true && ('${contacto['telefono'] ?? ''}'.isNotEmpty || '${contacto['correo'] ?? ''}'.isNotEmpty)) ...[
                const SizedBox(height: 10),
                FilledButton.icon(
                  style: EstiloBoton.principal,
                  icon: const Icon(Symbols.group_add_rounded),
                  label: const Text('Pedir entrar'),
                  onPressed: () {
                    final msj = Uri.encodeComponent(
                      'Hola, soy ${widget.sesion.nombre}. Uso Pivot y quisiera sumarme a ${l['nombre']}. ¿Me pueden compartir el enlace de inscripción?',
                    );
                    final tel = '${contacto['telefono'] ?? ''}'.replaceAll(RegExp(r'\D'), '');
                    final u = tel.isNotEmpty
                        ? 'https://wa.me/$tel?text=$msj'
                        : 'mailto:${contacto['correo']}?subject=${Uri.encodeComponent('Quiero sumarme a ${l['nombre']}')}&body=$msj';
                    launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
                  },
                ),
                const SizedBox(height: 4),
                Text(
                  'Le llega a la liga un mensaje para que te mande su enlace. Con ese enlace te sumas y la ficha queda en Mis ligas.',
                  style: TextStyle(fontSize: 12.5, color: c.pivot.textoSecundario),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final q = _q.trim().toLowerCase();
    final l = _l?.where((x) => q.isEmpty || '${x['nombre']} ${x['ciudad']} ${x['pais']}'.toLowerCase().contains(q)).toList();
    // Tu liga primero y después por nombre (Victor, 2026-12-16).
    l?.sort((a, b) {
      final ma = a['mia'] == true ? 0 : 1;
      final mb = b['mia'] == true ? 0 : 1;
      if (ma != mb) return ma.compareTo(mb);
      return '${a['nombre']}'.toLowerCase().compareTo('${b['nombre']}'.toLowerCase());
    });
    return PopScope(
      canPop: !_buscando,
      onPopInvokedWithResult: (hizo, _) {
        if (!hizo && _buscando) _cerrarBusqueda();
      },
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: BarraPivot(
          leading: _buscando ? IconButton(tooltip: 'Cerrar búsqueda', icon: const Icon(Symbols.arrow_back_rounded), onPressed: _cerrarBusqueda) : null,
          title: _buscando
              ? CampoBusquedaBarra(
                  controller: _buscar,
                  focusNode: _focoBusqueda,
                  hint: 'Buscar en ligas',
                  autofocus: true,
                  onChanged: (v) => setState(() => _q = v),
                  onLimpiar: () => setState(() => _q = ''),
                  onCerrar: _cerrarBusqueda,
                )
              : _BotonBuscarNav(alTocar: _abrirBusqueda),
        ),
        body: AnimatedSwitcher(
          duration: Movimiento.medio,
          child: l == null
              ? (_error == null ? const Esqueleto(key: ValueKey('c')) : Center(key: const ValueKey('e'), child: Text(_error!)))
              : ListView(
                  key: const ValueKey('l'),
                  padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
                  children: [
                    // Cada liga en su tarjeta, como en Mis ligas (punto 27, 2026-12-11).
                    for (final x in l)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Material(
                          color: p.tarjeta,
                          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                            leading: CircleAvatar(
                              backgroundColor: p.suave,
                              backgroundImage: '${x['logo'] ?? ''}'.isNotEmpty ? NetworkImage('${x['logo']}') : null,
                              child: '${x['logo'] ?? ''}'.isNotEmpty ? null : Icon(Symbols.shield_rounded, color: p.sobreSuave),
                            ),
                            title: Text('${x['nombre']}${x['mia'] == true ? ' (tu liga)' : ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text(
                              [
                                'Roller derby',
                                x['ciudad'],
                                x['pais'],
                                if (x['mia'] == true && x['visible'] == false) 'Oculta',
                              ].where((v) => '${v ?? ''}'.isNotEmpty).join(' · '),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (x['mia'] == true && widget.sesion.esAdmin)
                                  IconButton(
                                    tooltip: 'Editar tu liga en el directorio',
                                    onPressed: _editarMiLiga,
                                    icon: Icon(Symbols.settings_rounded, color: p.textoSecundario),
                                  ),
                                Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
                              ],
                            ),
                            onTap: () => _ver(x),
                          ),
                        ),
                      ),
                    if (l.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
                        child: Text(
                          q.isEmpty ? 'No hay ligas aún registradas' : 'No hay resultados con esos filtros',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: p.textoSecundario),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Botón ancho «Buscar» de la barra (Victor, 2026-12-16): reemplaza al título
/// de Ligas en Pivot y abre el buscador.
class _BotonBuscarNav extends StatelessWidget {
  const _BotonBuscarNav({required this.alTocar});
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Material(
      color: PivotExpresivo.buscador(p),
      borderRadius: BorderRadius.circular(PivotRadios.chip),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alTocar,
        child: SizedBox(
          height: CampoBusqueda.alto,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                Icon(Symbols.search_rounded, size: 26, color: p.sobreSuave),
                const SizedBox(width: 10),
                Text('Buscar', style: TextStyle(fontSize: 16.5, color: p.sobreSuave)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lo que tu liga muestra en el directorio.
class MiLigaDirectorioScreen extends StatefulWidget {
  const MiLigaDirectorioScreen({super.key, required this.sesion});
  final Sesion sesion;
  @override
  State<MiLigaDirectorioScreen> createState() => _MiLigaDirectorioScreenState();
}

class _MiLigaDirectorioScreenState extends State<MiLigaDirectorioScreen> {
  bool? _visible;
  bool _comunidad = false;
  bool _guardando = false;
  String? _error;
  final _contacto = <String, dynamic>{};
  String _contactoNombre = '';
  String _contactoTelefono = '';
  String _contactoPersona = '';
  late final ComunidadRepo _redes = ComunidadRepo.de(widget.sesion);

  @override
  void initState() {
    super.initState();
    _cargar();
    _redes.cargar();
  }

  Future<void> _cargar() async {
    try {
      final r = await widget.sesion.api.get('adminMiLigaDirectorio', {'adminToken': widget.sesion.adminToken});
      if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo cargar.'}');
      final l = Map<String, dynamic>.from(r['liga'] as Map? ?? const {});
      final co = Map<String, dynamic>.from(l['contacto'] as Map? ?? const {});
      if (!mounted) return;
      setState(() {
        _visible = l['visible'] != false;
        _comunidad = l['mostrar_comunidad'] == true;
        _contacto
          ..clear()
          ..addAll(co);
        _contactoNombre = '${co['nombre'] ?? ''}'.trim();
        _contactoTelefono = '${co['telefono'] ?? ''}'.trim();
        _contactoPersona = '${co['persona'] ?? ''}'.trim();
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = _err(e));
    }
  }

  String get _textoContacto => [_contactoNombre, _contactoTelefono].where((x) => x.trim().isNotEmpty).join(' · ');

  Map<String, dynamic> _contactoParaGuardar() {
    final m = <String, dynamic>{};
    for (final e in _contacto.entries) {
      final k = e.key;
      final v = '${e.value ?? ''}'.trim();
      if (v.isEmpty || const {'nombre', 'telefono', 'persona'}.contains(k)) continue;
      m[k] = v;
    }
    if (_contactoNombre.trim().isNotEmpty) m['nombre'] = _contactoNombre.trim();
    if (_contactoTelefono.trim().isNotEmpty) m['telefono'] = _contactoTelefono.trim();
    if (_contactoPersona.trim().isNotEmpty) m['persona'] = _contactoPersona.trim();
    return m;
  }

  Future<bool> _guardar() async {
    if (_guardando) return false;
    setState(() => _guardando = true);
    try {
      final r = await widget.sesion.api.post('adminMiLigaDirectorio', {
        'adminToken': widget.sesion.adminToken,
        'accion': 'guardar',
        'visible': _visible ?? true,
        'mostrarComunidad': _comunidad,
        'contacto': _contactoParaGuardar(),
      });
      if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo guardar.'}');
      if (!mounted) return true;
      setState(() => _guardando = false);
      return true;
    } catch (e) {
      if (!mounted) return false;
      setState(() => _guardando = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_err(e))));
      return false;
    }
  }

  Future<void> _cambiarVisible(bool x) async {
    final antes = _visible;
    setState(() => _visible = x);
    if (!await _guardar() && mounted) setState(() => _visible = antes);
  }

  Future<void> _cambiarComunidad(bool x) async {
    final antes = _comunidad;
    setState(() => _comunidad = x);
    if (!await _guardar() && mounted) setState(() => _comunidad = antes);
  }

  Future<void> _elegirContacto() async {
    final x = await elegirPersona(context, widget.sesion, titulo: 'Contacto de la liga');
    if (x == null || !mounted) return;
    final pre = x.prefijo.isNotEmpty ? x.prefijo : Paises.porCodigo(ConfigLiga.de(widget.sesion).pais).prefijo;
    final numero = x.telefono.startsWith('0') ? x.telefono.substring(1) : x.telefono;
    final antes = <String>[_contactoNombre, _contactoTelefono, _contactoPersona];
    setState(() {
      _contactoNombre = x.nombreMostrar;
      _contactoTelefono = x.telefono.isEmpty ? '' : '+$pre$numero';
      _contactoPersona = x.username;
    });
    if (!await _guardar() && mounted) {
      setState(() {
        _contactoNombre = antes[0];
        _contactoTelefono = antes[1];
        _contactoPersona = antes[2];
      });
    }
  }

  Future<void> _abrirComunidad() async {
    await SubAjustes.abrir<void>(context, ComunidadScreen(repo: _redes));
    if (mounted) await _redes.cargar();
  }

  Widget _bloqueRedes(BuildContext context) {
    final p = context.pivot;
    if (!_redes.cargado) return const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: EsqueletoFilas(filas: 2));
    if (_redes.error != null) {
      return Padding(
        padding: const EdgeInsets.all(8),
        child: Text(_redes.error!, style: TextStyle(color: p.textoSecundario)),
      );
    }
    if (_redes.enlaces.isEmpty) {
      return TarjetaCrear(
        icono: Symbols.groups_2_rounded,
        titulo: 'Todavía no hay redes en Comunidad',
        texto: 'Agrega los grupos y redes de la liga (correo, Instagram y más) para que se vean aquí y en el directorio.',
        boton: 'Crear comunidades',
        alTocar: _guardando ? null : _abrirComunidad,
      );
    }
    return GrupoAjustes(
      filas: [
        for (final e in _redes.enlaces)
          FilaAjuste(
            icono: e.icono,
            titulo: e.nombreVisible,
            valor: e.nombreVisible == e.nombreRed ? null : e.nombreRed,
            alTocar: () => abrirEnlace(context, e.url),
          ),
        FilaAjuste(icono: Symbols.edit_rounded, titulo: 'Editar en Comunidad', alTocar: _guardando ? null : _abrirComunidad),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final v = _visible;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(title: const Text('Tu liga en el directorio'), ocupado: _guardando),
      body: v == null
          ? (_error == null ? const Esqueleto(forma: FormaEsqueleto.ajustes) : Center(child: Text(_error!)))
          : ListView(
              padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
              children: [
                GrupoAjustes(
                  filas: [
                    SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                      title: const Text('Aparecer en Ligas en Pivot', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('Tu liga aparece en el directorio con su nombre, logo, ciudad y país.'),
                      value: v,
                      onChanged: _guardando ? null : _cambiarVisible,
                    ),
                    SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                      title: const Text('Mostrar la comunidad', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('Los enlaces de Comunidad (grupos, redes y correo) que ya cargaste.'),
                      value: _comunidad,
                      onChanged: _guardando ? null : _cambiarComunidad,
                    ),
                  ],
                ),
                const EncabezadoSeccion(titulo: 'Contacto', arriba: 8),
                GrupoAjustes(
                  filas: [
                    FilaAjuste(
                      icono: Symbols.person_rounded,
                      seccion: 'identidad',
                      titulo: 'Persona de contacto',
                      valor: _textoContacto,
                      alTocar: _guardando ? null : _elegirContacto,
                    ),
                  ],
                ),
                const EncabezadoSeccion(titulo: 'Redes de contacto', arriba: 8),
                ListenableBuilder(listenable: _redes, builder: (context, _) => _bloqueRedes(context)),
              ],
            ),
    );
  }
}

/// Panel del equipo de Pivot: todas las ligas creadas.
class PanelPivotScreen extends StatefulWidget {
  const PanelPivotScreen({super.key, required this.sesion});
  final Sesion sesion;
  @override
  State<PanelPivotScreen> createState() => _PanelPivotScreenState();
}

class _PanelPivotScreenState extends State<PanelPivotScreen> {
  List<Map<String, dynamic>>? _l;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.sesion.api.get('superLigas', {'adminToken': widget.sesion.adminToken}).then((r) {
      if (!mounted) return;
      if (r['exito'] == false) return setState(() => _error = '${r['error']}');
      setState(() => _l = [for (final x in (r['ligas'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)]);
    }, onError: (Object e) => mounted ? setState(() => _error = _err(e)) : null);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final l = _l;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: _barra('Panel de Pivot'),
      body: l == null
          ? (_error == null ? const Esqueleto() : Center(child: Text(_error!)))
          : ListView(
              padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 32 + MediaQuery.paddingOf(context).bottom),
              children: [
                // Números arriba y cada liga en su tarjeta (Victor, 2026-12-05).
                Builder(
                  builder: (context) {
                    final personas = l.fold<int>(0, (a, x) => a + ((x['personas'] as num?) ?? 0).toInt());
                    final activas = l.where((x) => ((x['marcas30'] as num?) ?? 0) > 0).length;
                    final mes = DateTime.now().toIso8601String().substring(0, 7);
                    final nuevas = l.where((x) => '${x['creada_en'] ?? ''}'.startsWith(mes)).length;
                    Widget dato(String t, int n) => Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t, style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
                            const SizedBox(height: 4),
                            Text(
                              '$n',
                              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: p.texto),
                            ),
                          ],
                        ),
                      ),
                    );
                    return Column(
                      children: [
                        Row(children: [dato('Ligas', l.length), const SizedBox(width: 10), dato('Personas', personas)]),
                        const SizedBox(height: 10),
                        Row(children: [dato('Activas en 30 días', activas), const SizedBox(width: 10), dato('Nuevas este mes', nuevas)]),
                      ],
                    );
                  },
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
                  child: Text('LIGAS', style: PivotEstilos.tituloSeccion(p)),
                ),
                for (final x in l)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
                    child: ListTile(
                      title: Text('${x['nombre']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        [
                          [x['ciudad'], x['pais']].where((v) => '${v ?? ''}'.isNotEmpty).join(', '),
                          '${x['personas']} personas',
                          '${x['marcas30']} marcas de asistencia en 30 días',
                          'creada ${'${x['creada_en'] ?? ''}'.split('T').first}',
                          if (x['visible'] == false) 'oculta',
                        ].where((v) => v.isNotEmpty).join(' · '),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// Después del camino rápido: "¿Armamos tus equipos y reglas?". Omitir no
/// vuelve a preguntar; Recordar más tarde, a los 5 días.
class SugerenciaReglas {
  static const _clave = 'liga.sugerir_reglas';
  static const _hasta = 'liga.sugerir_reglas_hasta';

  static Future<void> marcarPendiente() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_clave, true);
  }

  static Future<void> siCorresponde(BuildContext context, Sesion s, {required VoidCallback abrir}) async {
    if (!s.esAdmin) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_clave) != true) return;
    if (DateTime.now().millisecondsSinceEpoch < (prefs.getInt(_hasta) ?? 0) || !context.mounted) return;
    final r = await abrirHoja<String>(
      context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('¿Armamos tus equipos y reglas?', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                'Tu liga está con valores por defecto. En Liga, en Ajustes, ajustas equipos, cuota, entrenamientos y reglas en unos minutos.',
                style: TextStyle(height: 1.4, color: c.pivot.textoSecundario),
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => Navigator.of(c).pop('si'), child: const Text('Vamos')),
              TextButton(onPressed: () => Navigator.of(c).pop('luego'), child: const Text('Recordar más tarde')),
              TextButton(onPressed: () => Navigator.of(c).pop('omitir'), child: const Text('Omitir')),
            ],
          ),
        ),
      ),
    );
    if (r == 'luego') {
      await prefs.setInt(_hasta, DateTime.now().add(const Duration(days: 5)).millisecondsSinceEpoch);
    } else if (r == 'si' || r == 'omitir') {
      await prefs.remove(_clave);
      if (r == 'si') abrir();
    }
  }
}

/// Lista de primeros pasos en Mi Liga para una liga recién creada.
class PrimerosPasos extends StatefulWidget {
  const PrimerosPasos({super.key, required this.pasos});

  /// (clave, ícono, texto, al tocar).
  final List<(String, IconData, String, VoidCallback)> pasos;

  static Future<void> activar() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('liga.primeros_pasos', true);
  }

  @override
  State<PrimerosPasos> createState() => _PrimerosPasosState();
}

class _PrimerosPasosState extends State<PrimerosPasos> {
  bool _activo = false;
  Set<String> _hechos = {};

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        _activo = p.getBool('liga.primeros_pasos') == true;
        _hechos = {...?p.getStringList('liga.primeros_pasos_hechos')};
      });
    });
  }

  Future<void> _marcar(String k) async {
    final p = await SharedPreferences.getInstance();
    setState(() => _hechos.add(k));
    await p.setStringList('liga.primeros_pasos_hechos', _hechos.toList());
    if (widget.pasos.every((x) => _hechos.contains(x.$1))) await p.remove('liga.primeros_pasos');
  }

  Future<void> _ocultar() async {
    final p = await SharedPreferences.getInstance();
    await p.remove('liga.primeros_pasos');
    if (mounted) setState(() => _activo = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final visible = _activo && !widget.pasos.every((x) => _hechos.contains(x.$1));
    return AnimatedSize(
      duration: Movimiento.medio,
      alignment: Alignment.topCenter,
      child: !visible
          ? const SizedBox(width: double.infinity)
          : Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Primeros pasos',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                        ),
                      ),
                      TextButton(onPressed: _ocultar, child: const Text('Ocultar')),
                    ],
                  ),
                  for (final x in widget.pasos)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Icon(
                        _hechos.contains(x.$1) ? Symbols.check_circle_rounded : x.$2,
                        color: _hechos.contains(x.$1) ? p.marcaTexto : p.textoSecundario,
                      ),
                      title: Text(x.$3, style: TextStyle(fontSize: 15, decoration: _hechos.contains(x.$1) ? TextDecoration.lineThrough : null)),
                      onTap: () {
                        _marcar(x.$1);
                        x.$4();
                      },
                    ),
                ],
              ),
            ),
    );
  }
}

/// Fila "Ligas en Pivot" (y el panel para el equipo de Pivot) en Ajustes de la liga
/// (Victor, 2026-12-16: pasó de Comunidad a Más sobre la liga).
class FilasDirectorio extends StatefulWidget {
  const FilasDirectorio({super.key, required this.sesion});
  final Sesion sesion;

  /// Si quien usa la app es dueñx de Pivot (ve el Panel de Pivot).
  static Future<bool> precargar(Sesion s) async {
    if (_FilasDirectorioState._cache != null) return _FilasDirectorioState._cache!;
    try {
      final r = await s.api.get('esDuenxPivot', {'adminToken': s.adminToken});
      return _FilasDirectorioState._cache = r['duenx'] == true;
    } catch (_) {
      return false;
    }
  }

  @override
  State<FilasDirectorio> createState() => _FilasDirectorioState();
}

class _FilasDirectorioState extends State<FilasDirectorio> {
  // Se recuerda la respuesta: así el panel no aparece tarde al abrir Ajustes de la liga
  // (Victor, 2026-12-07). [precargar] la pide antes, al abrir Liga.
  static bool? _cache;
  bool _duenx = _cache ?? false;

  @override
  void initState() {
    super.initState();
    FilasDirectorio.precargar(widget.sesion).then((v) {
      if (mounted && v != _duenx) setState(() => _duenx = v);
    });
  }

  @override
  Widget build(BuildContext context) => GrupoAjustes(
    filas: [
      FilaAjuste(
        icono: Symbols.travel_explore_rounded,
        seccion: 'liga',
        titulo: 'Ligas en Pivot',
        valor: 'Otras ligas, su contacto y lo que muestra la tuya',
        alTocar: () => SubAjustes.abrir(context, DirectorioLigasScreen(sesion: widget.sesion)),
      ),
      if (_duenx)
        FilaAjuste(
          icono: Symbols.insights_rounded,
          seccion: 'liga',
          titulo: 'Panel de Pivot',
          valor: 'Todas las ligas creadas',
          alTocar: () => SubAjustes.abrir(context, PanelPivotScreen(sesion: widget.sesion)),
        ),
    ],
  );
}
