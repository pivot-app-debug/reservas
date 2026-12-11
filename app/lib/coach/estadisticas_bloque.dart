import 'package:flutter/material.dart';

import '../ajustes/componentes.dart' show SubAjustes;
import '../core/movimiento.dart';
import '../core/tema.dart';
import '../equipo/equipo_modelos.dart';
import '../equipo/equipo_repo.dart';
import '../equipo/estadisticas.dart';
import '../eventos/widgets_comunes.dart' show AvatarPersona;
import '../sesion/sesion.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/grupo_conectado.dart';

/// ¿Quien mira puede ver el modo «La liga»? (Victor, 2026-12-09).
/// - Jugador sin rol: no.
/// - Pivot: sí.
/// - Equipo técnico: sí, con la lista recortada.
/// - Personal de liga: sí.
/// Si no hay permiso no se muestra el modo ni el selector: solo «Yo».
bool verLaLiga(Sesion s) => s.esAdmin || s.esCoach || s.datos['personalLiga'] == true;

/// Personas que entran en «La liga», según el rol de quien mira
/// (Victor, 2026-12-09). Es puro y se prueba en
/// `test/estadisticas_bloque_test.dart`.
///
/// Pivot y personal de liga ven a todas las personas. El equipo técnico ve
/// jugadores y equipo técnico, pero no al personal de liga ni a los Pivots que
/// no juegan (quienes son personal de liga: `personalLiga` es la marca de «no
/// juega» que usa el servidor). Un jugador sin rol no ve a nadie.
List<Integrante> personasDeLaLiga(Sesion s, List<Integrante> todas) {
  if (s.esAdmin || s.datos['personalLiga'] == true) return todas;
  if (s.esCoach)
    return [
      for (final p in todas)
        if (!p.personalLiga) p,
    ];
  return const [];
}

/// Bloque «Estadísticas» de Progreso › Resumen (Victor, 2026-12-09): la vista
/// corta de la persona y, si su rol puede, la de toda la liga. Reemplaza al
/// resumen que vivía en la ficha de Liga: la ficha queda para los datos de la
/// persona y lo que un Pivot gestiona; los números viven en Progreso.
///
/// «La liga» sale de la lista de equipo que ya está en memoria
/// (`EquipoRepo`), sin otra consulta, y cada persona abre sus estadísticas
/// completas en una subsección (`EstadisticasScreen`), sin duplicar pantalla.
class EstadisticasBloque extends StatefulWidget {
  const EstadisticasBloque({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<EstadisticasBloque> createState() => _EstadisticasBloqueState();
}

class _EstadisticasBloqueState extends State<EstadisticasBloque> {
  late final EquipoRepo _repo = EquipoRepo.de(widget.sesion);

  /// Arranca en «La liga» para quien no juega (personal de liga): sus números
  /// propios no dicen nada y lo útil es ver al equipo (Victor, 2026-12-09).
  late bool _laLiga = widget.sesion.datos['personalLiga'] == true;

  @override
  void initState() {
    super.initState();
    _repo.addListener(_refrescar);
    // La lista de equipo ya se carga al abrir Equipo; si no está, se pide acá
    // una sola vez (EquipoRepo guarda el resultado y no repite la consulta).
    _repo.cargar();
  }

  @override
  void dispose() {
    _repo.removeListener(_refrescar);
    super.dispose();
  }

  void _refrescar() {
    if (mounted) setState(() {});
  }

  Sesion get _s => widget.sesion;

  @override
  Widget build(BuildContext context) {
    final pal = context.pivot;
    final todas = _repo.personas;
    final conLiga = todas == null || personasDeLaLiga(_s, todas).isNotEmpty;
    final verSelector = verLaLiga(_s) && conLiga;
    final yo = todas == null
        ? null
        : (todas.where((p) => _repo.esYo(p)).firstOrNull ?? todas.where((p) => p.username.toLowerCase() == (_s.nombre ?? '').toLowerCase()).firstOrNull);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Sin título (Victor, 2026-12-09): el bloque se explica solo con el
        // selector Yo / La liga.
        // Estilo expresivo (mockup de Progreso, 2026-12-11): Yo / La liga
        // arriba y suelto; en Yo, cada número en su propia tarjeta.
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (verSelector) ...[
              Row(
                children: [
                  GrupoConectado<bool>(
                    showSelectedIcon: false,
                    style: const ButtonStyle(visualDensity: VisualDensity.compact),
                    segments: const [
                      ButtonSegment(value: false, label: Text('Yo')),
                      ButtonSegment(value: true, label: Text('La liga')),
                    ],
                    selected: {_laLiga},
                    onSelectionChanged: (v) => setState(() => _laLiga = v.first),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            // La altura cambia entre modos: se anima junto con el fundido.
            AnimatedSize(
              duration: Movimiento.medio,
              curve: Movimiento.curva,
              alignment: Alignment.topCenter,
              child: AnimatedSwitcher(
                duration: Movimiento.medio,
                switchInCurve: Movimiento.curva,
                switchOutCurve: Movimiento.curvaSalida,
                layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
                transitionBuilder: Movimiento.fundido,
                child: KeyedSubtree(
                  key: ValueKey(_laLiga && verSelector),
                  child: _laLiga && verSelector
                      ? Material(
                          color: pal.tarjeta,
                          borderRadius: BorderRadius.circular(PivotRadios.grande),
                          clipBehavior: Clip.antiAlias,
                          child: Padding(padding: const EdgeInsets.fromLTRB(14, 12, 14, 12), child: _contenidoLiga(context, todas ?? const [])),
                        )
                      : _contenidoYo(context, yo),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ─── Modo «Yo» ──────────────────────────────────────────────────────────

  Widget _contenidoYo(BuildContext context, Integrante? yo) {
    final pal = context.pivot;
    if (_repo.personas == null) return _cargando();
    final pct = yo?.asistenciaPct;
    final racha = yo?.racha ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _Dato(valor: pct == null ? '—' : '$pct %', etiqueta: 'Asistencia este mes'),
            if (yo?.personalLiga != true) ...[
              const SizedBox(width: 8),
              _Dato(valor: numero(yo?.puntos ?? 0), etiqueta: 'Puntos este mes'),
              const SizedBox(width: 8),
              _Dato(valor: '$racha', etiqueta: racha == 1 ? 'Mes de racha' : 'Meses de racha'),
            ],
          ],
        ),
        if (yo == null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Todavía no se cargaron tus datos de este mes.', style: TextStyle(fontSize: 12.5, color: pal.textoSecundario)),
          ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
            onPressed: () => _abrir(context, yo),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Ver mis estadísticas completas',
                  style: TextStyle(fontWeight: FontWeight.w700, color: pal.marcaTexto),
                ),
                Icon(Symbols.chevron_right_rounded, size: 20, color: pal.marcaTexto),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ─── Modo «La liga» ─────────────────────────────────────────────────────

  Widget _contenidoLiga(BuildContext context, List<Integrante> todas) {
    final pal = context.pivot;
    if (_repo.personas == null) return _cargando();
    final visibles = personasDeLaLiga(_s, todas);
    final personal = <Integrante>[], tecnico = <Integrante>[], jugadores = <Integrante>[];
    for (final p in visibles) {
      if (p.personalLiga) {
        personal.add(p);
      } else if (p.funcionesTecnicas.isNotEmpty) {
        tecnico.add(p);
      } else {
        jugadores.add(p);
      }
    }
    void ordenar(List<Integrante> l) => l.sort((a, b) => a.nombreMostrar.toLowerCase().compareTo(b.nombreMostrar.toLowerCase()));
    ordenar(jugadores);
    ordenar(tecnico);
    ordenar(personal);
    final filas = <Widget>[];
    void grupo(String titulo, List<Integrante> l) {
      if (l.isEmpty) return;
      if (filas.isNotEmpty) filas.add(const SizedBox(height: 10));
      filas.add(
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 2),
          child: Text(titulo.toUpperCase(), style: PivotEstilos.tituloSeccion(pal)),
        ),
      );
      for (final (i, p) in l.indexed) {
        if (i > 0) filas.add(Divider(height: 1, indent: 52, color: pal.fondo));
        filas.add(_filaPersona(p));
      }
    }

    grupo('Jugadores', jugadores);
    grupo('Equipo técnico', tecnico);
    grupo('Personal de liga', personal);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Quien entra en la lista, dicho sin rodeos (Victor, 2026-12-09).
        Text(
          _s.esAdmin || _s.datos['personalLiga'] == true
              ? 'Todas las personas de la liga. Toca una para ver sus estadísticas completas.'
              : 'Jugadores y equipo técnico. Toca una persona para ver sus estadísticas completas.',
          style: TextStyle(fontSize: 12.5, height: 1.3, color: pal.textoSecundario),
        ),
        const SizedBox(height: 6),
        if (filas.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text('No hay personas para mostrar.', style: TextStyle(color: pal.textoSecundario)),
          )
        else
          ...filas,
      ],
    );
  }

  /// Una persona de la liga con sus números del mes; tocar abre la subsección
  /// con todas sus estadísticas (mismo `EstadisticasScreen` de siempre).
  Widget _filaPersona(Integrante p) {
    final pal = context.pivot;
    final pct = p.asistenciaPct;
    final sub = p.personalLiga ? p.etiquetaPersonal : (p.funcionesTecnicas.isNotEmpty ? 'Equipo técnico · ${p.categoria}' : p.categoria);
    return InkWell(
      onTap: () => EstadisticasScreen.abrir(context, _repo, p),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            AvatarPersona(nombre: p.nombreMostrar, foto: p.foto, tamano: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.nombreMostrar,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: pal.texto),
                  ),
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: pal.textoSecundario),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  pct == null ? '—' : '$pct%',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: pal.texto),
                ),
                if (!p.personalLiga) Text('${numero(p.puntos)} pts', style: TextStyle(fontSize: 11.5, color: pal.textoSecundario)),
              ],
            ),
            const SizedBox(width: 2),
            Icon(Symbols.chevron_right_rounded, size: 18, color: pal.textoSecundario),
          ],
        ),
      ),
    );
  }

  Widget _cargando() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Center(
      child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: context.pivot.marcaTexto)),
    ),
  );

  /// Abre las estadísticas completas de una persona. Si es quien mira y no
  /// está en la lista cargada, se abre igual con su sesión.
  void _abrir(BuildContext context, Integrante? p) {
    if (p != null) {
      EstadisticasScreen.abrir(context, _repo, p);
      return;
    }
    SubAjustes.abrir<void>(context, EstadisticasScreen(repo: _repo, username: _s.nombre ?? '', nombre: _s.nombreMostrar));
  }
}

/// Un número con su etiqueta, como el resumen de antes en la ficha.
class _Dato extends StatelessWidget {
  const _Dato({required this.valor, required this.etiqueta});
  final String valor;
  final String etiqueta;

  @override
  Widget build(BuildContext context) {
    final pal = context.pivot;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
        decoration: BoxDecoration(color: pal.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta - 2)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              valor,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: pal.texto),
            ),
            const SizedBox(height: 2),
            Text(etiqueta, style: TextStyle(fontSize: 11.5, height: 1.2, color: pal.textoSecundario)),
          ],
        ),
      ),
    );
  }
}
