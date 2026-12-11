import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../ajustes/componentes.dart' show SubAjustes;
import '../core/campo_busqueda.dart';
import '../core/fechas.dart';
import '../core/movimiento.dart';
import '../core/tema.dart';
import '../core/vidrio.dart';
import '../equipo/equipo_repo.dart';
import '../sesion/sesion.dart';
import 'reglamento_datos.dart';
import 'reglamento_progreso.dart';
import 'reglamento_texto.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Reglamento de roller derby en Progreso (Victor, 2026-11-28): buscador,
/// accesos rápidos, las partes del documento, glosario, faltas con su señal,
/// libro de casos y un modo para ponerse a prueba. Solo en ligas de roller
/// derby. El texto del documento queda tal como lo escribió Victor.

/// Abre un enlace interno del reglamento.
void abrirEnlaceReglamento(BuildContext context, Sesion s, String enlace) {
  final r = ReglamentoRepo.datos.value;
  if (r == null) return;
  if (enlace.startsWith('pivot:s/')) {
    final id = enlace.substring(8);
    if (r.secciones.containsKey(id)) SubAjustes.abrir(context, SeccionReglamentoScreen(sesion: s, id: id));
  } else if (enlace.startsWith('pivot:p/')) {
    final p = r.parte(enlace.substring(8));
    if (p != null) abrirParte(context, s, p);
  }
}

void abrirParte(BuildContext context, Sesion s, ParteReglamento p) {
  final pantalla = switch (p.id) {
    'glosario' => GlosarioScreen(sesion: s),
    'casos' => CasosIndiceScreen(sesion: s),
    _ => ParteReglamentoScreen(sesion: s, parte: p),
  };
  SubAjustes.abrir(context, pantalla);
}

const _iconos = <String, IconData>{
  'reglas': Symbols.menu_book_rounded,
  'casos': Symbols.lightbulb_rounded,
  'senales': Symbols.front_hand_rounded,
  'procedimientos': Symbols.rule_rounded,
  'riesgos': Symbols.health_and_safety_rounded,
  'nso': Symbols.school_rounded,
  'glosario': Symbols.sort_by_alpha_rounded,
};

const _orden = ['reglas', 'casos', 'senales', 'glosario', 'procedimientos', 'nso', 'riesgos'];

String _nombreParte(ParteReglamento p) => switch (p.id) {
  'senales' => 'Faltas, señales y códigos',
  _ => p.titulo,
};

String? _paraQuien(String parte) => switch (parte) {
  'senales' || 'procedimientos' => 'Para oficiales',
  'nso' => 'Para NSO',
  'riesgos' => 'Para organizar',
  _ => null,
};

/// Roles de la ficha de quien está mirando. Null mientras Equipo carga, para
/// no mostrar ni guardar una barra general por error (Victor, 2026-12-09).
List<String>? rolesDeLaPersona(Sesion s) {
  final equipo = EquipoRepo.de(s);
  if (equipo.personas == null) return null;
  return equipo.persona(s.nombre ?? '')?.roles ?? const [];
}

/// Espera a que Equipo tenga la ficha y devuelve los planes de sus roles.
/// Lo usan marcar leído y contestar una prueba, que pueden correr antes de
/// que termine la carga (Victor, 2026-12-09).
Future<List<PlanRol>> planesDeLaPersona(Sesion s, Reglamento r) async {
  final equipo = EquipoRepo.de(s);
  if (equipo.personas == null) {
    unawaited(equipo.cargar());
    for (var i = 0; i < 25 && equipo.personas == null && equipo.cargando; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }
  }
  return planesPara(r, equipo.persona(s.nombre ?? '')?.roles ?? const []);
}

/// «Jammer», «Jammer y Pivot», «Jammer, Pivot y Coach» (Victor, 2026-12-09).
String _nombres(List<String> nombres) {
  if (nombres.length <= 1) return nombres.join();
  return '${nombres.sublist(0, nombres.length - 1).join(', ')} y ${nombres.last}';
}

/// Aviso de una barra recién completada, con el atajo al repaso
/// (Victor, 2026-12-09).
void avisarCompletado(BuildContext context, Sesion sesion, List<String> nuevos, List<PlanRol> planes) {
  if (nuevos.isEmpty) return;
  final plan = planes.where((p) => nuevos.contains(p.nombre)).firstOrNull;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(nuevos.length == 1 ? '¡Completaste ${nuevos.single}!' : '¡Completaste ${_nombres(nuevos)}!'),
      action: plan == null
          ? null
          : SnackBarAction(
              label: 'Repaso',
              onPressed: () => SubAjustes.abrir(context, AprenderReglamentoScreen(sesion: sesion, rol: plan, repaso: true)),
            ),
      duration: const Duration(seconds: 6),
    ),
  );
}

/// Tarjeta llamativa en Progreso.
class TarjetaReglamento extends StatelessWidget {
  const TarjetaReglamento({super.key, required this.sesion});
  final Sesion sesion;

  @override
  Widget build(BuildContext context) {
    ReglamentoRepo.cargar(sesion);
    const blanco = PivotPaleta.sobreSeccion;
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: const BoxDecoration(gradient: PivotPaleta.degradadoNoche),
          child: InkWell(
            onTap: () => SubAjustes.abrir(context, ReglamentoScreen(sesion: sesion)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(color: PivotPaleta.sobreNoche.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(16)),
                    child: const Icon(Symbols.menu_book_rounded, color: PivotPaleta.estrella, size: 28),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Reglamento',
                          style: TextStyle(color: blanco, fontSize: 18, fontWeight: FontWeight.w800),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Reglas, faltas y señales, libro de casos y glosario. Busca una duda o ponte a prueba.',
                          style: TextStyle(color: PivotPaleta.sobreNocheSecundario, fontSize: 13.5, height: 1.3),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Symbols.chevron_right_rounded, color: PivotPaleta.sobreNoche),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Envoltorio: espera los datos y muestra un cargando sencillo.
class _ConDatos extends StatelessWidget {
  const _ConDatos({required this.builder});
  final Widget Function(BuildContext, Reglamento) builder;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Reglamento?>(
      valueListenable: ReglamentoRepo.datos,
      builder: (context, r, _) => AnimatedSwitcher(
        duration: Movimiento.medio,
        child: r == null ? const Center(child: CircularProgressIndicator()) : KeyedSubtree(key: ValueKey(r.version), child: builder(context, r)),
      ),
    );
  }
}

class ReglamentoScreen extends StatefulWidget {
  const ReglamentoScreen({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<ReglamentoScreen> createState() => _ReglamentoScreenState();
}

class _ReglamentoScreenState extends State<ReglamentoScreen> {
  final _buscar = TextEditingController();
  Timer? _espera;
  String _consulta = '';

  @override
  void initState() {
    super.initState();
    final s = widget.sesion;
    ReglamentoRepo.cargar(s);
    ReglamentoRepo.cargarLocal();
    // Avance por persona y los roles de su ficha (Victor, 2026-12-09).
    ReglamentoProgresoServicio.instancia.cargar(s.nombre ?? '');
    unawaited(EquipoRepo.de(s).cargar());
  }

  @override
  void dispose() {
    _espera?.cancel();
    _buscar.dispose();
    super.dispose();
  }

  void _alEscribir(String v) {
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 220), () {
      if (mounted) setState(() => _consulta = v.trim());
    });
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
        titleSpacing: 16,
        // El buscador reemplaza al título «Reglamento» (Victor, 2026-12-10).
        title: CampoBusquedaBarra(
          controller: _buscar,
          hint: 'Buscar en el reglamento',
          autofocus: false,
          onChanged: _alEscribir,
          onLimpiar: () => setState(() => _consulta = ''),
        ),
      ),
      body: _ConDatos(
        builder: (context, r) => ListView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
          children: [
            AnimatedSwitcher(
              duration: Movimiento.medio,
              child: _consulta.isEmpty
                  ? KeyedSubtree(key: const ValueKey('inicio'), child: _inicio(context, r, p))
                  : KeyedSubtree(
                      key: ValueKey('b$_consulta'),
                      child: ResultadosReglamento(sesion: widget.sesion, consulta: _consulta),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _inicio(BuildContext context, Reglamento r, PivotPaleta p) {
    final s = widget.sesion;
    final rapidos = <(String, IconData, VoidCallback)>[
      if (r.secciones.containsKey('reglas:resumen'))
        ('Lo esencial', Symbols.bolt_rounded, () => SubAjustes.abrir(context, SeccionReglamentoScreen(sesion: s, id: 'reglas:resumen'))),
      ('Faltas y señales', Symbols.front_hand_rounded, () => SubAjustes.abrir(context, FaltasScreen(sesion: s))),
      for (final (num, nombre, icono) in const [
        ('2.2.2', 'Jammer líder', Symbols.star_rounded),
        ('2.3', 'El pack', Symbols.groups_rounded),
        ('3', 'Puntuación', Symbols.scoreboard_rounded),
        ('1.1', 'Tiempos', Symbols.timer_rounded),
      ])
        if (r.secciones.containsKey('reglas:$num')) (nombre, icono, () => SubAjustes.abrir(context, SeccionReglamentoScreen(sesion: s, id: 'reglas:$num'))),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // «Sabes X %» arriba, en una sola card que abre el detalle por parte
        // (Victor, 2026-12-10).
        _ConAvance(
          sesion: s,
          reglamento: r,
          builder: (context, _, progresos) => _TarjetaAvance(sesion: s, reglamento: r, progresos: progresos),
        ),
        ValueListenableBuilder<String?>(
          valueListenable: ReglamentoRepo.avisoWftda,
          builder: (context, fecha, _) => AnimatedSize(
            duration: Movimiento.medio,
            child: fecha == null ? const SizedBox(width: double.infinity) : _avisoWftda(context, fecha, p),
          ),
        ),
        ValueListenableBuilder<List<VersionWftda>>(
          valueListenable: ReglamentoRepo.cambios,
          builder: (context, versiones, _) => versiones.isEmpty ? const SizedBox.shrink() : _tarjetaCambios(context, versiones.first, p),
        ),
        ValueListenableBuilder<String?>(
          valueListenable: ReglamentoRepo.ultima,
          builder: (context, id, _) {
            final sec = id == null ? null : r.secciones[id];
            if (sec == null) return const SizedBox.shrink();
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: Icon(Symbols.bookmark_rounded, color: p.marcaTexto),
                title: const Text('Seguir leyendo', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(sec.completo, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: const Icon(Symbols.chevron_right_rounded),
                onTap: () => SubAjustes.abrir(context, SeccionReglamentoScreen(sesion: s, id: sec.id)),
              ),
            );
          },
        ),
        // En una fila que se desliza (Victor, 2026-12-07): no ocupa alto.
        // Bordes difuminados: los botones se desvanecen en vez de cortarse (Victor, 2026-12-07).
        SizedBox(
          height: 48,
          child: BordesDifuminados(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: rapidos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, k) {
                final (t, i, f) = rapidos[k];
                return Center(
                  child: ActionChip(
                    avatar: Icon(i, size: 18, color: p.marcaTexto),
                    label: Text(t),
                    onPressed: f,
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 14),
        _tarjetaAprender(context, r),
        // El modo de práctica, debajo de «Ponte a prueba»: una card corta con
        // su interruptor (Victor, 2026-12-10).
        _ConAvance(
          sesion: s,
          reglamento: r,
          builder: (context, avance, _) => _TarjetaModo(sesion: s, avance: avance),
        ),
        // El recordatorio del día y los logros siguen existiendo, ahora
        // debajo de todo lo anterior (Victor, 2026-12-10).
        _ConAvance(
          sesion: s,
          reglamento: r,
          builder: (context, avance, progresos) => _Recordatorio(sesion: s, reglamento: r, avance: avance, progresos: progresos),
        ),
        _ConAvance(
          sesion: s,
          reglamento: r,
          builder: (context, _, progresos) => _Logros(sesion: s, progresos: progresos),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text('TODO EL REGLAMENTO', style: PivotEstilos.tituloSeccion(p)),
        ),
        for (final id in _orden)
          if (r.parte(id) case final parte?) _tarjetaParte(context, r, parte, p),
        ValueListenableBuilder<List<String>>(
          valueListenable: ReglamentoRepo.favoritos,
          builder: (context, favs, _) {
            final lista = [for (final id in favs) ?r.secciones[id]];
            if (lista.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
                  child: Text('GUARDADAS', style: PivotEstilos.tituloSeccion(p)),
                ),
                Card(
                  child: Column(
                    children: [
                      for (final sec in lista)
                        ListTile(
                          leading: Icon(Symbols.bookmark_rounded, color: p.marcaTexto),
                          title: Text(sec.completo),
                          subtitle: Text(_nombreParte(r.parte(sec.parte)!)),
                          onTap: () => SubAjustes.abrir(context, SeccionReglamentoScreen(sesion: s, id: sec.id)),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        for (final c in r.creditos)
          Text(
            c,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: p.textoSecundario),
          ),
      ],
    );
  }

  Widget _tarjetaCambios(BuildContext context, VersionWftda v, PivotPaleta p) {
    final reglas = v.cambios.where((c) => c.esRegla).length;
    final casos = v.cambios.where((c) => c.esCaso).length;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: p.suave,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        side: BorderSide(color: p.marca, width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        onTap: () => SubAjustes.abrir(context, CambiosReglamentoScreen(sesion: widget.sesion, version: v)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Symbols.new_releases_rounded, color: p.marcaTexto, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Qué cambió en el reglamento',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: p.sobreSuave),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        'WFTDA publicó la ${v.nombre} el ${Fechas.corta(v.fecha)}',
                        if (reglas > 0) '$reglas ${reglas == 1 ? 'regla' : 'reglas'}',
                        if (casos > 0) '$casos ${casos == 1 ? 'escenario' : 'escenarios'}',
                      ].join(' · '),
                      style: TextStyle(color: p.sobreSuave, fontSize: 13.5),
                    ),
                  ],
                ),
              ),
              Icon(Symbols.chevron_right_rounded, color: p.sobreSuave),
            ],
          ),
        ),
      ),
    );
  }

  Widget _avisoWftda(BuildContext context, String fecha, PivotPaleta p) {
    final s = widget.sesion;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: p.suave,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'WFTDA actualizó las reglas',
              style: TextStyle(fontWeight: FontWeight.w800, color: p.sobreSuave, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              'Pivot notó un cambio en los PDF oficiales el $fecha. Revisa qué cambió y actualiza tu documento; la app lo toma sola al día siguiente.',
              style: TextStyle(color: p.sobreSuave),
            ),
            Wrap(
              alignment: WrapAlignment.end,
              children: [
                TextButton(onPressed: () => ReglamentoRepo.marcarVisto(s), child: const Text('Ya lo revisé')),
                // Antes no mostraba nada mientras leía o si fallaba (Victor, 2026-12-05).
                TextButton(
                  onPressed: () async {
                    final m = ScaffoldMessenger.of(context);
                    m.showSnackBar(const SnackBar(content: Text('Leyendo el documento del reglamento…'), duration: Duration(seconds: 30)));
                    String txt;
                    try {
                      txt = await ReglamentoRepo.actualizarAhora(s);
                    } catch (_) {
                      txt = 'No se pudo leer el documento. Revisa tu conexión e inténtalo de nuevo.';
                    }
                    m
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(content: Text(txt)));
                  },
                  child: const Text('Actualizar desde el documento'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _tarjetaAprender(BuildContext context, Reglamento r) {
    const blanco = PivotPaleta.sobreSeccion;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(gradient: PivotPaleta.degradadoMarca),
        child: InkWell(
          onTap: () => SubAjustes.abrir(context, AprenderReglamentoScreen(sesion: widget.sesion)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(Symbols.quiz_rounded, color: blanco, size: 30),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Ponte a prueba',
                        style: TextStyle(color: blanco, fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                      Text(
                        '${r.casos.length} escenarios reales del libro de casos: ¿hay falta o no? Cada acierto suma a tu barra.',
                        style: TextStyle(color: blanco.withValues(alpha: 0.88), fontSize: 13.5),
                      ),
                    ],
                  ),
                ),
                const Icon(Symbols.chevron_right_rounded, color: blanco),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tarjetaParte(BuildContext context, Reglamento r, ParteReglamento parte, PivotPaleta p) {
    final detalle = switch (parte.id) {
      'casos' => '${r.casos.length} escenarios con su explicación',
      'glosario' => '${r.glosario.length} términos, en español y en inglés',
      'senales' => '${r.faltas.length} faltas con su código y su señal',
      _ => '${r.seccionesDe(parte.id).where((x) => x.nivel <= 2).length} secciones',
    };
    final quien = _paraQuien(parte.id);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
        leading: CircleAvatar(
          backgroundColor: p.suave,
          child: Icon(_iconos[parte.id] ?? Symbols.article_rounded, color: p.marcaTexto),
        ),
        title: Text(_nombreParte(parte), style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(detalle),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (quien != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(99)),
                child: Text(
                  quien,
                  style: TextStyle(fontSize: 11.5, color: p.sobreSuave, fontWeight: FontWeight.w600),
                ),
              ),
            const Icon(Symbols.chevron_right_rounded),
          ],
        ),
        onTap: () => abrirParte(context, widget.sesion, parte),
      ),
    );
  }
}

/// Envuelve lo que depende del avance guardado y de los roles de la ficha.
/// Mientras falte alguno no dibuja nada, para no mostrar un 0 que no es real
/// (Victor, 2026-12-10).
class _ConAvance extends StatelessWidget {
  const _ConAvance({required this.sesion, required this.reglamento, required this.builder});
  final Sesion sesion;
  final Reglamento reglamento;
  final Widget Function(BuildContext, AvanceReglamento, List<ProgresoRol>) builder;

  @override
  Widget build(BuildContext context) {
    final servicio = ReglamentoProgresoServicio.instancia;
    final equipo = EquipoRepo.de(sesion);
    return AnimatedSize(
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      alignment: Alignment.topCenter,
      child: ListenableBuilder(
        listenable: Listenable.merge([equipo, servicio]),
        builder: (context, _) {
          final avance = servicio.avance;
          final roles = rolesDeLaPersona(sesion);
          if (avance == null || (roles == null && equipo.cargando)) return const SizedBox(width: double.infinity);
          final planes = planesPara(reglamento, roles ?? const []);
          final progresos = [for (final plan in planes) CalculoReglamento.calcular(plan, avance.roles[plan.clave])];
          if (progresos.isEmpty) return const SizedBox(width: double.infinity);
          return builder(context, avance, progresos);
        },
      ),
    );
  }
}

/// Card muy resumida con cuánto sabe del reglamento; el detalle de cada parte
/// está en su subsección (Victor, 2026-12-10).
class _TarjetaAvance extends StatelessWidget {
  const _TarjetaAvance({required this.sesion, required this.reglamento, required this.progresos});
  final Sesion sesion;
  final Reglamento reglamento;
  final List<ProgresoRol> progresos;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => SubAjustes.abrir(context, AvanceReglamentoScreen(sesion: sesion, reglamento: reglamento)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(end: porcentajeTotal(progresos).toDouble()),
                duration: Movimiento.medio,
                curve: Movimiento.curva,
                builder: (_, v, _) =>
                    Text('Sabes el ${v.round()} % del reglamento', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.2)),
              ),
              const SizedBox(height: 2),
              Text('Lo leído y lo acertado en Ponte a prueba.', style: TextStyle(fontSize: 13.5, color: p.textoSecundario)),
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(
                    'Ver el detalle',
                    style: TextStyle(fontWeight: FontWeight.w700, color: p.marcaTexto),
                  ),
                  Icon(Symbols.chevron_right_rounded, color: p.marcaTexto),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Card del modo de práctica, debajo de «Ponte a prueba»: el interruptor y una
/// línea con lo que hace (Victor, 2026-12-10).
class _TarjetaModo extends StatelessWidget {
  const _TarjetaModo({required this.sesion, required this.avance});
  final Sesion sesion;
  final AvanceReglamento avance;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: SwitchListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
        title: const Text('Modo de práctica', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text('Recuerda tus lecturas y pruebas, y cuándo toca repasar.', style: TextStyle(fontSize: 13, height: 1.3, color: p.textoSecundario)),
        ),
        value: avance.modo,
        onChanged: (v) => _cambiar(context, v),
      ),
    );
  }

  Future<void> _cambiar(BuildContext context, bool activo) async {
    final m = ScaffoldMessenger.of(context);
    await ReglamentoProgresoServicio.instancia.alternarModo(sesion.nombre ?? '', activo: activo);
    m.showSnackBar(SnackBar(content: Text(activo ? 'Modo activado: aquí mismo te recordamos qué te toca.' : 'Modo desactivado: tu avance sigue guardado.')));
  }
}

/// «Tu recordatorio de hoy»: el paso que toca leer o probar. Solo aparece con
/// el modo activo (Victor, 2026-12-09) y ahora va debajo de su card
/// (Victor, 2026-12-10).
class _Recordatorio extends StatelessWidget {
  const _Recordatorio({required this.sesion, required this.reglamento, required this.avance, required this.progresos});
  final Sesion sesion;
  final Reglamento reglamento;
  final AvanceReglamento avance;
  final List<ProgresoRol> progresos;

  @override
  Widget build(BuildContext context) {
    if (!avance.modo) return const SizedBox.shrink();
    final paso = siguientePaso(progresos);
    if (paso == null) return const SizedBox.shrink();
    final p = context.pivot;
    final texto = _textoPaso(paso, Fechas.hoy());
    final accion = _accion(context, paso);
    return Card(
      margin: const EdgeInsets.only(top: 12),
      color: p.suave,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        side: BorderSide(color: p.marca, width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        onTap: accion,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 10, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Symbols.notifications_active_rounded, color: p.marcaTexto, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tu recordatorio de hoy',
                      style: TextStyle(fontWeight: FontWeight.w800, color: p.sobreSuave, fontSize: 15.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(texto, style: TextStyle(color: p.sobreSuave, height: 1.35)),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: accion,
                  iconAlignment: IconAlignment.end,
                  icon: Icon(switch (paso.tipo) {
                    PasoSiguienteTipo.leer => Symbols.menu_book_rounded,
                    PasoSiguienteTipo.prueba => Symbols.quiz_rounded,
                    PasoSiguienteTipo.repasar => Symbols.refresh_rounded,
                  }),
                  label: Text(switch (paso.tipo) {
                    PasoSiguienteTipo.leer => 'Leer',
                    PasoSiguienteTipo.prueba => 'Probar',
                    PasoSiguienteTipo.repasar => 'Repaso',
                  }),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _textoPaso(PasoSiguiente paso, DateTime hoy) {
    final plan = paso.progreso.plan;
    switch (paso.tipo) {
      case PasoSiguienteTipo.leer:
        final sec = reglamento.secciones['reglas:${paso.capitulo}'];
        return 'Te toca leer ${sec?.completo ?? paso.capitulo}. Suma a tu barra de ${plan.nombre}.';
      case PasoSiguienteTipo.prueba:
        final faltan = paso.progreso.faltanAciertos;
        return 'Te toca una prueba de ${plan.nombre}: ${faltan == 1 ? 'te falta 1 acierto' : 'te faltan $faltan aciertos'} para completar la barra.';
      case PasoSiguienteTipo.repasar:
        final d = paso.progreso.diasSinRepaso(hoy);
        return paso.repasoPendiente
            ? 'Toca repasar ${plan.nombre}: ${d == 1 ? 'pasó 1 día' : 'pasaron $d días'} desde la última vez.'
            : 'Estás al día con ${plan.nombre}. Un repaso rápido lo mantiene fresco.';
    }
  }

  VoidCallback _accion(BuildContext context, PasoSiguiente paso) => switch (paso.tipo) {
    PasoSiguienteTipo.leer => () => SubAjustes.abrir(context, SeccionReglamentoScreen(sesion: sesion, id: 'reglas:${paso.capitulo}')),
    PasoSiguienteTipo.prueba => () => SubAjustes.abrir(context, AprenderReglamentoScreen(sesion: sesion, rol: paso.progreso.plan)),
    PasoSiguienteTipo.repasar => () => SubAjustes.abrir(context, AprenderReglamentoScreen(sesion: sesion, rol: paso.progreso.plan, repaso: true)),
  };
}

/// Logros de las barras completadas, con su repaso (Victor, 2026-12-09).
class _Logros extends StatelessWidget {
  const _Logros({required this.sesion, required this.progresos});
  final Sesion sesion;
  final List<ProgresoRol> progresos;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final logros = [
      for (final x in progresos)
        if (x.completadoEn != null) x,
    ];
    if (logros.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
          child: Text('LOGROS', style: PivotEstilos.tituloSeccion(p)),
        ),
        for (final x in logros) _logro(context, x, p),
      ],
    );
  }

  Widget _logro(BuildContext context, ProgresoRol x, PivotPaleta p) {
    final fecha = x.completadoEn!;
    final due = x.diasSinRepaso(Fechas.hoy()) >= 14;
    final detalle = due
        ? 'Toca repasar para no olvidarlo.'
        : (x.ultimoRepaso == null ? 'Todavía no hiciste un repaso.' : 'Último repaso: ${Fechas.corta(x.ultimoRepaso!)}.');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Row(
          children: [
            Icon(Symbols.emoji_events_rounded, color: p.marcaTexto, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Completaste ${x.plan.nombre}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(
                    '${Fechas.corta(fecha)} · $detalle',
                    style: TextStyle(fontSize: 12.5, color: due ? p.marcaTexto : p.textoSecundario, height: 1.3, fontWeight: due ? FontWeight.w700 : null),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => SubAjustes.abrir(context, AprenderReglamentoScreen(sesion: sesion, rol: x.plan, repaso: true)),
              child: const Text('Repaso'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Barra de una parte del reglamento con su porcentaje y su detalle
/// (Victor, 2026-12-09). Ahora vive en el detalle de «Sabes X %»
/// (Victor, 2026-12-10).
class _BarraParte extends StatelessWidget {
  const _BarraParte(this.x);
  final ProgresoRol x;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(x.plan.nombre, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              Text(
                '${x.porcentaje} %',
                style: TextStyle(fontWeight: FontWeight.w800, color: x.completo ? p.marcaTexto : p.texto),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(PivotRadios.chip),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: x.porcentaje / 100),
              duration: Movimiento.largo,
              curve: Movimiento.curva,
              builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 10, backgroundColor: p.suave, color: p.marca),
            ),
          ),
          const SizedBox(height: 4),
          Text(x.detalle, style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
        ],
      ),
    );
  }
}

/// Detalle de «Sabes X % del reglamento»: cuánto sabe de cada parte, con su
/// barra y su porcentaje (Victor, 2026-12-10).
class AvanceReglamentoScreen extends StatefulWidget {
  const AvanceReglamentoScreen({super.key, required this.sesion, required this.reglamento});
  final Sesion sesion;
  final Reglamento reglamento;

  @override
  State<AvanceReglamentoScreen> createState() => _AvanceReglamentoScreenState();
}

class _AvanceReglamentoScreenState extends State<AvanceReglamentoScreen> {
  @override
  void initState() {
    super.initState();
    // Por si la subsección se abre sin pasar por Reglamento: el avance y los
    // roles se piden igual (Victor, 2026-12-10).
    final s = widget.sesion;
    unawaited(ReglamentoProgresoServicio.instancia.cargar(s.nombre ?? ''));
    unawaited(EquipoRepo.de(s).cargar());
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
        title: const Text('Tu avance', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: _ConAvance(
        sesion: widget.sesion,
        reglamento: widget.reglamento,
        builder: (context, _, progresos) => ListView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(end: porcentajeTotal(progresos).toDouble()),
                      duration: Movimiento.medio,
                      curve: Movimiento.curva,
                      builder: (_, v, _) =>
                          Text('Sabes el ${v.round()} % del reglamento', style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, height: 1.2)),
                    ),
                    const SizedBox(height: 4),
                    Text('Cuenta los capítulos que leíste y lo que aciertas en Ponte a prueba.', style: TextStyle(color: p.textoSecundario, height: 1.35)),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
              child: Text('CÓMO VAS POR PARTE', style: PivotEstilos.tituloSeccion(p)),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final x in progresos) _BarraParte(x)]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Resultados del buscador, por tipo.
class ResultadosReglamento extends StatelessWidget {
  const ResultadosReglamento({super.key, required this.sesion, required this.consulta});
  final Sesion sesion;
  final String consulta;

  @override
  Widget build(BuildContext context) {
    final r = ReglamentoRepo.datos.value!;
    final p = context.pivot;
    final res = r.buscar(consulta);
    if (res.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Text(
          'No encontramos nada con "$consulta". Prueba con otras palabras, por ejemplo "codo", "jammer líder" o "corte".',
          textAlign: TextAlign.center,
          style: TextStyle(color: p.textoSecundario),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final x in res)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: switch (x) {
              Termino g => ListTile(
                leading: Icon(Symbols.sort_by_alpha_rounded, color: p.marcaTexto),
                title: Text(g.t, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(g.en.isEmpty ? 'Glosario' : 'Glosario · ${g.en}'),
                onTap: () => verTermino(context, g, (e) => abrirEnlaceReglamento(context, sesion, e)),
              ),
              Falta f => ListTile(
                leading: _CodigoFalta(f.codigo),
                title: Text(_capital(f.nombre), style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('Falta · ${f.en}'),
                onTap: () => SubAjustes.abrir(context, FaltasScreen(sesion: sesion, enfocar: f.codigo)),
              ),
              Caso c => ListTile(
                leading: Icon(Symbols.lightbulb_rounded, color: p.marcaTexto),
                title: Text('Escenario ${c.id}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(_sinMarcas(c.texto), maxLines: 2, overflow: TextOverflow.ellipsis),
                onTap: () => SubAjustes.abrir(context, CasosScreen(sesion: sesion, titulo: 'Escenario ${c.id}', casos: [c], abiertos: true)),
              ),
              Regla s => ListTile(
                leading: Icon(_iconos[s.parte] ?? Symbols.article_rounded, color: p.marcaTexto),
                title: Text(s.completo, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(_extracto(s.md, consulta).ifEmpty(_nombreParte(r.parte(s.parte)!)), maxLines: 2, overflow: TextOverflow.ellipsis),
                onTap: () => SubAjustes.abrir(context, SeccionReglamentoScreen(sesion: sesion, id: s.id)),
              ),
              _ => const SizedBox.shrink(),
            },
          ),
      ],
    );
  }
}

String _sinMarcas(String md) => md.replaceAll(RegExp(r'\[([^\]]*)\]\([^)]*\)'), r'$1').replaceAll(RegExp(r'[*#|⏎]'), '').replaceAll(RegExp(r'\s+'), ' ').trim();

String _capital(String s) => s.isEmpty ? s : s[0] + s.substring(1).toLowerCase();

/// La frase del texto donde aparece la primera palabra buscada.
String _extracto(String md, String consulta) {
  final plano = _sinMarcas(md.replaceAllMapped(RegExp(r'\[([^\]]*)\]\([^)]*\)'), (m) => m.group(1)!));
  final norm = Reglamento.normalizar(plano);
  for (final p in Reglamento.palabras(consulta)) {
    final i = norm.indexOf(p);
    if (i >= 0) {
      final a = max(0, i - 60);
      return '${a > 0 ? '…' : ''}${plano.substring(a, min(plano.length, i + 120))}…';
    }
  }
  return '';
}

extension on String {
  String ifEmpty(String otro) => isEmpty ? otro : this;
}

class _CodigoFalta extends StatelessWidget {
  const _CodigoFalta(this.codigo, {this.grande = false});
  final String codigo;
  final bool grande;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final lado = grande ? 52.0 : 40.0;
    return Container(
      width: lado,
      height: lado,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: p.marca, borderRadius: BorderRadius.circular(grande ? 16 : 12)),
      child: Text(
        codigo,
        style: TextStyle(color: p.sobreMarca, fontWeight: FontWeight.w900, fontSize: grande ? 24 : 18),
      ),
    );
  }
}

/// Índice de una parte: los títulos grandes agrupan a sus secciones.
class ParteReglamentoScreen extends StatelessWidget {
  const ParteReglamentoScreen({super.key, required this.sesion, required this.parte});
  final Sesion sesion;
  final ParteReglamento parte;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: Text(_nombreParte(parte), style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: _ConDatos(
        builder: (context, r) {
          final secs = r.seccionesDe(parte.id);
          final minimo = secs.isEmpty ? 1 : secs.map((x) => x.nivel).reduce(min);
          return ListView(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 32 + MediaQuery.paddingOf(context).bottom),
            children: [
              if (parte.id == 'senales')
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    leading: Icon(Symbols.front_hand_rounded, color: p.marcaTexto),
                    title: const Text('Faltas: código y señal', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${r.faltas.length} faltas, cada una con su regla'),
                    trailing: const Icon(Symbols.chevron_right_rounded),
                    onTap: () => SubAjustes.abrir(context, FaltasScreen(sesion: sesion)),
                  ),
                ),
              for (final s in secs)
                if (s.nivel == minimo)
                  Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 2),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => SubAjustes.abrir(context, SeccionReglamentoScreen(sesion: sesion, id: s.id)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                        child: Text(
                          s.completo,
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.texto),
                        ),
                      ),
                    ),
                  )
                else
                  ListTile(
                    dense: s.nivel > minimo + 1,
                    contentPadding: EdgeInsets.only(left: 4.0 + (s.nivel - minimo - 1) * 18, right: 4),
                    title: Row(
                      children: [
                        Flexible(
                          child: Text(s.completo, style: TextStyle(fontWeight: s.nivel == minimo + 1 ? FontWeight.w600 : FontWeight.w400)),
                        ),
                        if (s.parte == 'reglas' && ReglamentoRepo.reglasNuevas.contains(s.num)) const PastillaNuevo(),
                      ],
                    ),
                    trailing: Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
                    onTap: () => SubAjustes.abrir(context, SeccionReglamentoScreen(sesion: sesion, id: s.id)),
                  ),
            ],
          );
        },
      ),
    );
  }
}

/// Una sección: texto, faltas y escenarios de esa regla, sus subsecciones,
/// guardar y «Anterior / Siguiente».
class SeccionReglamentoScreen extends StatefulWidget {
  const SeccionReglamentoScreen({super.key, required this.sesion, required this.id});
  final Sesion sesion;
  final String id;

  @override
  State<SeccionReglamentoScreen> createState() => _SeccionReglamentoScreenState();
}

class _SeccionReglamentoScreenState extends State<SeccionReglamentoScreen> {
  late String _id = widget.id;
  bool _casos = false;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    ReglamentoRepo.leyendo(_id);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _ir(String id) {
    setState(() {
      _id = id;
      _casos = false;
    });
    ReglamentoRepo.leyendo(id);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final s = widget.sesion;
    return _ConDatos(
      builder: (context, r) {
        final sec = r.secciones[_id];
        if (sec == null) return const Scaffold(body: Center(child: Text('Esta sección ya no está en el reglamento.')));
        final parte = r.parte(sec.parte)!;
        final lista = r.seccionesDe(sec.parte);
        final i = lista.indexOf(sec);
        final anterior = i > 0 ? lista[i - 1] : null;
        final siguiente = i >= 0 && i < lista.length - 1 ? lista[i + 1] : null;
        final num = sec.parte == 'reglas' || sec.parte == 'casos' ? sec.num : '';
        final casos = r.casosDe(num);
        final faltas = sec.parte == 'reglas' ? r.faltasDe(num) : const <Falta>[];
        final hijas = r.hijas(sec);
        return Scaffold(
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
            flexibleSpace: const Vidrio(child: SizedBox.expand()),
            title: Text(_nombreParte(parte), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
            actions: [
              ValueListenableBuilder<List<String>>(
                valueListenable: ReglamentoRepo.favoritos,
                builder: (context, favs, _) => IconButton(
                  tooltip: favs.contains(_id) ? 'Quitar de guardadas' : 'Guardar',
                  icon: AnimatedSwitcher(
                    duration: Movimiento.corto,
                    child: Icon(favs.contains(_id) ? Symbols.bookmark_rounded : Symbols.bookmark_border_rounded, key: ValueKey(favs.contains(_id))),
                  ),
                  onPressed: () => ReglamentoRepo.alternarFavorito(_id),
                ),
              ),
            ],
          ),
          body: AnimatedSwitcher(
            duration: Movimiento.medio,
            child: ListView(
              key: ValueKey(_id),
              controller: _scroll,
              padding: EdgeInsets.fromLTRB(18, 6, 18, 32 + MediaQuery.paddingOf(context).bottom),
              children: [
                if (sec.num.isNotEmpty)
                  Row(
                    children: [
                      Text(
                        'Sección ${sec.num}',
                        style: TextStyle(color: p.marcaTexto, fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                      if (sec.parte == 'reglas' && ReglamentoRepo.reglasNuevas.contains(sec.num)) const PastillaNuevo(),
                    ],
                  ),
                if (sec.parte == 'reglas' && ReglamentoRepo.reglasNuevas.contains(sec.num))
                  for (final v in ReglamentoRepo.cambios.value.take(1))
                    for (final c in v.cambios.where((c) => c.esRegla && c.num == sec.num))
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: TarjetaCambio(sesion: s, cambio: c, traducido: v.traducido, conBoton: false),
                      ),
                Text(sec.titulo, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.2)),
                const SizedBox(height: 14),
                if (sec.md.isNotEmpty) TextoRegla(sec.md, alAbrir: (e) => _enlace(context, r, e)),
                if (faltas.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text('FALTAS DE ESTA SECCIÓN', style: PivotEstilos.tituloSeccion(p)),
                  const SizedBox(height: 8),
                  for (final f in faltas)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: _CodigoFalta(f.codigo),
                        title: Text(_capital(f.nombre), style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(f.en),
                        trailing: const Icon(Symbols.chevron_right_rounded),
                        onTap: () => SubAjustes.abrir(context, FaltasScreen(sesion: s, enfocar: f.codigo)),
                      ),
                    ),
                ],
                if (hijas.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Card(
                    child: Column(
                      children: [
                        for (final h in hijas)
                          ListTile(
                            title: Text(h.completo, style: const TextStyle(fontWeight: FontWeight.w600)),
                            trailing: Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
                            onTap: () => _ir(h.id),
                          ),
                      ],
                    ),
                  ),
                ],
                if (casos.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Card(
                    color: p.suave,
                    child: ListTile(
                      leading: Icon(Symbols.lightbulb_rounded, color: p.sobreSuave),
                      title: Text(
                        casos.length == 1 ? 'Ver 1 ejemplo del libro de casos' : 'Ver ${casos.length} ejemplos del libro de casos',
                        style: TextStyle(fontWeight: FontWeight.w700, color: p.sobreSuave),
                      ),
                      trailing: AnimatedRotation(
                        turns: _casos ? 0.5 : 0,
                        duration: Movimiento.medio,
                        child: Icon(Symbols.expand_more_rounded, color: p.sobreSuave),
                      ),
                      onTap: () => setState(() => _casos = !_casos),
                    ),
                  ),
                  AnimatedSize(
                    duration: Movimiento.medio,
                    curve: Movimiento.curva,
                    alignment: Alignment.topCenter,
                    child: _casos
                        ? Column(
                            children: [for (final c in casos) TarjetaCaso(sesion: s, caso: c)],
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                ],
                // Cada capítulo de las reglas se puede marcar como leído y suma
                // a las barras de los roles que lo piden (Victor, 2026-12-09).
                if (sec.parte == 'reglas' && sec.num.isNotEmpty) ...[const SizedBox(height: 8), _CapituloLeido(sesion: s, reglamento: r, seccion: sec.num)],
                const SizedBox(height: 20),
                Row(
                  children: [
                    if (anterior != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _ir(anterior.id),
                          icon: const Icon(Symbols.chevron_left_rounded),
                          label: Text(anterior.num.isEmpty ? 'Anterior' : anterior.num, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    if (anterior != null && siguiente != null) const SizedBox(width: 10),
                    if (siguiente != null)
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _ir(siguiente.id),
                          iconAlignment: IconAlignment.end,
                          icon: const Icon(Symbols.chevron_right_rounded),
                          label: Text(siguiente.num.isEmpty ? 'Siguiente' : siguiente.num, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _enlace(BuildContext context, Reglamento r, String e) {
    // Dentro de la misma parte se cambia de sección sin apilar pantallas.
    if (e.startsWith('pivot:s/') && r.secciones[e.substring(8)]?.parte == r.secciones[_id]?.parte) {
      _ir(e.substring(8));
      return;
    }
    abrirEnlaceReglamento(context, widget.sesion, e);
  }
}

/// «Marcar como leído» al final de un capítulo: suma a la barra de los roles
/// que piden ese capítulo y avisa si con eso se completa uno
/// (Victor, 2026-12-09).
class _CapituloLeido extends StatefulWidget {
  const _CapituloLeido({required this.sesion, required this.reglamento, required this.seccion});
  final Sesion sesion;
  final Reglamento reglamento;
  final String seccion;

  @override
  State<_CapituloLeido> createState() => _CapituloLeidoState();
}

class _CapituloLeidoState extends State<_CapituloLeido> {
  bool _guardando = false;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final servicio = ReglamentoProgresoServicio.instancia;
    return ListenableBuilder(
      listenable: Listenable.merge([EquipoRepo.de(widget.sesion), servicio]),
      builder: (context, _) {
        final avance = servicio.avance;
        final roles = rolesDeLaPersona(widget.sesion);
        if (avance == null || roles == null) return const SizedBox.shrink();
        final cubren = [
          for (final plan in planesPara(widget.reglamento, roles))
            if (plan.cubre(widget.seccion)) plan,
        ];
        if (cubren.isEmpty) return const SizedBox.shrink();
        final leido = cubren.any((plan) => avance.rol(plan.clave).leidos.contains(widget.seccion));
        return Card(
          margin: const EdgeInsets.only(top: 14),
          child: InkWell(
            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
            onTap: _guardando ? null : () => _alternar(cubren),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Row(
                children: [
                  AnimatedSwitcher(
                    duration: Movimiento.corto,
                    child: Icon(
                      leido ? Symbols.check_circle_rounded : Symbols.radio_button_unchecked_rounded,
                      key: ValueKey(leido),
                      color: leido ? p.marcaTexto : p.textoSecundario,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(leido ? 'Capítulo leído' : 'Marcar como leído', style: const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(
                          leido ? 'Ya cuenta para tu barra. Toca para quitarlo.' : 'Suma a tu barra de ${_nombres([for (final plan in cubren) plan.nombre])}.',
                          style: TextStyle(fontSize: 12.5, color: p.textoSecundario, height: 1.3),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _alternar(List<PlanRol> cubren) async {
    final servicio = ReglamentoProgresoServicio.instancia;
    final avance = await servicio.cargar(widget.sesion.nombre ?? '');
    final leido = cubren.any((plan) => avance.rol(plan.clave).leidos.contains(widget.seccion));
    if (mounted) setState(() => _guardando = true);
    final nuevos = await servicio.marcarLeido(usuario: widget.sesion.nombre ?? '', planes: cubren, seccion: widget.seccion, leido: !leido);
    if (!mounted) return;
    setState(() => _guardando = false);
    if (nuevos.isNotEmpty) {
      avisarCompletado(context, widget.sesion, nuevos, cubren);
    } else if (leido) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Quitaste este capítulo de tu avance.')));
    }
  }
}

/// Escenario del libro de casos: primero la situación, «Ver resultado» muestra
/// el resultado y la explicación.
class TarjetaCaso extends StatefulWidget {
  const TarjetaCaso({super.key, required this.sesion, required this.caso, this.abierto = false, this.conSituacion = true});
  final Sesion sesion;
  final Caso caso;
  final bool abierto;

  /// En «Ponte a prueba» la situación ya está arriba.
  final bool conSituacion;

  @override
  State<TarjetaCaso> createState() => _TarjetaCasoState();
}

class _TarjetaCasoState extends State<TarjetaCaso> {
  late bool _abierto = widget.abierto;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final c = widget.caso;
    void enlace(String e) => abrirEnlaceReglamento(context, widget.sesion, e);
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Escenario ${c.id}',
              style: TextStyle(fontWeight: FontWeight.w800, color: p.marcaTexto),
            ),
            if (widget.conSituacion) ...[const SizedBox(height: 6), TextoRegla(c.texto, alAbrir: enlace, tamano: 15)],
            AnimatedSize(
              duration: Movimiento.medio,
              curve: Movimiento.curva,
              alignment: Alignment.topCenter,
              child: !_abierto
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => setState(() => _abierto = true),
                        icon: const Icon(Symbols.visibility_rounded),
                        label: const Text('Ver resultado'),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (c.resultado.isNotEmpty) _bloque('Resultado', c.resultado, enlace, p, fuerte: true),
                        if (c.explicacion.isNotEmpty) _bloque('Explicación', c.explicacion, enlace, p),
                        if (c.extra.isNotEmpty) TextoRegla(c.extra, alAbrir: enlace, tamano: 14.5),
                        if (r(c) case final regla?)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () => SubAjustes.abrir(context, SeccionReglamentoScreen(sesion: widget.sesion, id: regla.id)),
                              icon: const Icon(Symbols.menu_book_rounded),
                              label: Text('Ir a la regla ${regla.num}'),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Regla? r(Caso c) => ReglamentoRepo.datos.value?.reglaPorNumero(c.seccion);

  Widget _bloque(String titulo, String md, void Function(String) enlace, PivotPaleta p, {bool fuerte = false}) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 2),
      decoration: BoxDecoration(
        color: fuerte ? p.suave : null,
        border: fuerte ? null : Border.all(color: p.bordeSuave),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo.toUpperCase(),
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: fuerte ? p.sobreSuave : p.textoSecundario),
          ),
          const SizedBox(height: 4),
          TextoRegla(md, alAbrir: enlace, tamano: 15),
        ],
      ),
    );
  }
}

/// Libro de casos: agrupado por la sección de las reglas.
class CasosIndiceScreen extends StatelessWidget {
  const CasosIndiceScreen({super.key, required this.sesion});
  final Sesion sesion;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: const Text('Libro de casos', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: _ConDatos(
        builder: (context, r) {
          final grupos = r.casosPorSeccion.keys.toList();
          return ListView(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 32 + MediaQuery.paddingOf(context).bottom),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 10, left: 2, right: 2),
                child: Text(
                  'Situaciones reales con su resultado. Lee la situación, piensa qué cobrarías y después mira el resultado.',
                  style: TextStyle(color: p.textoSecundario),
                ),
              ),
              Card(
                child: Column(
                  children: [
                    for (final num in grupos)
                      ListTile(
                        title: Text(r.reglaPorNumero(num)?.completo ?? num, style: const TextStyle(fontWeight: FontWeight.w600)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${r.casosPorSeccion[num]!.length}',
                              style: TextStyle(color: p.textoSecundario, fontWeight: FontWeight.w700),
                            ),
                            Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
                          ],
                        ),
                        onTap: () => SubAjustes.abrir(
                          context,
                          CasosScreen(sesion: sesion, titulo: r.reglaPorNumero(num)?.completo ?? num, casos: r.casosPorSeccion[num]!),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class CasosScreen extends StatelessWidget {
  const CasosScreen({super.key, required this.sesion, required this.titulo, required this.casos, this.abiertos = false});
  final Sesion sesion;
  final String titulo;
  final List<Caso> casos;
  final bool abiertos;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 32 + MediaQuery.paddingOf(context).bottom),
        children: [for (final c in casos) TarjetaCaso(sesion: sesion, caso: c, abierto: abiertos)],
      ),
    );
  }
}

/// Glosario de la A a la Z con buscador (español o inglés).
class GlosarioScreen extends StatefulWidget {
  const GlosarioScreen({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<GlosarioScreen> createState() => _GlosarioScreenState();
}

class _GlosarioScreenState extends State<GlosarioScreen> {
  final _buscar = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _buscar.dispose();
    super.dispose();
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
        title: const Text('Glosario', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: _ConDatos(
        builder: (context, r) {
          final q = Reglamento.normalizar(_q.trim());
          final lista = [
            for (final g in r.glosario)
              if (q.isEmpty || Reglamento.normalizar('${g.t} ${g.en}').contains(q)) g,
          ]..sort((a, b) => Reglamento.normalizar(a.t).compareTo(Reglamento.normalizar(b.t)));
          String? letra;
          return ListView(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 32 + MediaQuery.paddingOf(context).bottom),
            children: [
              CampoBusqueda(controller: _buscar, hint: 'Buscar un término (también en inglés)', onChanged: (v) => setState(() => _q = v)),
              const SizedBox(height: 8),
              for (final g in lista) ...[
                if (letra != (letra = Reglamento.normalizar(g.t).substring(0, 1).toUpperCase()))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 14, 4, 4),
                    child: Text(
                      letra,
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: p.marcaTexto),
                    ),
                  ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: Text(g.t, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(g.en.isEmpty ? _sinMarcas(g.def) : g.en, maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => verTermino(context, g, (e) => abrirEnlaceReglamento(context, widget.sesion, e)),
                ),
              ],
              if (lista.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 30),
                  child: Text(
                    'No hay términos con "$_q".',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.textoSecundario),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Faltas con su código, la señal del árbitro y la regla.
class FaltasScreen extends StatelessWidget {
  const FaltasScreen({super.key, required this.sesion, this.enfocar});
  final Sesion sesion;
  final String? enfocar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: const Text('Faltas y señales', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: _ConDatos(
        builder: (context, r) {
          final lista = [
            for (final f in r.faltas)
              if (f.codigo == enfocar) f,
            for (final f in r.faltas)
              if (f.codigo != enfocar) f,
          ];
          return ListView(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 32 + MediaQuery.paddingOf(context).bottom),
            children: [
              for (final f in lista)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: f.codigo == enfocar
                      ? RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(color: p.marca, width: 2),
                        )
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _CodigoFalta(f.codigo, grande: true),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(_capital(f.nombre), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                                  if (f.en.isNotEmpty)
                                    Text(
                                      f.en,
                                      style: TextStyle(color: p.textoSecundario, fontStyle: FontStyle.italic),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (f.senal.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text('SEÑAL', style: PivotEstilos.tituloSeccion(p)),
                          const SizedBox(height: 4),
                          TextoRegla(f.senal, glosario: false, alAbrir: (_) {}, tamano: 15),
                        ],
                        if (f.nota.isNotEmpty) TextoRegla(f.nota, alAbrir: (e) => abrirEnlaceReglamento(context, sesion, e), tamano: 14),
                        if (r.reglaPorNumero(f.seccion) case final regla?)
                          TextButton.icon(
                            onPressed: () => SubAjustes.abrir(context, SeccionReglamentoScreen(sesion: sesion, id: regla.id)),
                            icon: const Icon(Symbols.menu_book_rounded),
                            label: Text('Regla ${regla.num}', overflow: TextOverflow.ellipsis),
                          ),
                      ],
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

/// Ponte a prueba: escenarios al azar del libro de casos. Si el resultado dice
/// si hay falta, se elige «Hay falta / No hay falta»; si no, se piensa y se
/// mira la respuesta. Con [rol] usa solo los escenarios de su barra y con
/// [repaso] arma una prueba corta para refrescarla (Victor, 2026-12-09).
class AprenderReglamentoScreen extends StatefulWidget {
  const AprenderReglamentoScreen({super.key, required this.sesion, this.rol, this.repaso = false})
    : assert(!repaso || rol != null, 'Un repaso necesita el rol de la barra.');

  final Sesion sesion;

  /// Rol de la barra: limita los escenarios a los capítulos de su plan
  /// (Victor, 2026-12-09).
  final PlanRol? rol;

  /// Prueba corta de repaso: 6 escenarios y corre la fecha del próximo
  /// (Victor, 2026-12-09).
  final bool repaso;

  @override
  State<AprenderReglamentoScreen> createState() => _AprenderReglamentoScreenState();
}

class _AprenderReglamentoScreenState extends State<AprenderReglamentoScreen> {
  final _azar = Random();
  final _hechos = <String>{};
  Caso? _caso;
  bool? _eleccion;
  bool _visto = false;
  int _bien = 0, _total = 0;
  bool _terminado = false;
  bool _marcadoRepaso = false;
  int _meta = 0;

  static const _escenariosRepaso = 6;

  bool get _esRepaso => widget.repaso;

  /// Escenarios disponibles: todo el libro o solo los del rol
  /// (Victor, 2026-12-09).
  List<Caso> _pool(Reglamento r) {
    final base = widget.rol == null ? r.casos : casosDelPlan(r, widget.rol!);
    return [
      for (final c in base)
        if (c.resultado.isNotEmpty) c,
    ];
  }

  void _siguiente(Reglamento r) {
    final pool = _pool(r);
    if (pool.isEmpty) {
      if (_esRepaso) _terminar();
      return;
    }
    if (_esRepaso && _meta == 0) _meta = min(_escenariosRepaso, pool.length);
    final quedan = [
      for (final c in pool)
        if (!_hechos.contains(c.id)) c,
    ];
    if (_esRepaso && (quedan.isEmpty || _hechos.length >= _meta)) {
      _terminar();
      return;
    }
    if (quedan.isEmpty) _hechos.clear();
    final lista = quedan.isEmpty ? pool : quedan;
    setState(() {
      _caso = lista[_azar.nextInt(lista.length)];
      _hechos.add(_caso!.id);
      _eleccion = null;
      _visto = false;
    });
  }

  void _terminar() {
    if (_esRepaso && !_marcadoRepaso && widget.rol != null) {
      _marcadoRepaso = true;
      unawaited(ReglamentoProgresoServicio.instancia.marcarRepaso(widget.sesion.nombre ?? '', widget.rol!.clave));
    }
    setState(() {
      _terminado = true;
      _caso = null;
    });
  }

  void _reiniciar(Reglamento r) {
    setState(() {
      _hechos.clear();
      _bien = 0;
      _total = 0;
      _meta = 0;
      _terminado = false;
      _marcadoRepaso = false;
      _eleccion = null;
      _visto = false;
      _caso = null;
    });
    _siguiente(r);
  }

  void _elegir(bool hayFalta) {
    final c = _caso!;
    final acierto = c.hayFalta == hayFalta;
    setState(() {
      _eleccion = hayFalta;
      _visto = true;
      _total++;
      if (acierto) _bien++;
    });
    unawaited(_registrar(c, acierto));
    // El repaso queda hecho al contestar el último escenario, aunque después
    // se salga sin tocar «Terminar» (Victor, 2026-12-09).
    if (_esRepaso && _total >= _meta && !_marcadoRepaso && widget.rol != null) {
      _marcadoRepaso = true;
      unawaited(ReglamentoProgresoServicio.instancia.marcarRepaso(widget.sesion.nombre ?? '', widget.rol!.clave));
    }
  }

  /// Cada respuesta suma a las barras de los roles que piden ese capítulo y,
  /// si completa una, avisa con el atajo al repaso (Victor, 2026-12-09).
  Future<void> _registrar(Caso c, bool acierto) async {
    final r = ReglamentoRepo.datos.value;
    if (r == null) return;
    final planes = await planesDeLaPersona(widget.sesion, r);
    final nuevos = await ReglamentoProgresoServicio.instancia.registrarRespuesta(
      usuario: widget.sesion.nombre ?? '',
      planes: planes,
      seccion: c.seccion,
      acierto: acierto,
    );
    if (!mounted || nuevos.isEmpty) return;
    avisarCompletado(context, widget.sesion, nuevos, planes);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final titulo = widget.repaso ? 'Repaso de ${widget.rol!.nombre}' : (widget.rol == null ? 'Ponte a prueba' : 'Prueba de ${widget.rol!.nombre}');
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
        actions: [
          if (_total > 0)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text('$_bien de $_total', style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
        ],
      ),
      body: _ConDatos(
        builder: (context, r) {
          if (_terminado) return _final(context, r);
          if (_caso == null) {
            WidgetsBinding.instance.addPostFrameCallback((_) => mounted && _caso == null && !_terminado ? _siguiente(r) : null);
          }
          final c = _caso;
          if (c == null) return const SizedBox.shrink();
          final tipo = c.hayFalta;
          void enlace(String e) => abrirEnlaceReglamento(context, widget.sesion, e);
          return AnimatedSwitcher(
            duration: Movimiento.medio,
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(begin: const Offset(0.05, 0), end: Offset.zero).animate(a),
                child: child,
              ),
            ),
            child: ListView(
              key: ValueKey(c.id),
              padding: EdgeInsets.fromLTRB(16, 4, 16, 32 + MediaQuery.paddingOf(context).bottom),
              children: [
                if (_esRepaso)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Pregunta ${_visto ? _total : _total + 1} de $_meta',
                      style: TextStyle(color: p.textoSecundario, fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                  ),
                Text(
                  r.reglaPorNumero(c.seccion)?.completo ?? 'Escenario ${c.id}',
                  style: TextStyle(color: p.marcaTexto, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                    child: TextoRegla(c.texto, alAbrir: enlace),
                  ),
                ),
                const SizedBox(height: 12),
                if (!_visto && tipo != null)
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonal(onPressed: () => _elegir(false), child: const Text('No hay falta')),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(onPressed: () => _elegir(true), child: const Text('Hay falta')),
                      ),
                    ],
                  )
                else if (!_visto)
                  FilledButton.icon(
                    onPressed: () => setState(() => _visto = true),
                    icon: const Icon(Symbols.visibility_rounded),
                    label: const Text('¿Qué pasa? Ver la respuesta'),
                  ),
                AnimatedSize(
                  duration: Movimiento.medio,
                  curve: Movimiento.curva,
                  alignment: Alignment.topCenter,
                  child: !_visto
                      ? const SizedBox(width: double.infinity)
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_eleccion != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  children: [
                                    Icon(
                                      _eleccion == tipo ? Symbols.check_circle_rounded : Symbols.cancel_rounded,
                                      color: _eleccion == tipo ? p.marcaTexto : p.textoSecundario,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(_eleccion == tipo ? '¡Bien!' : 'Esta vez no', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                                  ],
                                ),
                              ),
                            TarjetaCaso(sesion: widget.sesion, caso: c, abierto: true, conSituacion: false),
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              onPressed: () => _siguiente(r),
                              iconAlignment: IconAlignment.end,
                              icon: const Icon(Symbols.arrow_forward_rounded),
                              label: Text(_esRepaso && _total >= _meta ? 'Terminar el repaso' : 'Otro escenario'),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Resumen del repaso; corre la fecha del próximo al terminar
  /// (Victor, 2026-12-09).
  Widget _final(BuildContext context, Reglamento r) {
    final p = context.pivot;
    final rol = widget.rol;
    if (rol == null) return const SizedBox.shrink();
    final perfecto = _total > 0 && _bien == _total;
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Symbols.emoji_events_rounded, color: p.marcaTexto, size: 44),
                const SizedBox(height: 10),
                Text(
                  'Repaso de ${rol.nombre} listo',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  _total == 0
                      ? 'Todavía no hay escenarios de este rol en el libro de casos.'
                      : 'Acertaste $_bien de $_total.${perfecto ? ' Sin errores.' : ''} El próximo repaso toca en dos semanas.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.textoSecundario, height: 1.35),
                ),
                const SizedBox(height: 16),
                if (_total > 0) ...[
                  FilledButton.icon(onPressed: () => _reiniciar(r), icon: const Icon(Symbols.refresh_rounded), label: const Text('Otro repaso')),
                  const SizedBox(height: 8),
                ],
                OutlinedButton(onPressed: () => Navigator.of(context).maybePop(), child: const Text('Listo')),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// «Nuevo»: la regla cambió en la última versión de WFTDA.
class PastillaNuevo extends StatelessWidget {
  const PastillaNuevo({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Container(
      margin: const EdgeInsets.only(left: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: p.marca, borderRadius: BorderRadius.circular(99)),
      child: Text(
        'Nuevo',
        style: TextStyle(color: p.sobreMarca, fontSize: 11.5, fontWeight: FontWeight.w800),
      ),
    );
  }
}

/// Qué cambió en una versión del reglamento de WFTDA.
class CambiosReglamentoScreen extends StatelessWidget {
  const CambiosReglamentoScreen({super.key, required this.sesion, required this.version});
  final Sesion sesion;
  final VersionWftda version;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final v = version;
    final grupos = <(String, List<CambioWftda>)>[
      ('REGLAS', v.cambios.where((c) => c.esRegla).toList()),
      ('LIBRO DE CASOS', v.cambios.where((c) => c.esCaso).toList()),
      ('GLOSARIO', v.cambios.where((c) => !c.esRegla && !c.esCaso).toList()),
    ];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: const Text('Qué cambió', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 32 + MediaQuery.paddingOf(context).bottom),
        children: [
          Text(
            'WFTDA publicó la ${v.nombre} el ${Fechas.corta(v.fecha)}: ${v.total} ${v.total == 1 ? 'cambio' : 'cambios'}.',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
            child: Text(
              v.traducido
                  ? 'Los cambios ya están traducidos en el reglamento. Aquí ves el texto oficial en inglés: tachado lo que salió y resaltado lo nuevo.'
                  : 'Texto oficial de WFTDA en inglés: tachado lo que salió y resaltado lo nuevo. La traducción al español llega al reglamento en unos días.',
              style: TextStyle(color: p.sobreSuave),
            ),
          ),
          for (final (titulo, lista) in grupos)
            if (lista.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 18, 2, 4),
                child: Text(titulo, style: PivotEstilos.tituloSeccion(p)),
              ),
              for (final c in lista) TarjetaCambio(sesion: sesion, cambio: c, traducido: v.traducido),
            ],
          if (v.total > v.cambios.length)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text('Se muestran ${v.cambios.length} de ${v.total} cambios.', style: TextStyle(color: p.textoSecundario)),
            ),
        ],
      ),
    );
  }
}

class TarjetaCambio extends StatelessWidget {
  const TarjetaCambio({super.key, required this.sesion, required this.cambio, required this.traducido, this.conBoton = true});
  final Sesion sesion;
  final CambioWftda cambio;
  final bool traducido;
  final bool conBoton;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final c = cambio;
    final tipo = switch (c.tipo) {
      'nuevo' => 'Nuevo',
      'quitado' => 'Se quitó',
      _ => 'Cambió',
    };
    final partes = diferenciaPalabras(c.antes, c.despues);
    final regla = c.esRegla ? ReglamentoRepo.datos.value?.reglaPorNumero(c.num) : null;
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: c.tipo == 'quitado' ? p.bordeSuave : p.marca, borderRadius: BorderRadius.circular(99)),
                  child: Text(
                    tipo,
                    style: TextStyle(color: c.tipo == 'quitado' ? p.texto : p.sobreMarca, fontSize: 11.5, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(c.esRegla && c.num.isNotEmpty ? '${c.num}. ${c.titulo}' : c.titulo, style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(
                style: TextStyle(fontSize: 14.5, height: 1.45, color: p.texto),
                children: [
                  for (final (t, k) in partes)
                    TextSpan(
                      text: t,
                      style: switch (k) {
                        -1 => TextStyle(decoration: TextDecoration.lineThrough, decorationColor: p.marcaTexto, color: p.textoSecundario),
                        1 => TextStyle(backgroundColor: p.suave, color: p.sobreSuave, fontWeight: FontWeight.w700),
                        _ => null,
                      },
                    ),
                ],
              ),
              maxLines: 30,
              overflow: TextOverflow.ellipsis,
            ),
            if (conBoton && regla != null)
              TextButton.icon(
                onPressed: () => SubAjustes.abrir(context, SeccionReglamentoScreen(sesion: sesion, id: regla.id)),
                icon: const Icon(Symbols.menu_book_rounded),
                label: Text(traducido ? 'Ver la regla ${regla.num} en español' : 'Ver la regla ${regla.num}'),
              ),
          ],
        ),
      ),
    );
  }
}
