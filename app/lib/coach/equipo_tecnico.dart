import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/seleccion_personas.dart';

import '../ajustes/componentes.dart' show SubAjustes;
import '../core/tema.dart';
import '../equipo/funciones_tecnicas.dart';
import '../eventos/widgets_comunes.dart' show AvatarPersona;
import '../sesion/sesion.dart';
import 'coach_screen.dart' show elegirEquiposCoach, errorCoach;
import 'mi_estimado.dart';
import '../core/movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/dialogo.dart';
import '../core/vidrio.dart';
import '../core/toast.dart';

/// Equipo técnico en Entreno (Victor, 2026-11-27): antes era un botón de la
/// barra. Un carrusel con cada persona del equipo técnico y los equipos que
/// entrena. Pivots y el mismo equipo técnico suman gente con «+» y cambian
/// equipos con los tres puntos; aprobar pedidos y quitar, solo Pivots. Quien
/// entrena ve también lo que lleva este mes.
class EquipoTecnicoSeccion extends StatefulWidget {
  const EquipoTecnicoSeccion({super.key, required this.sesion, this.abrirUsuario, this.lista = false});
  final Sesion sesion;

  /// En Gestionar equipo técnico (Victor, 18-12-2026): una persona debajo de
  /// otra, sin la tarjeta Agregar (lo hace el botón flotante), como en Pivots.
  final bool lista;

  /// Al cargar, abre la ficha técnica de esta persona (desde Liga).
  final String? abrirUsuario;

  @override
  State<EquipoTecnicoSeccion> createState() => _EquipoTecnicoSeccionState();
}

class _EquipoTecnicoSeccionState extends State<EquipoTecnicoSeccion> {
  /// Lo último cargado por liga/sesión: al volver a verse al hacer scroll no
  /// parpadea y no se mezcla con otra liga (Victor, 2026-12-16).
  static final Map<String, List<Map<String, dynamic>>> _ultimas = {};
  static String _claveDe(Sesion s) => '${s.api.token ?? ''}|${s.nombre ?? ''}';
  List<Map<String, dynamic>>? _l;
  Sesion get s => widget.sesion;
  bool get _pivot => s.esAdmin && s.adminToken != null;
  bool _abierta = false;

  @override
  void initState() {
    super.initState();
    _l = _ultimas[_claveDe(s)];
    _cargar();
  }

  Future<void> _cargar([Map<String, Object?> q = const {'accion': 'listar'}]) async {
    try {
      final Map<String, dynamic> r = await s.api.post('adminCoaches', {if (_pivot) 'adminToken': s.adminToken, ...q});
      if (r['exito'] == false) throw Exception('${r['error']}');
      final lista = [for (final c in (r['coaches'] as List? ?? const [])) Map<String, dynamic>.from(c as Map)];
      _ultimas[_claveDe(s)] = lista;
      if (mounted) setState(() => _l = lista);
      final u = widget.abrirUsuario;
      if (u != null && !_abierta && mounted) {
        _abierta = true;
        final c = lista.where((x) => '${x['username']}' == u).firstOrNull;
        if (c != null) WidgetsBinding.instance.addPostFrameCallback((_) => _abrir(c));
      }
    } catch (e) {
      if (mounted && q['accion'] != 'listar') Avisos(context).mostrar(errorCoach(e), error: true);
      if (mounted && _l == null) setState(() => _l = const []);
    }
  }

  Future<void> _sumar() async {
    if (await sumarAlEquipoTecnico(context, s, coaches: _l ?? const [])) await _cargar();
  }

  Future<void> _dejar() async {
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('¿Dejar el equipo técnico?'),
        content: const Text('Dejas de ver las herramientas de entrenamiento. Las evaluaciones y notas que hiciste se conservan.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Dejarlo')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final r = await s.api.post('dejarDeSerCoach', {});
      if (r['exito'] == false) throw Exception('${r['error']}');
      await s.cargarCoach();
      if (mounted) Avisos(context).mostrar('Ya no estás en el equipo técnico.');
    } catch (e) {
      if (mounted) Avisos(context).mostrar(errorCoach(e), error: true);
    }
  }

  /// Tocar a alguien abre su subsección (QA 2026-11-27: en lugar de los tres
  /// puntos y la hoja de abajo).
  Future<void> _abrir(Map<String, dynamic> c) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _PersonaTecnicaScreen(sesion: s, c: c, pivot: _pivot, alAccion: (a) => _hacer(c, a)),
      ),
    );
  }

  /// Ejecuta una acción sobre alguien del equipo técnico; true si se hizo.
  Future<bool> _hacer(Map<String, dynamic> c, String a) async {
    final propio = '${c['username']}' == s.nombre;
    if (a == 'dejar') {
      await _dejar();
      await _cargar();
      return !s.esCoach;
    }
    if (a == 'aprobar' || a == 'equipos') {
      final eq = await elegirEquiposCoach(context, s, [for (final e in (c['equipos'] as List? ?? const [])) '$e']);
      if (eq == null) return false;
      await _cargar({'accion': a, 'username': c['username'], 'equipos': jsonEncode(eq)});
    } else {
      await _cargar({'accion': a, 'username': c['username']});
    }
    if (propio) await s.cargarCoach();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final l = _l;
    if (!_pivot && !s.esCoach) return const SizedBox.shrink();
    final (degradado, sobre) = PivotPaleta.seccion('entrenamientos', Theme.of(context).brightness);
    Widget tarjeta({required Widget hijo, VoidCallback? alTocar}) => SizedBox(
      width: 150,
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.grande),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: alTocar, child: hijo),
      ),
    );
    if (widget.lista) return _comoLista(p, l);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 10, 2, 8),
          child: Text('EQUIPO TÉCNICO', style: PivotEstilos.tituloSeccion(p)),
        ),
        AnimatedSwitcher(
          duration: Movimiento.medio,
          child: l == null
              ? const SizedBox(key: ValueKey('c'), height: 184)
              : SizedBox(
                  key: const ValueKey('l'),
                  height: 184,
                  // Llega al borde de la pantalla: las tarjetas ya no se ven
                  // por fuera del difuminado (Victor, 2026-12-04).
                  child: BordesDifuminados(
                    sangria: 16,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: l.length + 1,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (context, i) {
                        if (i == l.length) {
                          return tarjeta(
                            alTocar: _sumar,
                            hijo: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(gradient: degradado, shape: BoxShape.circle),
                                  child: Icon(Symbols.add_rounded, color: sobre, size: 28),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Agregar',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                                ),
                              ],
                            ),
                          );
                        }
                        final c = l[i];
                        final equipos = [for (final e in (c['equipos'] as List? ?? const [])) '$e'];
                        final pendiente = c['estado'] == 'pendiente';
                        final conMenu = _pivot || !pendiente || '${c['username']}' == s.nombre;
                        return tarjeta(
                          alTocar: conMenu ? () => _abrir(c) : null,
                          hijo: Stack(
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
                                child: Column(
                                  children: [
                                    AvatarPersona(nombre: '${c['nombre']}', foto: '${c['foto'] ?? ''}', tamano: 52),
                                    const SizedBox(height: 8),
                                    Text(
                                      '${c['nombre']}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontWeight: FontWeight.w800, color: p.texto),
                                    ),
                                    // Sus funciones técnicas (Victor, 2026-12-03).
                                    if (!pendiente) ...[
                                      const SizedBox(height: 4),
                                      PillsFunciones(funciones: [for (final f in (c['funciones'] as List? ?? const [])) '$f'], siempre: true),
                                    ],
                                    const SizedBox(height: 2),
                                    Text(
                                      pendiente ? 'Pidió sumarse' : (equipos.isEmpty ? 'Todos los equipos' : equipos.join(' · ')),
                                      maxLines: 2,
                                      textAlign: TextAlign.center,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 12.5, color: pendiente ? p.marcaTexto : p.textoSecundario),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 6),
      ],
    );
  }
}

extension on _EquipoTecnicoSeccionState {
  /// Una persona debajo de otra (Victor, 18-12-2026).
  Widget _comoLista(PivotPaleta p, List<Map<String, dynamic>>? l) => AnimatedSwitcher(
    duration: Movimiento.medio,
    child: l == null
        ? const SizedBox(key: ValueKey('c'), height: 120)
        : l.isEmpty
        ? Padding(
            key: const ValueKey('v'),
            padding: const EdgeInsets.only(top: 24),
            child: Text(
              _pivot ? 'Todavía no hay nadie en el equipo técnico. Agrega a alguien con el botón de abajo.' : 'Todavía no hay nadie en el equipo técnico.',
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textoSecundario),
            ),
          )
        : Column(key: const ValueKey('l'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final c in l) _fila(p, c)]),
  );

  Widget _fila(PivotPaleta p, Map<String, dynamic> c) {
    final equipos = [for (final e in (c['equipos'] as List? ?? const [])) '$e'];
    final pendiente = c['estado'] == 'pendiente';
    final conMenu = _pivot || !pendiente || '${c['username']}' == s.nombre;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
          leading: AvatarPersona(nombre: '${c['nombre']}', foto: '${c['foto'] ?? ''}', tamano: 44),
          title: Row(
            children: [
              Flexible(
                child: Text(
                  '${c['nombre']}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                ),
              ),
              if (!pendiente) ...[
                const SizedBox(width: 6),
                PillsFunciones(funciones: [for (final f in (c['funciones'] as List? ?? const [])) '$f'], siempre: true),
              ],
            ],
          ),
          subtitle: Text(
            pendiente ? 'Pidió sumarse' : (equipos.isEmpty ? 'Todos los equipos' : equipos.join(' · ')),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: pendiente ? p.marcaTexto : p.textoSecundario),
          ),
          trailing: conMenu ? Icon(Symbols.chevron_right_rounded, color: p.textoSecundario) : null,
          onTap: conMenu ? () => _abrir(c) : null,
        ),
      ),
    );
  }
}

/// Sumar o quitar del equipo técnico (Victor, 18-12-2026): casillas y Guardar.
/// A quienes se suman se les eligen los equipos una vez; quitar pide confirmar.
/// Lo usan Gestionar equipo técnico y el FAB de Liga.
Future<bool> sumarAlEquipoTecnico(BuildContext context, Sesion s, {List<Map<String, dynamic>>? coaches}) async {
  // Se abre al instante; la lista y quiénes ya están llegan después.
  final datos = ValueNotifier<(List<PersonaElegible>, Set<String>)?>(null);
  final inicial = <String>{};
  Future<void> cargar() async {
    try {
      final rs = await Future.wait([
        s.api.get('adminGetRosterEquipo', {'adminToken': s.adminToken}),
        if (coaches == null) s.api.post('adminCoaches', {'adminToken': s.adminToken, 'accion': 'listar'}),
      ]);
      final actuales = coaches ?? [for (final x in (rs[1]['coaches'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
      inicial.addAll({
        for (final c in actuales)
          if (c['estado'] == 'aprobado') '${c['username']}',
      });
      datos.value = (
        [
          for (final x in (rs[0]['personas'] as List? ?? const []))
            PersonaElegible(
              usuario: '${(x as Map)['nombre']}',
              nombre: '${(x['nombreDerby'] ?? '').toString().isEmpty ? x['nombre'] : x['nombreDerby']}',
              foto: '${x['fotoPerfil'] ?? ''}',
              detalle: '@${x['nombre']}',
            ),
        ],
        {...inicial},
      );
    } catch (e) {
      datos.value = (const <PersonaElegible>[], <String>{});
      if (context.mounted) Avisos(context).mostrar(errorCoach(e), error: true);
    }
  }

  final carga = cargar();
  final elegidos = await SubAjustes.abrir<Set<String>>(
    context,
    ValueListenableBuilder<(List<PersonaElegible>, Set<String>)?>(
      valueListenable: datos,
      builder: (_, d, _) => SeleccionPersonasScreen(personas: d?.$1, inicial: d?.$2 ?? const {}, hint: 'Buscar para el equipo técnico'),
    ),
  );
  await carga;
  if (elegidos == null || !context.mounted) return false;
  final suman = elegidos.difference(inicial), quitan = inicial.difference(elegidos);
  if (suman.isEmpty && quitan.isEmpty) return false;
  List<String> eq = const [];
  if (suman.isNotEmpty) {
    final r = await elegirEquiposCoach(context, s, const []);
    if (r == null) return false;
    eq = r;
  }
  if (quitan.isNotEmpty && context.mounted) {
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(quitan.length == 1 ? '¿Quitar a 1 persona del equipo técnico?' : '¿Quitar a ${quitan.length} personas del equipo técnico?'),
        content: const Text('Dejan de ver las herramientas de entrenamiento. Lo que hicieron se conserva.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Quitar')),
        ],
      ),
    );
    if (ok != true) return false;
  }
  try {
    for (final u in suman) {
      final r = await s.api.post('adminCoaches', {'adminToken': s.adminToken, 'accion': 'nombrar', 'username': u, 'equipos': jsonEncode(eq)});
      if (r['exito'] == false) throw Exception('${r['error']}');
    }
    for (final u in quitan) {
      final r = await s.api.post('adminCoaches', {'adminToken': s.adminToken, 'accion': 'quitar', 'username': u});
      if (r['exito'] == false) throw Exception('${r['error']}');
    }
    if (context.mounted) Avisos(context).mostrar('Equipo técnico actualizado');
    return true;
  } catch (e) {
    if (context.mounted) Avisos(context).mostrar(errorCoach(e), error: true);
    return true;
  }
}

/// Subsección de alguien del equipo técnico (QA 2026-11-27): sus equipos y
/// funciones, lo que lleva este mes si eres tú, y lo que se puede hacer.
class _PersonaTecnicaScreen extends StatefulWidget {
  const _PersonaTecnicaScreen({required this.sesion, required this.c, required this.pivot, required this.alAccion});
  final Sesion sesion;
  final Map<String, dynamic> c;
  final bool pivot;
  final Future<bool> Function(String accion) alAccion;

  @override
  State<_PersonaTecnicaScreen> createState() => _PersonaTecnicaScreenState();
}

class _PersonaTecnicaScreenState extends State<_PersonaTecnicaScreen> {
  bool _ocupado = false;

  Future<void> _hacer(String a, {bool salir = false}) async {
    setState(() => _ocupado = true);
    final ok = await widget.alAccion(a);
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (ok && salir) Navigator.of(context).pop();
    if (ok && !salir) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final c = widget.c;
    final s = widget.sesion;
    final propio = '${c['username']}' == s.nombre;
    final pendiente = c['estado'] == 'pendiente';
    final equipos = [for (final e in (c['equipos'] as List? ?? const [])) '$e'];
    Widget fila(IconData i, String t, String sub) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(i, color: p.textoSecundario),
      title: Text(
        t,
        style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
      ),
      subtitle: Text(sub, style: TextStyle(color: p.textoSecundario)),
    );
    return Scaffold(
      // El contenido pasa por detrás de la barra (Victor, 2026-12-11).
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(title: const Text('Equipo técnico')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 32 + MediaQuery.paddingOf(context).bottom),
        children: [
          Center(
            child: AvatarPersona(nombre: '${c['nombre']}', foto: '${c['foto'] ?? ''}', tamano: 88),
          ),
          const SizedBox(height: 10),
          Text(
            '${c['nombre']}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: p.texto),
          ),
          if (pendiente)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Pidió sumarse al equipo técnico${'${c['mensaje'] ?? ''}'.isEmpty ? '' : ': "${c['mensaje']}"'}',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.marcaTexto),
              ),
            ),
          const SizedBox(height: 16),
          // Lo que lleva este mes, solo si eres tú (antes en Mi perfil).
          if (propio && s.esCoach) ...[MiEstimado(sesion: s), const SizedBox(height: 12)],
          if (!pendiente) fila(Symbols.groups_rounded, 'Equipos', equipos.isEmpty ? 'Todos los equipos' : equipos.join(', ')),
          // Rendimiento como coach (Victor, 2026-12-06).
          // Sus estadísticas están en Progreso (Victor, 18-12-2026).
          // Sin «Funciones» (Victor, 2026-11-28): los roles ya se ven en Liga.
          const SizedBox(height: 16),
          if (pendiente && widget.pivot)
            FilledButton.icon(onPressed: _ocupado ? null : () => _hacer('aprobar'), icon: const Icon(Symbols.check_rounded), label: const Text('Aprobar')),
          if (!pendiente)
            OutlinedButton.icon(
              onPressed: _ocupado ? null : () => _hacer('equipos'),
              icon: const Icon(Symbols.groups_rounded),
              label: const Text('Cambiar equipos'),
            ),
          const SizedBox(height: 8),
          if (propio && !pendiente)
            TextButton.icon(
              onPressed: _ocupado ? null : () => _hacer('dejar', salir: true),
              icon: Icon(Symbols.logout_rounded, color: p.marcaTexto),
              label: Text('Dejar el equipo técnico', style: TextStyle(color: p.marcaTexto)),
            )
          else if (widget.pivot)
            TextButton.icon(
              onPressed: _ocupado ? null : () => _hacer(pendiente ? 'rechazar' : 'quitar', salir: true),
              icon: Icon(Symbols.person_remove_rounded, color: p.marcaTexto),
              label: Text(pendiente ? 'Rechazar el pedido' : 'Quitar del equipo técnico', style: TextStyle(color: p.marcaTexto)),
            ),
        ],
      ),
    );
  }
}

/// Equipo técnico como subsección (Victor, 2026-12-06): se abre desde Liga
/// para sumar personas y, al tocar a alguien, ver su ficha técnica con
/// Cambiar equipos y Quitar del equipo técnico.
class EquipoTecnicoScreen extends StatefulWidget {
  const EquipoTecnicoScreen({super.key, required this.sesion, this.abrirUsuario});
  final Sesion sesion;
  final String? abrirUsuario;

  @override
  State<EquipoTecnicoScreen> createState() => _EquipoTecnicoScreenState();
}

/// En lista, con el botón flotante Agregar al equipo técnico, como Pivots y
/// permisos (Victor, 18-12-2026).
class _EquipoTecnicoScreenState extends State<EquipoTecnicoScreen> {
  final _seccion = GlobalKey<_EquipoTecnicoSeccionState>();

  @override
  Widget build(BuildContext context) {
    final s = widget.sesion;
    return Scaffold(
      // El contenido pasa por detrás de la barra (Victor, 2026-12-11).
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(title: const Text('Equipo técnico')),
      floatingActionButton: s.esAdmin && s.adminToken != null
          ? FloatingActionButton.extended(
              onPressed: () => _seccion.currentState?._sumar(),
              icon: const Icon(Symbols.person_add_rounded),
              label: const Text('Agregar al equipo técnico'),
            )
          : null,
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 96 + MediaQuery.paddingOf(context).bottom),
        children: [EquipoTecnicoSeccion(key: _seccion, sesion: s, abrirUsuario: widget.abrirUsuario, lista: true)],
      ),
    );
  }
}
