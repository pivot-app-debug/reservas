import 'package:flutter/material.dart';

import '../core/esqueleto.dart';
import '../core/campo_busqueda.dart';
import '../core/fechas.dart';
import '../core/banner_ayuda.dart';
import '../core/asistente.dart';
import '../core/tema.dart';
import '../core/vidrio.dart' show altoBarra;
import '../equipo/equipo_repo.dart';
import '../eventos/widgets_comunes.dart' show AvatarPersona;
import 'niveles_coach.dart';
import '../eventos/modelos.dart';
import '../sesion/sesion.dart';
import 'coach_screen.dart';
import '../core/movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

/// Armar el plan de un entrenamiento en pasos (Victor, 2026-11-26: antes era
/// un bottom sheet enorme). 1) qué entrenamiento, 2) para quién (toda la
/// liga, un equipo, un nivel o personas puntuales) y después el editor del plan.
class ArmarPlanScreen extends StatefulWidget {
  const ArmarPlanScreen({super.key, required this.sesion, required this.entrenamientos, this.inicial});
  final Sesion sesion;
  final List<Evento> entrenamientos;

  /// Entrenamiento ya elegido (desde su tarjeta o su detalle): empieza en el paso 2.
  final Evento? inicial;

  @override
  State<ArmarPlanScreen> createState() => _ArmarPlanScreenState();
}

class _ArmarPlanScreenState extends State<ArmarPlanScreen> {
  int _paso = 0;
  Evento? _evento;
  Map<String, dynamic>? _datos;
  String? _error;

  @override
  void initState() {
    super.initState();
    // El estado del plan de cada entrenamiento, por detrás.
    for (final e in widget.entrenamientos.take(12)) {
      PlanEnEvento.precargar(widget.sesion, e.id).then((_) {
        if (mounted) setState(() {});
      }, onError: (_) {});
    }
    final i = widget.inicial;
    if (i != null) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _elegirEvento(i) : null);
  }

  Future<void> _elegirEvento(Evento e) async {
    setState(() {
      _evento = e;
      _adelante = true;
      _paso = 1;
      _datos = PlanEnEvento.cache[e.id];
      _error = null;
    });
    try {
      final r = await PlanEnEvento.precargar(widget.sesion, e.id, forzar: true);
      if (!mounted || _evento != e) return;
      setState(() => _datos = r ?? const {});
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo cargar. Revisa tu conexión.');
    }
  }

  List<Map<String, dynamic>> get _hechos => [for (final x in (_datos?['planes'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];

  Future<void> _elegirPara(String para) async {
    final e = _evento!;
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            PlanEventoScreen(sesion: widget.sesion, evento: e, equipo: para, plan: _hechos.where((x) => '${x['equipo'] ?? ''}' == para).firstOrNull),
      ),
    );
    if (ok == true) {
      await PlanEnEvento.precargar(widget.sesion, e.id, forzar: true).catchError((_) => null);
      if (mounted) Navigator.of(context).pop(true);
    }
  }

  /// Hacia dónde va el último cambio de paso (para la transición).
  bool _adelante = true;

  void _atras() {
    // Abierto desde un entrenamiento: atrás cierra el asistente (QA 2026-11-28).
    if (widget.inicial != null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _adelante = false;
      _paso = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Mismo marco que todos los asistentes (mockup «Asistente», Victor 2026-12-11).
    return Asistente(
      titulo: 'Armar un plan',
      indice: _paso,
      total: 2,
      tituloPaso: _paso == 0 ? 'Entrenamiento' : 'Para quién',
      ayuda: _paso == 0
          ? 'Los próximos del calendario.'
          : (_evento == null ? null : '${Fechas.dia(_evento!.fecha)} ${Fechas.corta(_evento!.fecha)} · ${_evento!.horaInicio}'),
      clavePaso: _paso,
      adelante: _adelante,
      alAtras: _atras,
      cuerpo: _paso == 0 ? _pasoEvento(context) : _pasoPara(context),
    );
  }

  EdgeInsets _relleno(BuildContext context) => EdgeInsets.fromLTRB(20, 16, 20, 40 + MediaQuery.paddingOf(context).bottom);

  Widget _pasoEvento(BuildContext context) {
    return ListView(
      padding: _relleno(context),
      children: [
        // Qué es armar un plan, antes de elegir (Victor, 2026-12-09).
        const BannerAyuda(
          clave: 'ayuda_armar_plan',
          titulo: '¿Qué es armar un plan?',
          texto: 'Es preparar el entrenamiento antes de que empiece: qué se va a trabajar, en qué orden y cuánto dura cada bloque. Queda guardado en el evento y el equipo lo ve en el calendario.',
        ),
        for (final e in widget.entrenamientos.take(12))
          OpcionAsistente(
            icono: Symbols.event_rounded,
            titulo: '${Fechas.dia(e.fecha)} ${Fechas.corta(e.fecha)} · ${e.horaInicio}',
            texto: [
              if (e.lugar.isNotEmpty) e.lugar,
              switch (PlanEnEvento.cache[e.id]?['planes'] as List?) {
                null => 'Revisando el plan…',
                final l when l.isEmpty => 'Sin plan',
                final l => l.length == 1 ? 'Ya tiene 1 plan' : 'Ya tiene ${l.length} planes',
              },
            ].join(' · '),
            activa: _evento?.id == e.id,
            alTocar: () => _elegirEvento(e),
          ),
      ],
    );
  }

  Widget _pasoPara(BuildContext context) {
    final p = context.pivot;
    final d = _datos;
    if (d == null) {
      return _error != null ? Center(child: Text(_error!)) : const Esqueleto(forma: FormaEsqueleto.lista);
    }
    final equipos = [for (final e in (d['equiposPlan'] as List? ?? const [])) '$e'];
    final hay = {for (final x in _hechos) '${x['equipo'] ?? ''}'};
    Widget opcion(String para, IconData icono, String titulo) => OpcionAsistente(
      icono: icono,
      titulo: titulo,
      texto: hay.contains(para) ? 'Ya tiene plan: editarlo' : 'Sin plan',
      iconoFinal: hay.contains(para) ? Symbols.assignment_turned_in_rounded : null,
      activa: false,
      alTocar: () => _elegirPara(para),
    );
    return ListView(
      padding: _relleno(context),
      children: [
        if (d['deTodaLaLiga'] == true) opcion('', Symbols.groups_rounded, 'Toda la liga'),
        for (final x in equipos) opcion(x, Symbols.group_rounded, x),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
          child: Text('POR NIVEL', style: PivotEstilos.tituloSeccion(p)),
        ),
        for (final n in nivelesCoachElegibles.entries) opcion('nivel:${n.key}', Symbols.stairs_rounded, n.value),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
          child: Text('Un plan por nivel lo ven, si lo compartes, las personas de ese nivel.', style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
        ),
        // Planes por persona (Victor, 2026-11-27): por ejemplo, una clase individual.
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
          child: Text('PARA PERSONAS', style: PivotEstilos.tituloSeccion(p)),
        ),
        for (final x in hay.where((x) => x.startsWith('personas:'))) opcion(x, Symbols.person_outline_rounded, paraPlan(x)),
        OpcionAsistente(
          icono: Symbols.person_add_rounded,
          titulo: 'Elegir personas',
          texto: 'Un plan solo para una o unas pocas personas.',
          activa: false,
          alTocar: () async {
            final gente = await Navigator.of(context).push<List<String>>(
              MaterialPageRoute(
                builder: (_) => _ElegirPersonasPlan(sesion: widget.sesion, equipos: d['deTodaLaLiga'] == true ? null : equipos),
              ),
            );
            if (gente == null || gente.isEmpty || !mounted) return;
            _elegirPara('personas:${(gente..sort()).join(',')}');
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
          child: Text('Un plan para personas lo ven, si lo compartes, solo esas personas.', style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
        ),
      ],
    );
  }
}

/// Buscador de personas para un plan (con avatares; las elegidas arriba).
/// [equipos] limita a los equipos de lx entrenadorx (null: toda la liga).
class _ElegirPersonasPlan extends StatefulWidget {
  const _ElegirPersonasPlan({required this.sesion, this.equipos});
  final Sesion sesion;
  final List<String>? equipos;
  @override
  State<_ElegirPersonasPlan> createState() => _ElegirPersonasPlanState();
}

class _ElegirPersonasPlanState extends State<_ElegirPersonasPlan> {
  final _busca = TextEditingController();
  final Set<String> _elegidas = {};
  late final EquipoRepo _repo = EquipoRepo.de(widget.sesion);

  @override
  void initState() {
    super.initState();
    _repo.cargar().then((_) => mounted ? setState(() {}) : null, onError: (_) {});
  }

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final todas = [
      for (final x in _repo.personas ?? const [])
        if (widget.equipos == null || widget.equipos!.contains(x.categoria)) x,
    ];
    final q = _busca.text.trim().toLowerCase();
    final lista = [
      for (final x in todas)
        if (_elegidas.contains(x.username)) x,
      for (final x in todas)
        if (!_elegidas.contains(x.username) && (q.isEmpty || '${x.username} ${x.nombreMostrar}'.toLowerCase().contains(q))) x,
    ];
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: barraCoach('¿Para quién es el plan?'),
      body: _repo.personas == null
          ? const Esqueleto(forma: FormaEsqueleto.lista)
          : ListView(
              padding: EdgeInsets.fromLTRB(16, 12 + altoBarra(context), 16, 120 + MediaQuery.paddingOf(context).bottom),
              children: [
                CampoBusqueda(controller: _busca, hint: 'Buscar persona', onChanged: (_) => setState(() {})),
                const SizedBox(height: 8),
                for (final x in lista)
                  ListTile(
                    key: ValueKey(x.username),
                    contentPadding: EdgeInsets.zero,
                    leading: AvatarPersona(nombre: x.nombreMostrar, foto: x.foto, tamano: 36),
                    title: Text(x.nombreMostrar),
                    subtitle: Text(x.categoria),
                    trailing: AnimatedSwitcher(
                      duration: Movimiento.corto,
                      child: Icon(
                        _elegidas.contains(x.username) ? Symbols.check_circle_rounded : Symbols.radio_button_unchecked_rounded,
                        key: ValueKey(_elegidas.contains(x.username)),
                        color: _elegidas.contains(x.username) ? p.marcaTexto : p.textoSecundario,
                      ),
                    ),
                    onTap: () => setState(() => _elegidas.contains(x.username) ? _elegidas.remove(x.username) : _elegidas.add(x.username)),
                  ),
              ],
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56), shape: const StadiumBorder()),
            onPressed: _elegidas.isEmpty ? null : () => Navigator.of(context).pop(_elegidas.toList()),
            child: Text(
              _elegidas.isEmpty ? 'Elige al menos una persona' : (_elegidas.length == 1 ? 'Seguir con 1 persona' : 'Seguir con ${_elegidas.length} personas'),
            ),
          ),
        ),
      ),
    );
  }
}
