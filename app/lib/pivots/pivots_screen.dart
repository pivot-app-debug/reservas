import '../core/banner_ayuda.dart';
import '../core/campo_busqueda.dart';

import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/sincroniza.dart';

import '../ajustes/componentes.dart';
import '../core/api.dart';
import '../core/config_liga.dart';
import '../core/asistente.dart';
import '../core/tema.dart';
import '../equipo/equipo_modelos.dart';
import '../equipo/equipo_repo.dart';
import '../eventos/widgets_comunes.dart';
import '../sesion/sesion.dart';
import '../core/vidrio.dart';
import 'editores_liga.dart';
import '../core/esqueleto.dart';
import '../core/movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/dialogo.dart';
import '../core/espacio_barra.dart';
import '../core/toast.dart';

/// Áreas que puede tener un Pivot (Victor, 2026-11-13). El servidor bloquea
/// cada acción según su área (`AREA_DE_ACCION`) y filtra la Bandeja y los avisos.
const areasPivot = {
  'finanzas': ('Finanzas', 'Pagos, cuotas, excepciones de cuota, reservas y la sección Finanzas.', Symbols.account_balance_wallet_rounded),
  'asistencia': ('Asistencia y eventos', 'Tomar lista, rectificaciones, cancelar eventos y lugares.', Symbols.event_available_rounded),
  'equipo': ('Personas y equipos', 'Estados, equipos y puntos, roles, viajes y temporadas de descanso.', Symbols.groups_rounded),
  'salud': ('Salud y emergencias', 'Ficha de emergencia y lesiones. Información confidencial.', Symbols.health_and_safety_rounded),
  'inventario': ('Inventario', 'Listas, préstamos, botiquín y reglas de préstamo.', Symbols.inventory_2_rounded),
  'tareas': ('Tareas', 'Crear, validar y repartir tareas.', Symbols.task_alt_rounded),
  'liga': ('Liga y Pivots', 'Ajustes de la liga, comunicación, avisos a todo el equipo y quién es Pivot.', Symbols.shield_rounded),
  // Victor, 2026-11-20. Con solo esta área no ve las demás herramientas de Pivot.
  'sociales': (
    'Fiestas y eventos sociales',
    'Crear y organizar fiestas y eventos sociales. Con solo esta área, no ve las demás herramientas de Pivot.',
    Symbols.celebration_rounded,
  ),
};

/// Avisos de Pivot de cada área (Notificaciones → Avisos de Pivot). La clave
/// guardada es `pivot_<area>_<aviso>`; el servidor los filtra igual.
const avisosPivot = {
  'finanzas': [('reservas', 'Pagos y reservas por revisar'), ('excepciones', 'Pedidos de excepción de cuota'), ('pagos', 'Pagos que avisan las personas')],
  'asistencia': [
    ('rectificaciones', 'Pedidos de rectificación de asistencia'),
    ('cambios', 'Cambios de asistencia a última hora'),
    ('resumen', 'Resumen una hora antes de cada evento'),
  ],
  'equipo': [('cambios', 'Cambios de equipo por revisar')],
  'salud': [('lesiones', 'Lesiones reportadas')],
  'inventario': [
    ('pedidos', 'Pedidos de equipamiento'),
    ('plazos', 'Préstamos que vencen o siguen sin devolverse'),
    ('botiquin', 'Botiquín por vencer o por reponer'),
  ],
  'tareas': [('validar', 'Tareas por validar y tareas propuestas')],
};

String textoAreas(List<String> a) {
  if (a.length >= areasPivot.length) return 'Todas las áreas';
  final n = [
    for (final k in areasPivot.keys)
      if (a.contains(k)) areasPivot[k]!.$1,
  ];
  return n.isEmpty ? 'Sin áreas' : n.join(', ');
}

class PivotInfo {
  PivotInfo(Map<String, dynamic> m)
    : username = '${m['username']}',
      nombre = '${m['nombre'] ?? m['username']}',
      foto = '${m['foto'] ?? ''}',
      principal = m['principal'] == true,
      yo = m['yo'] == true,
      areas = [for (final a in (m['areas'] as List? ?? const [])) '$a'];
  final String username, nombre, foto;
  final bool principal, yo;
  final List<String> areas;
}

class PivotsRepo {
  PivotsRepo(this.sesion);
  final Sesion sesion;
  Map<String, Object?> get _t => {'adminToken': ?sesion.adminToken};

  /// Lista de Pivots para la hoja "Consultas o dudas" (Victor, 2026-12-16):
  /// se pide al abrir la ficha y queda en la sesión, para que la hoja abra
  /// sin esperar al servidor. Se olvida al nombrar o quitar Pivots.
  static Sesion? _sesionConsultas;
  static String? _claveConsultas;
  static Future<(List<PivotInfo>, List<String>)>? _enCursoConsultas;
  static (List<PivotInfo>, List<String>)? _datosConsultas;

  static String _claveSesion(Sesion s) => '${s.nombre ?? ''}|${s.adminToken ?? ''}';

  static bool _mismaSesion(Sesion s) => identical(_sesionConsultas, s) && _claveConsultas == _claveSesion(s);

  static (List<PivotInfo>, List<String>)? consultasCargadas(Sesion s) => _mismaSesion(s) ? _datosConsultas : null;

  static Future<(List<PivotInfo>, List<String>)> consultas(Sesion s) {
    if (_mismaSesion(s)) {
      final datos = _datosConsultas;
      if (datos != null) return Future.value(datos);
      final enCurso = _enCursoConsultas;
      if (enCurso != null) return enCurso;
    }
    _sesionConsultas = s;
    _claveConsultas = _claveSesion(s);
    _datosConsultas = null;
    late final Future<(List<PivotInfo>, List<String>)> f;
    f = PivotsRepo(s).listar().then(
      (r) {
        if (identical(_sesionConsultas, s) && _enCursoConsultas == f) {
          _datosConsultas = r;
          _enCursoConsultas = null;
        }
        return r;
      },
      onError: (Object e) {
        if (identical(_sesionConsultas, s) && _enCursoConsultas == f) _enCursoConsultas = null;
        throw e;
      },
    );
    _enCursoConsultas = f;
    return f;
  }

  static Future<void> precargarConsultas(Sesion s) async {
    try {
      await consultas(s);
    } catch (_) {}
  }

  static void _olvidarConsultas() {
    _sesionConsultas = null;
    _claveConsultas = null;
    _enCursoConsultas = null;
    _datosConsultas = null;
  }

  Future<(List<PivotInfo>, List<String>)> listar() async {
    final r = await sesion.api.get('adminPivots', {..._t, 'accion': 'listar'});
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo cargar.'}');
    return (
      [
        for (final p in (r['pivots'] as List? ?? const []))
          if (p is Map<String, dynamic>) PivotInfo(p),
      ],
      [for (final a in (r['misAreas'] as List? ?? const [])) '$a'],
    );
  }

  Future<void> guardar(String username, List<String> areas) async {
    final r = await sesion.api.post('adminPivots', {..._t, 'accion': 'guardar', 'username': username, 'areas': jsonEncode(areas)});
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo guardar.'}');
    _olvidarConsultas();
  }

  Future<void> quitar(String username) async {
    final r = await sesion.api.post('adminPivots', {..._t, 'accion': 'quitar', 'username': username});
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo quitar.'}');
    _olvidarConsultas();
  }
}

/// Mi Liga → Pivots y permisos. Con [persona], abre directo esa persona
/// (atajo desde la ficha): si ya es Pivot, sus áreas; si no, el asistente.
class PivotsScreen extends StatefulWidget {
  const PivotsScreen({super.key, required this.sesion, this.persona});
  final Sesion sesion;
  final Integrante? persona;

  @override
  State<PivotsScreen> createState() => _PivotsScreenState();
}

class _PivotsScreenState extends State<PivotsScreen> {
  /// El interruptor cambia al instante y se guarda por detrás (Victor,
  /// 2026-11-16: se trababa esperando al servidor). Si falla, vuelve.
  bool? _aprobacion;

  Future<void> _cambiarAprobacion(ConfigLiga c, bool v) async {
    setState(() => _aprobacion = v);
    await guardarLiga(context, c, {'solicitudesPivots': v ? 'otro' : 'auto'});
    if (mounted) setState(() => _aprobacion = null);
  }

  late final repo = PivotsRepo(widget.sesion);
  List<PivotInfo>? _pivots;
  List<String> _misAreas = const [];
  String? _error;
  bool _atajoHecho = false;

  bool get _puedeEditar => _misAreas.contains('liga');

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final (l, a) = await repo.listar();
      if (!mounted) return;
      setState(() {
        _pivots = l;
        _misAreas = a;
        _error = null;
      });
      if (!_atajoHecho && widget.persona != null) {
        _atajoHecho = true;
        final ya = l.where((x) => x.username == widget.persona!.username).firstOrNull;
        if (ya != null) {
          await _editar(ya);
        } else if (_puedeEditar) {
          await _nombrar(widget.persona);
        }
        // Desde la ficha de una persona: al terminar se vuelve a la ficha,
        // no a la lista de Pivots (bug, Victor 2026-11-14).
        if (mounted) Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.');
    }
  }

  void _aviso(String t, {bool error = false}) => Avisos(context).mostrar(t, error: error);

  Future<void> _nombrar([Integrante? persona]) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            NombrarPivotAsistente(sesion: widget.sesion, repo: repo, excluir: {for (final x in _pivots ?? const <PivotInfo>[]) x.username}, persona: persona),
      ),
    );
    if (ok == true && mounted) {
      _aviso('Listo. Se le avisó a la persona.');
      _cargar();
    }
  }

  Future<void> _editar(PivotInfo x) async {
    final sel = {...x.areas};
    final soloVer = !_puedeEditar || x.principal;
    // Pantalla propia en vez de hoja grande (Victor, 2026-11-15).
    final res = await SubAjustes.abrir<String>(context, _PivotDetalleScreen(x: x, sel: sel, soloVer: soloVer));
    if (!mounted || res == null) return;
    try {
      if (res == 'guardar') {
        await repo.guardar(x.username, sel.toList());
        _aviso('Guardado');
      } else {
        if ((_pivots?.length ?? 0) <= 1) {
          _aviso('La liga no puede quedarse sin Pivots.', error: true);
          return;
        }
        final ok = await mostrarDialogo<bool>(
          context: context,
          builder: (d) => AlertDialog(
            title: Text('¿Quitar a ${x.nombre} como Pivot?'),
            content: const Text('Deja de ver los Ajustes de la liga, las notificaciones de Pivots y los avisos de Pivot. Sus datos no cambian.'),
            actions: [
              TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Volver')),
              FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Quitar')),
            ],
          ),
        );
        if (ok != true) return;
        await repo.quitar(x.username);
        _aviso('${x.nombre} ya no es Pivot');
      }
      if (x.yo) widget.sesion.cargarAreas();
      await _cargar();
    } catch (e) {
      _aviso(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = _pivots;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: Text(widget.sesion.esAdmin ? 'Pivots y permisos' : 'Pivots', style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: widget.persona != null && _error == null
          ? const Esqueleto(forma: FormaEsqueleto.lista)
          : AnimatedSwitcher(
              duration: Movimiento.medio,
              child: l == null
                  ? (_error != null ? Center(child: Text(_error!)) : const Esqueleto(forma: FormaEsqueleto.lista))
                  : Sincroniza(
                      key: const ValueKey('l'),
                      onRefresh: _cargar,
                      child: ListView(
                        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
                        children: [
                          // El desplegable de Pivots vive aquí (Victor, 2026-11-26).
                          const Padding(
                            padding: EdgeInsets.only(bottom: 12),
                            child: BannerAyuda(
                              clave: 'equipo_Pivots',
                              titulo: '¿Qué son Pivots?',
                              texto: 'Quienes administran la liga. Cada Pivot gestiona las áreas que se le asignan (finanzas, asistencia, equipo, inventario…): editar equipos y cobros, archivar personas, invitar al equipo o cambiar reglas. Los nombra la persona dueña de la liga u otro Pivot con ese permiso.',
                            ),
                          ),
                          for (final x in l)
                            Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                leading: AvatarPersona(nombre: x.nombre, foto: x.foto, tamano: 40),
                                title: Text(x.yo ? '${x.nombre} (tú)' : x.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
                                subtitle: Text(x.principal ? 'Pivot principal · todas las áreas' : textoAreas(x.areas)),
                                trailing: const Icon(Symbols.chevron_right_rounded),
                                onTap: () => _editar(x),
                              ),
                            ),
                          // Pedidos de Pivots aquí, junto a quiénes son (Victor, 2026-11-14).
                          // Solo para Pivots: quien no lo es solo ve quiénes son (2026-12-04).
                          if (widget.sesion.esAdmin) const SizedBox(height: 12),
                          if (widget.sesion.esAdmin)
                            ListenableBuilder(
                              listenable: ConfigLiga.de(widget.sesion),
                              builder: (context, _) {
                                final c = ConfigLiga.de(widget.sesion);
                                final aprueba = _aprobacion ?? c.solicitudesPivots != 'auto';
                                return GrupoAjustes(
                                  filas: [
                                    // Interruptor con ⓘ en vez de hoja (Victor, 2026-11-15).
                                    FilaAjuste(
                                      icono: Symbols.verified_user_rounded,
                                      seccion: 'roles',
                                      titulo: 'Aprobación de solicitudes',
                                      valor: aprueba ? null : 'Apagado: se aprueban solos',
                                      derecha: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            tooltip: 'Qué significa',
                                            icon: const Icon(Symbols.info_rounded),
                                            onPressed: () => mostrarDialogo<void>(
                                              context: context,
                                              builder: (d) => AlertDialog(
                                                title: const Text('Pedidos de Pivots'),
                                                content: const Text(
                                                  'Cuando un Pivot pide algo para sí (excepción de cuota, rectificación, equipamiento, lesión o una tarea), otro Pivot lo aprueba. '
                                                  'Si la liga tiene un solo Pivot, se aprueba solo. Los pagos siempre los confirma otro Pivot.',
                                                ),
                                                actions: [TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Entendido'))],
                                              ),
                                            ),
                                          ),
                                          Switch(value: aprueba, onChanged: (v) => _cambiarAprobacion(c, v)),
                                        ],
                                      ),
                                      alTocar: () => _cambiarAprobacion(c, !aprueba),
                                    ),
                                  ],
                                );
                              },
                            ),
                        ],
                      ),
                    ),
            ),
      floatingActionButton: _puedeEditar && l != null
          ? FloatingActionButton(tooltip: 'Nombrar Pivot', onPressed: _nombrar, child: const Icon(Symbols.add_rounded))
          : null,
    );
  }
}

enum _PasoPivot { persona, areas, confirmar }

/// Nombrar Pivot: persona → áreas (con explicación) → confirmar.
class NombrarPivotAsistente extends StatefulWidget {
  const NombrarPivotAsistente({super.key, required this.sesion, required this.repo, required this.excluir, this.persona});
  final Sesion sesion;
  final PivotsRepo repo;
  final Set<String> excluir;
  final Integrante? persona;

  @override
  State<NombrarPivotAsistente> createState() => _NombrarPivotAsistenteState();
}

class _NombrarPivotAsistenteState extends State<NombrarPivotAsistente> {
  late final equipo = EquipoRepo.de(widget.sesion);
  late _PasoPivot _paso = widget.persona != null ? _PasoPivot.areas : _PasoPivot.persona;
  bool _adelante = true, _ocupado = false;
  late Integrante? _persona = widget.persona;
  final _areas = <String>{};
  final _buscar = TextEditingController();

  /// Quienes ya son Pivots no aparecen (Victor, 18-12-2026: al abrir al
  /// instante salían Pechugas o Tormento): se completa cuando llega la lista.
  late final Set<String> _excluir = {...widget.excluir};
  late bool _excluirListo = widget.excluir.isNotEmpty;

  @override
  void initState() {
    super.initState();
    equipo.addListener(_refrescar);
    equipo.cargar();
    PivotsRepo.consultas(widget.sesion).then(
      (r) {
        if (mounted) {
          setState(() {
            _excluir.addAll(r.$1.map((x) => x.username));
            _excluirListo = true;
          });
        }
      },
      onError: (_) {
        if (mounted) setState(() => _excluirListo = true);
      },
    );
  }

  void _refrescar() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    equipo.removeListener(_refrescar);
    _buscar.dispose();
    super.dispose();
  }

  void _ir(int d) {
    final i = _paso.index + d;
    if (i < 0 || (widget.persona != null && i < 1)) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _adelante = d > 0;
      _paso = _PasoPivot.values[i];
    });
  }

  Future<void> _guardar() async {
    setState(() => _ocupado = true);
    try {
      await widget.repo.guardar(_persona!.username, _areas.toList());
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _ocupado = false);
      Avisos(context).mostrar(e is ApiException ? e.message : 'No se pudo guardar.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inicio = widget.persona != null ? 1 : 0;
    return Asistente(
      titulo: 'Nombrar Pivot',
      indice: _paso.index - inicio,
      total: _PasoPivot.values.length - inicio,
      clavePaso: _paso,
      // En Persona, el fundido va debajo del buscador (Victor, 18-12-2026).
      fundido: _paso != _PasoPivot.persona,
      adelante: _adelante,
      alAtras: () => _ir(-1),
      tituloPaso: switch (_paso) {
        _PasoPivot.persona => 'Persona',
        _PasoPivot.areas => 'Áreas',
        _PasoPivot.confirmar => 'Resumen',
      },
      ayuda: switch (_paso) {
        _PasoPivot.persona => 'Esta persona podrá gestionar opciones avanzadas, así que úsalo con cautela.',
        _PasoPivot.areas => 'Solo verá y recibirá avisos de estas áreas. Puedes cambiarlas cuando quieras.',
        _PasoPivot.confirmar => null,
      },
      cuerpo: switch (_paso) {
        _PasoPivot.persona => _pasoPersona(context),
        _PasoPivot.areas => _pasoAreas(context),
        _PasoPivot.confirmar => _pasoConfirmar(context),
      },
      textoBoton: switch (_paso) {
        _PasoPivot.persona => null,
        _PasoPivot.areas => 'Siguiente',
        _PasoPivot.confirmar => 'Nombrar Pivot',
      },
      alContinuar: switch (_paso) {
        _PasoPivot.persona => null,
        _PasoPivot.areas => _areas.isEmpty ? null : () => _ir(1),
        _PasoPivot.confirmar => _guardar,
      },
      ocupado: _ocupado,
    );
  }

  Widget _pasoPersona(BuildContext context) {
    final p = context.pivot;
    final q = _buscar.text.trim().toLowerCase();
    final gente = [
      for (final x in equipo.personas ?? const <Integrante>[])
        if (!_excluir.contains(x.username) && x.email.isNotEmpty && (q.isEmpty || x.nombreMostrar.toLowerCase().contains(q))) x,
    ]..sort((a, b) => a.nombreMostrar.toLowerCase().compareTo(b.nombreMostrar.toLowerCase()));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          // Buscador compartido (Victor, 2026-12-09).
          child: CampoBusqueda(controller: _buscar, hint: 'Buscar en personas', onChanged: (_) => setState(() {})),
        ),
        Expanded(
          // Esqueleto hasta saber quiénes ya son Pivots: así nadie aparece y
          // después desaparece (Victor, 18-12-2026).
          child: equipo.personas == null || !_excluirListo
              ? const Esqueleto(forma: FormaEsqueleto.lista, arriba: 8)
              : FundidoArriba(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                    itemCount: gente.length,
                    itemBuilder: (_, i) {
                      final x = gente[i];
                      return ListTile(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
                        leading: AvatarPersona(nombre: x.nombreMostrar, foto: x.foto, tamano: 40),
                        title: Text(
                          x.nombreMostrar,
                          style: TextStyle(fontWeight: FontWeight.w600, color: p.texto),
                        ),
                        onTap: () {
                          _persona = x;
                          _ir(1);
                        },
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _pasoAreas(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      for (final a in areasPivot.entries)
        OpcionAsistente(
          icono: a.value.$3,
          titulo: a.value.$1,
          texto: a.value.$2,
          activa: _areas.contains(a.key),
          alTocar: () => setState(() => _areas.contains(a.key) ? _areas.remove(a.key) : _areas.add(a.key)),
        ),
      TextButton(
        onPressed: () => setState(() => _areas.length == areasPivot.length ? _areas.clear() : _areas.addAll(areasPivot.keys)),
        child: Text(_areas.length == areasPivot.length ? 'Quitar todas' : 'Elegir todas'),
      ),
    ],
  );

  Widget _pasoConfirmar(BuildContext context) {
    final p = context.pivot;
    final x = _persona!;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            AvatarPersona(nombre: x.nombreMostrar, foto: x.foto, tamano: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                x.nombreMostrar,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.texto),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'Podrá ver y gestionar:',
          style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
        ),
        const SizedBox(height: 8),
        for (final k in areasPivot.keys)
          if (_areas.contains(k))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(areasPivot[k]!.$3, color: p.marcaTexto),
              title: Text(areasPivot[k]!.$1),
              subtitle: Text(areasPivot[k]!.$2),
            ),
        const SizedBox(height: 8),
        Text('Se le avisará por notificación.', style: TextStyle(color: p.textoSecundario)),
      ],
    );
  }
}

/// Áreas de un Pivot: qué puede ver y hacer (antes era una hoja inferior).
class _PivotDetalleScreen extends StatefulWidget {
  const _PivotDetalleScreen({required this.x, required this.sel, required this.soloVer});
  final PivotInfo x;
  final Set<String> sel;
  final bool soloVer;

  @override
  State<_PivotDetalleScreen> createState() => _PivotDetalleScreenState();
}

class _PivotDetalleScreenState extends State<_PivotDetalleScreen> {
  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final x = widget.x, sel = widget.sel, soloVer = widget.soloVer;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: Text(x.nombre, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
        children: [
          Center(
            child: AvatarPersona(nombre: x.nombre, foto: x.foto, tamano: 72),
          ),
          const SizedBox(height: 12),
          Text(
            x.principal
                ? 'Pivot principal: siempre tiene todas las áreas.'
                : (soloVer ? 'Para cambiar áreas necesitas "Liga y Pivots".' : 'Qué puede ver y hacer. Recibe avisos solo de estas áreas.'),
            textAlign: TextAlign.center,
            style: TextStyle(color: p.textoSecundario),
          ),
          const SizedBox(height: 12),
          GrupoAjustes(
            filas: [
              for (final a in areasPivot.entries)
                CheckboxListTile(
                  value: sel.contains(a.key),
                  secondary: Icon(a.value.$3, color: p.marcaTexto),
                  title: Text(a.value.$1, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(a.value.$2),
                  onChanged: soloVer ? null : (v) => setState(() => v == true ? sel.add(a.key) : sel.remove(a.key)),
                ),
            ],
          ),
          if (!soloVer) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: sel.isEmpty ? null : () => Navigator.of(context).pop('guardar'), child: const Text('Guardar')),
            if (!x.yo) TextButton(onPressed: () => Navigator.of(context).pop('quitar'), child: const Text('Quitar como Pivot')),
          ],
        ],
      ),
    );
  }
}
