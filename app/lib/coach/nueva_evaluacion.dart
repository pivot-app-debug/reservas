import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../core/api.dart';
import '../core/asistente.dart';
import '../core/campo_busqueda.dart';
import '../core/espacio_barra.dart' show aireAbajo;
import '../core/movimiento.dart';
import '../core/tema.dart';
import '../core/toast.dart';
import '../eventos/widgets_comunes.dart' show AvatarPersona;
import '../sesion/sesion.dart';
import 'coach_screen.dart' show HabilidadesEvaluarScreen, EscalaDiez, QuienVe, errorCoach;

/// «Nueva evaluación» desde el botón flotante de Evaluar (Victor, 18-12-2026):
/// 1. a quién (con las sugeridas arriba), 2. sus grupos de habilidades con
/// No / Proceso / Sí, 3. feedback con nota y Guardar. Devuelve true si guardó.
Future<bool> abrirNuevaEvaluacion(
  BuildContext context, {
  required Sesion sesion,
  required List<Map<String, dynamic>> personas,
  required Set<String> sugeridas,
  Map<String, dynamic>? persona,
}) async {
  final r = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder: (_) => NuevaEvaluacionScreen(sesion: sesion, personas: personas, sugeridas: sugeridas, persona: persona),
    ),
  );
  return r == true;
}

class NuevaEvaluacionScreen extends StatefulWidget {
  const NuevaEvaluacionScreen({super.key, required this.sesion, required this.personas, required this.sugeridas, this.persona});
  final Sesion sesion;
  final List<Map<String, dynamic>> personas;
  final Set<String> sugeridas;

  /// Ya elegida (desde la página de la persona): empieza en sus habilidades
  /// y Atrás sale (Victor, 18-12-2026).
  final Map<String, dynamic>? persona;

  @override
  State<NuevaEvaluacionScreen> createState() => _NuevaEvaluacionScreenState();
}

class _NuevaEvaluacionScreenState extends State<NuevaEvaluacionScreen> {
  Sesion get s => widget.sesion;
  late int _paso = widget.persona == null ? 0 : 1;
  bool _adelante = true, _guardando = false;
  String _buscar = '', _buscarHab = '';
  late Map<String, dynamic>? _persona = widget.persona;
  int get _primerPaso => widget.persona == null ? 0 : 1;
  Map<String, String> _cambios = {};
  int? _nota;
  String _visible = 'jugadorx,';
  final _comentario = TextEditingController();
  final _busqueda = TextEditingController();
  final _busquedaHab = TextEditingController();

  @override
  void dispose() {
    _comentario.dispose();
    _busqueda.dispose();
    _busquedaHab.dispose();
    super.dispose();
  }

  String get _u => '${_persona?['username'] ?? ''}';

  void _ir(int paso) => setState(() {
    _adelante = paso > _paso;
    _paso = paso;
  });

  void _elegir(Map<String, dynamic> x) {
    if (x['username'] != _persona?['username']) {
      _cambios = {};
      _nota = null;
      _busquedaHab.clear();
      _buscarHab = '';
      _comentario.clear();
    }
    _persona = x;
    _ir(1);
  }

  Future<void> _guardar() async {
    final m = Avisos(context);
    setState(() => _guardando = true);
    try {
      for (final e in _cambios.entries) {
        final r = await s.api.post('coachGuardar', {'accion': 'evaluar', 'username': _u, 'habilidadId': e.key, 'nivel': e.value});
        if (r['exito'] == false) throw ApiException('${r['error']}');
      }
      final com = _comentario.text.trim();
      if (_nota != null || com.isNotEmpty) {
        final r = await s.api.post('coachFeedbackEvento', {
          'accion': 'guardar',
          'suelta': 'true',
          'visible': _visible,
          'items': jsonEncode([
            {'username': _u, 'tema': 'General', 'nota': _nota, 'comentario': com},
          ]),
        });
        if (r['exito'] == false) throw ApiException('${r['error']}');
      }
    } catch (e) {
      m.mostrar(errorCoach(e), error: true);
      if (mounted) setState(() => _guardando = false);
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
    m.mostrar('Evaluación de ${_persona?['nombre'] ?? 'la persona'} guardada.');
  }

  @override
  Widget build(BuildContext context) {
    final nombre = '${_persona?['nombre'] ?? ''}';
    return switch (_paso) {
      0 => Asistente(
        titulo: 'Nueva evaluación',
        indice: 0,
        total: 3,
        tituloPaso: '¿A quién evalúas?',
        clavePaso: 'persona',
        adelante: _adelante,
        alAtras: () => Navigator.of(context).pop(),
        fundido: false,
        cuerpo: _pasoPersona(context),
      ),
      1 => Asistente(
        titulo: 'Nueva evaluación',
        indice: 1 - _primerPaso,
        total: 3 - _primerPaso,
        tituloPaso: 'Habilidades',
        ayuda: 'Marca cada habilidad de $nombre: no, en proceso o sí.',
        clavePaso: 'habs-$_u',
        adelante: _adelante,
        alAtras: () => widget.persona == null ? _ir(0) : Navigator.of(context).pop(),
        textoBoton: 'Continuar',
        alContinuar: () => _ir(2),
        // El buscador queda fijo y el difuminado va debajo de él, como en el
        // paso 1 (Victor, 18-12-2026).
        fundido: false,
        cuerpo: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: CampoBusqueda(
                controller: _busquedaHab,
                hint: 'Buscar en habilidades',
                onChanged: (v) => setState(() => _buscarHab = v),
                onLimpiar: () => setState(() => _buscarHab = ''),
              ),
            ),
            Expanded(
              child: FundidoArriba(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, aireAbajo(context)),
                  children: [
                    HabilidadesEvaluarScreen(
                      key: ValueKey('habs:$_u'),
                      sesion: s,
                      username: _u,
                      nombre: nombre,
                      cambiosIniciales: _cambios,
                      embebida: true,
                      consulta: _buscarHab,
                      alCambiar: () => setState(() {}),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      _ => Asistente(
        titulo: 'Nueva evaluación',
        indice: 2 - _primerPaso,
        total: 3 - _primerPaso,
        tituloPaso: 'Feedback',
        ayuda: 'Opcional: una nota y un comentario para $nombre.',
        clavePaso: 'feedback',
        adelante: _adelante,
        alAtras: () => _ir(1),
        textoBoton: 'Guardar',
        ocupado: _guardando,
        alContinuar: _cambios.isEmpty && _nota == null && _comentario.text.trim().isEmpty ? null : _guardar,
        cuerpo: _pasoFeedback(context),
      ),
    };
  }

  Widget _pasoPersona(BuildContext context) {
    final p = context.pivot;
    final q = _buscar.trim().toLowerCase();
    final lista = widget.personas.where((x) => q.isEmpty || '${x['nombre']}'.toLowerCase().contains(q)).toList();
    final sug = q.isEmpty ? lista.where((x) => widget.sugeridas.contains(x['username'])).toList() : <Map<String, dynamic>>[];
    final resto = lista.where((x) => !sug.contains(x)).toList()..sort((a, b) => '${a['nombre']}'.toLowerCase().compareTo('${b['nombre']}'.toLowerCase()));
    Widget titulo(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
      child: Text(t, style: PivotEstilos.tituloSeccion(p)),
    );
    Widget fila(Map<String, dynamic> x) => ListTile(
      key: ValueKey('p-${x['username']}'),
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: AvatarPersona(nombre: '${x['nombre']}', foto: '${x['foto'] ?? ''}', tamano: 40),
      title: Text('${x['nombre']}', maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: '${x['equipo'] ?? ''}'.isEmpty ? null : Text('${x['equipo']}'),
      trailing: const Icon(Symbols.chevron_right_rounded),
      onTap: () => _elegir(x),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: CampoBusqueda(
            controller: _busqueda,
            hint: 'Buscar persona',
            onChanged: (v) => setState(() => _buscar = v),
            onLimpiar: () => setState(() => _buscar = ''),
          ),
        ),
        Expanded(
          child: FundidoArriba(
            child: AnimatedSwitcher(
              duration: Movimiento.medio,
              child: ListView(
                key: ValueKey(q.isEmpty),
                padding: EdgeInsets.fromLTRB(16, 4, 16, aireAbajo(context)),
                children: [
                  if (sug.isNotEmpty) ...[titulo('SUGERIDAS'), for (final x in sug) fila(x)],
                  if (resto.isNotEmpty) ...[titulo(q.isEmpty ? 'TODAS' : 'RESULTADOS'), for (final x in resto) fila(x)],
                  if (lista.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Text(
                        'No hay nadie con ese nombre',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.textoSecundario),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _pasoFeedback(BuildContext context) {
    final p = context.pivot;
    Widget titulo(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Text(t, style: PivotEstilos.tituloSeccion(p)),
    );
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, aireAbajo(context)),
      children: [
        titulo('¿CÓMO LE VA? (1 A 10)'),
        EscalaDiez(valor: _nota, alCambiar: (n) => setState(() => _nota = n)),
        titulo('COMENTARIO'),
        TextField(
          controller: _comentario,
          minLines: 2,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(hintText: 'Qué está haciendo bien y qué le falta'),
        ),
        titulo('QUIÉN LO VE'),
        QuienVe(valor: _visible, alCambiar: (v) => setState(() => _visible = v)),
      ],
    );
  }
}
