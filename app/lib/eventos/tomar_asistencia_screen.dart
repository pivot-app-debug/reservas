import 'package:flutter/material.dart';

import '../core/campo_busqueda.dart';
import '../core/config_liga.dart';
import '../core/fechas.dart';
import '../core/tema.dart';
import 'eventos_repo.dart';
import 'modelos.dart';
import 'widgets_comunes.dart';
import '../core/vidrio.dart';
import '../core/esqueleto.dart';
import '../core/movimiento.dart';
import '../core/encabezado_seccion.dart';
import '../core/espacio_barra.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/grupo_conectado.dart';
import '../core/flotante.dart';
import '../core/toast.dart';

/// "Tomar asistencia" (solo admins, desde que el evento empieza). Mismo
/// comportamiento que la subpantalla de la web (`_evAbrirMarcarAsistencia()`):
/// equipo completo con buscador, activos arriba e "Inactivxs" abajo, y por
/// persona "A horario" / "Tarde" (tocar la opción marcada la quita).
class TomarAsistenciaScreen extends StatefulWidget {
  const TomarAsistenciaScreen({super.key, required this.repo, required this.eventoId});
  final EventosRepo repo;
  final String eventoId;

  @override
  State<TomarAsistenciaScreen> createState() => _TomarAsistenciaScreenState();
}

class _TomarAsistenciaScreenState extends State<TomarAsistenciaScreen> {
  List<MiembroRoster>? _roster;
  String? _error;
  final _buscar = TextEditingController();
  String _busqueda = '';

  @override
  void dispose() {
    widget.repo.cola.removeListener(_alCambiarCola);
    _buscar.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    widget.repo.cola.addListener(_alCambiarCola);
    _cargar();
  }

  /// El aviso de "sin señal" sale una sola vez por pantalla.
  bool _avisoSinSenal = false;

  /// Avisa cuando un cambio queda guardado en el teléfono por falta de red
  /// (Victor, 2026-12-16).
  void _alCambiarCola() {
    if (!mounted || _avisoSinSenal) return;
    final cola = widget.repo.cola;
    if (!cola.sinConexion || cola.pendientes == 0) return;
    _avisoSinSenal = true;
    Avisos(context).mostrar('Sin señal: la asistencia se guarda en el teléfono y se sube sola cuando vuelva la conexión.');
  }

  Future<void> _cargar() async {
    setState(() => _error = null);
    // Primero la lista guardada en el teléfono: aparece al instante aunque no
    // haya señal (bug, Victor 2026-11-16: sin conexión no cargaba).
    final guardado = await widget.repo.rosterGuardado();
    if (guardado != null && mounted && _roster == null) setState(() => _roster = guardado);
    try {
      final r = await widget.repo.roster(forzar: true);
      if (mounted) setState(() => _roster = r);
    } catch (_) {
      // Con la lista guardada en pantalla, se sigue; sin ella, el error.
      if (mounted && _roster == null) {
        setState(() => _error = 'Sin señal y todavía no hay una lista guardada del equipo. Abre la app una vez con conexión.');
      }
    }
  }

  Future<void> _marcar(Evento ev, Persona persona, EstadoReal? estado) async {
    try {
      // La repo aplica la marca en la pantalla al instante y la guarda en la
      // cola; la subida sigue en segundo plano (Victor, 2026-12-16).
      await widget.repo.marcarReal(ev, persona, estado);
    } catch (e) {
      if (mounted) Avisos(context).mostrar(e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return ListenableBuilder(
      listenable: widget.repo,
      builder: (context, _) {
        final ev = widget.repo.porId(widget.eventoId);
        if (ev == null) {
          return Scaffold(
            extendBodyBehindAppBar: true,
            appBar: BarraPivot(),
            body: const Center(child: Text('No encontramos este evento.')),
          );
        }
        final marcados = {for (final a in ev.asistentes) a.persona.username.trim().toUpperCase(): a.estado};
        return Scaffold(
          extendBodyBehindAppBar: true,
          appBar: BarraPivot(
            // El buscador va en la barra en vez del título (Victor, 2026-12-16).
            title: CampoBusquedaBarra(controller: _buscar, hint: 'Buscar en personas', autofocus: false, onChanged: (v) => setState(() => _busqueda = v)),
            actions: [
              // El contador va en el pill de las acciones, sin otro pill adentro
              // (estilo nuevo, Victor, 2026-12-16).
              AnimatedSwitcher(
                duration: Movimiento.corto,
                transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                child: Padding(
                  key: ValueKey(marcados.length),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    '${marcados.length} ${marcados.length == 1 ? 'presente' : 'presentes'}',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.texto),
                  ),
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 8),
                child: Text('${ev.tipo} · ${Fechas.encabezado(ev.fecha)} · ${ev.horaInicio}', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
              ),
              _AvisoTolerancia(ev: ev, minutos: ConfigLiga.de(widget.repo.sesion).toleranciaMin),
              // Las filas se desvanecen en el borde de arriba en vez de cortarse
              // (Victor, 2026-12-17).
              Expanded(child: FundidoArriba(child: _lista(context, ev, marcados))),
            ],
          ),
        );
      },
    );
  }

  Widget _lista(BuildContext context, Evento ev, Map<String, EstadoReal> marcados) {
    final p = context.pivot;
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _cargar, child: const Text('Reintentar')),
          ],
        ),
      );
    }
    if (_roster == null) return const Esqueleto(forma: FormaEsqueleto.lista);
    final q = _busqueda.trim().toLowerCase();
    bool coincide(MiembroRoster m) => q.isEmpty || m.persona.nombreMostrar.toLowerCase().contains(q) || m.persona.username.toLowerCase().contains(q);
    // Arriba van solo quienes dijeron "Asistiré" a este evento; el resto del
    // equipo va abajo (Victor, 2026-12-16).
    final dijeron = {
      for (final r in ev.rsvps)
        if (r.estado == EstadoRsvp.asistire) r.persona.username.trim().toUpperCase(),
    };
    final asistiran = q.isEmpty ? _roster!.where((m) => dijeron.contains(m.persona.username.trim().toUpperCase())).toList() : const <MiembroRoster>[];
    final activos = _roster!.where((m) => !m.inactivo && coincide(m) && !asistiran.contains(m)).toList();
    final inactivos = _roster!.where((m) => m.inactivo && coincide(m) && !asistiran.contains(m)).toList();
    if (_roster!.isEmpty) {
      // Sin nadie en el equipo: la tarjeta sin botón (Victor, 2026-12-17).
      return ListView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, aireAbajo(context)),
        children: [
          TarjetaCrear(
            icono: Symbols.groups_rounded,
            seccion: 'eventos',
            titulo: 'No hay personas aún registradas',
            texto: 'Cuando el equipo sume personas, van a aparecer aquí para marcar la asistencia.',
          ),
        ],
      );
    }
    if (asistiran.isEmpty && activos.isEmpty && inactivos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'No hay resultados con esos filtros',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textoSecundario),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () {
                  _buscar.clear();
                  setState(() => _busqueda = '');
                },
                child: const Text('Quitar búsqueda'),
              ),
            ],
          ),
        ),
      );
    }
    return ListView(
      // El aire de abajo deja ver a las últimas personas por encima de la barra
      // flotante; sin él la lista no podía deslizarse hasta el final
      // (Victor, 2026-12-17).
      padding: EdgeInsets.fromLTRB(16, 16, 16, aireAbajo(context)),
      children: [
        if (asistiran.isNotEmpty) ...[_separador(p, 'Dijeron que asistirán'), for (final m in asistiran) _fila(context, ev, m, marcados)],
        if (asistiran.isNotEmpty) _separador(p, 'Resto del equipo'),
        for (final m in activos) _fila(context, ev, m, marcados),
        if (inactivos.isNotEmpty) ...[
          // Título chico sin líneas (estilo expresivo, 2026-12-11).
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
            child: Text('INACTIVXS', style: PivotEstilos.tituloSeccion(p)),
          ),
          for (final m in inactivos) _fila(context, ev, m, marcados),
        ],
      ],
    );
  }

  // Título chico en mayúsculas, sin líneas a los lados (estilo expresivo,
  // 2026-12-11).
  Widget _separador(PivotPaleta p, String texto) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
    child: Text(texto.toUpperCase(), style: PivotEstilos.tituloSeccion(p)),
  );

  Widget _fila(BuildContext context, Evento ev, MiembroRoster m, Map<String, EstadoReal> marcados) {
    final p = context.pivot;
    final actual = marcados[m.persona.username.trim().toUpperCase()];
    // Su respuesta previa (RSVP), como ayuda al pasar lista.
    Rsvp? rsvp;
    for (final r in ev.rsvps) {
      if (r.persona.username.trim().toUpperCase() == m.persona.username.trim().toUpperCase()) rsvp = r;
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          AvatarPersona(nombre: m.persona.nombreMostrar, foto: m.persona.fotoPerfil, tamano: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.persona.nombreMostrar,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w600, color: p.texto),
                ),
                if (rsvp != null) Text('Respondió: ${rsvp.estado.valor}', style: TextStyle(fontSize: 12, color: p.textoSecundario)),
              ],
            ),
          ),
          GrupoConectado<EstadoReal>(
            emptySelectionAllowed: true,
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
            segments: [for (final e in EstadoReal.values) ButtonSegment(value: e, label: Text(e.etiqueta))],
            selected: {?actual},
            onSelectionChanged: (s) => _marcar(ev, m.persona, s.isEmpty ? null : s.first),
          ),
        ],
      ),
    );
  }
}

/// Pasada la tolerancia de llegada (Mi Liga → reglas), sugiere marcar
/// "Tarde" a quien llega ahora. Nunca marca nada solo.
class _AvisoTolerancia extends StatelessWidget {
  const _AvisoTolerancia({required this.ev, required this.minutos});
  final Evento ev;
  final int minutos;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final hm = ev.horaInicio.split(':');
    final h = int.tryParse(hm.first), m = hm.length > 1 ? int.tryParse(hm[1]) : 0;
    if (h == null || m == null || minutos <= 0) return const SizedBox.shrink();
    final inicio = DateTime(ev.fecha.year, ev.fecha.month, ev.fecha.day, h, m);
    final ahora = DateTime.now();
    final limite = inicio.add(Duration(minutes: minutos));
    if (ahora.isBefore(limite) || ahora.difference(inicio).inHours >= 6) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
        child: Row(
          children: [
            Icon(Symbols.schedule_rounded, size: 18, color: p.sobreSuave),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Ya pasaron los $minutos minutos de tolerancia. A quien llegue ahora, sugerimos marcarlo Tarde.',
                style: TextStyle(fontSize: 13, color: p.sobreSuave),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
