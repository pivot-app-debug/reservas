import 'package:flutter/material.dart';

import '../ajustes/herramientas_liga.dart' show FuncionesLiga;
import '../core/campo_busqueda.dart';

import '../ajustes/componentes.dart' show SubAjustes;
import '../core/config_liga.dart';
import '../core/movimiento.dart';
import '../core/tema.dart';
import '../core/encabezado_seccion.dart';
import '../equipo/equipo_modelos.dart';
import '../equipo/equipo_repo.dart';
import '../equipo/estadisticas.dart';
import '../eventos/widgets_comunes.dart' show AvatarPersona;
import '../sesion/sesion.dart';
import 'tus_ingresos.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/grupo_conectado.dart';
import '../core/tabs_flotantes.dart';

/// ¿Quien mira puede ver el modo «La liga»? (Victor, 2026-12-09).
/// - Jugador sin rol: no.
/// - Pivot: sí.
/// - Equipo técnico: sí, con la lista recortada.
/// - Personal de liga: sí.
/// Si no hay permiso no se muestra el modo ni el selector: solo «Yo».
bool verLaLiga(Sesion s) => !tienePestanaPersonas(s) && (s.esAdmin || s.esCoach || s.datos['personalLiga'] == true);

/// Quien tiene la pestaña de las personas en Progreso (equipo técnico) ve a
/// la liga ahí, y su Resumen queda solo para sí (Victor, 18-12-2026).
bool tienePestanaPersonas(Sesion s) => s.esCoach && FuncionesLiga.coach(s);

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
/// Yo o La liga para todo el Resumen (Victor, Pulir nuevo diseño): arriba de
/// todo; en «La liga» se ven los números de todxs y se esconde lo propio.
class ModoResumen {
  static final laLiga = ValueNotifier<bool>(false);
  static String? _de;

  /// Arranca en «La liga» para quien no juega (personal de liga): sus números
  /// propios no dicen nada y lo útil es ver al equipo (Victor, 2026-12-09).
  static void iniciar(Sesion s) {
    final quien = '${s.api.token}';
    if (_de == quien) return;
    _de = quien;
    laLiga.value = s.datos['personalLiga'] == true;
  }

  /// ¿Se puede elegir La liga? Si no, el Resumen queda en Yo.
  static bool disponible(Sesion s) => verLaLiga(s);
}

/// Pestañas Yo / La liga arriba del Resumen, como las de Progreso.
class SelectorResumen extends StatelessWidget {
  const SelectorResumen({super.key, required this.sesion});
  final Sesion sesion;

  @override
  Widget build(BuildContext context) {
    if (!ModoResumen.disponible(sesion)) return const SizedBox.shrink();
    ModoResumen.iniciar(sesion);
    return ValueListenableBuilder<bool>(
      valueListenable: ModoResumen.laLiga,
      builder: (context, laLiga, _) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TabsFlotantes(
          ancho: true,
          indice: laLiga ? 1 : 0,
          alElegir: (i) => ModoResumen.laLiga.value = i == 1,
          tabs: const [
            TabFlotante(icono: Symbols.person_rounded, texto: 'Yo'),
            TabFlotante(icono: Symbols.groups_rounded, texto: 'La liga'),
          ],
        ),
      ),
    );
  }
}

/// Lo que es solo de quien mira: se pliega en «La liga».
class SoloYo extends StatelessWidget {
  const SoloYo({super.key, required this.sesion, required this.child});
  final Sesion sesion;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!ModoResumen.disponible(sesion)) return child;
    ModoResumen.iniciar(sesion);
    return ValueListenableBuilder<bool>(
      valueListenable: ModoResumen.laLiga,
      builder: (context, laLiga, hijo) => Plegable(
        abierto: !laLiga,
        child: SizedBox(width: double.infinity, child: hijo),
      ),
      child: child,
    );
  }
}

class EstadisticasBloque extends StatefulWidget {
  const EstadisticasBloque({super.key, required this.sesion, this.conSelector = false});
  final Sesion sesion;

  /// Con su propio Yo / La liga (cuando no hay `SelectorResumen` arriba).
  final bool conSelector;

  @override
  State<EstadisticasBloque> createState() => _EstadisticasBloqueState();
}

class _EstadisticasBloqueState extends State<EstadisticasBloque> {
  late final EquipoRepo _repo = EquipoRepo.de(widget.sesion);

  bool get _laLiga => ModoResumen.laLiga.value;

  /// La liga (mockup de Resumen, Victor 18-12-2026): buscador y grupos de 3
  /// personas con «Ver las N».
  final _buscaLiga = TextEditingController();
  String _qLiga = '';
  final Set<String> _gruposCompletos = {};

  /// Yo / La liga dentro de la tarjeta de estadísticas.
  bool get _enTarjeta => widget.conSelector;

  @override
  void initState() {
    super.initState();
    ModoResumen.iniciar(widget.sesion);
    ModoResumen.laLiga.addListener(_refrescar);
    _repo.addListener(_refrescar);
    // La lista de equipo ya se carga al abrir Equipo; si no está, se pide acá
    // una sola vez (EquipoRepo guarda el resultado y no repite la consulta).
    _repo.cargar();
  }

  @override
  void dispose() {
    _repo.removeListener(_refrescar);
    ModoResumen.laLiga.removeListener(_refrescar);
    _buscaLiga.dispose();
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
    final bloque = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Sin título (Victor, 2026-12-09): el bloque se explica solo con el
        // selector Yo / La liga.
        // Estilo expresivo (mockup de Progreso, 2026-12-11): Yo / La liga
        // arriba y suelto; en Yo, cada número en su propia tarjeta.
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_enTarjeta) ...[
              // Yo / La liga dentro de la tarjeta, junto a su título (mockup
              // de Resumen, Victor 18-12-2026).
              Row(
                children: [
                  Expanded(child: Text('ESTADÍSTICAS', style: PivotEstilos.tituloSeccion(pal))),
                  if (verSelector)
                    GrupoConectado<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: false, label: Text('Yo')),
                        ButtonSegment(value: true, label: Text('La liga')),
                      ],
                      selected: {_laLiga},
                      onSelectionChanged: (v) => ModoResumen.laLiga.value = v.first,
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
                  child: _laLiga && verSelector && _enTarjeta
                      ? _contenidoLiga(context, todas ?? const [])
                      : _laLiga && verSelector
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
    if (!_enTarjeta) return bloque;
    return Material(
      color: pal.tarjeta,
      borderRadius: BorderRadius.circular(PivotRadios.grande),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: const EdgeInsets.fromLTRB(14, 12, 14, 8), child: bloque),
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
            // Sin puntos en la liga, sin puntos ni racha (17-12-2026).
            if (yo?.personalLiga != true && ConfigLiga.de(widget.sesion).reglas['usaPuntos'] != false) ...[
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
                Flexible(
                  child: Text(
                    'Ver mis estadísticas completas',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w700, color: pal.marcaTexto),
                  ),
                ),
                Icon(Symbols.chevron_right_rounded, size: 20, color: pal.marcaTexto),
              ],
            ),
          ),
        ),
        // Tus ingresos (Victor, 18-12-2026): solo si cobras como equipo técnico.
        if (_s.esCoach) TusIngresosTarjeta(sesion: _s),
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
    final q = _qLiga.trim().toLowerCase();
    // Cada grupo muestra 3 personas y «Ver las N»; buscando, todas las que
    // coinciden (mockup de Resumen, Victor 18-12-2026).
    void grupo(String titulo, List<Integrante> todasDelGrupo) {
      final l = q.isEmpty ? todasDelGrupo : todasDelGrupo.where((p) => p.nombreMostrar.toLowerCase().contains(q)).toList();
      if (l.isEmpty) return;
      final completo = q.isNotEmpty || _gruposCompletos.contains(titulo) || l.length <= 3;
      if (filas.isNotEmpty) filas.add(const SizedBox(height: 10));
      filas.add(
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 2),
          child: Text('${titulo.toUpperCase()} · ${l.length}', style: PivotEstilos.tituloSeccion(pal)),
        ),
      );
      filas.add(
        AnimatedSize(
          duration: Movimiento.medio,
          curve: Movimiento.curva,
          alignment: Alignment.topCenter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, p) in (completo ? l : l.take(3)).indexed) ...[if (i > 0) const SizedBox(height: 4), _filaPersona(p)],
            ],
          ),
        ),
      );
      if (l.length > 3 && q.isEmpty) {
        filas.add(
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _gruposCompletos.contains(titulo) ? _gruposCompletos.remove(titulo) : _gruposCompletos.add(titulo)),
              child: Text(_gruposCompletos.contains(titulo) ? 'Ver menos' : 'Ver las ${l.length}'),
            ),
          ),
        );
      }
    }

    grupo('Jugadores', jugadores);
    grupo('Equipo técnico', tecnico);
    grupo('Personal de liga', personal);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (visibles.length > 3)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CampoBusqueda(
              controller: _buscaLiga,
              hint: 'Buscar persona',
              onChanged: (v) => setState(() => _qLiga = v),
              onLimpiar: () => setState(() => _qLiga = ''),
            ),
          ),
        // Sin el texto «Todas las personas de la liga…» (Victor, notas del doc).
        if (filas.isEmpty && q.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'No hay nadie con ese nombre',
              textAlign: TextAlign.center,
              style: TextStyle(color: pal.textoSecundario),
            ),
          )
        else if (filas.isEmpty)
          TarjetaCrear(
            icono: Symbols.groups_rounded,
            seccion: 'entrenamientos',
            titulo: 'No hay personas para mostrar',
            texto: 'Las personas de la liga con sus números del mes aparecen aquí.',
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
        // Dentro de la tarjeta de estadísticas, con el tono secundario.
        decoration: BoxDecoration(color: PivotExpresivo.secundaria(pal), borderRadius: BorderRadius.circular(PivotRadios.tarjeta - 2)),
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
