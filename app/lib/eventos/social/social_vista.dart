import 'package:flutter/material.dart';

import '../../core/banner_ayuda.dart';
import '../../core/fechas.dart';
import '../../core/tabs_flotantes.dart';
import '../../core/tema.dart';
import '../widgets_comunes.dart';
import 'que_lleva_calculo.dart';
import 'ruletas_pendientes.dart';
import 'social_repo.dart';
import 'social_widgets.dart';
import '../../core/movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../../core/flotante.dart';
import '../../core/vidrio.dart';
import '../../core/espacio_barra.dart';

// ─── Vista de una fiesta (Victor, 2026-11-21) ──────────────────────────────
// Cards con lo importante para ti; el detalle completo de cada cosa se abre en
// una subsección (y ahí se edita, desde su barra). Arriba de todo, un banner
// con lo que te falta completar.

/// Último estado cargado de cada fiesta (solo en memoria) y un aviso cuando
/// cambia, para que el detalle del evento y las subsecciones se refresquen.
final estadosSociales = <String, EstadoSocial>{};
final versionSocial = ValueNotifier<int>(0);

void guardarEstadoSocial(String idEvento, EstadoSocial e) {
  estadosSociales[idEvento] = e;
  versionSocial.value++;
  // Los puntos de Novedades siguen al estado más reciente (Victor, 2026-12-06).
  RuletasPendientes.marcarPreguntas(idEvento, e.preguntasSinResponder > 0);
  RuletasPendientes.marcarRespuestas(idEvento, e);
  RuletasPendientes.marcarFaltas(idEvento, e);
  if (e.modulo('amigoSecreto') && e.estadoAmigo == 'revelado') RuletasPendientes.marcar(idEvento, false);
}

/// Control para que el arrastre lateral de una subsección cambie de pestaña
/// (Victor, 2026-12-15): el gesto va sobre toda la vista, también el espacio
/// vacío de abajo, y acepta distancia o velocidad como las demás pestañas.
class _ArrastrePestanas {
  void Function(int direccion)? _cambiar;
  double _distancia = 0;

  void registrar(void Function(int) cambiar) => _cambiar = cambiar;
  void olvidar() => _cambiar = null;
  void iniciar() => _distancia = 0;
  void mover(double dx) => _distancia += dx;
  void terminar(double velocidad) {
    final cambiar = _cambiar;
    if (cambiar == null) return;
    if (_distancia.abs() < 70 && velocidad.abs() < 450) return;
    cambiar(_distancia + velocidad / 10 < 0 ? 1 : -1);
  }
}

class _ArrastrePestanasScope extends InheritedWidget {
  const _ArrastrePestanasScope({required this.control, required super.child});
  final _ArrastrePestanas control;

  static _ArrastrePestanas? de(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_ArrastrePestanasScope>()?.control;

  @override
  bool updateShouldNotify(_ArrastrePestanasScope oldWidget) => control != oldWidget.control;
}

/// Subsección de una pieza de la fiesta: se refresca sola al guardar y el
/// lápiz de la tarjeta queda en la barra.
Future<void> abrirSubseccionSocial(
  BuildContext context, {
  required String idEvento,
  required String titulo,
  required Widget Function(EstadoSocial e) contenido,
  // La cabecera fija va en la barra, en lugar del título (Qué llevar: sus
  // pestañas arriba de todo, Victor, notas del doc).
  bool cabeceraEnBarra = false,
}) {
  final accion = ValueNotifier<Widget?>(null);
  final fab = ValueNotifier<Widget?>(null);
  final cabecera = ValueNotifier<Widget Function(bool compacta)?>(null);
  final arrastre = _ArrastrePestanas();
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (_) => arrastre.iniciar(),
        onHorizontalDragUpdate: (d) => arrastre.mover(d.delta.dx),
        onHorizontalDragEnd: (d) => arrastre.terminar(d.primaryVelocity ?? 0),
        child: Scaffold(
          // El contenido pasa por detrás de la barra (Victor, 2026-12-11).
          extendBodyBehindAppBar: true,
          floatingActionButton: ValueListenableBuilder<Widget?>(
            valueListenable: fab,
            builder: (_, f, _) => AnimatedSwitcher(
              duration: Movimiento.medio,
              transitionBuilder: (h, a) => ScaleTransition(
                scale: CurvedAnimation(parent: a, curve: Movimiento.curva),
                child: h,
              ),
              child: f ?? const SizedBox.shrink(),
            ),
          ),
          // Sin acción no se arma el pill de las acciones: quedaba una barrita
          // fina y vacía a la derecha de las pestañas de Qué llevar (Victor,
          // 2026-12-11).
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(BarraPivot.alto),
            child: ValueListenableBuilder<Widget?>(
              valueListenable: accion,
              builder: (_, a, _) => BarraPivot(
                title: !cabeceraEnBarra
                    ? Text(titulo)
                    : ValueListenableBuilder<Widget Function(bool)?>(
                        valueListenable: cabecera,
                        builder: (_, c, _) => AnimatedSwitcher(
                          duration: Movimiento.medio,
                          transitionBuilder: Movimiento.fundido,
                          child: c == null
                              ? Align(
                                  key: const ValueKey('t'),
                                  alignment: AlignmentDirectional.centerStart,
                                  child: TituloFlotante(child: Text(titulo)),
                                )
                              : KeyedSubtree(key: const ValueKey('c'), child: c(false)),
                        ),
                      ),
                actions: a == null
                    ? null
                    : a is IconButton
                    // Un solo ícono (el lápiz): en el círculo de la barra, no en
                    // un pill ovalado (Victor, 2026-12-11).
                    ? [AccionBarraSocial(hijo: a)]
                    : [AnimatedSwitcher(duration: Movimiento.corto, child: a), const SizedBox(width: 4)],
              ),
            ),
          ),
          // Una sola lista: la cabecera opcional (la playlist) va adentro y se
          // desplaza con el contenido, así nada queda tapado por la barra y se
          // puede scrollear hasta el final, con 96 de aire más el borde del
          // sistema (Victor, 2026-12-11: antes la barra tapaba casi todo y el
          // scroll se trababa con la cabecera fija).
          // Sin SafeArea abajo: la lista pasa por detrás de la barra y `aireAbajo`
          // deja el aire (definición global; antes se cortaba con un borde).
          body: SafeArea(
            top: false,
            bottom: false,
            child: ValueListenableBuilder<int>(
              valueListenable: versionSocial,
              builder: (context, _, _) {
                final e = estadosSociales[idEvento];
                if (e == null) return const Center(child: CircularProgressIndicator());
                return ListView(
                  padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
                  children: [
                    // La cabecera de la barra (Qué llevar) no se repite acá.
                    if (!cabeceraEnBarra)
                      ValueListenableBuilder<Widget Function(bool)?>(
                        valueListenable: cabecera,
                        builder: (_, c, _) => c == null ? const SizedBox(width: double.infinity) : c(false),
                      ),
                    SinMarcoSocial(
                      accion: accion,
                      fab: fab,
                      cabecera: cabecera,
                      child: _ArrastrePestanasScope(control: arrastre, child: contenido(e)),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}

/// Acción de una tarjeta puesta en la barra de la subsección: un solo ícono va
/// en el círculo de la barra, con el mismo ancho y alto (Victor, 2026-12-11).
class AccionBarraSocial extends StatelessWidget implements AccionRedonda {
  const AccionBarraSocial({super.key, required this.hijo});
  final Widget? hijo;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(duration: Movimiento.corto, child: hijo ?? const SizedBox.shrink());
}

/// Card de una pieza: ícono, título, una línea de estado y se toca para abrir.
class _CardPieza extends StatelessWidget {
  const _CardPieza({
    required this.icono,
    required this.titulo,
    required this.texto,
    this.estado,
    this.estadoActivo = true,
    required this.alTocar,
    this.destacado,
    this.gradiente,
  });

  /// Fondo de regalo con degradado (amigo secreto y regalo robado, 2026-11-28).
  final LinearGradient? gradiente;
  final IconData icono;
  final String titulo, texto;

  /// Lo más importante, en negrita (ej. "Tope del regalo: $15").
  final String? destacado;
  final String? estado;
  final bool estadoActivo;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final g = gradiente;
    if (g != null) return _conGradiente(context, g);
    final p = context.pivot;
    return SizedBox(
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.grande),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: alTocar,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconoTarjetaSocial(icono: icono),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        titulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.texto),
                      ),
                    ),
                  ],
                ),
                // La pastilla debajo del título, para que nunca se corte (Victor, 2026-11-22).
                if (estado != null) ...[const SizedBox(height: 8), Etiqueta(texto: estado!, apagada: !estadoActivo)],
                const SizedBox(height: 8),
                if (destacado != null)
                  Text(
                    destacado!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.texto),
                  ),
                Text(
                  texto,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: p.textoSecundario),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

extension on _CardPieza {
  Widget _conGradiente(BuildContext context, LinearGradient g) {
    const t = PivotPaleta.sobreSeccion;
    return Container(
      decoration: BoxDecoration(gradient: g, borderRadius: BorderRadius.circular(PivotRadios.grande)),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: alTocar,
          child: Stack(
            children: [
              // Moño de regalo de fondo.
              Positioned(right: -14, bottom: -18, child: Icon(icono, size: 96, color: t.withValues(alpha: 0.13))),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(color: t.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(PivotRadios.chip)),
                          child: Icon(icono, size: 18, color: t),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            titulo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: t),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // En una sola línea: las cards son compactas y de alto fijo (2026-12-03).
                    Row(
                      children: [
                        if (estado != null) Flexible(child: _pill(estado!, estadoActivo ? Symbols.check_rounded : Symbols.remove_rounded)),
                        if (estado != null && destacado != null) const SizedBox(width: 6),
                        if (destacado != null) Flexible(child: _pill(destacado!, Symbols.sell_rounded)),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      texto,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, height: 1.3, color: t.withValues(alpha: 0.9)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pill(String texto, IconData i) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(color: PivotPaleta.sobreSeccion.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(PivotRadios.chip)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(i, size: 14, color: PivotPaleta.sobreSeccion),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            texto,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: PivotPaleta.sobreSeccion),
          ),
        ),
      ],
    ),
  );
}

/// Mis pistas y lista de deseos a simple vista (Victor, 2026-11-28): tarjeta
/// de regalo con degradado, tus deseos y gustos en pastillas.
class MisPistasTarjeta extends StatelessWidget {
  const MisPistasTarjeta({super.key, required this.estado, required this.alTocar});
  final EstadoSocial estado;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    const t = PivotPaleta.sobreSeccion;
    final pf = estado.perfil;
    final deseos = [...pf.wishlist]..sort((a, b) => (b.favorito ? 1 : 0) - (a.favorito ? 1 : 0));
    final chips = [
      for (final d in deseos) (d.favorito ? Symbols.favorite_rounded : Symbols.redeem_rounded, d.texto),
      for (final g in pf.gustos) (Symbols.auto_awesome_rounded, g),
    ];
    final (g, _, _, _) = PivotPaleta.festivo('');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Container(
        decoration: BoxDecoration(gradient: g, borderRadius: BorderRadius.circular(PivotRadios.grande)),
        clipBehavior: Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: alTocar,
            child: Stack(
              children: [
                Positioned(right: -10, top: -16, child: Icon(Symbols.card_giftcard_rounded, size: 110, color: t.withValues(alpha: 0.12))),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Symbols.redeem_rounded, color: t),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Mis pistas',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: t),
                            ),
                          ),
                          Icon(Symbols.chevron_right_rounded, color: t),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (chips.isEmpty)
                        Text(
                          'Cuéntale a tu amigo secreto qué te gusta y qué te haría ilusión recibir.',
                          style: TextStyle(fontSize: 13.5, height: 1.35, color: t.withValues(alpha: 0.92)),
                        )
                      else
                        // Como máximo 2 filas de pastillas y «y N más» (Victor, 2026-12-04).
                        LayoutBuilder(
                          builder: (context, c) {
                            final caben = cuantasCabenEnFilas(
                              [for (final (_, x) in chips) x],
                              c.maxWidth,
                              filas: 2,
                              extra: 39,
                              maxTexto: 200,
                              estilo: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                            );
                            final resto = chips.length - caben;
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final (i, x) in chips.take(caben))
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                        decoration: BoxDecoration(color: t.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(PivotRadios.chip)),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(i, size: 14, color: t),
                                            const SizedBox(width: 5),
                                            ConstrainedBox(
                                              constraints: const BoxConstraints(maxWidth: 200),
                                              child: Text(
                                                x,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: t),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                                if (resto > 0) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    'y $resto más',
                                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: t.withValues(alpha: 0.9)),
                                  ),
                                ],
                              ],
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Qué llevar" en la vista del evento (Victor, 2026-11-22): compacta. El
/// título con "Tu parte N %", lo que falta y, si no cubriste tu parte, las
/// secciones donde puedes anotarte para deslizar. Al 100 % no muestra más.
class QueLlevaResumen extends StatelessWidget {
  const QueLlevaResumen({super.key, required this.repo, required this.estado, required this.alCambiar, required this.alAbrir});
  final SocialRepo repo;
  final EstadoSocial estado;
  final VoidCallback alCambiar;
  final VoidCallback alAbrir;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final e = estado;
    final t = ComidaTarjeta(repo: repo, estado: e, alCambiar: alCambiar);
    final faltan = [
      for (final c in e.comida)
        if (!c.cerrada && (c.falta || (c.meta > 0 && c.aportado < c.meta))) c.nombre,
    ];
    final cuenta = e.asiste && e.seccionesParte.isNotEmpty;
    final parte = e.miParte.clamp(0, 1).toDouble();
    final paraAnotar = cuenta && parte < 1
        ? [
            for (final c in e.comida)
              if (!c.llena && !c.cerrada) c,
          ]
        : const <CategoriaComida>[];
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.grande),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: alAbrir,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const IconoTarjetaSocial(icono: Symbols.restaurant_rounded),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Qué llevar',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.texto),
                      ),
                    ),
                    Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
                  ],
                ),
                // La pastilla en su propia línea para que no apriete el título (Victor, 2026-12-04).
                if (cuenta)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Etiqueta(texto: 'Tu parte: ${(parte * 100).round()} %', apagada: parte >= 1),
                  ),
                if (faltan.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  // Es una sugerencia, no una obligación (QA Victor, 2026-12-03).
                  Text('Sugerido según dietas y asistentes', style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (final f in faltan.take(3))
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.chip)),
                            child: Text(
                              'Falta $f',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.sobreSuave),
                            ),
                          ),
                        if (faltan.length > 3)
                          Text(
                            'y ${faltan.length - 3} más',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.textoSecundario),
                          ),
                      ],
                    ),
                  ),
                ],
                if (!e.asiste)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('Confirma tu asistencia para anotarte.', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                  ),
                if (paraAnotar.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 70,
                    // Se desvanece en los bordes en vez de cortarse (Victor, 2026-12-09).
                    child: BordesDifuminados(
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: paraAnotar.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final c = paraAnotar[i];
                          final hace = c.falta || (c.meta > 0 && c.aportado < c.meta);
                          return Material(
                            color: hace ? PivotExpresivo.informativa(p) : PivotExpresivo.secundaria(p),
                            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                              onTap: () => t.anotarEn(context, c),
                              child: Container(
                                width: 150,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            c.nombre,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(fontWeight: FontWeight.w700, color: hace ? p.sobreSuave : p.texto),
                                          ),
                                          Text(hace ? 'Hace falta' : 'Anótate', style: TextStyle(fontSize: 12, color: hace ? p.sobreSuave : p.textoSecundario)),
                                        ],
                                      ),
                                    ),
                                    Icon(Symbols.add_circle_outline_rounded, size: 20, color: p.marcaTexto),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Subsección de Qué llevar con tres pestañas: Yo llevo, El resto lleva y Falta.
class QueLlevarVista extends StatefulWidget {
  const QueLlevarVista({super.key, required this.repo, required this.estado, required this.alCambiar, this.asisten = const []});
  final SocialRepo repo;
  final EstadoSocial estado;
  final VoidCallback alCambiar;
  final List<(String, String)> asisten;

  @override
  State<QueLlevarVista> createState() => _QueLlevarVistaState();
}

class _QueLlevarVistaState extends State<QueLlevarVista> with SingleTickerProviderStateMixin {
  static const _vistas = ['mio', 'resto', 'falta'];
  late var _vista = widget.estado.asiste && widget.estado.comida.any((c) => c.aportes.any((a) => a['mio'] == true)) ? 'mio' : 'falta';

  /// Hacia dónde se movió la pestaña: el contenido entra deslizándose desde ese lado.
  var _dir = 1;
  late final TabController _tabs = TabController(length: 3, vsync: this, initialIndex: _vistas.indexOf(_vista))
    ..addListener(() {
      if (mounted && _vistas[_tabs.index] != _vista) {
        setState(() {
          _dir = _tabs.index > _vistas.indexOf(_vista) ? 1 : -1;
          _vista = _vistas[_tabs.index];
        });
      }
    });
  _ArrastrePestanas? _arrastre;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nuevo = _ArrastrePestanasScope.de(context);
    if (nuevo == _arrastre) return;
    _arrastre?.olvidar();
    _arrastre = nuevo;
    // El gesto de toda la subsección cambia de pestaña (Victor, 2026-12-15).
    nuevo?.registrar((direccion) {
      final i = (_tabs.index + direccion).clamp(0, 2);
      if (i != _tabs.index) _tabs.animateTo(i);
    });
  }

  @override
  void dispose() {
    _arrastre?.olvidar();
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Pestañas como las de Progreso (Victor, 2026-12-05), fijas arriba al bajar
    // (Victor, 2026-12-06), y que se lea completo El resto lleva.
    // Pestañas en un pill flotante, sin franja de fondo (estilo expresivo,
    // Victor 2026-12-11).
    // La pestaña elegida va directo a la nueva: antes se armaba con el valor
    // redondeado de la animación y, al pasar de Yo llevo a Falta, se veía un
    // instante El resto lleva, que es la del medio (Victor, 2026-12-11).
    final pestanas = TabsFlotantes(
      ancho: true,
      indice: _tabs.index,
      alElegir: (i) => _tabs.animateTo(i),
      tabs: const [
        TabFlotante(icono: Symbols.shopping_bag_rounded, texto: 'Yo llevo'),
        TabFlotante(icono: Symbols.groups_rounded, texto: 'El resto lleva'),
        TabFlotante(icono: Symbols.playlist_add_rounded, texto: 'Falta'),
      ],
    );
    final marco = SinMarcoSocial.marco(context);
    final fijas = marco?.cabecera != null;
    if (fijas) {
      WidgetsBinding.instance.addPostFrameCallback((_) => marco!.cabecera!.value = (_) => pestanas);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!fijas) pestanas,
        if (!fijas) const SizedBox(height: 12),
        // Debajo de las pestañas (Victor, 2026-12-05).
        // Mucha gente creía que llegar al 100 % era obligatorio (QA Victor, 2026-12-03).
        // 12 px hasta lo que sigue y sin aire de más al final (Victor, 2026-12-11).
        const BannerAyuda(
          clave: 'ayuda.social.que_llevar',
          titulo: '¿Hay que llegar al 100 %?',
          texto:
              'No. Tu parte y lo que falta son sugerencias: Pivot las calcula según cuántas personas asisten y sus dietas, '
              'para que alcance. Puedes llevar menos o más: completar el 100 % no es obligatorio.',
          margenAbajo: 12,
          pasos: [
            (Symbols.groups_rounded, 'Si se suma o se baja alguien, las cantidades sugeridas se ajustan solas.'),
            (Symbols.restaurant_rounded, 'Las dietas y alergias de quienes van (sin nombres) cambian lo que se sugiere llevar.'),
            (Symbols.volunteer_activism_rounded, 'Lo importante es coordinar para que no falte nada ni sobre demasiado.'),
          ],
        ),
        // El gesto para cambiar de pestaña va en toda la subsección
        // (Victor, 2026-12-15): así funciona también en el espacio vacío de
        // abajo y acepta distancia o velocidad, como las demás pestañas.
        // Cambio de pestaña con deslizamiento y fundido, y el alto que se
        // ajusta suave: antes se cortaba de golpe (Victor, 2026-12-07).
        AnimatedSize(
          duration: Movimiento.medio,
          curve: Movimiento.curva,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: Movimiento.medio,
            switchInCurve: Movimiento.curva,
            switchOutCurve: Movimiento.curvaSalida,
            layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
            transitionBuilder: (hijo, a) {
              final entra = hijo.key == ValueKey(_vista);
              final desde = Offset((entra ? 0.12 : -0.12) * _dir, 0);
              return FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(begin: desde, end: Offset.zero).animate(a),
                  child: hijo,
                ),
              );
            },
            child: KeyedSubtree(
              key: ValueKey(_vista),
              child: ComidaTarjeta(
                repo: widget.repo,
                estado: widget.estado,
                alCambiar: widget.alCambiar,
                vista: _vista,
                asisten: widget.asisten,
                alAgregar: () => _tabs.animateTo(2),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Actividades del evento en cards que se deslizan (amigo secreto, regalo
/// robado, playlist, dress code, premios). Cada una abre su subsección.
class ActividadesSocial extends StatelessWidget {
  const ActividadesSocial({super.key, required this.estado, required this.alAbrir, this.simbolo, this.alPistas, this.repo, this.alCambiar});

  /// Para traer el nombre de la playlist y girar la ruleta.
  final SocialRepo? repo;

  /// Recargar el evento después de girar la ruleta.
  final VoidCallback? alCambiar;

  /// Abre «Mis pistas»; si está, se muestra la tarjeta de deseos arriba.
  final VoidCallback? alPistas;
  final EstadoSocial estado;
  final String? simbolo;

  /// 'amigo' | 'robado' | 'playlist' | 'dress' | 'premios'
  final void Function(String) alAbrir;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final e = estado;
    final cierre = e.cierre;
    final linkPlaylist = '${e.playlist?['link'] ?? ''}';
    final nombrePlaylist = SocialRepo.nombresPlaylist[linkPlaylist];
    // Trae el nombre una vez; al llegar, la tarjeta se vuelve a dibujar.
    if (nombrePlaylist == null && linkPlaylist.isNotEmpty && repo != null && !SocialRepo.vistasPlaylist.containsKey(linkPlaylist)) {
      repo!.vistaPlaylist(linkPlaylist).then((_) => versionSocial.value++, onError: (_) {});
    }
    final cards = <_CardPieza>[
      if (e.modulo('regaloRobado'))
        _CardPieza(
          gradiente: PivotPaleta.festivo('navidad').$1,
          icono: Symbols.card_giftcard_rounded,
          titulo: 'Regalo robado',
          estado: e.asiste ? (e.participaRobado ? 'Participas' : 'No participas') : null,
          estadoActivo: e.participaRobado,
          destacado: e.topeRobado != null ? 'Tope ${montoSocial(e.topeRobado, simbolo)}' : null,
          texto: e.juegoRobado['fase'] != null ? 'El juego ya empezó' : 'Trae un regalo envuelto',
          alTocar: () => alAbrir('robado'),
        ),
      // Todas con el mismo estilo de degradado que las de regalo (QA Victor,
      // 2026-12-03: la playlist se veía distinta y se perdía).
      if (e.playlist != null)
        // Con el nombre de la playlist cuando se conoce (Victor, 2026-12-05).
        _CardPieza(
          gradiente: PivotPaleta.degradadoNoche,
          icono: Symbols.queue_music_rounded,
          titulo: nombrePlaylist == null ? 'Playlist' : 'Playlist $nombrePlaylist',
          texto: '${e.playlist!['link'] ?? ''}'.isEmpty ? 'Sin enlace todavía.' : 'Agrega tus canciones.',
          alTocar: () => alAbrir('playlist'),
        ),
      if (e.dress != null)
        _CardPieza(
          gradiente: PivotPaleta.degradadoIdentidad,
          icono: Symbols.checkroom_rounded,
          titulo: 'Dress code',
          texto: '${e.dress!['texto'] ?? ''}'.trim().isEmpty ? 'Ven como quieras.' : '${e.dress!['texto']}'.trim(),
          alTocar: () => alAbrir('dress'),
        ),
      if (e.premios != null)
        _CardPieza(
          gradiente: PivotPaleta.festivo('anio_nuevo').$1,
          icono: Symbols.emoji_events_rounded,
          titulo: 'Premios',
          texto: e.premios!.isEmpty ? 'Por definir.' : '${e.premios!.length} ${e.premios!.length == 1 ? 'premio' : 'premios'}',
          alTocar: () => alAbrir('premios'),
        ),
    ];
    if (cards.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
          child: Text('ACTIVIDADES DEL EVENTO', style: PivotEstilos.tituloSeccion(p)),
        ),
        // Una sola tarjeta para el amigo secreto: cómo vas, la ruleta y a quién
        // le regalas, con el mismo estilo que Mis pistas (Victor, 2026-12-06).
        if (e.modulo('amigoSecreto'))
          AmigoSecretoUnaTarjeta(
            titulo: 'Amigo secreto',
            texto: !e.asiste
                ? 'Marca Asistiré para participar.'
                : !e.participaAmigo
                ? (e.inscripcionAbierta ? 'No participas. Todavía puedes sumarte.' : 'Esta vez no participas.')
                : cierre != null
                ? 'Participas. Sorteo el ${Fechas.corta(cierre)}.'
                : 'Participas. El sorteo es cuando cierre la inscripción.',
            ficha: e.estadoAmigo == 'revelado' ? e.ficha : null,
            idEvento: e.idEvento,
            tope: e.topeAmigo,
            simbolo: simbolo,
            alGirar: e.estadoAmigo == 'por_revelar' && repo != null && alCambiar != null
                ? () => girarRuletaAmigo(context, repo: repo!, estado: e, simbolo: simbolo, alCambiar: alCambiar!)
                : null,
            alAbrir: () => alAbrir('amigo'),
            alGestionar: e.puedeArea('amigo') ? () => alAbrir('amigoOrg') : null,
            repo: repo,
            alCambiar: alCambiar,
          ),
        if (alPistas != null && e.modulo('amigoSecreto') && e.asiste && e.participaAmigo) MisPistasTarjeta(estado: e, alTocar: alPistas!),
        // Lo que te preguntó tu amigo secreto, para responder (Victor, 2026-12-06).
        if (repo != null && alCambiar != null && e.modulo('amigoSecreto')) PreguntasRecibidasTarjeta(repo: repo!, estado: e, alCambiar: alCambiar!),
        // Filas a lo ancho, con el título y el estado completos (Victor, 2026-12-04).
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [for (final c in cards) Padding(padding: const EdgeInsets.only(bottom: 8), child: _FilaPieza(c))],
          ),
        ),
      ],
    );
  }
}

/// Lo que te falta completar en la fiesta, con atajos (arriba del todo).
class PendientesFiesta extends StatelessWidget {
  const PendientesFiesta({super.key, required this.estado, required this.alParticipar, required this.alDeseos, required this.alComida, this.alSortear});
  final EstadoSocial estado;
  final VoidCallback alParticipar, alDeseos, alComida;

  /// Quien organiza: cerrar la inscripción y sortear (avisa a todxs).
  final VoidCallback? alSortear;

  static List<(IconData, String, String, String)> pendientes(EstadoSocial e) => [
    // El día del cierre (o después), a quien organiza (Victor, 2026-12-05).
    if (e.organiza &&
        e.puedeArea('amigo') &&
        e.modulo('amigoSecreto') &&
        !e.sorteado &&
        e.estadoAprobacion == 'publicado' &&
        e.cierre != null &&
        !Fechas.hoy().isBefore(e.cierre!))
      (
        Symbols.shuffle_rounded,
        Fechas.hoy().isAtSameMomentAs(e.cierre!)
            ? 'Hoy es el último día para inscribirse al amigo secreto. Cierra la inscripción y haz el sorteo.'
            : 'Ya pasó la fecha de inscripción del amigo secreto. Cierra la inscripción y haz el sorteo.',
        'Cerrar y sortear',
        'sortear',
      ),
    if (e.asiste && e.modulo('amigoSecreto') && !e.participaAmigo && e.inscripcionAbierta && !e.sorteado)
      (Symbols.redeem_rounded, 'No participas del amigo secreto. ¿Quieres participar?', 'Participar', 'amigo'),
    if (e.asiste && e.modulo('amigoSecreto') && e.participaAmigo && e.perfil.vacio)
      (Symbols.list_alt_rounded, 'No completaste tus pistas. ¿Las completas?', 'Completar', 'deseos'),
    if (e.asiste && e.modulo('comida') && e.seccionesParte.isNotEmpty && e.miParte < 1)
      (
        Symbols.restaurant_rounded,
        e.miParte <= 0 ? 'Aún no pusiste qué llevarás al evento.' : 'Te falta completar lo que llevas.',
        e.miParte <= 0 ? 'Anotar' : 'Completar',
        'comida',
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final l = pendientes(estado);
    return AnimatedSize(
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      alignment: Alignment.topCenter,
      child: l.isEmpty
          ? const SizedBox(width: double.infinity)
          // Con el formato de las ayudas (como "¿Qué es un curso?"), pero
          // siempre abierto y con un botón por cosa (Victor, 2026-11-22).
          // Aparece con fundido y dice directamente qué falta (Victor, 2026-12-05).
          : TweenAnimationBuilder<double>(
              key: ValueKey(l.map((x) => x.$4).join()),
              tween: Tween(begin: 0, end: 1),
              duration: Movimiento.largo,
              curve: Movimiento.curva,
              builder: (_, v, hijo) => Opacity(
                opacity: v,
                child: Transform.translate(offset: Offset(0, 12 * (1 - v)), child: hijo),
              ),
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, (_, texto, boton, que)) in l.indexed) ...[
                      if (i > 0) const SizedBox(height: 20),
                      Text(
                        texto,
                        style: TextStyle(fontSize: 15, height: 1.35, fontWeight: FontWeight.w700, color: p.sobreSuave),
                      ),
                      const SizedBox(height: 10),
                      FilledButton(
                        onPressed: switch (que) {
                          'amigo' => alParticipar,
                          'deseos' => alDeseos,
                          'sortear' => alSortear,
                          _ => alComida,
                        },
                        child: Text(boton),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}

/// Fila de una actividad: ícono con degradado, título y estado completos, flecha.
class _FilaPieza extends StatelessWidget {
  const _FilaPieza(this.c);
  final _CardPieza c;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final linea = [if (c.estado != null) c.estado!, if (c.destacado != null) c.destacado!].join(' · ');
    return Material(
      color: p.tarjeta,
      borderRadius: BorderRadius.circular(PivotRadios.grande),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: c.alTocar,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(gradient: c.gradiente ?? PivotPaleta.degradadoMarca, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
                child: Icon(c.icono, size: 22, color: PivotPaleta.sobreSeccion),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.titulo,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.texto),
                    ),
                    if (linea.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        linea,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.estadoActivo ? p.marcaTexto : p.textoSecundario),
                      ),
                    ],
                    const SizedBox(height: 2),
                    Text(c.texto, style: TextStyle(fontSize: 13, height: 1.3, color: p.textoSecundario)),
                  ],
                ),
              ),
              Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cuántas pastillas entran en [filas] filas de [ancho] (Wrap con separación 6).
/// [extra] es lo que suma cada pastilla además del texto (relleno e ícono).
int cuantasCabenEnFilas(List<String> textos, double ancho, {int filas = 2, double extra = 20, double maxTexto = 200, required TextStyle estilo}) {
  var fila = 1;
  var x = 0.0;
  for (var i = 0; i < textos.length; i++) {
    final tp = TextPainter(
      text: TextSpan(text: textos[i], style: estilo),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout();
    final w = (tp.width > maxTexto ? maxTexto : tp.width) + extra;
    final nx = x == 0 ? w : x + 6 + w;
    if (nx > ancho && x > 0) {
      fila++;
      if (fila > filas) return i;
      x = w;
    } else {
      x = nx;
    }
  }
  return textos.length;
}
