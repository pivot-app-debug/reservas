import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ajustes/componentes.dart' show SubAjustes, abrirFormulario;
import '../core/banner_ayuda.dart';
import '../core/tema.dart';
import '../reglamento/reglamento_datos.dart';
import '../sesion/sesion.dart';
import 'motor.dart';
import 'red_local.dart';
import 'statsbook.dart';
import 'sync.dart';
import '../core/vidrio.dart';
import '../core/hoja_vidrio.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../core/grupo_conectado.dart';

/// Marcador oficial (parte 5, Victor 2026-11-28; solo roller derby): pantalla
/// grande, mesa de control (relojes, tiempos muertos, puntos, lead), faltas y
/// caja de penalizaciones. Varias pantallas a la vez sobre el mismo registro.

const _codigosBase = ['B', 'A', 'L', 'H', 'F', 'E', 'C', 'D', 'M', 'P', 'X', 'N', 'I', 'G'];

class MarcadorScreen extends StatefulWidget {
  const MarcadorScreen({super.key, required this.sesion, required this.id});
  final Sesion sesion;
  final String id;

  @override
  State<MarcadorScreen> createState() => _MarcadorScreenState();
}

class _MarcadorScreenState extends State<MarcadorScreen> {
  late final SyncMarcador _s = SyncMarcador(widget.sesion, widget.id)..empezar();

  @override
  void initState() {
    super.initState();
    ReglamentoRepo.cargar(widget.sesion);
  }

  @override
  void dispose() {
    _s.dispose();
    super.dispose();
  }

  void _abrir(Widget w) => SubAjustes.abrir<void>(context, w);

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return ListenableBuilder(
      listenable: _s,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          flexibleSpace: const Vidrio(child: SizedBox.expand()),
          title: Text(_s.partido['nombre']?.toString() ?? 'Marcador', style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
        body: _s.partido.isEmpty
            ? (_s.conectado
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        const Text('Sin conexión. Reintentando…', textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        RedLocalMarcador(s: _s),
                      ],
                    ))
            : ListView(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
                children: [
                  const BannerAyuda(
                    clave: 'ayuda.marcador',
                    titulo: '¿Cómo se usa el marcador?',
                    texto: 'Cada oficial abre su pantalla en su teléfono o computadora; todo se sincroniza en segundos.',
                    pasos: [
                      (Symbols.tv_rounded, 'Pantalla: para proyectar en grande. Cualquiera de la liga la puede abrir.'),
                      (Symbols.timer_rounded, 'Mesa: relojes, jams, tiempos muertos, puntos y lead (SBO y Scorekeepers).'),
                      (Symbols.groups_2_rounded, 'Line-ups: jammer, pivot y blockers de cada jam; se cargan durante el line-up para el jam que viene.'),
                      (Symbols.front_hand_rounded, 'Faltas: el número de la persona y el código (Penalty Tracker).'),
                      (Symbols.event_seat_rounded, 'Caja: quién entra y sale de la caja de penalizaciones, con su tiempo.'),
                      (Symbols.undo_rounded, 'Si te equivocas, "Deshacer" anula tu última acción sin borrar nada.'),
                    ],
                  ),
                  _Reloj(
                    sync: _s,
                    builder: (_) => MiniMarcador(s: _s),
                  ),
                  const SizedBox(height: 16),
                  _rol(p, Symbols.tv_rounded, 'Pantalla', 'Para proyectar', () => _abrir(PantallaMarcador(sync: _s))),
                  if (_s.puedeAnotar) ...[
                    _rol(p, Symbols.timer_rounded, 'Mesa', 'Relojes, jams, tiempos muertos, puntos y lead', () => _abrir(MesaMarcador(sync: _s))),
                    _rol(p, Symbols.groups_2_rounded, 'Line-ups', 'Quién entra en cada jam (Line-up Tracker)', () => _abrir(LineupsMarcador(sync: _s))),
                    _rol(p, Symbols.front_hand_rounded, 'Faltas', 'Penalty Tracker', () => _abrir(FaltasMarcador(sync: _s))),
                    _rol(p, Symbols.event_seat_rounded, 'Caja', 'Penalty Box', () => _abrir(CajaMarcador(sync: _s))),
                    _rol(p, Symbols.groups_rounded, 'Equipos y rosters', 'Nombres y números de cada equipo', () => _abrir(RostersMarcador(sync: _s))),
                    _rol(p, Symbols.table_view_rounded, 'Statsbook', 'El Excel de WFTDA lleno con el partido', () => _abrir(StatsbookMarcador(sync: _s))),
                  ] else
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('Para anotar hay que ser Pivot, del equipo técnico u oficial de este encuentro.', style: TextStyle(color: p.textoSecundario)),
                    ),
                  const SizedBox(height: 16),
                  RedLocalMarcador(s: _s),
                ],
              ),
      ),
    );
  }

  Widget _rol(PivotPaleta p, IconData i, String t, String sub, VoidCallback f) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: ListTile(
      leading: CircleAvatar(
        backgroundColor: p.suave,
        child: Icon(i, color: p.sobreSuave),
      ),
      title: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(sub),
      trailing: const Icon(Symbols.chevron_right_rounded),
      onTap: f,
    ),
  );
}

/// Vuelve a dibujar cada 100 ms (relojes) y cuando llegan acciones.
class _Reloj extends StatefulWidget {
  const _Reloj({required this.sync, required this.builder});
  final SyncMarcador sync;
  final WidgetBuilder builder;

  @override
  State<_Reloj> createState() => _RelojState();
}

class _RelojState extends State<_Reloj> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.sync, builder: (c, _) => widget.builder(c));
}

String _faseTexto(EstadoMarcador e) => switch (e.fase) {
  Fase.antes => 'Antes del partido',
  Fase.jam => 'Jam ${e.jam}',
  Fase.lineup => 'Line-up',
  Fase.tiempoMuerto => switch (e.tiempoTipo) {
    'equipo' => 'Tiempo muerto de equipo',
    'revision' => 'Revisión oficial',
    _ => 'Tiempo oficial',
  },
  Fase.intermedio => 'Medio tiempo',
  Fase.fin => 'Final',
};

/// Reloj grande según la fase: jam, line-up, tiempo muerto o medio tiempo.
(String, String) _relojFase(EstadoMarcador e, DateTime ahora) => switch (e.fase) {
  Fase.jam => ('JAM', reloj(e.jamRestante(ahora), decimas: true)),
  Fase.lineup => ('LINE-UP', reloj(e.lineupTranscurrido(ahora))),
  Fase.tiempoMuerto => (
    e.tiempoTipo == 'equipo' ? 'TIEMPO' : 'OFICIAL',
    reloj(e.tiempoTipo == 'equipo' ? e.tiempoRestante(ahora) : e.tiempoTranscurrido(ahora)),
  ),
  Fase.intermedio => ('MEDIO TIEMPO', reloj(e.intermedioRestante(ahora))),
  _ => ('', ''),
};

class MiniMarcador extends StatelessWidget {
  const MiniMarcador({super.key, required this.s});
  final SyncMarcador s;

  @override
  Widget build(BuildContext context) {
    final e = s.estado;
    final ahora = s.ahora;
    final (etq, valor) = _relojFase(e, ahora);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(gradient: PivotPaleta.degradadoNoche, borderRadius: BorderRadius.circular(PivotRadios.grande)),
      child: Column(
        children: [
          Row(
            children: [
              for (final i in [0, 1]) ...[
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        s.nombreEquipo(i),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: PivotPaleta.marcadorEquipos[i], fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '${e.puntos[i]}',
                        style: const TextStyle(color: PivotPaleta.sobreNoche, fontSize: 40, fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                ),
                if (i == 0)
                  Column(
                    children: [
                      Text(e.periodo == 0 ? '' : 'P${e.periodo}', style: const TextStyle(color: PivotPaleta.sobreNocheSecundario)),
                      Text(
                        reloj(e.periodo == 0 ? s.config.periodo : e.periodoRestante(ahora)),
                        style: const TextStyle(
                          color: PivotPaleta.estrella,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            [_faseTexto(e), if (valor.isNotEmpty) '$etq $valor', if (!s.conectado) 'sin conexión', if (s.enCola > 0) '${s.enCola} por enviar'].join(' · '),
            style: const TextStyle(color: PivotPaleta.sobreNocheSecundario),
          ),
        ],
      ),
    );
  }
}

/// Pantalla grande para proyectar.
class PantallaMarcador extends StatelessWidget {
  const PantallaMarcador({super.key, required this.sync});
  final SyncMarcador sync;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: PivotPaleta.degradadoNoche),
        child: SafeArea(
          child: _Reloj(
            sync: sync,
            builder: (context) {
              final e = sync.estado;
              final ahora = sync.ahora;
              final (etq, valor) = _relojFase(e, ahora);
              final j = e.jamActual;
              return LayoutBuilder(
                builder: (context, c) {
                  final g = (c.maxWidth / 12).clamp(24.0, 120.0);
                  return Stack(
                    children: [
                      Positioned(
                        top: 4,
                        left: 4,
                        child: IconButton(
                          tooltip: 'Salir',
                          icon: const Icon(Symbols.close_rounded, color: PivotPaleta.sobreNocheSecundario),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                      Column(
                        children: [
                          SizedBox(height: g * 0.4),
                          Expanded(
                            child: Row(
                              children: [
                                for (final i in [0, 1]) ...[
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          sync.nombreEquipo(i).toUpperCase(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(color: PivotPaleta.marcadorEquipos[i], fontSize: g * 0.45, fontWeight: FontWeight.w900),
                                        ),
                                        FittedBox(
                                          child: Text(
                                            '${e.puntos[i]}',
                                            style: TextStyle(color: PivotPaleta.sobreNoche, fontSize: g * 2.6, fontWeight: FontWeight.w900, height: 1),
                                          ),
                                        ),
                                        Text(
                                          [if (j != null && e.fase == Fase.jam && j.lead == i) '★ LEAD', if (j != null) 'Jam: ${j.puntos[i]}'].join('   '),
                                          style: TextStyle(color: PivotPaleta.estrella, fontSize: g * 0.35, fontWeight: FontWeight.w800),
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            for (var k = 0; k < sync.config.tiemposPorEquipo; k++)
                                              Container(
                                                margin: const EdgeInsets.symmetric(horizontal: 4),
                                                width: g * 0.3,
                                                height: g * 0.3,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: k < e.tiemposQuedan(i) ? PivotPaleta.marcadorEquipos[i] : null,
                                                  border: Border.all(color: PivotPaleta.marcadorEquipos[i], width: 2),
                                                ),
                                              ),
                                            SizedBox(width: g * 0.2),
                                            Text(
                                              e.revisionesQuedan(i) > 0 ? 'OR' : '',
                                              style: TextStyle(color: PivotPaleta.marcadorEquipos[i], fontSize: g * 0.3, fontWeight: FontWeight.w900),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Wrap(
                                          spacing: 8,
                                          children: [
                                            for (final cj in e.caja.where((x) => x.equipo == i))
                                              Container(
                                                padding: EdgeInsets.symmetric(horizontal: g * 0.15, vertical: 2),
                                                decoration: BoxDecoration(
                                                  border: Border.all(color: PivotPaleta.marcadorAlerta),
                                                  borderRadius: BorderRadius.circular(PivotRadios.chip),
                                                ),
                                                child: Text(
                                                  '#${cj.numero} ${reloj(e.cajaRestante(cj, ahora))}',
                                                  style: TextStyle(color: PivotPaleta.marcadorAlerta, fontSize: g * 0.3, fontWeight: FontWeight.w800),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (i == 0)
                                    Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          e.periodo == 0 ? 'PERIODO' : 'PERIODO ${e.periodo}',
                                          style: TextStyle(color: PivotPaleta.sobreNocheSecundario, fontSize: g * 0.3, fontWeight: FontWeight.w700),
                                        ),
                                        Text(
                                          reloj(e.periodo == 0 ? sync.config.periodo : e.periodoRestante(ahora)),
                                          style: TextStyle(
                                            color: PivotPaleta.sobreNoche,
                                            fontSize: g * 1.1,
                                            fontWeight: FontWeight.w900,
                                            fontFeatures: const [FontFeature.tabularFigures()],
                                          ),
                                        ),
                                        SizedBox(height: g * 0.3),
                                        Text(
                                          etq,
                                          style: TextStyle(color: PivotPaleta.sobreNocheSecundario, fontSize: g * 0.3, fontWeight: FontWeight.w700),
                                        ),
                                        Text(
                                          valor,
                                          style: TextStyle(
                                            color: PivotPaleta.estrella,
                                            fontSize: g * 1.3,
                                            fontWeight: FontWeight.w900,
                                            fontFeatures: const [FontFeature.tabularFigures()],
                                          ),
                                        ),
                                        Text(
                                          e.fase == Fase.jam ? 'JAM ${e.jam}' : _faseTexto(e).toUpperCase(),
                                          style: TextStyle(color: PivotPaleta.sobreNocheSecundario, fontSize: g * 0.3, fontWeight: FontWeight.w700),
                                        ),
                                      ],
                                    ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Mesa de control (SBO y Scorekeepers).
class MesaMarcador extends StatefulWidget {
  const MesaMarcador({super.key, required this.sync});
  final SyncMarcador sync;

  @override
  State<MesaMarcador> createState() => _MesaMarcadorState();
}

class _MesaMarcadorState extends State<MesaMarcador> {
  SyncMarcador get s => widget.sync;
  bool _finEnviado = false;

  void _anotar(String tipo, [Map<String, dynamic> datos = const {}]) {
    HapticFeedback.lightImpact();
    s.anotar(tipo, datos);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: const Text('Mesa', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          ListenableBuilder(
            listenable: s,
            builder: (_, _) => TextButton.icon(
              onPressed: s.ultimaPropia == null ? null : () => s.deshacer(),
              icon: const Icon(Symbols.undo_rounded),
              label: const Text('Deshacer'),
            ),
          ),
        ],
      ),
      body: _Reloj(
        sync: s,
        builder: (context) {
          final e = s.estado;
          final ahora = s.ahora;
          // El jam llega a 2:00: la mesa lo termina sola.
          if (e.fase == Fase.jam && e.jamRestante(ahora) == Duration.zero) {
            if (!_finEnviado) {
              _finEnviado = true;
              WidgetsBinding.instance.addPostFrameCallback((_) => s.anotar('jam_fin', {'motivo': 'tiempo'}));
            }
          } else {
            _finEnviado = false;
          }
          final enJuego = e.fase == Fase.jam;
          return ListView(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
            children: [
              MiniMarcador(s: s),
              const SizedBox(height: 12),
              // Jam.
              SizedBox(
                height: 64,
                child: enJuego
                    ? FilledButton.icon(
                        onPressed: () => _anotar('jam_fin', {'motivo': 'llamado'}),
                        icon: const Icon(Symbols.stop_rounded, size: 30),
                        label: const Text('Terminar jam', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                      )
                    : FilledButton.icon(
                        onPressed: e.fase == Fase.fin ? null : () => _anotar('jam_inicio'),
                        icon: const Icon(Symbols.play_arrow_rounded, size: 30),
                        label: Text(
                          e.fase == Fase.antes || e.fase == Fase.intermedio ? 'Empezar periodo ${e.periodo + 1}' : 'Empezar jam ${e.jam + 1}',
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                        ),
                      ),
              ),
              const SizedBox(height: 10),
              // Tiempos muertos.
              if (e.fase == Fase.tiempoMuerto)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: () => _anotar('tiempo_fin'),
                  icon: const Icon(Symbols.play_circle_rounded),
                  label: const Text('Terminar tiempo muerto'),
                )
              else if (e.fase != Fase.fin && e.periodo > 0)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final i in [0, 1])
                      OutlinedButton(
                        onPressed: e.tiemposQuedan(i) > 0 ? () => _anotar('tiempo_muerto', {'tipo': 'equipo', 'equipo': i}) : null,
                        child: Text('Tiempo ${s.nombreEquipo(i)} (${e.tiemposQuedan(i)})'),
                      ),
                    for (final i in [0, 1])
                      OutlinedButton(
                        onPressed: e.revisionesQuedan(i) > 0 ? () => _anotar('tiempo_muerto', {'tipo': 'revision', 'equipo': i}) : null,
                        child: Text('Revisión ${s.nombreEquipo(i)}'),
                      ),
                    OutlinedButton(onPressed: () => _anotar('tiempo_muerto', {'tipo': 'oficial'}), child: const Text('Tiempo oficial')),
                  ],
                ),
              if (e.fase == Fase.tiempoMuerto && e.tiempoTipo == 'revision' && e.tiempoEquipo != null)
                TextButton(
                  onPressed: () => _anotar('revision_retenida', {'equipo': e.tiempoEquipo}),
                  child: const Text('La revisión fue a favor: el equipo la conserva'),
                ),
              const SizedBox(height: 16),
              // Puntos y lead por equipo.
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final i in [0, 1]) ...[if (i == 1) const SizedBox(width: 10), Expanded(child: _equipo(context, e, i, p))],
                ],
              ),
              const SizedBox(height: 18),
              Text('FIN DE PERIODO O PARTIDO', style: PivotEstilos.tituloSeccion(p)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: e.periodo == 0 || e.fase == Fase.fin
                        ? null
                        : () => _confirmar('¿Terminar el periodo ${e.periodo}?', () => _anotar('periodo_fin')),
                    child: const Text('Terminar periodo'),
                  ),
                  OutlinedButton(
                    onPressed: e.fase == Fase.fin ? null : () => _confirmar('¿Terminar el partido?', () => _anotar('partido_fin')),
                    child: const Text('Terminar partido'),
                  ),
                  OutlinedButton(onPressed: e.periodo == 0 ? null : () => _ajustarPeriodo(e), child: const Text('Ajustar reloj')),
                  OutlinedButton(
                    onPressed: e.fase != Fase.jam ? null : () => _anotar('jam_fin', {'motivo': 'lesion'}),
                    child: const Text('Terminar por lesión'),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _equipo(BuildContext context, EstadoMarcador e, int i, PivotPaleta p) {
    final j = e.jamActual;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.nombreEquipo(i),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          Text(
            '${e.puntos[i]}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900),
          ),
          Text(
            [
              'Este jam: ${j?.puntos[i] ?? 0}',
              if (j?.lineups[i]?.jammer != null) 'jammer #${j!.lineups[i]!.jammer}',
              if (j != null && j.pasadas[i].isNotEmpty) 'pasadas ${j.pasadas[i].join(' · ')}',
            ].join(' · '),
            textAlign: TextAlign.center,
            style: TextStyle(color: p.textoSecundario),
          ),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 1.4,
            children: [
              // Cada botón anota una pasada con esos puntos (Scorekeeper); −1 corrige.
              for (final d in [0, 1, 2, 3, 4, -1])
                FilledButton.tonal(
                  style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: j == null || (d < 0 && (j.puntos[i]) == 0)
                      ? null
                      : () => d < 0 ? _anotar('puntos', {'equipo': i, 'delta': -1}) : _anotar('pasada', {'equipo': i, 'puntos': d}),
                  child: Text(d > 0 ? '+$d' : (d == 0 ? '0' : '−1'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          FilterChip(
            label: const Text('Lead'),
            selected: j?.lead == i,
            onSelected: j == null || (j.lead != null && j.lead != i) ? null : (v) => _anotar('lead', {'equipo': i, if (!v) 'quitar': true}),
          ),
          FilterChip(
            label: const Text('Perdió el lead'),
            selected: j?.perdio[i] == true,
            onSelected: j == null ? null : (v) => _anotar('perdio_lead', {'equipo': i, if (!v) 'quitar': true}),
          ),
          FilterChip(
            label: const Text('Llamó el jam'),
            selected: j?.llamo == i,
            onSelected: j == null || e.fase != Fase.jam ? null : (_) => _anotar('llamo', {'equipo': i}),
          ),
          FilterChip(
            label: const Text('Pase de estrella'),
            selected: j?.estrella[i] == true,
            onSelected: j == null ? null : (v) => _anotar('pase_estrella', {'equipo': i, if (!v) 'quitar': true}),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmar(String t, VoidCallback f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sí')),
        ],
      ),
    );
    if (ok == true) f();
  }

  Future<void> _ajustarPeriodo(EstadoMarcador e) async {
    final r = e.periodoRestante(s.ahora);
    final m = TextEditingController(text: '${r.inMinutes}'), sg = TextEditingController(text: '${r.inSeconds % 60}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Reloj del periodo'),
        content: Row(
          children: [
            Expanded(
              child: TextField(
                controller: m,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Minutos'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: sg,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Segundos'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Ajustar')),
        ],
      ),
    );
    if (ok != true) return;
    final ms = ((int.tryParse(m.text) ?? 0) * 60 + (int.tryParse(sg.text) ?? 0)) * 1000;
    _anotar('ajuste_periodo', {'ms': ms});
  }
}

/// Selector de equipo arriba de Faltas y Caja.
class _SelectorEquipo extends StatelessWidget {
  const _SelectorEquipo({required this.s, required this.valor, required this.alCambiar});
  final SyncMarcador s;
  final int valor;
  final ValueChanged<int> alCambiar;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: GrupoConectado<int>(
      segments: [
        for (final i in [0, 1])
          ButtonSegment(
            value: i,
            label: Text(s.nombreEquipo(i), overflow: TextOverflow.ellipsis),
          ),
      ],
      selected: {valor},
      onSelectionChanged: (v) => alCambiar(v.first),
    ),
  );
}

List<String> _numeros(SyncMarcador s, int eq) {
  final l = [
    for (final r in s.roster(eq))
      if ('${r['numero']}'.isNotEmpty) '${r['numero']}',
  ];
  return l;
}

String _nombreDe(SyncMarcador s, int eq, String numero) => '${s.roster(eq).where((r) => '${r['numero']}' == numero).firstOrNull?['nombre'] ?? ''}';

/// Faltas (Penalty Tracker).
class FaltasMarcador extends StatefulWidget {
  const FaltasMarcador({super.key, required this.sync});
  final SyncMarcador sync;

  @override
  State<FaltasMarcador> createState() => _FaltasMarcadorState();
}

class _FaltasMarcadorState extends State<FaltasMarcador> {
  int _eq = 0;
  SyncMarcador get s => widget.sync;

  List<(String, String)> get _codigos {
    final r = ReglamentoRepo.datos.value;
    if (r == null || r.faltas.isEmpty) return [for (final c in _codigosBase) (c, c)];
    return [for (final f in r.faltas) (f.codigo, f.nombre.isEmpty ? f.codigo : f.nombre[0] + f.nombre.substring(1).toLowerCase())];
  }

  Future<void> _falta(String numero) async {
    final p = context.pivot;
    final codigo = await abrirHoja<String>(context, builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('#$numero ${_nombreDe(s, _eq, numero)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 5,
                shrinkWrap: true,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: [
                  for (final (cod, nombre) in _codigos)
                    Tooltip(
                      message: nombre,
                      child: FilledButton.tonal(
                        style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                        onPressed: () => Navigator.pop(c, cod),
                        child: Text(
                          cod,
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: p.sobreSuave),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (codigo == null) return;
    HapticFeedback.lightImpact();
    s.anotar('falta', {'equipo': _eq, 'numero': numero, 'codigo': codigo});
    final n = s.estado.faltasDe(_eq, numero).where((f) => f.codigo != '?').length;
    if (n >= s.config.faltasCese - 1 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(n >= s.config.faltasCese ? '#$numero llegó a ${s.config.faltasCese} faltas: queda fuera del partido.' : '#$numero tiene $n faltas.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: const Text('Faltas', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          ListenableBuilder(
            listenable: s,
            builder: (_, _) => TextButton.icon(
              onPressed: s.ultimaPropia == null ? null : () => s.deshacer(),
              icon: const Icon(Symbols.undo_rounded),
              label: const Text('Deshacer'),
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          final e = s.estado;
          final numeros = _numeros(s, _eq);
          return ListView(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
            children: [
              _SelectorEquipo(s: s, valor: _eq, alCambiar: (v) => setState(() => _eq = v)),
              const SizedBox(height: 6),
              Text('Toca el número y después el código.', style: TextStyle(color: p.textoSecundario)),
              const SizedBox(height: 10),
              if (numeros.isEmpty) Text('Este equipo no tiene roster: cárgalo en "Equipos y rosters".', style: TextStyle(color: p.textoSecundario)),
              for (final n in numeros)
                Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  color: e.fuera(_eq, n) ? p.suave : null,
                  child: ListTile(
                    onTap: () => _falta(n),
                    leading: CircleAvatar(
                      backgroundColor: p.marca,
                      child: Text(
                        n,
                        style: TextStyle(color: p.sobreMarca, fontWeight: FontWeight.w900),
                      ),
                    ),
                    title: Text(_nombreDe(s, _eq, n), style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                      e.faltasDe(_eq, n).isEmpty ? 'Sin faltas' : e.faltasDe(_eq, n).map((f) => '${f.codigo}${f.jam > 0 ? f.jam : ''}').join('  '),
                      style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.5),
                    ),
                    trailing: Text(
                      e.fuera(_eq, n) ? 'FUERA' : '${e.faltasDe(_eq, n).length}',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                        color: e.faltasDe(_eq, n).length >= s.config.faltasCese - 1 ? p.marcaTexto : p.texto,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Caja de penalizaciones (Penalty Box).
class CajaMarcador extends StatefulWidget {
  const CajaMarcador({super.key, required this.sync});
  final SyncMarcador sync;

  @override
  State<CajaMarcador> createState() => _CajaMarcadorState();
}

class _CajaMarcadorState extends State<CajaMarcador> {
  int _eq = 0;
  SyncMarcador get s => widget.sync;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: const Text('Caja', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          ListenableBuilder(
            listenable: s,
            builder: (_, _) => TextButton.icon(
              onPressed: s.ultimaPropia == null ? null : () => s.deshacer(),
              icon: const Icon(Symbols.undo_rounded),
              label: const Text('Deshacer'),
            ),
          ),
        ],
      ),
      body: _Reloj(
        sync: s,
        builder: (context) {
          final e = s.estado;
          final ahora = s.ahora;
          final sentados = e.caja.where((c) => c.equipo == _eq).toList();
          return ListView(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
            children: [
              _SelectorEquipo(s: s, valor: _eq, alCambiar: (v) => setState(() => _eq = v)),
              const SizedBox(height: 12),
              Text('EN LA CAJA', style: PivotEstilos.tituloSeccion(p)),
              if (sentados.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text('Nadie.', style: TextStyle(color: p.textoSecundario)),
                ),
              for (final c in sentados)
                Card(
                  margin: const EdgeInsets.only(top: 8),
                  color: e.cajaRestante(c, ahora) <= const Duration(seconds: 10) ? p.suave : null,
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: p.marca,
                      child: Text(
                        c.numero,
                        style: TextStyle(color: p.sobreMarca, fontWeight: FontWeight.w900),
                      ),
                    ),
                    title: Text(
                      reloj(e.cajaRestante(c, ahora)),
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, fontFeatures: [FontFeature.tabularFigures()]),
                    ),
                    subtitle: Text(
                      [
                        _nombreDe(s, _eq, c.numero),
                        c.faltas.map((f) => f.codigo).join(' '),
                        if (c.faltas.any((f) => f.codigo == '?')) 'falta por anotar en Faltas',
                        if (c.corriendoDesde == null) 'en pausa (sin jam)',
                      ].where((x) => x.isNotEmpty).join(' · '),
                    ),
                    trailing: FilledButton(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        s.anotar('caja_sale', {'equipo': _eq, 'numero': c.numero});
                      },
                      child: const Text('Salió'),
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              Text('SENTAR A…', style: PivotEstilos.tituloSeccion(p)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final n in _numeros(s, _eq))
                    ActionChip(
                      label: Text('#$n', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                      onPressed: sentados.any((c) => c.numero == n)
                          ? null
                          : () {
                              HapticFeedback.lightImpact();
                              s.anotar('caja_entra', {'equipo': _eq, 'numero': n});
                            },
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Nombres y rosters de los dos equipos.
class RostersMarcador extends StatefulWidget {
  const RostersMarcador({super.key, required this.sync});
  final SyncMarcador sync;

  @override
  State<RostersMarcador> createState() => _RostersMarcadorState();
}

class _RostersMarcadorState extends State<RostersMarcador> {
  late final List<TextEditingController> _nombres = [
    for (final i in [0, 1]) TextEditingController(text: widget.sync.nombreEquipo(i)),
  ];
  late final List<List<(TextEditingController, TextEditingController, String?)>> _rosters = [
    for (final i in [0, 1])
      [
        for (final r in widget.sync.roster(i))
          (TextEditingController(text: '${r['numero'] ?? ''}'), TextEditingController(text: '${r['nombre'] ?? ''}'), r['username'] as String?),
      ],
  ];
  bool _guardando = false;

  Future<void> _guardar() async {
    setState(() => _guardando = true);
    await widget.sync.guardarDatos({
      'equipos': [
        for (final i in [0, 1])
          {
            'nombre': _nombres[i].text.trim(),
            'roster': [
              for (final (n, nom, u) in _rosters[i])
                if (n.text.trim().isNotEmpty) {'numero': n.text.trim(), 'nombre': nom.text.trim(), 'username': u},
            ],
          },
      ],
    });
    if (mounted) {
      setState(() => _guardando = false);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: const Text('Equipos y rosters', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _guardando ? null : _guardar,
        icon: const Icon(Symbols.check_rounded),
        label: const Text('Guardar'),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 100 + MediaQuery.paddingOf(context).bottom),
        children: [
          for (final i in [0, 1]) ...[
            TextField(
              controller: _nombres[i],
              decoration: InputDecoration(labelText: i == 0 ? 'Equipo local' : 'Equipo visitante'),
            ),
            const SizedBox(height: 8),
            for (final (k, (n, nom, _)) in _rosters[i].indexed)
              Row(
                children: [
                  SizedBox(
                    width: 72,
                    child: TextField(
                      controller: n,
                      decoration: const InputDecoration(labelText: 'N.º'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: nom,
                      decoration: const InputDecoration(labelText: 'Nombre'),
                    ),
                  ),
                  IconButton(tooltip: 'Quitar', icon: const Icon(Symbols.close_rounded), onPressed: () => setState(() => _rosters[i].removeAt(k))),
                ],
              ),
            TextButton.icon(
              onPressed: _rosters[i].length >= 30 ? null : () => setState(() => _rosters[i].add((TextEditingController(), TextEditingController(), null))),
              icon: const Icon(Symbols.add_rounded),
              label: const Text('Agregar a alguien'),
            ),
            Divider(color: p.bordeSuave, height: 32),
          ],
        ],
      ),
    );
  }
}

/// Line-ups (Line-up Tracker): jammer, pivot y blockers de cada equipo.
class LineupsMarcador extends StatefulWidget {
  const LineupsMarcador({super.key, required this.sync});
  final SyncMarcador sync;

  @override
  State<LineupsMarcador> createState() => _LineupsMarcadorState();
}

class _LineupsMarcadorState extends State<LineupsMarcador> {
  int _eq = 0;
  String? _jammer, _pivot;
  final _blockers = <String>[];
  bool _sinPivot = false;
  String _cargadoPara = '';
  SyncMarcador get s => widget.sync;

  // Trae lo ya anotado cuando cambia el jam o el equipo.
  void _cargarDesde(EstadoMarcador e) {
    final clave = '$_eq:${e.periodo}:${e.jam}:${e.fase == Fase.jam}';
    if (clave == _cargadoPara) return;
    _cargadoPara = clave;
    final l = e.fase == Fase.jam ? e.jamActual?.lineups[_eq] : e.proximo[_eq];
    _jammer = l?.jammer;
    _pivot = l?.pivot;
    _blockers
      ..clear()
      ..addAll(l?.blockers ?? const []);
    _sinPivot = l?.sinPivot ?? false;
  }

  void _guardar() {
    HapticFeedback.lightImpact();
    s.anotar('lineup', {
      'equipo': _eq,
      'jammer': _jammer,
      'pivot': _sinPivot ? null : _pivot,
      'blockers': [..._blockers],
      'sinPivot': _sinPivot,
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Line-up anotado.')));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: const Text('Line-ups', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          ListenableBuilder(
            listenable: s,
            builder: (_, _) => TextButton.icon(
              onPressed: s.ultimaPropia == null ? null : () => s.deshacer(),
              icon: const Icon(Symbols.undo_rounded),
              label: const Text('Deshacer'),
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          final e = s.estado;
          _cargarDesde(e);
          final enCaja = {for (final c in e.caja.where((c) => c.equipo == _eq)) c.numero};
          final numeros = _numeros(s, _eq);
          final usados = {?_jammer, ?_pivot, ..._blockers};
          final maxBlockers = _sinPivot ? 4 : 3;
          Widget fila(String titulo, List<String> elegidos, void Function(String) tocar) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$titulo${elegidos.isEmpty ? '' : ': ${elegidos.map((n) => '#$n').join(' ')}'}', style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final n in numeros)
                      FilterChip(
                        label: Text('#$n${enCaja.contains(n) ? ' (caja)' : ''}'),
                        selected: elegidos.contains(n),
                        onSelected: e.fuera(_eq, n) || (usados.contains(n) && !elegidos.contains(n)) ? null : (_) => setState(() => tocar(n)),
                      ),
                  ],
                ),
              ],
            ),
          );
          final proximoJam = e.fase == Fase.antes || e.fase == Fase.intermedio ? 1 : e.jam + 1;
          return ListView(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 100 + MediaQuery.paddingOf(context).bottom),
            children: [
              _SelectorEquipo(s: s, valor: _eq, alCambiar: (v) => setState(() => _eq = v)),
              const SizedBox(height: 8),
              Text(
                e.fase == Fase.jam ? 'Jam ${e.jam} en curso: corrige si hace falta.' : 'Para el jam $proximoJam.',
                style: TextStyle(color: p.textoSecundario, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              if (numeros.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text('Este equipo no tiene roster: cárgalo en "Equipos y rosters".', style: TextStyle(color: p.textoSecundario)),
                ),
              fila('★ Jammer', [?_jammer], (n) => _jammer = _jammer == n ? null : n),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Sin pivot (4 blockers)'),
                value: _sinPivot,
                onChanged: (v) => setState(() {
                  _sinPivot = v;
                  if (v) _pivot = null;
                  while (_blockers.length > (v ? 4 : 3)) {
                    _blockers.removeLast();
                  }
                }),
              ),
              if (!_sinPivot) fila('Pivot', [?_pivot], (n) => _pivot = _pivot == n ? null : n),
              fila('Blockers', _blockers, (n) {
                if (_blockers.contains(n)) {
                  _blockers.remove(n);
                } else if (_blockers.length < maxBlockers) {
                  _blockers.add(n);
                }
              }),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: _jammer == null && _blockers.isEmpty ? null : _guardar,
                icon: const Icon(Symbols.check_rounded),
                label: const Text('Anotar line-up'),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Sin internet en el lugar: un teléfono hace de anfitrión en el Wi-Fi y los
/// demás se conectan a él. Al volver internet, el anfitrión sube todo.
class RedLocalMarcador extends StatelessWidget {
  const RedLocalMarcador({super.key, required this.s});
  final SyncMarcador s;

  Future<void> _conectar(BuildContext context) async {
    final ip = TextEditingController(text: s.hostLocal ?? ''), codigo = TextEditingController(text: s.codigoLocal ?? '');
    final ok = await abrirFormulario<bool>(
      context,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(c).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Conectarme al anfitrión', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('Escribe la dirección y el código que aparecen en el teléfono anfitrión. Tienen que estar en el mismo Wi-Fi.'),
            const SizedBox(height: 12),
            TextField(
              controller: ip,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Dirección (por ejemplo 192.168.1.20:8787)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: codigo,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Código'),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Conectarme')),
          ],
        ),
      ),
    );
    if (ok == true && ip.text.trim().isNotEmpty) await s.conectarA(ip.text, codigo.text);
  }

  Future<void> _serAnfitrion(BuildContext context) async {
    final error = await s.serAnfitrion();
    if (error != null && context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final a = s.anfitrion;
        final hijos = <Widget>[
          Row(
            children: [
              Icon(Symbols.wifi_tethering_rounded, color: p.sobreSuave),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Sin internet en el lugar', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ];
        if (!redLocalDisponible) {
          hijos.add(
            Text('La red local funciona en la app de Android. Desde la web, el marcador necesita internet.', style: TextStyle(color: p.textoSecundario)),
          );
        } else if (a != null) {
          hijos.addAll([
            const Text('Este teléfono es el anfitrión. En los demás, toca "Conectarme al anfitrión" y escribe:'),
            const SizedBox(height: 8),
            SelectableText(
              'Dirección: ${a.ip ?? '¿sin Wi-Fi?'}:${a.puerto}\nCódigo: ${a.codigo}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              a.nubeConectada
                  ? 'Con internet: todo está subido a Pivot.'
                  : 'Sin internet: ${a.sinSubir} acciones esperan para subir a Pivot. Deja esta pantalla abierta y el teléfono con la pantalla encendida.',
              style: TextStyle(color: p.textoSecundario),
            ),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: s.usarInternet, child: const Text('Dejar de ser anfitrión')),
          ]);
        } else if (s.modo == 'cliente') {
          hijos.addAll([
            Text(
              s.errorLocal ?? (s.conectado ? 'Conectado al anfitrión ${s.hostLocal}.' : 'No llegamos al anfitrión ${s.hostLocal}. ¿Están en el mismo Wi-Fi?'),
              style: TextStyle(color: s.errorLocal != null || !s.conectado ? PivotPaleta.marcadorAlerta : p.textoSecundario),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(onPressed: () => _conectar(context), child: const Text('Cambiar de anfitrión')),
                OutlinedButton(onPressed: () => _serAnfitrion(context), child: const Text('Ser el anfitrión')),
                OutlinedButton(onPressed: s.usarInternet, child: const Text('Volver a internet')),
              ],
            ),
          ]);
        } else {
          hijos.addAll([
            Text(
              'Si no hay internet, un teléfono con la app hace de anfitrión en el Wi-Fi del lugar (puede ser el punto de acceso de un teléfono) y los demás se conectan a él. Cuando vuelve internet, el anfitrión sube todo a Pivot. Si el anfitrión se queda sin batería, otro toma su lugar sin perder nada.',
              style: TextStyle(color: p.textoSecundario),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonal(onPressed: () => _serAnfitrion(context), child: const Text('Ser el anfitrión')),
                OutlinedButton(onPressed: () => _conectar(context), child: const Text('Conectarme al anfitrión')),
              ],
            ),
          ]);
        }
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: hijos),
          ),
        );
      },
    );
  }
}

/// Statsbook de WFTDA (etapa 4): la liga sube una vez la plantilla en blanco
/// (como en CRG) y Pivot la llena con lo anotado en el marcador.
class StatsbookMarcador extends StatefulWidget {
  const StatsbookMarcador({super.key, required this.sync});
  final SyncMarcador sync;

  @override
  State<StatsbookMarcador> createState() => _StatsbookMarcadorState();
}

class _StatsbookMarcadorState extends State<StatsbookMarcador> {
  static const _clave = 'marcador.statsbook.plantilla', _claveNombre = 'marcador.statsbook.nombre';
  Uint8List? _plantilla;
  String _nombre = '';
  bool _cargando = true, _armando = false;

  @override
  void initState() {
    super.initState();
    _leer();
  }

  Future<void> _leer() async {
    try {
      final pr = await SharedPreferences.getInstance();
      final t = pr.getString(_clave);
      _plantilla = t == null ? null : base64Decode(t);
      _nombre = pr.getString(_claveNombre) ?? '';
    } catch (_) {}
    if (mounted) setState(() => _cargando = false);
  }

  void _avisar(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _subir() async {
    final l = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['xlsx']);
    if (l.isEmpty) return;
    final bytes = await l.first.readAsBytes();
    final error = Statsbook.revisar(bytes);
    if (error != null) return _avisar(error);
    final pr = await SharedPreferences.getInstance();
    await pr.setString(_clave, base64Encode(bytes));
    await pr.setString(_claveNombre, l.first.name);
    if (!mounted) return;
    setState(() {
      _plantilla = bytes;
      _nombre = l.first.name;
    });
    _avisar('Plantilla guardada en este dispositivo.');
  }

  Future<void> _armar() async {
    final s = widget.sync;
    setState(() => _armando = true);
    try {
      final equipos = [
        for (final e in (s.partido['equipos'] as List? ?? const []))
          if (e is Map) e.cast<String, dynamic>(),
      ];
      final bytes = Statsbook.llenar(
        _plantilla!,
        s.estado,
        equipos,
        torneo: '${s.partido['encuentro'] ?? s.partido['nombre'] ?? ''}',
        lugar: '${s.partido['lugar'] ?? ''}',
      );
      final nombre = 'statsbook-${'${s.partido['nombre'] ?? 'partido'}'.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}.xlsx';
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', name: nombre)],
          fileNameOverrides: [nombre],
          subject: 'Statsbook: ${s.partido['nombre'] ?? 'partido'}',
        ),
      );
    } catch (e) {
      _avisar(e is StateError ? e.message : 'No se pudo armar el statsbook: $e');
    } finally {
      if (mounted) setState(() => _armando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: const Text('Statsbook', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
              children: [
                const BannerAyuda(
                  clave: 'ayuda.statsbook',
                  titulo: '¿Cómo se arma el statsbook?',
                  texto: 'Pivot llena el Excel oficial de WFTDA con lo que se anotó en el marcador, igual que el marcador de CRG.',
                  pasos: [
                    (Symbols.download_rounded, 'Descarga el statsbook en blanco desde resources.wftda.org/stats (carta o A4, sin abrirlo en Google Sheets).'),
                    (Symbols.upload_file_rounded, 'Súbelo aquí una sola vez: queda guardado en este dispositivo para todos los partidos.'),
                    (Symbols.table_view_rounded, 'Al terminar el partido, toca "Armar el statsbook" y envíalo a los equipos o guárdalo.'),
                    (Symbols.fact_check_rounded, 'Revísalo en Excel antes de mandarlo a WFTDA: completa oficiales, firmas y lo que el marcador no anota.'),
                  ],
                ),
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    leading: Icon(_plantilla == null ? Symbols.upload_file_rounded : Symbols.check_circle_rounded, color: p.sobreSuave),
                    title: Text(_plantilla == null ? 'Sube la plantilla en blanco' : 'Plantilla lista'),
                    subtitle: Text(_plantilla == null ? 'El statsbook de WFTDA, en .xlsx' : (_nombre.isEmpty ? 'Guardada en este dispositivo' : _nombre)),
                    trailing: TextButton(onPressed: _subir, child: Text(_plantilla == null ? 'Subir' : 'Cambiar')),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: _plantilla == null || _armando ? null : _armar,
                  icon: _armando
                      ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Symbols.table_view_rounded),
                  label: const Text('Armar el statsbook'),
                ),
                const SizedBox(height: 16),
                Text(
                  'Se llenan: equipos y rosters (IGRF), faltas con su jam (y FO a la séptima), puntos por pasada, lead, perdió el lead, llamó, lesión y pase de estrella (Score), line-ups con entradas a la caja (Lineups) y duración de cada jam con tiempos muertos y revisiones (Game Clock). '
                  'Los nombres de oficiales, el lugar y las firmas se completan en Excel.',
                  style: TextStyle(color: p.textoSecundario),
                ),
              ],
            ),
    );
  }
}
