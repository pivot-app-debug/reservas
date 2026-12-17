import '../equipo/inventario_screen.dart' show LoQueTienesDeLaLiga;
import '../ajustes/componentes.dart' show SubAjustes;
import '../core/navegacion.dart';
import '../sesion/sesion.dart';
import '../tareas/tarea_screen.dart' show TareaScreen;
import '../tareas/tareas_modelos.dart';

import 'package:flutter/material.dart';

import '../core/movimiento.dart';
import '../eventos/social/ruletas_pendientes.dart';
import '../eventos/social/social_repo.dart';
import '../eventos/social/social_vista.dart' show estadosSociales, guardarEstadoSocial, PendientesFiesta, versionSocial;
import '../eventos/social/social_widgets.dart' show abrirAmigoDetalle, girarRuletaAmigo, textoInvitadxPreguntas, textoPreguntasSinResponder;

import 'package:material_symbols_icons/symbols.dart';

import '../core/encabezado_seccion.dart';
import '../core/fechas.dart';
import '../core/banner_ayuda.dart';
import '../core/tema.dart';
import '../ajustes/pagos_screen.dart';
import '../cursos/cursos_screen.dart';
import '../eventos/tarjeta_cumple.dart';
import '../eventos/detalle_screen.dart';
import '../eventos/eventos_repo.dart';
import '../eventos/modelos.dart';
import '../eventos/tipos_evento.dart';
import '../pivots/bandeja_repo.dart';
import '../pivots/bandeja_screen.dart';
import '../tareas/tareas_repo.dart';
import '../tareas/tareas_screen.dart' show TareasScreen;
import '../core/flotante.dart';

/// Pestañas de Actividad.
enum PestanaActividad { notificaciones, tareas, clases, entrenamiento, pagos }

/// Actividad (Victor, 2026-11-20): lo que se abre con la campana del
/// Calendario. Junta en pestañas Notificaciones, Tareas, Clases (cursos y
/// clínicas) y Fiestas y eventos sociales; cada pestaña muestra lo de hoy y
/// deja crear desde ahí. Reemplaza los íconos de Tareas y Cursos de la barra.
class ActividadScreen extends StatefulWidget {
  const ActividadScreen({
    super.key,
    required this.eventos,
    required this.bandeja,
    required this.tareas,
    required this.verClases,
    this.verPagos = true,
    this.cursosNuevos = false,
    this.inicial = PestanaActividad.notificaciones,
    this.alCrearSocial,
    this.alCrearEvento,
    this.alVerCursos,
    this.alVerTareas,
    this.embebida = false,
  });

  /// Dentro del Calendario, como pestaña (Victor, 2026-12-11): sin barra
  /// propia; Pagos va arriba de la lista.
  final bool embebida;

  /// «Ver todas las tareas» cambia a la pestaña Tareas del Calendario.
  final VoidCallback? alVerTareas;

  final EventosRepo eventos;
  final BandejaRepo bandeja;
  final TareasRepo tareas;

  /// Pivots, coaches o quien tiene cursos para tomar.
  final bool verClases;

  /// Quien paga cuota o tiene pagos con el equipo.
  final bool verPagos;
  final bool cursosNuevos;
  final PestanaActividad inicial;

  /// Al crear una fiesta: el Calendario recarga y salta a la fecha.
  final void Function(Map r)? alCrearSocial;

  /// Al crear un evento desde Nuevo evento (resultado de `CrearEventoScreen`).
  final void Function(Object r)? alCrearEvento;

  /// Al entrar a Clases (quita el punto de cursos nuevos).
  final VoidCallback? alVerCursos;

  @override
  State<ActividadScreen> createState() => _ActividadScreenState();
}

class _ActividadScreenState extends State<ActividadScreen> {
  // Bandeja como una sola lista, «Novedades» (Victor, 2026-11-26): eventos,
  // tareas y cursos nuevos; Tareas y Pagos en pills rojas arriba. Cursos y
  // Entrenamiento pasaron a Entrenamiento, en la barra de abajo.
  Sesion get s => widget.eventos.sesion;
  final _kPills = GlobalKey(debugLabel: 'tour-pills');
  final _kCuerpo = GlobalKey(debugLabel: 'tour-cuerpo');
  EstadoCursos _cursos = const EstadoCursos([], false);

  @override
  void initState() {
    super.initState();
    widget.tareas.cargar();
    estadoCursos(s).then((e) {
      if (mounted) setState(() => _cursos = e);
    });
    // Desde una notificación: abre directo lo que pidió.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      switch (widget.inicial) {
        case PestanaActividad.tareas:
          _abrirTareas();
        case PestanaActividad.pagos:
          _abrirPagos();
        case PestanaActividad.clases:
          _irACursos();
        case PestanaActividad.entrenamiento:
          _irA('entrenamiento');
        case PestanaActividad.notificaciones:
          break;
      }
    });
  }

  // El tour de Novedades pasó a la tarjeta informativa «¿Qué hay en
  // Novedades?» (Victor, notas del doc: los tours solo en el Calendario).

  void _abrirTareas() => widget.alVerTareas != null ? widget.alVerTareas!() : SubAjustes.abrir<void>(context, TareasScreen(repo: widget.tareas));
  void _abrirPagos() => SubAjustes.abrir<void>(context, PagosScreen(repo: widget.eventos));

  /// Ir a Entrenamiento en la barra de abajo.
  void _irA(String vista) {
    Navegacion.entrenamiento.value = vista;
    Navegacion.ir.value = Pestana.entrenamiento;
  }

  void _irACursos() {
    widget.alVerCursos?.call();
    _irA('cursos');
  }

  /// Pill roja de acceso (Victor, 2026-11-26).
  Widget _pill(PivotPaleta p, IconData icono, String texto, VoidCallback alTocar, {int? numero}) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Material(
      color: PivotExpresivo.activo(p),
      borderRadius: BorderRadius.circular(PivotRadios.chip),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icono, size: 18, color: PivotExpresivo.sobreActivo(p)),
              const SizedBox(width: 6),
              Text(
                texto,
                style: TextStyle(fontWeight: FontWeight.w700, color: PivotExpresivo.sobreActivo(p)),
              ),
              if (numero != null && numero > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: p.sobreMarca, borderRadius: BorderRadius.circular(PivotRadios.chip)),
                  child: Text(
                    '$numero',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.marcaTexto),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  Widget _pills(PivotPaleta p) => KeyedSubtree(
    key: _kPills,
    child: ListenableBuilder(
      listenable: widget.tareas,
      builder: (context, _) => Row(mainAxisSize: MainAxisSize.min, children: [if (widget.verPagos) _pill(p, Symbols.payments, 'Pagos', _abrirPagos)]),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: widget.embebida
          ? null
          : BarraPivot(
              title: const Text('Novedades', style: TextStyle(fontWeight: FontWeight.w800)),
              actions: [_pills(p), const SizedBox(width: 4)],
            ),
      body: KeyedSubtree(
        key: _kCuerpo,
        child: BandejaPivotsScreen(
          repo: widget.bandeja,
          embebida: true,
          encabezado: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.embebida && widget.verPagos)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(padding: const EdgeInsets.only(bottom: 12), child: _pills(p)),
                ),
              const BannerAyuda(
                clave: 'ayuda.novedades',
                titulo: '¿Qué hay en Novedades?',
                texto: 'Lo que viene en los próximos días (eventos, cumpleaños y fiestas), tus tareas, los cursos nuevos y tus notificaciones.',
                // 12 px hasta la sección de abajo, como en Tareas y Contenidos
                // (Victor, 2026-12-11: la tarjeta quedaba muy lejos).
                margenAbajo: 12,
                pasos: [
                  (Symbols.event_rounded, 'Toca un evento para ver quiénes van y responder si vas.'),
                  (Symbols.checklist_rounded, 'Tus tareas y las que hay para tomar están también en la pestaña Tareas.'),
                  (Symbols.payments_rounded, 'En Pagos ves tus pagos y suscripciones.'),
                ],
              ),
              _SeccionEventos(eventos: widget.eventos, alCrearSocial: widget.alCrearSocial, alCrearEvento: widget.alCrearEvento),
              // Lo que toca devolver a la liga (Victor, 2026-12-07).
              LoQueTienesDeLaLiga(sesion: s, soloAvisos: true),
              _SeccionTareas(repo: widget.tareas, alVerTodas: _abrirTareas),
              if (_cursos.nuevosLista.isNotEmpty) ...[
                EncabezadoSeccion(titulo: 'Cursos nuevos', icono: Symbols.school_rounded, cantidad: _cursos.nuevosLista.length),
                for (final c in _cursos.nuevosLista.take(3))
                  Card(
                    margin: const EdgeInsets.only(top: 8),
                    child: ListTile(
                      leading: Icon(Symbols.school_rounded, color: p.marcaTexto),
                      title: Text(
                        c.$2,
                        style: TextStyle(fontWeight: FontWeight.w600, color: p.texto),
                      ),
                      subtitle: Text('Nuevo · míralo en Progreso, en Cursos', style: TextStyle(color: p.textoSecundario)),
                      trailing: Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
                      onTap: _irACursos,
                    ),
                  ),
                const SizedBox(height: 16),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Tareas en Novedades (Victor, 2026-11-26): las que tomaste y las que hay
/// para tomar.
class _SeccionTareas extends StatelessWidget {
  const _SeccionTareas({required this.repo, required this.alVerTodas});
  final TareasRepo repo;
  final VoidCallback alVerTodas;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        final mias = repo.mias.where((m) => !m.terminada).toList();
        final libres = repo.disponibles;
        if (mias.isEmpty && libres.isEmpty) return const SizedBox.shrink();
        Widget fila(Tarea t, String sub, {MiTarea? mia}) => Card(
          margin: const EdgeInsets.only(top: 8),
          child: ListTile(
            leading: Icon(Symbols.checklist, color: p.marcaTexto),
            title: Text(
              t.titulo,
              style: TextStyle(fontWeight: FontWeight.w600, color: p.texto),
            ),
            subtitle: Text(sub, style: TextStyle(color: p.textoSecundario)),
            trailing: Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
            onTap: () => SubAjustes.abrir<void>(context, TareaScreen(repo: repo, tarea: t, mia: mia)),
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EncabezadoSeccion(titulo: 'Tareas', icono: Symbols.checklist, cantidad: mias.length + libres.length),
            for (final m in mias.take(3)) fila(m.tarea, m.enRevision ? 'Tomada por ti · en revisión' : 'Tomada por ti · ${textoVence(m.vence)}', mia: m),
            for (final t in libres.take(3)) fila(t, t.puntos > 0 ? 'Para tomar · ${t.puntos} puntos' : 'Para tomar'),
            if (mias.length + libres.length > 6 || libres.length > 3)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(onPressed: alVerTodas, child: const Text('Ver todas las tareas')),
              ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }
}

/// Próximos eventos arriba de Novedades (Victor, 2026-11-20): los de la
/// próxima semana, los cumpleaños de los próximos 10 días y las fiestas. Para
/// quien puede crear eventos, un botón fijo (sin botón flotante): un Pivot usa
/// Nuevo evento (que incluye Social o fiesta); un Pivot solo de fiestas, el
/// asistente de fiestas.
class _SeccionEventos extends StatelessWidget {
  const _SeccionEventos({required this.eventos, this.alCrearSocial, this.alCrearEvento});
  final EventosRepo eventos;
  final void Function(Map r)? alCrearSocial;
  final void Function(Object r)? alCrearEvento;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return ListenableBuilder(
      listenable: eventos,
      builder: (context, _) {
        final hoy = Fechas.hoy();
        final finSemana = hoy.add(const Duration(days: 8));
        final proximos = eventos.eventos.where((e) => !e.fecha.isBefore(hoy)).toList()..sort((a, b) => a.fecha.compareTo(b.fecha));
        final semana = proximos.where((e) => e.fecha.isBefore(finSemana)).toList();
        final fiestas = proximos.where((e) => e.tipo == kTipoSocial && !e.fecha.isBefore(finSemana)).toList();
        final cumples = eventos.cumples.where((c) => !c.fecha.isBefore(hoy) && c.fecha.difference(hoy).inDays <= 10).toList()
          ..sort((a, b) => a.fecha.compareTo(b.fecha));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Pegado a la tarjeta informativa de arriba (Victor, 2026-12-11).
            EncabezadoSeccion(titulo: 'Próximos 7 días', icono: Symbols.event_rounded, cantidad: semana.isEmpty ? null : semana.length, arriba: 0),
            // Sin eventos esta semana y sin nada que crear acá: la tarjeta sin
            // botón (Victor, 2026-12-17).
            if (semana.isEmpty)
              TarjetaCrear(
                icono: Symbols.event_rounded,
                seccion: 'eventos',
                titulo: 'No hay eventos en los próximos 7 días',
                texto: 'Aquí aparecen los entrenamientos, partidos y fiestas de la semana.',
              ),
            for (final e in semana) _fila(context, p, e),
            // Crear un evento pasó al «+» del Calendario (QA 2026-11-27).
            if (cumples.isNotEmpty) ...[
              EncabezadoSeccion(titulo: 'Cumpleaños', icono: Symbols.cake_rounded, cantidad: cumples.length),
              // Igual que en el timeline (Victor, 2026-11-22).
              for (final c in cumples)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TarjetaCumple(cumple: c),
                ),
            ],
            if (fiestas.isNotEmpty) ...[
              EncabezadoSeccion(titulo: 'Fiestas y eventos sociales', icono: Symbols.celebration_rounded, cantidad: fiestas.length),
              for (final e in fiestas) _fila(context, p, e),
            ],
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }

  Widget _fila(BuildContext context, PivotPaleta p, Evento e) {
    // Fiestas con el fondo y la animación del timeline (Victor, 2026-11-22).
    if (e.socialFestivo && e.socialSorpresa == null && !e.cancelado) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: FondoFestivo(
          clave: e.socialIcono ?? '',
          animada: !e.finalizado,
          child: Builder(
            builder: (c) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _tile(c, c.pivot, e),
                _RuletaPendiente(eventos: eventos, evento: e),
              ],
            ),
          ),
        ),
      );
    }
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _tile(context, p, e),
          _RuletaPendiente(eventos: eventos, evento: e),
        ],
      ),
    );
  }

  /// Fecha en un bloque (día y número) en vez de un ícono (Victor, 2026-12-05).
  Widget _tile(BuildContext context, PivotPaleta p, Evento e) => InkWell(
    borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetalleScreen(repo: eventos, eventoId: e.id),
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Column(
              children: [
                Text(
                  Fechas.diaCorto(e.fecha).toUpperCase(),
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: p.marcaTexto),
                ),
                Text(
                  '${e.fecha.day}',
                  style: TextStyle(fontSize: 22, height: 1.1, fontWeight: FontWeight.w800, color: p.texto),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.tipo == kTipoSocial ? (e.socialTitulo ?? e.lugar) : etiquetaTipoEvento(e.tipo),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.texto),
                ),
                const SizedBox(height: 2),
                Text(
                  [e.rangoHorario, if (e.lugar.isNotEmpty && e.tipo != kTipoSocial) e.lugar].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: p.textoSecundario),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// En Novedades, dentro de la fiesta: «Girar mi ruleta» cuando el sorteo del
/// amigo secreto ya se hizo y todavía no la giraste (Victor, 2026-12-05).
class _RuletaPendiente extends StatefulWidget {
  const _RuletaPendiente({required this.eventos, required this.evento});
  final EventosRepo eventos;
  final Evento evento;

  @override
  State<_RuletaPendiente> createState() => _RuletaPendienteState();
}

class _RuletaPendienteState extends State<_RuletaPendiente> {
  SocialRepo? _repo;

  @override
  void initState() {
    super.initState();
    final ev = widget.evento;
    if (!RuletasPendientes.esSocialActivo(ev)) return;
    final s = widget.eventos.sesion;
    _repo = SocialRepo.miembro(s.api, idEvento: ev.id, adminToken: s.adminToken);
    RuletasPendientes.revisar(widget.eventos);
  }

  /// Después de girar: se confirma con el servidor y se apagan el punto y el botón.
  Future<void> _cargar() async {
    try {
      final e = await _repo!.cargar();
      guardarEstadoSocial(widget.evento.id, e);
      RuletasPendientes.marcar(widget.evento.id, e.modulo('amigoSecreto') && e.estadoAmigo == 'por_revelar');
      RuletasPendientes.marcarPreguntasDe(widget.evento.id, e);
      await RuletasPendientes.marcarRespuestas(widget.evento.id, e);
      RuletasPendientes.marcarFaltas(widget.evento.id, e);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([RuletasPendientes.ids, RuletasPendientes.preguntas, RuletasPendientes.respuestas, RuletasPendientes.faltas, versionSocial]),
    builder: (context, _) {
      final listo = _repo != null && RuletasPendientes.ids.value.contains(widget.evento.id);
      // Preguntas del amigo secreto sin responder, mías o de mis invitadxs
      // (Victor, 2026-12-06 y 2026-12-16).
      final est = estadosSociales[widget.evento.id];
      final activo = _repo != null && est != null && RuletasPendientes.preguntas.value.contains(widget.evento.id);
      final mias = activo ? est.preguntasSinResponder : 0;
      final invitadxs = activo
          ? [
              for (final x in est.invitadxsConPreguntas)
                if ((x['pendientes'] as num? ?? 0) > 0) x,
            ]
          : const <Map<String, dynamic>>[];
      final filaPreguntas = AnimatedSize(
        duration: Movimiento.medio,
        curve: Movimiento.curva,
        alignment: Alignment.topCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (mias > 0) _avisoPregunta(context, texto: textoPreguntasSinResponder(mias), accion: 'amigo:responder'),
            for (final x in invitadxs)
              _avisoPregunta(
                context,
                texto: textoInvitadxPreguntas('${x['nombre'] ?? ''}'),
                accion: 'amigo:invitadx&inv=${Uri.encodeComponent('${x['id'] ?? ''}')}',
              ),
          ],
        ),
      );
      // Te respondieron (Victor, 2026-12-06): con punto hasta que abras la ficha de tu amigo.
      final respondio = _repo != null && est != null && est.ficha != null && RuletasPendientes.respuestas.value.contains(widget.evento.id);
      final filaRespuesta = AnimatedSize(
        duration: Movimiento.medio,
        curve: Movimiento.curva,
        alignment: Alignment.topCenter,
        child: !respondio
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(color: context.pivot.marca, shape: BoxShape.circle),
                    ),
                    Expanded(
                      child: Text('Tu amigo secreto te respondió.', style: TextStyle(fontSize: 13, color: context.pivot.texto)),
                    ),
                    FilledButton.tonal(
                      onPressed: () =>
                          abrirAmigoDetalle(context, ficha: est.ficha!, idEvento: est.idEvento, tope: est.topeAmigo, repo: _repo, alCambiar: _cargar),
                      child: const Text('Ver'),
                    ),
                  ],
                ),
              ),
      );
      // Lo que te falta completar de la fiesta, con punto (Victor, 2026-12-06).
      final faltan = _repo == null || est == null || !RuletasPendientes.faltas.value.contains(widget.evento.id)
          ? const <(IconData, String, String, String)>[]
          : PendientesFiesta.pendientes(est);
      final filasFaltan = AnimatedSize(
        duration: Movimiento.medio,
        curve: Movimiento.curva,
        alignment: Alignment.topCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final f in faltan)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(color: context.pivot.marca, shape: BoxShape.circle),
                    ),
                    Expanded(
                      child: Text(f.$2, style: TextStyle(fontSize: 13, color: context.pivot.texto)),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => DetalleScreen(repo: widget.eventos, eventoId: widget.evento.id),
                        ),
                      ),
                      child: Text(f.$3),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
      return Column(mainAxisSize: MainAxisSize.min, children: [_ruleta(context, listo), filaPreguntas, filaRespuesta, filasFaltan]);
    },
  );

  /// Aviso de preguntas sin responder en la card del evento: al tocarlo abre
  /// el evento y la ventana de responder (Victor, 2026-12-16).
  Widget _avisoPregunta(BuildContext context, {required String texto, required String accion}) {
    final p = context.pivot;
    void abrir() => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DetalleScreen(repo: widget.eventos, eventoId: widget.evento.id, accionSocial: accion),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        onTap: abrir,
        child: Row(
          children: [
            Container(
              width: 9,
              height: 9,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(color: p.marca, shape: BoxShape.circle),
            ),
            Expanded(
              child: Text(texto, style: TextStyle(fontSize: 13, color: p.texto)),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(onPressed: abrir, child: const Text('Responder')),
          ],
        ),
      ),
    );
  }

  Widget _ruleta(BuildContext context, bool listo) {
    return AnimatedSize(
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      alignment: Alignment.topCenter,
      child: !listo
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Row(
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(color: context.pivot.marca, shape: BoxShape.circle),
                  ),
                  Expanded(
                    child: Text('Tu ruleta del amigo secreto está lista.', style: TextStyle(fontSize: 13, color: context.pivot.texto)),
                  ),
                  FilledButton.icon(
                    onPressed: () async {
                      final estado = estadosSociales[widget.evento.id] ?? await _repo!.cargar();
                      if (!context.mounted) return;
                      await girarRuletaAmigo(context, repo: _repo!, estado: estado, alCambiar: _cargar);
                    },
                    icon: const Icon(Symbols.casino_rounded, size: 18),
                    label: const Text('Girar'),
                  ),
                ],
              ),
            ),
    );
  }
}
