import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../ajustes/componentes.dart' show SubAjustes;
import '../core/banner_ayuda.dart';
import '../core/encabezado_seccion.dart' show TarjetaCrear;
import '../core/fechas.dart';
import '../core/tema.dart';
import '../sesion/sesion.dart';
import 'eventos_repo.dart';
import 'modelos.dart' show Evento;
import 'partido_juego.dart' show PartidoCoachingScreen;
import 'widgets_comunes.dart' show AvatarPersona, Etiqueta;
import '../core/movimiento.dart';
import '../core/vidrio.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../core/grupo_conectado.dart';

/// Partidos del equipo, parte 1 (Victor, 2026-11-28; solo roller derby): en un
/// evento «Partido» cada persona se postula hasta la fecha límite y el equipo
/// técnico arma el roster con posiciones y lo anuncia. Con la postulación
/// abierta, el evento no muestra «Asistiré»: quien queda en el roster lo marca
/// al anunciarse.

/// «¿Cómo funciona un partido?», plegado, en el evento y al abrir la postulación.
class ComoFuncionaPartido extends StatelessWidget {
  const ComoFuncionaPartido({super.key});

  @override
  Widget build(BuildContext context) => const BannerAyuda(
    clave: 'ayuda.partido',
    titulo: '¿Cómo funciona un partido?',
    texto: 'En un partido no se marca "Asistiré": te postulas y el equipo técnico arma el roster.',
    pasos: [
      (Symbols.how_to_reg_rounded, 'Responde "Me postulo" o "No puedo" antes de la fecha límite. Puedes cambiar tu respuesta mientras esté abierta.'),
      (Symbols.lock_clock_rounded, 'Al pasar la fecha límite se cierra la postulación y el equipo técnico elige quién juega.'),
      (Symbols.sports_rounded, 'El equipo técnico define la posición de cada persona (Jammer, Blocker o Pivot) y quién va de suplente.'),
      (Symbols.campaign_rounded, 'Cuando se anuncia el roster te llega un aviso con tu posición, o el aviso de que esta vez no quedaste.'),
      (Symbols.event_available_rounded, 'Jugar el partido cuenta como asistencia: al día siguiente quedas con "A tiempo".'),
    ],
  );
}

/// Eventos con postulación de partido (el detalle oculta «Tu asistencia»).
final partidosConPostulacion = ValueNotifier<Set<String>>(const {});

class PersonaPartido {
  PersonaPartido(Map m)
    : username = '${m['username']}',
      nombre = '${m['nombre'] ?? m['username']}',
      foto = '${m['foto'] ?? ''}',
      respuesta = m['respuesta']?.toString(),
      nota = '${m['nota'] ?? ''}',
      enRoster = m['enRoster'] == true,
      posiciones = [for (final x in (m['posiciones'] as List? ?? const [])) '$x'],
      suplente = m['suplente'] == true;
  final String username, nombre, foto, nota;
  final String? respuesta;
  bool enRoster, suplente;
  List<String> posiciones;

  Map<String, Object?> json() => {'username': username, 'enRoster': enRoster, 'posiciones': posiciones, 'suplente': suplente};
}

class DatosPartido {
  DatosPartido(Map<String, dynamic> r)
    : configurado = r['configurado'] == true,
      puedeGestionar = r['puedeGestionar'] == true,
      puedoPostular = r['puedoPostular'] == true,
      posicionesPosibles = [
        for (final x in (r['posiciones'] as List? ?? const ['Jammer', 'Blocker', 'Pivot'])) '$x',
      ],
      rival = '${(r['partido'] as Map?)?['rival'] ?? ''}',
      equipo = (r['partido'] as Map?)?['equipo']?.toString(),
      limite = DateTime.tryParse('${(r['partido'] as Map?)?['limite'] ?? ''}')?.toLocal(),
      cupo = ((r['partido'] as Map?)?['cupo'] as num?)?.toInt() ?? 14,
      estado = '${(r['partido'] as Map?)?['estado'] ?? 'abierto'}',
      abierto = (r['partido'] as Map?)?['abierto'] == true,
      mia = r['mia'] is Map ? PersonaPartido(r['mia'] as Map) : null,
      conteo = Map<String, int>.from({for (final e in ((r['conteo'] as Map?) ?? const {}).entries) '${e.key}': (e.value as num).toInt()}),
      roster = [for (final x in (r['roster'] as List? ?? const [])) PersonaPartido(x as Map)],
      personas = r['personas'] is List ? [for (final x in r['personas'] as List) PersonaPartido(x as Map)] : null;

  final bool configurado, puedeGestionar, puedoPostular, abierto;
  final List<String> posicionesPosibles;
  final String rival, estado;
  final String? equipo;
  final DateTime? limite;
  final int cupo;
  final PersonaPartido? mia;
  final Map<String, int> conteo;
  final List<PersonaPartido> roster;
  final List<PersonaPartido>? personas;
  bool get anunciado => estado == 'anunciado';
}

Future<DatosPartido> cargarPartido(Sesion s, String idEvento) async {
  final r = await s.api.get('getPartido', {'idEvento': idEvento, 'adminToken': s.adminToken});
  if (r['exito'] != true) throw Exception(r['error'] ?? 'No se pudo cargar el partido.');
  final d = DatosPartido(r);
  final set = {...partidosConPostulacion.value};
  d.configurado ? set.add(idEvento) : set.remove(idEvento);
  if (!setEquals(set, partidosConPostulacion.value)) partidosConPostulacion.value = set;
  return d;
}

Future<String?> accionPartido(Sesion s, String idEvento, String accion, [Map<String, Object?> datos = const {}]) async {
  final r = await s.api.post('adminPartido', {'idEvento': idEvento, 'accion': accion, 'adminToken': s.adminToken, 'datos': jsonEncode(datos)});
  return r['exito'] == true ? null : '${r['error'] ?? 'No se pudo guardar.'}';
}

String _textoLimite(DateTime d) => '${Fechas.dia(d).toLowerCase()} ${Fechas.corta(d)} a las ${Fechas.hora(d)}';

/// Bloque del partido en el detalle del evento.
class PartidoEnEvento extends StatefulWidget {
  const PartidoEnEvento({super.key, required this.repo, required this.evento});
  final EventosRepo repo;
  final Evento evento;

  @override
  State<PartidoEnEvento> createState() => _PartidoEnEventoState();
}

class _PartidoEnEventoState extends State<PartidoEnEvento> {
  DatosPartido? _d;
  String? _error;
  bool _guardando = false;

  Sesion get s => widget.repo.sesion;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final d = await cargarPartido(s, widget.evento.id);
      if (mounted) setState(() => (_d = d, _error = null));
    } catch (e) {
      if (mounted) setState(() => _error = '$e'.replaceFirst('Exception: ', ''));
    }
  }

  void _avisar(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _responder(String respuesta) async {
    setState(() => _guardando = true);
    try {
      final r = await s.api.post('partidoResponder', {'idEvento': widget.evento.id, 'respuesta': respuesta});
      if (r['exito'] != true) _avisar('${r['error'] ?? 'No se pudo guardar.'}');
      await _cargar();
    } catch (e) {
      _avisar('Sin conexión: intenta de nuevo.');
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _abrirConfig() async {
    final ok = await SubAjustes.abrir<bool>(context, ConfigPartidoScreen(sesion: s, evento: widget.evento, datos: _d));
    if (ok == true) {
      await _cargar();
      if (mounted) _avisar(_d?.configurado == true ? 'Listo: el equipo ya puede postularse.' : 'Cambios guardados.');
    }
  }

  Future<void> _abrirRoster() async {
    await SubAjustes.abrir<void>(context, RosterPartidoScreen(sesion: s, evento: widget.evento));
    await _cargar();
  }

  Future<void> _anunciar() async {
    final d = _d!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(d.anunciado ? '¿Anunciar los cambios?' : '¿Anunciar el roster?'),
        content: Text(
          d.anunciado ? 'Le avisamos a quienes están en el roster que cambió.' : 'A quienes quedaron les llega su posición y quedan con "Asistiré". A quienes se postularon y no quedaron les avisamos que ya está el roster. La postulación se cierra.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Anunciar')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _guardando = true);
    final err = await accionPartido(s, widget.evento.id, 'anunciar');
    if (!mounted) return;
    setState(() => _guardando = false);
    if (err != null) return _avisar(err);
    _avisar('Roster anunciado.');
    await _cargar();
    widget.repo.cargar(forzar: true);
  }

  Future<void> _cerrarOAbrir() async {
    final d = _d!;
    if (d.abierto) {
      final err = await accionPartido(s, widget.evento.id, 'cerrar');
      if (err != null) return _avisar(err);
      _avisar('Postulación cerrada.');
    } else {
      final fecha = await _elegirLimite(context, widget.evento, null);
      if (fecha == null) return;
      final err = await accionPartido(s, widget.evento.id, 'reabrir', {'limite': fecha.toUtc().toIso8601String()});
      if (err != null) return _avisar(err);
      _avisar('Postulación abierta otra vez.');
    }
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final d = _d;
    return AnimatedSize(
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: d == null
            ? (_error == null ? const SizedBox(height: 4, width: double.infinity) : Text(_error!, style: TextStyle(color: p.textoSecundario)))
            : !d.configurado
            ? (d.puedeGestionar
                  ? TarjetaCrear(
                      icono: Symbols.sports_rounded,
                      titulo: 'Abre la postulación',
                      texto: 'Pon contra quién juegan, qué equipo juega y hasta cuándo postularse. Le avisamos al equipo.',
                      boton: 'Abrir la postulación',
                      alTocar: _abrirConfig,
                      seccion: 'entrenamientos',
                    )
                  : const SizedBox(width: double.infinity))
            : _vista(context, d, p),
      ),
    );
  }

  Widget _vista(BuildContext context, DatosPartido d, PivotPaleta p) {
    final estado = d.anunciado
        ? 'Roster anunciado'
        : d.abierto
        ? (d.limite == null ? 'Postulación abierta' : 'Hasta el ${Fechas.corta(d.limite!)}')
        : 'Postulación cerrada';
    final mia = d.mia;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [const ComoFuncionaPartido(), _tarjeta(context, d, p, estado, mia)]);
  }

  Widget _tarjeta(BuildContext context, DatosPartido d, PivotPaleta p, String estado, PersonaPartido? mia) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.grande)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Contra ${d.rival}',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.texto),
                ),
              ),
              if (d.puedeGestionar)
                PopupMenuButton<String>(
                  tooltip: 'Opciones del partido',
                  onSelected: (v) => switch (v) {
                    'datos' => _abrirConfig(),
                    _ => _cerrarOAbrir(),
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'datos', child: Text('Editar datos del partido')),
                    if (!d.anunciado) PopupMenuItem(value: 'estado', child: Text(d.abierto ? 'Cerrar la postulación ya' : 'Abrir la postulación otra vez')),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Etiqueta(texto: d.equipo ?? 'Toda la liga', icono: Symbols.groups_rounded),
              Etiqueta(texto: estado, icono: d.anunciado ? Symbols.campaign_rounded : Symbols.schedule_rounded, apagada: !d.abierto && !d.anunciado),
            ],
          ),
          // Tu lugar en el roster (después del anuncio).
          if (d.anunciado && mia != null && d.puedoPostular) ...[const SizedBox(height: 14), _miRoster(mia, p)],
          // Tu postulación.
          if (!d.anunciado && d.puedoPostular) ...[
            const SizedBox(height: 14),
            Text(
              '¿Quieres jugar?',
              style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: GrupoConectado<String>(
                emptySelectionAllowed: true,
                segments: const [
                  ButtonSegment(value: 'postulo', label: Text('Me postulo')),
                  ButtonSegment(value: 'no', label: Text('No puedo')),
                ],
                selected: {?mia?.respuesta},
                onSelectionChanged: !d.abierto || _guardando
                    ? null
                    : (sel) {
                        if (sel.isNotEmpty) _responder(sel.first);
                      },
              ),
            ),
            const SizedBox(height: 8),
            Text(
              d.abierto
                  ? (d.limite == null
                        ? 'El equipo técnico elige el roster y las posiciones.'
                        : 'Puedes cambiarla hasta el ${_textoLimite(d.limite!)}. El equipo técnico elige el roster y las posiciones.')
                  : 'La postulación cerró. El equipo técnico está armando el roster.',
              style: TextStyle(fontSize: 13, color: p.textoSecundario),
            ),
          ],
          // Equipo técnico: conteo, armar y anunciar.
          if (d.puedeGestionar) ...[
            const SizedBox(height: 14),
            Text(
              [
                '${d.conteo['postulo'] ?? 0} se postulan',
                if ((d.conteo['sinResponder'] ?? 0) > 0) '${d.conteo['sinResponder']} sin responder',
                '${d.roster.length} de ${d.cupo} en el roster',
              ].join(' · '),
              style: TextStyle(fontSize: 13.5, color: p.textoSecundario, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            // Coaching del partido (parte 2): antes, en vivo, números y después.
            if (d.roster.isNotEmpty) ...[
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () =>
                    SubAjustes.abrir<void>(context, PartidoCoachingScreen(sesion: s, evento: widget.evento, pestana: widget.evento.yaEmpezo ? 1 : 0)),
                icon: const Icon(Symbols.sports_score_rounded),
                label: const Text('Modo partido: estrategia, jams y faltas'),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(onPressed: _abrirRoster, icon: const Icon(Symbols.checklist_rounded), label: const Text('Armar roster')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: d.roster.isEmpty || _guardando ? null : _anunciar,
                    icon: const Icon(Symbols.campaign_rounded),
                    label: Text(d.anunciado ? 'Anunciar cambios' : 'Anunciar'),
                  ),
                ),
              ],
            ),
          ],
          if (d.roster.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(d.anunciado ? 'ROSTER' : 'ROSTER (TODAVÍA SIN ANUNCIAR)', style: PivotEstilos.tituloSeccion(p)),
            const SizedBox(height: 6),
            for (final x in [...d.roster.where((r) => !r.suplente), ...d.roster.where((r) => r.suplente)])
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: AvatarPersona(nombre: x.nombre, foto: x.foto, tamano: 36),
                title: Text(x.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text([...x.posiciones, if (x.suplente) 'Suplente'].join(' · ').ifEmpty('Sin posición')),
              ),
          ],
        ],
      ),
    );
  }

  Widget _miRoster(PersonaPartido mia, PivotPaleta p) {
    final dentro = mia.enRoster;
    const blanco = PivotPaleta.sobreSeccion;
    if (!dentro) {
      return Text(
        mia.respuesta == 'postulo' ? 'Esta vez no quedaste en el roster. Gracias por postularte.' : 'No estás en el roster de este partido.',
        style: TextStyle(color: p.textoSecundario),
      );
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(gradient: PivotPaleta.degradadoMarca, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Row(
        children: [
          const Icon(Symbols.emoji_events_rounded, color: blanco, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mia.suplente ? 'Vas como suplente' : '¡Estás en el roster!',
                  style: const TextStyle(color: blanco, fontWeight: FontWeight.w800, fontSize: 16),
                ),
                if (mia.posiciones.isNotEmpty) Text('Posición: ${mia.posiciones.join(' y ')}', style: TextStyle(color: blanco.withValues(alpha: 0.9))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

extension on String {
  String ifEmpty(String otro) => isEmpty ? otro : this;
}

/// Fecha límite: por defecto 3 días antes del partido a las 23:59.
Future<DateTime?> _elegirLimite(BuildContext context, Evento ev, DateTime? actual) async {
  final hoy = DateTime.now();
  var base = actual ?? DateTime(ev.fecha.year, ev.fecha.month, ev.fecha.day - 3, 23, 59);
  if (base.isBefore(hoy)) base = DateTime(hoy.year, hoy.month, hoy.day, 23, 59);
  final dia = await showDatePicker(
    context: context,
    initialDate: base.isAfter(ev.fecha) ? ev.fecha : base,
    firstDate: DateTime(hoy.year, hoy.month, hoy.day),
    lastDate: ev.fecha,
    helpText: 'Hasta cuándo pueden postularse',
  );
  if (dia == null || !context.mounted) return null;
  final hora = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: base.hour, minute: base.minute),
    helpText: 'Hora límite',
  );
  if (hora == null) return null;
  return DateTime(dia.year, dia.month, dia.day, hora.hour, hora.minute);
}

/// Datos del partido: rival, equipo, fecha límite y cupo.
class ConfigPartidoScreen extends StatefulWidget {
  const ConfigPartidoScreen({super.key, required this.sesion, required this.evento, this.datos});
  final Sesion sesion;
  final Evento evento;
  final DatosPartido? datos;

  @override
  State<ConfigPartidoScreen> createState() => _ConfigPartidoScreenState();
}

class _ConfigPartidoScreenState extends State<ConfigPartidoScreen> {
  late final _rival = TextEditingController(text: widget.datos?.configurado == true ? widget.datos!.rival : '');
  late String? _equipo = widget.datos?.equipo;
  late DateTime? _limite = widget.datos?.limite;
  late int _cupo = widget.datos?.configurado == true ? widget.datos!.cupo : 14;
  List<String> _equipos = const [];
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    if (_limite == null) {
      final e = widget.evento.fecha;
      final hoy = DateTime.now();
      final x = DateTime(e.year, e.month, e.day - 3, 23, 59);
      _limite = x.isBefore(hoy) ? DateTime(e.year, e.month, e.day - 1, 23, 59) : x;
      if (_limite!.isBefore(hoy)) _limite = null;
    }
    widget.sesion.api
        .get('getTiers', {'adminToken': widget.sesion.adminToken})
        .then((r) {
          if (mounted) setState(() => _equipos = [for (final t in (r['tiers'] as List? ?? const [])) '${(t as Map)['nombre']}']);
        })
        .catchError((_) {});
  }

  @override
  void dispose() {
    _rival.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_rival.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Escribe contra quién juegan.')));
      return;
    }
    setState(() => _guardando = true);
    final err = await accionPartido(widget.sesion, widget.evento.id, 'guardar', {
      'rival': _rival.text.trim(),
      'equipo': _equipo,
      'limite': _limite?.toUtc().toIso8601String(),
      'cupo': _cupo,
    });
    if (!mounted) return;
    setState(() => _guardando = false);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final nuevo = widget.datos?.configurado != true;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: Text(nuevo ? 'Abrir la postulación' : 'Datos del partido', style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 100 + MediaQuery.paddingOf(context).bottom),
        children: [
          const ComoFuncionaPartido(),
          TextField(
            controller: _rival,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Contra quién juegan', hintText: 'Nombre del equipo rival'),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String?>(
            initialValue: _equipos.contains(_equipo) ? _equipo : null,
            decoration: const InputDecoration(labelText: 'Qué equipo juega'),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('Toda la liga')),
              for (final e in _equipos) DropdownMenuItem<String?>(value: e, child: Text(e)),
            ],
            onChanged: (v) => setState(() => _equipo = v),
          ),
          const SizedBox(height: 6),
          Text('Solo esas personas pueden postularse y reciben el aviso.', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
          const SizedBox(height: 16),
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: Icon(Symbols.event_rounded, color: p.marcaTexto),
              title: const Text('Hasta cuándo pueden postularse'),
              subtitle: Text(_limite == null ? 'Sin fecha límite' : _textoLimite(_limite!)),
              trailing: const Icon(Symbols.edit_rounded),
              onTap: () async {
                final f = await _elegirLimite(context, widget.evento, _limite);
                if (f != null) setState(() => _limite = f);
              },
            ),
          ),
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: Icon(Symbols.groups_rounded, color: p.marcaTexto),
              title: const Text('Cupo del roster'),
              subtitle: const Text('WFTDA permite hasta 15 patinadores por partido.'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(onPressed: _cupo > 1 ? () => setState(() => _cupo--) : null, icon: const Icon(Symbols.remove_rounded)),
                  Text('$_cupo', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  IconButton(onPressed: _cupo < 40 ? () => setState(() => _cupo++) : null, icon: const Icon(Symbols.add_rounded)),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _guardando ? null : _guardar,
        icon: const Icon(Symbols.check_rounded),
        label: Text(nuevo ? 'Abrir y avisar al equipo' : 'Guardar'),
      ),
    );
  }
}

/// Armar el roster: quién juega, en qué posiciones y quién va de suplente.
class RosterPartidoScreen extends StatefulWidget {
  const RosterPartidoScreen({super.key, required this.sesion, required this.evento});
  final Sesion sesion;
  final Evento evento;

  @override
  State<RosterPartidoScreen> createState() => _RosterPartidoScreenState();
}

class _RosterPartidoScreenState extends State<RosterPartidoScreen> {
  DatosPartido? _d;
  final _cambiados = <String>{};
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    cargarPartido(widget.sesion, widget.evento.id).then((d) {
      if (mounted) setState(() => _d = d);
    });
  }

  static const _orden = {'postulo': 0, null: 1, 'no': 2};

  Future<bool> _guardar() async {
    final d = _d;
    if (d == null || _cambiados.isEmpty) return true;
    setState(() => _guardando = true);
    final err = await accionPartido(widget.sesion, widget.evento.id, 'roster', {
      'personas': [
        for (final x in d.personas ?? const <PersonaPartido>[])
          if (_cambiados.contains(x.username)) x.json(),
      ],
    });
    if (!mounted) return false;
    setState(() => _guardando = false);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return false;
    }
    _cambiados.clear();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final d = _d;
    final lista = [...?d?.personas]..sort((a, b) => (_orden[a.respuesta] ?? 2).compareTo(_orden[b.respuesta] ?? 2));
    final enRoster = lista.where((x) => x.enRoster).length;
    return PopScope(
      canPop: _cambiados.isEmpty,
      onPopInvokedWithResult: (hecho, _) async {
        if (hecho) return;
        final nav = Navigator.of(context);
        if (await _guardar()) nav.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          flexibleSpace: const Vidrio(child: SizedBox.expand()),
          title: const Text('Armar roster', style: TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            if (d != null)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Text(
                    '$enRoster de ${d.cupo}',
                    style: TextStyle(fontWeight: FontWeight.w800, color: enRoster > d.cupo ? p.marcaTexto : p.texto),
                  ),
                ),
              ),
          ],
        ),
        body: d == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 100 + MediaQuery.paddingOf(context).bottom),
                children: [
                  Text('Marca a quienes juegan y elige sus posiciones. El roster se ve recién cuando lo anuncias.', style: TextStyle(color: p.textoSecundario)),
                  const SizedBox(height: 10),
                  for (final x in lista) _fila(x, d, p),
                ],
              ),
        floatingActionButton: _cambiados.isEmpty
            ? null
            : FloatingActionButton.extended(
                onPressed: _guardando
                    ? null
                    : () async {
                        final nav = Navigator.of(context);
                        if (await _guardar()) nav.pop();
                      },
                icon: const Icon(Symbols.check_rounded),
                label: const Text('Guardar roster'),
              ),
      ),
    );
  }

  Widget _fila(PersonaPartido x, DatosPartido d, PivotPaleta p) {
    final respuesta = switch (x.respuesta) {
      'postulo' => 'Se postula',
      'no' => 'No puede',
      _ => 'Sin responder',
    };
    void cambio(VoidCallback f) => setState(() {
      f();
      _cambiados.add(x.username);
    });
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        children: [
          CheckboxListTile(
            value: x.enRoster,
            onChanged: (v) => cambio(() => x.enRoster = v == true),
            secondary: AvatarPersona(nombre: x.nombre, foto: x.foto, tamano: 40),
            title: Text(x.nombre, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(x.nota.isEmpty ? respuesta : '$respuesta · ${x.nota}', maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
          AnimatedSize(
            duration: Movimiento.medio,
            curve: Movimiento.curva,
            alignment: Alignment.topCenter,
            child: !x.enRoster
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final pos in d.posicionesPosibles)
                          FilterChip(
                            label: Text(pos),
                            selected: x.posiciones.contains(pos),
                            onSelected: (v) => cambio(
                              () => x.posiciones = [
                                for (final y in d.posicionesPosibles)
                                  if (y == pos ? v : x.posiciones.contains(y)) y,
                              ],
                            ),
                          ),
                        FilterChip(label: const Text('Suplente'), selected: x.suplente, onSelected: (v) => cambio(() => x.suplente = v)),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
