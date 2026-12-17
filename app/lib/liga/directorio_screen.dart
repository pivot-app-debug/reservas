import 'dart:convert';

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
import '../core/iconos_marca.dart';
import '../core/paises.dart';
import '../core/tema.dart';
import '../core/vidrio.dart';
import '../equipo/comunidad_screen.dart' show ComunidadRepo, ComunidadScreen, EnlaceComunidad, abrirEnlace;
import '../eventos/widgets_comunes.dart' show AvatarPersona;
import '../finanzas/tesoreria_screen.dart' show elegirPersona;
import '../sesion/sesion.dart';
import '../core/movimiento.dart';
import '../core/hoja_vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/asistente.dart' show EstiloBoton;
import '../core/toast.dart';

/// "Ligas en Pivot" (Victor, 2026-11-17): directorio para Pivots con la
/// información básica de cada liga y lo que cada una decide mostrar
/// (contacto, comunidad). Desde aquí se invitará a partidos y torneos.

BarraPivot _barra(String t) => BarraPivot(
  title: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
);

String _err(Object e) => e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.';

/// Nombre con el que se muestra a la persona de contacto (Victor, 2026-12-16):
/// su usuario, no el nombre derby; si no hay usuario, el nombre guardado.
String _nombreContacto(Map<String, dynamic> c) {
  for (final k in const ['username', 'nombre']) {
    final v = '${c[k] ?? ''}'.trim();
    if (v.isNotEmpty) return v;
  }
  return '';
}

String _fotoContacto(Map<String, dynamic> c) => '${c['foto_perfil'] ?? c['foto'] ?? ''}'.trim();
String _telefonoContacto(Map<String, dynamic> c) => '${c['telefono'] ?? ''}'.trim();
String _correoContacto(Map<String, dynamic> c) => '${c['correo'] ?? c['email'] ?? ''}'.trim();

/// Debajo del nombre va el teléfono o, si no tiene, el correo (Victor, 2026-12-16).
String _detalleContacto(Map<String, dynamic> c) {
  final tel = _telefonoContacto(c);
  return tel.isNotEmpty ? tel : _correoContacto(c);
}

/// Los grupos de WhatsApp no se muestran a otras ligas (Victor, 2026-12-16).
bool _esComunidadWhatsapp(Map<String, dynamic> x) {
  if ('${x['red'] ?? ''}'.trim().toLowerCase() == 'whatsapp') return true;
  final url = '${x['url'] ?? ''}'.trim().toLowerCase();
  return url.contains('whatsapp.com') || url.contains('wa.me/') || url.startsWith('whatsapp:');
}

class DirectorioLigasScreen extends StatefulWidget {
  const DirectorioLigasScreen({super.key, required this.sesion});
  final Sesion sesion;
  @override
  State<DirectorioLigasScreen> createState() => _DirectorioLigasScreenState();
}

class _DirectorioLigasScreenState extends State<DirectorioLigasScreen> {
  List<Map<String, dynamic>>? _l;
  String? _error;
  String _canalPropio = 'whatsapp';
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
        final canal = '${r['canal'] ?? ''}'.trim();
        setState(() {
          _l = [for (final x in (r['ligas'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
          _canalPropio = canal.isEmpty ? ConfigLiga.de(widget.sesion).canal : canal;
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
    final publica = l['visible'] != false;
    final contacto = publica ? Map<String, dynamic>.from(l['contacto'] as Map? ?? const {}) : <String, dynamic>{};
    final nombreContacto = _nombreContacto(contacto);
    final fotoContacto = _fotoContacto(contacto);
    final telefonoContacto = _telefonoContacto(contacto);
    final correoContacto = _correoContacto(contacto);
    final detalleContacto = _detalleContacto(contacto);
    final comunidad = publica
        ? [
            for (final c in (l['comunidad'] as List? ?? const []))
              if (c is Map && !_esComunidadWhatsapp(Map<String, dynamic>.from(c))) Map<String, dynamic>.from(c),
          ]
        : <Map<String, dynamic>>[];
    final telDigitos = telefonoContacto.replaceAll(RegExp(r'\D'), '');
    final canalLiga = '${l['canal'] ?? ''}'.trim();
    final canalPropio = _canalPropio.trim().isEmpty ? ConfigLiga.de(widget.sesion).canal : _canalPropio.trim();
    final puedeWhatsapp = canalLiga == 'whatsapp' && canalPropio == 'whatsapp' && telDigitos.isNotEmpty;
    final filasContacto = <(String, String)>[
      if (telefonoContacto.isNotEmpty) ('telefono', telefonoContacto),
      if (correoContacto.isNotEmpty) ('correo', correoContacto),
      if ('${contacto['instagram'] ?? ''}'.trim().isNotEmpty) ('instagram', '${contacto['instagram']}'.trim()),
      if ('${contacto['web'] ?? ''}'.trim().isNotEmpty) ('web', '${contacto['web']}'.trim()),
    ];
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
              if (!publica)
                Text('Tu liga no es pública: su contacto y su comunidad no se muestran a otras ligas.', style: TextStyle(color: c.pivot.textoSecundario))
              else if (contacto.isEmpty && comunidad.isEmpty)
                Text('Esta liga todavía no compartió su contacto.', style: TextStyle(color: c.pivot.textoSecundario)),
              if (nombreContacto.isNotEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: AvatarPersona(nombre: nombreContacto, foto: fotoContacto, tamano: 44),
                  title: Text(nombreContacto, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: detalleContacto.isEmpty ? null : Text(detalleContacto),
                ),
              for (final (k, v) in filasContacto)
                if (k == 'telefono' && puedeWhatsapp)
                  // WhatsApp y llamada al lado del número (Victor, 2026-12-17):
                  // solo cuando las dos ligas usan WhatsApp y hay teléfono.
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Symbols.phone_rounded),
                    title: Text(v),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Escribir por WhatsApp',
                          icon: Icon(IconosMarca.whatsapp),
                          onPressed: () => launchUrl(Uri.parse('https://wa.me/$telDigitos'), mode: LaunchMode.externalApplication),
                        ),
                        IconButton(
                          tooltip: 'Llamar',
                          icon: const Icon(Symbols.call_rounded),
                          onPressed: () => launchUrl(Uri.parse('tel:$telefonoContacto'), mode: LaunchMode.externalApplication),
                        ),
                      ],
                    ),
                  )
                else
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(switch (k) {
                      'correo' => Symbols.mail_outline_rounded,
                      'telefono' => Symbols.phone_rounded,
                      'instagram' => Symbols.camera_alt_rounded,
                      _ => Symbols.public_rounded,
                    }),
                    title: Text(v),
                    onTap: () {
                      final u = switch (k) {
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
              if (l['mia'] != true && (telefonoContacto.isNotEmpty || correoContacto.isNotEmpty)) ...[
                const SizedBox(height: 10),
                FilledButton.icon(
                  style: EstiloBoton.principal,
                  icon: const Icon(Symbols.group_add_rounded),
                  label: const Text('Pedir entrar'),
                  onPressed: () {
                    final msj = Uri.encodeComponent(
                      'Hola, soy ${widget.sesion.nombre}. Uso Pivot y quisiera sumarme a ${l['nombre']}. ¿Me pueden compartir el enlace de inscripción?',
                    );
                    final u = telDigitos.isNotEmpty
                        ? 'https://wa.me/$telDigitos?text=$msj'
                        : 'mailto:$correoContacto?subject=${Uri.encodeComponent('Quiero sumarme a ${l['nombre']}')}&body=$msj';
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

  /// Debajo del nombre de la liga, su persona de contacto con avatar y nombre
  /// (Victor, 2026-12-16), solo si la liga es pública.
  Widget _subtituloLiga(BuildContext context, Map<String, dynamic> x) {
    final p = context.pivot;
    final texto = [
      'Roller derby',
      x['ciudad'],
      x['pais'],
      if (x['mia'] == true && x['visible'] == false) 'Oculta',
    ].where((v) => '${v ?? ''}'.isNotEmpty).join(' · ');
    final contacto = x['visible'] != false ? Map<String, dynamic>.from(x['contacto'] as Map? ?? const {}) : <String, dynamic>{};
    final nombre = _nombreContacto(contacto);
    final detalle = _detalleContacto(contacto);
    final foto = _fotoContacto(contacto);
    if (nombre.isEmpty && detalle.isEmpty) return Text(texto);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(texto),
        const SizedBox(height: 8),
        Row(
          children: [
            AvatarPersona(nombre: nombre, foto: foto, tamano: 28),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (nombre.isNotEmpty)
                    Text(
                      nombre,
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.texto),
                    ),
                  if (detalle.isNotEmpty) Text(detalle, style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
                ],
              ),
            ),
          ],
        ),
      ],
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
                            title: Row(
                              children: [
                                Flexible(
                                  child: Text('${x['nombre']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                ),
                                if (x['mia'] == true) ...[
                                  const SizedBox(width: 6),
                                  Tooltip(
                                    message: 'Tu liga',
                                    child: Icon(Symbols.workspace_premium_rounded, size: 20, color: p.marca),
                                  ),
                                ],
                              ],
                            ),
                            subtitle: _subtituloLiga(context, x),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (x['mia'] == true && widget.sesion.esAdmin)
                                  IconButton(
                                    tooltip: 'Editar tu liga en Pivot',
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
  bool? _publica;
  bool _guardando = false;
  String? _error;
  final _contacto = <String, dynamic>{};
  late final ComunidadRepo _redes = ComunidadRepo.de(widget.sesion);

  String get _contactoNombreVisible => _nombreContacto(_contacto);
  String get _contactoFotoVisible => _fotoContacto(_contacto);
  String get _contactoDetalleVisible => _detalleContacto(_contacto);
  bool get _tieneContacto => _contactoNombreVisible.isNotEmpty || _contactoDetalleVisible.isNotEmpty;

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
        // Un solo interruptor (Victor, 2026-12-16): visible y comunidad van juntos.
        _publica = l['visible'] != false;
        _contacto
          ..clear()
          ..addAll(co);
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = _err(e));
    }
  }

  Map<String, dynamic> _contactoParaGuardar() {
    const claves = {'nombre', 'persona', 'username', 'telefono', 'correo', 'web', 'instagram', 'foto_perfil'};
    final m = <String, dynamic>{};
    for (final e in _contacto.entries) {
      final k = e.key;
      final v = '${e.value ?? ''}'.trim();
      if (v.isEmpty || !claves.contains(k)) continue;
      m[k] = v;
    }
    return m;
  }

  Future<bool> _guardar({bool? publica}) async {
    if (_guardando) return false;
    setState(() => _guardando = true);
    try {
      final r = await widget.sesion.api.post('adminMiLigaDirectorio', {
        'adminToken': widget.sesion.adminToken,
        'accion': 'guardar',
        'publica': ?publica,
        // El cuerpo va como formulario y sus valores se vuelven texto: el
        // contacto tiene que ir en JSON o el servidor no lo puede leer
        // (Victor, 2026-12-17).
        'contacto': jsonEncode(_contactoParaGuardar()),
      });
      if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo guardar.'}');
      if (!mounted) return true;
      setState(() => _guardando = false);
      return true;
    } catch (e) {
      if (!mounted) return false;
      setState(() => _guardando = false);
      Avisos(context).mostrar(_err(e), error: true);
      return false;
    }
  }

  Future<void> _cambiarPublica(bool x) async {
    final antes = _publica;
    setState(() => _publica = x);
    if (!await _guardar(publica: x) && mounted) setState(() => _publica = antes);
  }

  Future<void> _elegirContacto() async {
    final x = await elegirPersona(context, widget.sesion, titulo: 'Contacto de la liga');
    if (x == null || !mounted) return;
    final pre = x.prefijo.isNotEmpty ? x.prefijo : Paises.porCodigo(ConfigLiga.de(widget.sesion).pais).prefijo;
    final numero = x.telefono.startsWith('0') ? x.telefono.substring(1) : x.telefono;
    final antes = Map<String, dynamic>.from(_contacto);
    setState(() {
      _contacto
        ..['nombre'] = x.nombreMostrar
        ..['persona'] = x.username
        ..['username'] = x.username
        ..['telefono'] = x.telefono.isEmpty ? '' : '+$pre$numero'
        ..['correo'] = x.email.trim()
        ..['foto_perfil'] = x.foto.trim();
      _contacto.removeWhere((_, v) => '${v ?? ''}'.trim().isEmpty);
    });
    if (!await _guardar() && mounted) {
      setState(() {
        _contacto
          ..clear()
          ..addAll(antes);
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
        texto: 'Agrega los grupos y redes de la liga (correo, Instagram y más) para que se vean aquí. En el directorio, otras ligas ven todo menos los grupos de WhatsApp.',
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
    final v = _publica;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(title: const Text('Tu liga en Pivot'), ocupado: _guardando),
      body: v == null
          ? (_error == null ? const Esqueleto(forma: FormaEsqueleto.ajustes) : Center(child: Text(_error!)))
          : ListView(
              padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
              children: [
                GrupoAjustes(
                  filas: [
                    // Un solo interruptor (Victor, 2026-12-16): encendido, la liga
                    // aparece en el directorio y muestra su comunidad (sin los
                    // grupos de WhatsApp); apagado, queda privada.
                    SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                      title: const Text('Liga pública', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('Enlaces de comunidad visibles para otras ligas, menos los grupos de WhatsApp.'),
                      value: v,
                      onChanged: _guardando ? null : _cambiarPublica,
                    ),
                  ],
                ),
                const EncabezadoSeccion(titulo: 'Contacto', arriba: 8),
                GrupoAjustes(
                  filas: [
                    _FilaContacto(
                      titulo: _contactoNombreVisible.isNotEmpty ? _contactoNombreVisible : 'Elegir persona de contacto',
                      detalle: _contactoDetalleVisible,
                      foto: _contactoFotoVisible,
                      vacio: !_tieneContacto,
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

/// Fila de la persona de contacto (Victor, 2026-12-16): avatar y nombre en
/// lugar del ícono y «Persona de contacto»; debajo, teléfono o correo.
class _FilaContacto extends StatelessWidget {
  const _FilaContacto({required this.titulo, required this.detalle, required this.foto, required this.alTocar, this.vacio = false});
  final String titulo, detalle, foto;
  final VoidCallback? alTocar;
  final bool vacio;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return InkWell(
      onTap: alTocar,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            if (vacio)
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: p.suave, shape: BoxShape.circle),
                child: Icon(Symbols.person_rounded, color: p.sobreSuave),
              )
            else
              AvatarPersona(nombre: titulo, foto: foto, tamano: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: p.texto),
                  ),
                  if (detalle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      detalle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13.5, color: p.textoSecundario),
                    ),
                  ],
                ],
              ),
            ),
            Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
          ],
        ),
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

/// Fila "Ligas en Pivot" en Ajustes de la liga (Victor, 2026-12-16: pasó de
/// Comunidad a Más sobre la liga). El Panel de Pivot salió de aquí
/// (Victor, 2026-12-16): la pantalla sigue existiendo, pero ya no se ofrece.
class FilasDirectorio extends StatelessWidget {
  const FilasDirectorio({super.key, required this.sesion});
  final Sesion sesion;

  @override
  Widget build(BuildContext context) => GrupoAjustes(
    filas: [
      FilaAjuste(
        icono: Symbols.travel_explore_rounded,
        seccion: 'liga',
        titulo: 'Ligas en Pivot',
        valor: 'Otras ligas, su contacto y lo que muestra la tuya',
        alTocar: () => SubAjustes.abrir(context, DirectorioLigasScreen(sesion: sesion)),
      ),
    ],
  );
}
