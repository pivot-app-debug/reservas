import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/espacio_barra.dart';

import 'package:url_launcher/url_launcher.dart';

import '../../core/moneda.dart';
import '../../core/pronombres.dart';
import '../../core/fechas.dart';
import '../../core/onda_avance.dart';
import '../../core/tema.dart';
import '../widgets_comunes.dart';
import 'mensajeria.dart';
import 'pistas_screen.dart';
import 'ruletas_pendientes.dart';
import 'que_lleva_calculo.dart';
import 'social_editar_tarjetas.dart';
import 'social_juego_screen.dart';
import 'social_repo.dart';
import 'social_vista.dart' show estadosSociales, versionSocial;
import '../../core/movimiento.dart';
import '../../core/hoja_vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../../core/grupo_conectado.dart';
import '../../core/flotante.dart';
import '../../core/dialogo.dart';
import '../../core/vidrio.dart';
import '../../ajustes/componentes.dart' show abrirFormulario, HojaBase;
import '../../core/toast.dart';

/// Piezas del evento Social que comparten la cuenta del equipo (detalle del
/// evento) y lx invitadx +1 sin cuenta (InvitadoSocialScreen).

class TarjetaSocial extends StatelessWidget {
  const TarjetaSocial({super.key, required this.titulo, this.icono, required this.children, this.accion, this.estado, this.estadoActivo = true, this.fab});
  final String titulo;
  final IconData? icono;
  final List<Widget> children;
  final Widget? accion;

  /// Pastilla de estado a la derecha del título ("Participas", "50 %"), para
  /// saber qué te toca sin leer la tarjeta (Victor, 2026-11-20).
  final String? estado;

  /// Rosada si te toca o ya estás; gris si es solo un dato.
  /// Botón flotante cuando la tarjeta está en su subsección.
  final Widget? fab;
  final bool estadoActivo;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    // Dentro de una subsección va sin marco ni título: los pone la pantalla, y
    // el lápiz sube a su barra (Victor, 2026-11-21: los lápices se veían colgados).
    final sinMarco = context.dependOnInheritedWidgetOfExactType<SinMarcoSocial>();
    if (sinMarco != null) {
      final barra = sinMarco.accion;
      if (barra != null) WidgetsBinding.instance.addPostFrameCallback((_) => barra.value = accion);
      final flotante = sinMarco.fab;
      if (flotante != null) WidgetsBinding.instance.addPostFrameCallback((_) => flotante.value = fab);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (accion != null && barra == null) Align(alignment: Alignment.centerRight, child: accion),
          ...children,
        ],
      );
    }
    // Como Liga y Progreso (DISENO.md, 2026-12-05): el título va afuera, en
    // mayúsculas chicas, y la tarjeta lleva solo el contenido.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 0, 6),
            child: Row(
              children: [
                Expanded(child: Text(titulo.toUpperCase(), style: PivotEstilos.tituloSeccion(p))),
                if (estado != null) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Etiqueta(texto: estado!, apagada: !estadoActivo),
                  ),
                ],
                // El lápiz en un cuadro cuadrado, así se ve redondo y no
                // ovalado (Victor, 2026-12-11).
                if (accion != null)
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                    child: Center(child: accion),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
            child: AnimatedSize(
              duration: Movimiento.medio,
              curve: Movimiento.curva,
              alignment: Alignment.topCenter,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ícono de tarjeta en un cuadrito de color (mismo formato en toda la fiesta).
class IconoTarjetaSocial extends StatelessWidget {
  const IconoTarjetaSocial({super.key, required this.icono});
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.chip)),
      child: Icon(icono, size: 18, color: p.marcaTexto),
    );
  }
}

/// El tope del regalo bien a la vista (Victor, 2026-11-28): franja con
/// degradado, ícono de regalo y el valor grande.
class BannerTopeRegalo extends StatelessWidget {
  const BannerTopeRegalo({super.key, required this.monto, required this.gradiente, this.texto});
  final String monto;
  final LinearGradient gradiente;
  final String? texto;

  @override
  Widget build(BuildContext context) {
    const t = PivotPaleta.sobreSeccion;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(gradient: gradiente, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: t.withValues(alpha: 0.2), shape: BoxShape.circle),
            child: const Icon(Symbols.redeem_rounded, color: t),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tope del regalo',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: t.withValues(alpha: 0.9)),
                ),
                if (texto != null) Text(texto!, style: TextStyle(fontSize: 12.5, color: t.withValues(alpha: 0.85))),
              ],
            ),
          ),
          Text(
            monto,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: t),
          ),
        ],
      ),
    );
  }
}

/// Marca que una tarjeta va dentro de otra (filas de "Detalles").
class SinMarcoSocial extends InheritedWidget {
  const SinMarcoSocial({super.key, required super.child, this.accion, this.fab, this.cabecera});

  /// Cabecera fija arriba de la subsección (recibe si está compacta).
  final ValueNotifier<Widget Function(bool compacta)?>? cabecera;

  /// Si está, el lápiz de la tarjeta va a la barra de la pantalla.
  final ValueNotifier<Widget?>? accion;

  /// Botón flotante de la subsección (por ejemplo «Editar» en Qué llevar).
  final ValueNotifier<Widget?>? fab;
  static bool de(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SinMarcoSocial>() != null;
  static SinMarcoSocial? marco(BuildContext context) => context.getInheritedWidgetOfExactType<SinMarcoSocial>();
  @override
  bool updateShouldNotify(SinMarcoSocial oldWidget) => false;
}

/// Detalles de la fiesta en filas (Victor, 2026-11-20): dress code, playlist,
/// premios y dudas. Cada fila muestra una línea y se abre al tocarla.
class DetallesSocial extends StatefulWidget {
  const DetallesSocial({super.key, required this.filas});

  /// (ícono, título, resumen, contenido)
  final List<(IconData, String, String, Widget)> filas;

  @override
  State<DetallesSocial> createState() => _DetallesSocialState();
}

class _DetallesSocialState extends State<DetallesSocial> {
  final _abiertas = <String>{};

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.grande)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Text('DETALLES', style: PivotEstilos.tituloSeccion(p)),
          ),
          for (final (i, (icono, titulo, resumen, contenido)) in widget.filas.indexed) ...[
            if (i > 0) const SizedBox(height: 2),
            InkWell(
              onTap: () => setState(() => _abiertas.contains(titulo) ? _abiertas.remove(titulo) : _abiertas.add(titulo)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Icon(icono, size: 20, color: p.marcaTexto),
                    const SizedBox(width: 12),
                    Text(
                      titulo,
                      style: TextStyle(fontWeight: FontWeight.w600, color: p.texto),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _abiertas.contains(titulo) ? '' : resumen,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: TextStyle(fontSize: 13, color: p.textoSecundario),
                      ),
                    ),
                    AnimatedRotation(
                      turns: _abiertas.contains(titulo) ? 0.5 : 0,
                      duration: Movimiento.corto,
                      child: Icon(Symbols.expand_more_rounded, color: p.textoSecundario),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: Movimiento.medio,
              curve: Movimiento.curva,
              alignment: Alignment.topCenter,
              child: _abiertas.contains(titulo)
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      child: SinMarcoSocial(child: contenido),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

String montoSocial(num? n, [String? simbolo]) {
  if (n == null) return '';
  final s = (simbolo == null || simbolo.isEmpty) ? Moneda.s : simbolo;
  return '$s${n == n.roundToDouble() ? n.toInt() : n.toStringAsFixed(2)}';
}

/// Botón de solo ícono en un círculo, con el mismo ancho y alto (Victor,
/// 2026-12-11: el lápiz de las tarjetas se veía ovalado). Va en la cabecera de
/// las tarjetas y en las barras de las subsecciones de la fiesta.
Widget botonRedondoSocial({required IconData icono, required VoidCallback? alTocar, String? tooltip, double tam = 44}) => IconButton(
  tooltip: tooltip,
  onPressed: alTocar,
  icon: Icon(icono),
  style: IconButton.styleFrom(
    shape: const CircleBorder(),
    minimumSize: Size.square(tam),
    padding: EdgeInsets.zero,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  ),
);

String cantidadSocial(num n) => n == n.roundToDouble() ? '${n.toInt()}' : n.toStringAsFixed(1);

/// Unidad según la cantidad (Victor, 2026-12-17): con 1 va en singular y con
/// 0 o más en plural ("1 cosa", "2 cosas", "1 porción", "0 porciones").
String unidadSocial(String unidad, num cantidad) {
  final u = unidad.trim();
  if (u.isEmpty) return u;
  const invariables = {'kg', 'g', 'mg', 'ml', 'l', 'lt', 'lts', 'oz', 'lb', 'lbs', 'km', 'cm', 'mm', 'm'};
  if (invariables.contains(u.toLowerCase())) return u;
  return cantidad == 1 ? _unidadSingular(u) : _unidadPlural(u);
}

String _unidadSingular(String u) {
  final s = u.toLowerCase();
  if (s.endsWith('iones')) return '${u.substring(0, u.length - 5)}ión';
  if (s.endsWith('dades')) return '${u.substring(0, u.length - 5)}dad';
  if (s.endsWith('tades')) return '${u.substring(0, u.length - 5)}tad';
  if (s.endsWith('ones')) return '${u.substring(0, u.length - 4)}ón';
  if (s.endsWith('ces')) return '${u.substring(0, u.length - 3)}z';
  if (s.endsWith('ores') || s.endsWith('ares') || s.endsWith('eres') || s.endsWith('ires')) return u.substring(0, u.length - 2);
  if (s.endsWith('es') && s.length > 3) {
    // Plurales de palabras terminadas en consonante: paredes, árboles, meses.
    final tallo = s.substring(0, s.length - 2);
    if ('dlnrjs'.contains(tallo[tallo.length - 1])) return u.substring(0, u.length - 2);
  }
  if (s.endsWith('s') && s.length > 1) return u.substring(0, u.length - 1);
  return u;
}

String _unidadPlural(String u) {
  final s = u.toLowerCase();
  const vocales = 'aeiouáéíóúü';
  if (s.endsWith('s')) return u;
  if (s.endsWith('ión')) return '${u.substring(0, u.length - 3)}iones';
  if (s.endsWith('z')) return '${u.substring(0, u.length - 1)}ces';
  if (vocales.contains(s[s.length - 1])) return '${u}s';
  return '${u}es';
}

/// Formulario corto (Victor, 2026-11-20). Desde el 11/12 es una subsección
/// como los demás formularios (`abrirFormulario` + `HojaBase`): nada que se
/// escriba con teclado va en una hoja de abajo. Cerrar con la × es cancelar.
Future<bool?> hojaFormulario(
  BuildContext context, {
  required String titulo,
  required String accion,
  required Widget Function(BuildContext context, StateSetter set) contenido,
}) {
  return abrirFormulario<bool>(
    context,
    builder: (_) => StatefulBuilder(
      builder: (h, set) => HojaBase(titulo: titulo, accion: (accion, () => Navigator.pop(h, true)), child: contenido(h, set)),
    ),
  );
}

/// Al marcar Asistiré en una fiesta (Victor, 2026-11-20): ¿participas del
/// amigo secreto y del regalo robado? Se pregunta una vez; si se cierra sin
/// responder, cuenta como que sí participa.
Future<void> preguntarParticipacion(BuildContext context, SocialRepo repo, EstadoSocial e, VoidCallback alCambiar) async {
  final fase = e.juegoRobado['fase'];
  final amigo = e.modulo('amigoSecreto') && e.inscripcionAbierta && !e.sorteado;
  final robado = e.modulo('regaloRobado') && e.inscripcionAbierta && (fase == null || fase == 'pila');
  if (!e.asiste || e.respondioParticipa || (!amigo && !robado)) return;
  var siAmigo = e.participaAmigo, siRobado = e.participaRobado;
  await abrirHoja<void>(
    context,
    builder: (h) => StatefulBuilder(
      builder: (h, set) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('¡Vas a la fiesta!', style: Theme.of(h).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                'Cuéntanos si participas, así se te toma en cuenta. Lo puedes cambiar después desde cada tarjeta.',
                style: TextStyle(color: h.pivot.textoSecundario),
              ),
              const SizedBox(height: 8),
              if (amigo)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Symbols.redeem_rounded),
                  title: const Text('Participo del amigo secreto'),
                  value: siAmigo,
                  onChanged: (v) => set(() => siAmigo = v),
                ),
              if (robado)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Symbols.card_giftcard_rounded),
                  title: const Text('Juego al regalo robado'),
                  value: siRobado,
                  onChanged: (v) => set(() => siRobado = v),
                ),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => Navigator.pop(h), child: const Text('Listo')),
            ],
          ),
        ),
      ),
    ),
  );
  try {
    await repo.participar(amigo: amigo ? siAmigo : null, robado: robado ? siRobado : null);
    alCambiar();
  } catch (_) {}
}

/// ¿Come y bebe? (Victor, 18-12-2026): solo quien organiza, para casos
/// puntuales. Devuelve lo elegido o null.
Future<ComeBebe?> elegirComeBebe(BuildContext context, ComeBebe actual, {required String de}) => abrirHoja<ComeBebe>(
  context,
  builder: (h) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text('¿$de come y bebe en la fiesta?', style: Theme.of(h).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: Text('Así se calcula mejor cuánto llevar. Igual aporta con algo, aunque sea chico.', style: TextStyle(color: h.pivot.textoSecundario)),
          ),
          for (final o in ComeBebe.opciones)
            ListTile(
              leading: Icon(iconoComeBebe(o)),
              title: Text(o.textoDe),
              trailing: o == actual ? const Icon(Symbols.check_rounded) : null,
              onTap: () => Navigator.pop(h, o),
            ),
        ],
      ),
    ),
  ),
);

IconData iconoComeBebe(ComeBebe o) => switch ((o.come, o.bebe)) {
  (true, true) => Symbols.restaurant_rounded,
  (false, true) => Symbols.no_meals_rounded,
  (true, false) => Symbols.no_drinks_rounded,
  _ => Symbols.celebration_rounded,
};

/// Formulario grande en su propia pantalla (Victor, 2026-11-20): lo que tiene
/// muchos campos va en una subsección; lo corto, en [hojaFormulario].
Future<bool?> pantallaFormulario(
  BuildContext context, {
  required String titulo,
  required String accion,
  required Widget Function(BuildContext context, StateSetter set) contenido,
}) {
  return Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder: (_) => StatefulBuilder(
        builder: (h, set) => Scaffold(
          // El contenido pasa por detrás de la barra (Victor, 2026-12-11).
          extendBodyBehindAppBar: true,
          appBar: BarraPivot(
            title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          // Botón fijo en `BarraAbajo` (definición global: sin fondo sólido ni corte).
          // Sube con el teclado, como antes.
          bottomNavigationBar: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(h).bottom),
            child: BarraAbajo(
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56), shape: const StadiumBorder()),
                onPressed: () => Navigator.pop(h, true),
                child: Text(accion),
              ),
            ),
          ),
          body: SingleChildScrollView(padding: EdgeInsets.fromLTRB(20, aireArriba(h), 20, 16 + BarraAbajo.fundido), child: contenido(h, set)),
        ),
      ),
    ),
  );
}

void avisarSocial(BuildContext context, String texto) {
  Avisos(context).mostrar(texto);
}

// ─── Ficha del amigo secreto ──────────────────────────────────────────────

class FichaAmigoVista extends StatelessWidget {
  const FichaAmigoVista({super.key, required this.ficha, this.tope, this.simbolo, this.cabecera = true});
  final FichaAmigo ficha;
  final num? tope;
  final String? simbolo;

  /// false: sin la fila de nombre (la ruleta lo muestra grande arriba).
  final bool cabecera;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final pf = ficha.perfil;
    // Cada bloque en su tarjeta, ordenado (Victor, 2026-12-06).
    Widget tarjeta(String titulo, Widget hijo) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titulo, style: PivotEstilos.tituloSeccion(p)),
            const SizedBox(height: 8),
            hijo,
          ],
        ),
      ),
    );
    Widget bloque(String titulo, List<String> items, {bool apagado = false}) => items.isEmpty
        ? const SizedBox.shrink()
        : tarjeta(
            titulo,
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final t in items) Etiqueta(texto: t, apagada: apagado)],
            ),
          );

    final tallas = [
      if ((pf.tallas['camiseta'] ?? '').isNotEmpty) 'Camiseta: ${pf.tallas['camiseta']}',
      if ((pf.tallas['medias'] ?? '').isNotEmpty) 'Medias: ${pf.tallas['medias']}',
      if ((pf.tallas['otra'] ?? '').isNotEmpty) '${pf.tallas['otra']}',
    ];
    final deseos = pf.wishlist;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (cabecera)
          Row(
            children: [
              AvatarPersona(nombre: ficha.nombre, foto: ficha.foto, tamano: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ficha.nombre,
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.texto),
                    ),
                    if (ficha.invitadxDe != null) Text('Invitadx de ${ficha.invitadxDe}', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                    if (tope != null) ...[const SizedBox(height: 6), Etiqueta(texto: 'Tope ${montoSocial(tope, simbolo)}')],
                  ],
                ),
              ),
            ],
          ),
        if (pf.vacio) tarjeta('PISTAS', Text('Todavía no agregó pistas. Vuelve a mirar más adelante.', style: TextStyle(color: p.textoSecundario))),
        bloque('LE GUSTA', pf.gustos),
        bloque('SOBRE SU PERSONA', pf.sobreMi),
        bloque('PREFIERE QUE NO LE REGALEN', pf.noRegalar, apagado: true),
        bloque('TALLAS', tallas),
        if (deseos.isNotEmpty)
          tarjeta(
            'LISTA DE DESEOS',
            Column(
              children: [
                for (final d in deseos)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Icon(Symbols.card_giftcard_rounded, color: p.textoSecundario),
                    title: Text(d.texto, style: TextStyle(color: p.texto)),
                    subtitle: d.nota.isEmpty ? null : Text(d.nota),
                    trailing: d.link.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Abrir enlace',
                            icon: const Icon(Symbols.open_in_new_rounded),
                            onPressed: () => launchUrl(Uri.parse(d.link), mode: LaunchMode.externalApplication),
                          ),
                  ),
              ],
            ),
          ),
        // Wishlist externa (Wishdeck, Amazon u otra).
        if (pf.wishlistLink.trim().isNotEmpty)
          for (final (i, l) in pf.wishlistLink.split(RegExp(r'\s+')).where((x) => x.isNotEmpty).indexed) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => launchUrl(Uri.parse(l), mode: LaunchMode.externalApplication),
              icon: const Icon(Symbols.open_in_new_rounded),
              label: Text(i == 0 ? 'Ver su lista en otra app' : 'Ver su lista ${i + 1}'),
            ),
          ],
      ],
    );
  }
}

// ─── Amigo secreto (estado, ruleta y ficha oculta) ────────────────────────

class AmigoSecretoTarjeta extends StatefulWidget {
  const AmigoSecretoTarjeta({
    super.key,
    required this.repo,
    required this.estado,
    required this.alCambiar,
    this.simbolo,
    this.pronombres,
    this.organizar,
    this.soloOrganizar = false,
  });
  final SocialRepo repo;

  /// Desde el botón de ajustes de la tarjeta (Victor, 2026-12-06): solo lo que
  /// configura quien organiza (tope, cierre, inscritxs y sorteo).
  final bool soloOrganizar;

  /// Para quien organiza: inscritxs, cierre y sorteo, en la misma tarjeta (Victor, 2026-11-20).
  final Widget? organizar;

  /// Pronombres de quien mira: los textos para la persona se adaptan (Victor, 2026-11-20).
  final Object? pronombres;
  final EstadoSocial estado;
  final VoidCallback alCambiar;
  final String? simbolo;

  @override
  State<AmigoSecretoTarjeta> createState() => _AmigoSecretoTarjetaState();
}

class _AmigoSecretoTarjetaState extends State<AmigoSecretoTarjeta> {
  Widget _fundidoAmigo(String estado, Widget hijo) => AnimatedSwitcher(
    key: const ValueKey('amigo-principal'),
    duration: Movimiento.largo,
    switchInCurve: Movimiento.curva,
    switchOutCurve: Movimiento.curvaSalida,
    transitionBuilder: Movimiento.plegable,
    layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
    child: KeyedSubtree(key: ValueKey(estado), child: hijo),
  );

  Future<void> _girar() => girarRuletaAmigo(context, repo: widget.repo, estado: widget.estado, simbolo: widget.simbolo, alCambiar: widget.alCambiar);

  Future<void> _pistas() async {
    final cambio = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PistasScreen(repo: widget.repo, inicial: widget.estado.perfil),
      ),
    );
    if (cambio == true) widget.alCambiar();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final e = widget.estado;
    final cierre = e.cierre;
    final estado = e.estadoAmigo;
    final pf = e.perfil;
    final ficha = e.ficha;
    final List<Widget> contenido = [];
    if (widget.soloOrganizar) {
      final cierre0 = e.cierre;
      return TarjetaSocial(
        titulo: 'Organizar el amigo secreto',
        icono: Symbols.tune_rounded,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Symbols.payments_rounded, color: p.marcaTexto),
            title: const Text('Tope del regalo'),
            subtitle: Text(e.topeAmigo == null ? 'Sin tope' : montoSocial(e.topeAmigo, widget.simbolo)),
            trailing: TextButton(onPressed: () => EditarTarjetas(context, widget.repo, e, widget.alCambiar).amigo(), child: const Text('Cambiar')),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Symbols.event_busy_rounded, color: p.marcaTexto),
            title: const Text('Cierre de la inscripción'),
            subtitle: Text(e.sorteado ? 'El sorteo ya se hizo.' : (cierre0 == null ? 'Sin fecha' : '${Fechas.dia(cierre0)} ${Fechas.corta(cierre0)}')),
            trailing: e.sorteado
                ? null
                : TextButton(onPressed: () => EditarTarjetas(context, widget.repo, e, widget.alCambiar).amigo(), child: const Text('Cambiar')),
          ),
          ?widget.organizar,
        ],
      );
    }
    if (e.topeAmigo != null) {
      contenido.add(BannerTopeRegalo(monto: montoSocial(e.topeAmigo, widget.simbolo), gradiente: PivotPaleta.degradadoMarca));
      contenido.add(const SizedBox(height: 12));
    }
    switch (estado) {
      case 'sin_sorteo' when e.asiste && !e.participaAmigo:
        // Eligió no participar (Victor, 2026-11-20).
        contenido.add(
          Text(
            'Elegiste no participar del amigo secreto. Igual vienes a la fiesta.${e.inscripcionAbierta ? ' Para cambiarlo, toca el lápiz.' : ''}',
            style: TextStyle(color: p.textoSecundario),
          ),
        );
      case 'sin_sorteo':
        contenido.add(
          Text(
            !e.asiste
                ? 'Confirma tu asistencia para entrar al amigo secreto.'
                : e.inscripcionAbierta && cierre != null
                ? conPronombres(
                    'Estás inscritx. El sorteo se hace al cerrar la inscripción, el ${cierre.day}/${cierre.month}. Mientras tanto, completa tus pistas.',
                    widget.pronombres,
                  )
                : 'La inscripción cerró. Pronto se hará el sorteo.',
            style: TextStyle(color: p.textoSecundario),
          ),
        );

      case 'fuera':
        // Fuera del sorteo: se dice por qué y no se piden pistas (Victor, 2026-11-20).
        contenido.add(
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Symbols.info_rounded, size: 20, color: p.marcaTexto),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    e.asiste && !e.participaAmigo
                        ? 'Elegiste no participar del amigo secreto. Igual vienes a la fiesta.'
                        : e.asiste
                        ? 'No participas en el amigo secreto: marcaste Asistiré después de que se hizo el sorteo. Igual vienes a la fiesta.'
                        : 'El sorteo del amigo secreto ya se hizo. Si marcas Asistiré, vienes a la fiesta pero no participas en el amigo secreto.',
                    style: TextStyle(color: p.sobreSuave),
                  ),
                ),
              ],
            ),
          ),
        );
      // La ruleta y lo que te tocó ocupan el mismo lugar y pasan de uno a otro
      // con un fundido, sin corte (Victor, 2026-12-06).
      case 'por_revelar':
        contenido.add(
          _fundidoAmigo(
            'por_revelar',
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Gira tu ruleta para descubrir a quién le regalas.', style: TextStyle(color: p.texto)),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  onPressed: _girar,
                  icon: const Icon(Symbols.casino_rounded),
                  label: const Text('Girar mi ruleta'),
                ),
              ],
            ),
          ),
        );
      case 'revelado':
        contenido.add(
          _fundidoAmigo(
            'revelado',
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (e.amigoEntregaDespues)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Tu amigo secreto no podrá ir a la fiesta, pero sigue participando: entrégale tu regalo después.',
                      style: TextStyle(fontWeight: FontWeight.w600, color: p.marcaTexto),
                    ),
                  ),
                if (ficha != null)
                  AmigoAsignadoTarjeta(
                    ficha: ficha,
                    idEvento: e.idEvento,
                    tope: e.topeAmigo,
                    simbolo: widget.simbolo,
                    repo: widget.repo,
                    alCambiar: widget.alCambiar,
                  ),
              ],
            ),
          ),
        );
    }
    // Participar o no, a la vista (Victor, 2026-12-07): antes solo se elegía
    // al marcar Asistiré o con el lápiz, y no se encontraba.
    if (e.asiste && e.inscripcionAbierta && !e.sorteado) {
      contenido.add(
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            'Participo del amigo secreto',
            style: TextStyle(color: p.texto, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(e.participaAmigo ? 'Entras al sorteo.' : 'No entras al sorteo; igual vienes a la fiesta.'),
          value: e.participaAmigo,
          onChanged: (v) async {
            await widget.repo.participar(amigo: v);
            widget.alCambiar();
          },
        ),
      );
    }
    contenido.add(const SizedBox(height: 12));
    final fuera = estado == 'fuera' || (e.asiste && !e.participaAmigo);
    contenido.add(
      ListTile(
        // Fuera del sorteo, las pistas y la wishlist quedan deshabilitadas.
        enabled: !fuera,
        contentPadding: EdgeInsets.zero,
        leading: Icon(Symbols.lightbulb_outline_rounded, color: fuera ? p.textoSecundario : p.marcaTexto),
        title: Text(
          'Mis pistas',
          style: TextStyle(color: p.texto, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          fuera
              ? 'No hace falta: esta vez no participas'
              : pf.vacio
              ? 'Cuéntale a tu amigo secreto qué te gusta'
              : '${pf.gustos.length + pf.sobreMi.length + pf.noRegalar.length} pistas · ${pf.wishlist.length} regalos que te gustaría recibir',
        ),
        trailing: const Icon(Symbols.chevron_right_rounded),
        onTap: fuera ? null : _pistas,
      ),
    );
    return TarjetaSocial(
      titulo: 'Amigo secreto',
      icono: Symbols.redeem_rounded,
      estado: e.asiste ? (e.participaAmigo ? 'Participas' : 'No participas') : null,
      estadoActivo: e.participaAmigo,
      // Lápiz (Victor, 2026-11-20): quien organiza edita la tarjeta (y su participación);
      // el resto, solo si participa, hasta el cierre.
      accion: e.puedeArea('amigo')
          ? EditarTarjetas.boton(() => EditarTarjetas(context, widget.repo, e, widget.alCambiar).amigo())
          : e.asiste && e.inscripcionAbierta && !e.sorteado
          ? EditarTarjetas.boton(() => EditarTarjetas(context, widget.repo, e, widget.alCambiar).participacion(amigo: true))
          : null,
      children: [...contenido, ?widget.organizar],
    );
  }
}

/// Ruleta: gira suave, se detiene y revela a quién le regalas. El sorteo ya
/// está hecho en el servidor; la ruleta solo lo muestra.
class RuletaScreen extends StatefulWidget {
  const RuletaScreen({super.key, required this.repo, this.tope, this.simbolo});
  final SocialRepo repo;
  final num? tope;
  final String? simbolo;

  @override
  State<RuletaScreen> createState() => _RuletaScreenState();
}

class _RuletaScreenState extends State<RuletaScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _giro = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));
  late Animation<double> _angulo = const AlwaysStoppedAnimation(0);
  FichaAmigo? _ficha;
  String? _error;
  bool _girando = false, _listo = false;

  @override
  void dispose() {
    _giro.dispose();
    super.dispose();
  }

  Future<void> _girar() async {
    if (_girando) return;
    setState(() {
      _girando = true;
      _error = null;
    });
    final azar = math.Random();
    final fin = 2 * math.pi * (6 + azar.nextDouble());
    _angulo = Tween<double>(begin: 0, end: fin).animate(CurvedAnimation(parent: _giro, curve: Curves.easeOutQuart));
    final vuelta = _giro.forward(from: 0);
    try {
      final f = await widget.repo.revelar();
      await vuelta.orCancel.catchError((_) {});
      if (!mounted) return;
      setState(() {
        _ficha = f;
        _listo = true;
      });
    } catch (e) {
      _giro.stop();
      if (mounted) {
        setState(() {
          _girando = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      // El contenido pasa por detrás de la barra (Victor, 2026-12-11).
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: const Text('Tu amigo secreto'),
        leading: IconButton(icon: const Icon(Symbols.close_rounded), onPressed: () => Navigator.of(context).pop(_ficha)),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(24, aireArriba(context), 24, aireAbajo(context)),
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 500),
              switchInCurve: Curves.easeOutBack,
              transitionBuilder: (c, a) => FadeTransition(
                opacity: a,
                child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(a), child: c),
              ),
              child: _listo && _ficha != null
                  ? Column(
                      key: const ValueKey('revelado'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // «Te tocó:» y la persona en grande; abajo sus datos ordenados (Victor, 2026-12-06).
                        Text(
                          'Te tocó:',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 16, color: p.textoSecundario),
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: AvatarPersona(nombre: _ficha!.nombre, foto: _ficha!.foto, tamano: 92),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _ficha!.nombre,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: p.texto),
                        ),
                        if (_ficha!.invitadxDe != null)
                          Text(
                            'Invitadx de ${_ficha!.invitadxDe}',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: p.textoSecundario),
                          ),
                        if (widget.tope != null) ...[
                          const SizedBox(height: 8),
                          Center(child: Etiqueta(texto: 'Tope ${montoSocial(widget.tope, widget.simbolo)}')),
                        ],
                        const SizedBox(height: 8),
                        FichaAmigoVista(ficha: _ficha!, tope: widget.tope, simbolo: widget.simbolo, cabecera: false),
                        const SizedBox(height: 20),
                        Text(
                          'Es secreto: no se lo cuentes a nadie. Lo vuelves a ver en la tarjeta A quién le regalas.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: p.textoSecundario),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                          onPressed: () => Navigator.of(context).pop(_ficha),
                          child: const Text('Listo'),
                        ),
                      ],
                    )
                  : Column(
                      key: const ValueKey('ruleta'),
                      children: [
                        const SizedBox(height: 12),
                        Icon(Symbols.arrow_drop_down_rounded, size: 56, color: p.texto),
                        AspectRatio(
                          aspectRatio: 1,
                          child: AnimatedBuilder(
                            animation: _giro,
                            builder: (_, _) => Transform.rotate(
                              angle: _angulo.value,
                              child: CustomPaint(
                                painter: _PintorRuleta(colores: PivotPaleta.confeti, borde: p.tarjeta, texto: p.sobreMarca),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        if (_error != null) ...[
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: p.marcaTexto),
                          ),
                          const SizedBox(height: 12),
                        ],
                        FilledButton.icon(
                          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                          onPressed: _girando ? null : _girar,
                          icon: const Icon(Symbols.casino_rounded),
                          label: Text(_girando ? 'Girando…' : 'Girar'),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PintorRuleta extends CustomPainter {
  _PintorRuleta({required this.colores, required this.borde, required this.texto});
  final List<Color> colores;
  final Color borde, texto;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    const n = 12;
    final rect = Rect.fromCircle(center: c, radius: r);
    final sweep = 2 * math.pi / n;
    for (var i = 0; i < n; i++) {
      canvas.drawArc(rect, i * sweep - math.pi / 2, sweep, true, Paint()..color = colores[i % colores.length]);
      canvas.drawArc(
        rect,
        i * sweep - math.pi / 2,
        sweep,
        true,
        Paint()
          ..color = borde
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      final ang = i * sweep - math.pi / 2 + sweep / 2;
      final tp = TextPainter(
        text: TextSpan(
          text: '?',
          style: TextStyle(color: texto, fontSize: r * 0.16, fontWeight: FontWeight.w900),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final pos = c + Offset(math.cos(ang), math.sin(ang)) * r * 0.7;
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    }
    canvas.drawCircle(c, r * 0.16, Paint()..color = borde);
  }

  @override
  bool shouldRepaint(_PintorRuleta old) => old.colores != colores || old.borde != borde || old.texto != texto;
}

// ─── Comida compartida ────────────────────────────────────────────────────

/// "¿Qué llevamos?" (Victor, 2026-11-20): comida, bebida y cosas en una sola
/// lista de secciones. Todxs ven quién lleva qué para no repetir; quien está a
/// cargo arma las secciones desde aquí, marca lo que hace falta y deja ideas.
class ComidaTarjeta extends StatelessWidget {
  const ComidaTarjeta({
    super.key,
    required this.repo,
    required this.estado,
    required this.alCambiar,
    this.vista = 'todo',
    this.asisten = const [],
    this.alAgregar,
  });
  final SocialRepo repo;
  final EstadoSocial estado;
  final VoidCallback alCambiar;

  /// Qué llevar en 3 pestañas (Victor, 2026-11-22): 'mio' (Yo llevo),
  /// 'resto' (El resto lleva) o 'falta' (lo que hay que llevar). 'todo' = todo junto.
  final String vista;

  /// Quienes van (usuario, nombre): quien organiza ve en "El resto lleva" a quién le falta.
  final List<(String, String)> asisten;

  /// "Agregar algo" en Yo llevo: pasa a la pestaña Falta.
  final VoidCallback? alAgregar;

  /// Anotarse en una sección (desde la tarjeta resumida).
  Future<void> anotarEn(BuildContext context, CategoriaComida c) => _anotar(context, c);

  /// Anotarse (Victor, 2026-11-20): cuánto rinde lo que llevas lo decides tú,
  /// en la unidad de la sección (porciones, litros…).
  /// Siempre se puede llevar de más, aunque la sección o tu parte ya estén cubiertas.
  /// Editar lo que llevo (Victor, 18-12-2026): el mismo formulario con lo que
  /// anotaste; al guardar reemplaza lo anterior, sin borrar a mano.
  Future<void> editarMio(BuildContext context, CategoriaComida c, Map a) => _anotar(context, c, previo: a);

  Future<void> _anotar(BuildContext context, CategoriaComida c, {String? sugerencia, Map? previo}) async {
    final e = estado;
    // Cuánto rinde lo decide quien lleva (Victor, 2026-11-20: "un pollo rinde
    // más"): se pregunta en la unidad de la sección, sin cálculos de la app.
    final enLitros = c.liquida;
    final valor = TextEditingController(
      text: previo != null && !c.porCosa ? _num((previo['cantidad'] as num?) ?? 1) : (c.enPorciones || enLitros ? '' : _num(math.max(1, c.porPersona))),
    );
    final detalle = TextEditingController(text: previo != null ? '${previo['detalle'] ?? ''}' : (sugerencia ?? ''));
    bool? paraTodxs;
    final yaParte = e.miParte;
    // Para quién lo anotas: tú o tu invitadx (Victor, 18-12-2026).
    final invitables = e.asiste ? e.invitadxsParaAnotar : const <Map<String, dynamic>>[];
    String? paraInv = previo == null ? null : ('${previo['invitadoId'] ?? ''}'.isEmpty ? null : '${previo['invitadoId']}');
    final ok = await pantallaFormulario(
      context,
      titulo: c.nombre,
      accion: previo != null ? 'Guardar' : 'Me anoto',
      contenido: (d, set) {
        final p = d.pivot;
        final n = num.tryParse(valor.text.replaceAll(',', '.')) ?? 0;
        final cantidad = n;
        final restaCupo = math.max(0, c.limite - c.aportado);
        final restaMeta = math.max(0, c.meta - c.aportado);
        final parte = paraTodxs == false || !e.asiste ? 0.0 : e.parteDe(c, cantidad);
        final secundario = TextStyle(fontSize: 13, color: p.textoSecundario);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (invitables.isNotEmpty) ...[
              const Text('¿Para quién lo anotas?'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(label: const Text('Para mí'), selected: paraInv == null, onSelected: (_) => set(() => paraInv = null)),
                  for (final i in invitables)
                    ChoiceChip(label: Text('Para ${i['nombre']}'), selected: paraInv == '${i['id']}', onSelected: (_) => set(() => paraInv = '${i['id']}')),
                ],
              ),
              const SizedBox(height: 16),
            ],
            if (c.cerrada || c.limite > 0)
              Text(
                c.limite > 0
                    ? '${restaCupo == 1 ? 'Queda' : 'Quedan'} ${cantidadSocial(restaCupo)} de ${cantidadSocial(c.limite)}.'
                    : 'Esta sección ya está completa, pero igual puedes llevar más.',
                style: secundario,
              )
            else if (c.meta > 0 && !c.porCosa)
              Text('${restaMeta == 1 ? 'Falta' : 'Faltan'} ${cantidadSocial(restaMeta)} ${unidadSocial(c.unidad, restaMeta)}.', style: secundario),
            if (c.cerrada || c.limite > 0 || (c.meta > 0 && !c.porCosa)) const SizedBox(height: 12),
            TextField(
              controller: detalle,
              autofocus: sugerencia == null,
              maxLength: 80,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: c.porCosa ? '¿Qué llevas?' : '¿Qué llevas? (opcional)', counterText: ''),
              onChanged: (_) => set(() {}),
            ),
            if (!c.porCosa) ...[
              const SizedBox(height: 16),
              Text(c.enPorciones ? '¿Cuántas porciones rinde lo que llevas?' : (enLitros ? '¿Cuántos litros llevas?' : '¿Cuánto llevas?')),
              const SizedBox(height: 6),
              _Contador(controller: valor, paso: enLitros ? 0.5 : 1, sufijo: unidadSocial(c.unidad, n), alCambiar: () => set(() {})),
              if (c.enPorciones || enLitros) ...[const SizedBox(height: 6), Text('Tú decides cuánto rinde.', style: secundario)],
            ],
            // "¿Para quién?" solo con cosas de uso personal (vasos, platos,
            // cubiertos): la comida o las servilletas son para todxs (Victor, 2026-11-20).
            if (esDeUsoPersonal(c.nombre) || esDeUsoPersonal(detalle.text)) ...[
              const SizedBox(height: 16),
              const Text('¿Para quién?'),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: GrupoConectado<bool>(
                  emptySelectionAllowed: true,
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: true, label: Text('Para todxs')),
                    ButtonSegment(value: false, label: Text('Solo para mí')),
                  ],
                  selected: {?paraTodxs},
                  onSelectionChanged: (s) => set(() => paraTodxs = s.isEmpty ? null : s.first),
                ),
              ),
            ],
            // Sin «Ya cubriste tu parte» si ya tenías el 100 % (QA 2026-11-27).
            if (paraInv == null && e.asiste && e.cuentaParaParte(c) && paraTodxs != false && yaParte < 1) ...[
              const SizedBox(height: 10),
              Text(
                yaParte + parte >= 1 ? 'Con esto cubres tu parte ✓' : 'Con esto llegas al ${((yaParte + parte) * 100).round()} % de tu parte.',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.marcaTexto),
              ),
            ],
          ],
        );
      },
    );
    final v = c.porCosa ? 1 : num.tryParse(valor.text.replaceAll(',', '.'));
    final n = v;
    final texto = detalle.text.trim();
    // Se liberan cuando terminó de cerrarse la ventana (la animación todavía los usa).
    Future.delayed(const Duration(milliseconds: 400), () {
      valor.dispose();
      detalle.dispose();
    });
    if (ok != true || !context.mounted) return;
    if (c.porCosa && texto.isEmpty) return avisarSocial(context, 'Escribe qué llevas.');
    if (n == null || n <= 0) return avisarSocial(context, 'Indica cuánto llevas.');
    // ¿Está en la sección correcta? (Victor, 17-12-2026: una ensalada en
    // postres desordena la cuenta). Se puede dejar igual.
    var destino = c;
    if (c.enPorciones && texto.isNotEmpty) {
      final parece = tipoPlatoDe(texto);
      final actual = c.tipoPlato ?? tipoPlatoDe(c.nombre);
      final otra = estado.comida.where((x) => x.enPorciones && x.id != c.id && (x.tipoPlato ?? tipoPlatoDe(x.nombre)) == parece).firstOrNull;
      if (parece != null && actual != parece && otra != null && context.mounted) {
        final nombreTipo = tiposPlato.firstWhere((t) => t.$1 == parece).$2.toLowerCase();
        final tipoActual = tiposPlato.where((t) => t.$1 == actual).firstOrNull?.$2.toLowerCase();
        // Siempre que sospeche, una ventana para que se lea (Victor, 18-12-2026).
        final mover = await mostrarDialogo<bool>(
          context: context,
          builder: (d) => AlertDialog(
            icon: const Icon(Symbols.help_rounded),
            title: const Text('Espera…'),
            content: Text(
              '$texto parece $nombreTipo. ¿Quieres anotarlo en ${otra.nombre}?'
              '${tipoActual == null ? '' : ' ¿O crees que es $tipoActual?'}\n\nSi queda en su lugar, Pivot calcula mejor lo que falta y lo que sobra.',
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tipoActual == null ? 'Dejar en ${c.nombre}' : 'Es $tipoActual')),
              FilledButton(onPressed: () => Navigator.pop(d, true), child: Text('Anotar en ${otra.nombre}')),
            ],
          ),
        );
        if (mover == null || !context.mounted) return;
        if (mover) destino = otra;
      }
    }
    try {
      // Si no se preguntó, no se guarda (cuenta como para todxs).
      await repo.anotarComida(
        destino.id,
        n,
        texto,
        paraTodxs: esDeUsoPersonal(destino.nombre) || esDeUsoPersonal(texto) ? paraTodxs : null,
        paraInvitado: paraInv,
      );
      // Al editar, lo nuevo ya quedó: se quita lo anterior.
      if (previo != null) await repo.quitarAporte('${previo['id']}');
      alCambiar();
    } catch (e) {
      if (context.mounted) avisarSocial(context, e.toString());
    }
  }

  /// Número corto: 1, 1.5, 0.75.
  static String _num(num n) => n == n.roundToDouble() ? '${n.toInt()}' : n.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');

  // ─── Quien está a cargo ──────────────────────────────────────────────────

  // ─── Secciones por tipo (Victor, 2026-11-20) ──────────────────────────────
  // Comida (porciones) y Bebida (litros): se pide según cuántas personas
  // asisten y lo que come y toma cada una en promedio (lápiz de la tarjeta).
  // Cosas: sin límite, hasta N o 1 cada X personas.

  static const _sugeridas = <(String, String, IconData)>[
    ('Platos salados', 'comida', Symbols.dinner_dining_rounded),
    ('Acompañantes', 'comida', Symbols.rice_bowl_rounded),
    ('Postres', 'comida', Symbols.cake_rounded),
    ('Snacks', 'comida', Symbols.cookie_rounded),
    ('Pan', 'comida', Symbols.bakery_dining_rounded),
    ('Bebidas', 'bebida', Symbols.local_drink_rounded),
    ('Alcohol', 'bebida', Symbols.wine_bar_rounded),
    ('Jugos', 'bebida', Symbols.emoji_food_beverage_rounded),
    ('Hielo', 'cosas', Symbols.ac_unit_rounded),
    ('Vasos y platos', 'cosas', Symbols.local_cafe_rounded),
    ('Cubiertos', 'cosas', Symbols.restaurant_rounded),
    ('Servilletas', 'cosas', Symbols.layers_rounded),
    ('Adornos', 'cosas', Symbols.celebration_rounded),
  ];

  /// Ícono representativo de lo que se lleva en una sección (Victor,
  /// 2026-12-15): comida, bebida, hielo, vajilla, adornos… Usa los mismos
  /// íconos de las sugerencias para que todo se vea igual.
  static IconData iconoPara(CategoriaComida c) {
    final n = c.nombre.toLowerCase();
    if (n.contains('hielo')) return Symbols.ac_unit_rounded;
    if (n.contains('alcohol') || n.contains('vino') || n.contains('cerveza') || n.contains('trago')) return Symbols.wine_bar_rounded;
    if (n.contains('jugo') || n.contains('gaseosa') || n.contains('refresco')) return Symbols.emoji_food_beverage_rounded;
    if (n.contains('bebida') || n.contains('agua')) return Symbols.local_drink_rounded;
    if (n.contains('vaso') || n.contains('vajilla')) return Symbols.local_cafe_rounded;
    if (n.contains('cubierto')) return Symbols.restaurant_rounded;
    if (n.contains('servilleta') || n.contains('mantel')) return Symbols.layers_rounded;
    if (n.contains('adorno') || n.contains('decor') || n.contains('glob')) return Symbols.celebration_rounded;
    if (n.contains('postre') || n.contains('dulce') || n.contains('torta')) return Symbols.cake_rounded;
    if (n.contains('snack') || n.contains('bocadito')) return Symbols.cookie_rounded;
    if (n.contains('pan')) return Symbols.bakery_dining_rounded;
    if (n.contains('acompañ') || n.contains('arroz') || n.contains('papa') || n.contains('ensalada')) return Symbols.rice_bowl_rounded;
    if (n.contains('salado') || n.contains('plato') || n.contains('comida')) return Symbols.dinner_dining_rounded;
    if (c.dieta) return Symbols.restaurant_rounded;
    if (c.liquida) return Symbols.local_drink_rounded;
    if (c.enPorciones) return Symbols.dinner_dining_rounded;
    if (c.porCosa) return Symbols.inventory_2_rounded;
    return Symbols.restaurant_rounded;
  }

  /// "+": sugiere lo que todavía no está; o una sección propia.
  Future<void> _agregar(BuildContext context) async {
    final hay = {for (final c in estado.comida) c.nombre.trim().toLowerCase()};
    final libres = [
      for (final x in _sugeridas)
        if (!hay.contains(x.$1.toLowerCase())) x,
    ];
    final elegida = await abrirHoja<(String, String, IconData)?>(
      context,
      builder: (h) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('¿Qué agregamos?', style: Theme.of(h).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              if (libres.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final x in libres) ActionChip(avatar: Icon(x.$3, size: 18), label: Text(x.$1), onPressed: () => Navigator.pop(h, x))],
                ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                onPressed: () => Navigator.pop(h, ('', '', Symbols.add_rounded)),
                icon: const Icon(Symbols.add_rounded),
                label: const Text('Otra sección'),
              ),
            ],
          ),
        ),
      ),
    );
    if (elegida == null || !context.mounted) return;
    if (elegida.$1.isEmpty) return _editar(context);
    try {
      await repo.editarComida(
        nombre: elegida.$1,
        unidad: switch (elegida.$2) {
          'comida' => 'porciones',
          'bebida' => 'litros',
          _ => 'cosas',
        },
        porPersona: switch (elegida.$2) {
          'comida' => estado.consumoPorciones,
          'bebida' => estado.consumoLitros,
          _ => 1,
        },
        modo: elegida.$2 == 'cosas' ? 'libre' : 'meta',
        cupoTipo: '',
        cupo: 0,
      );
      alCambiar();
      if (context.mounted) avisarSocial(context, 'Se agregó ${elegida.$1}.');
    } catch (e) {
      if (context.mounted) avisarSocial(context, e.toString());
    }
  }

  /// Lápiz: cuánto come y toma cada persona en promedio.
  Future<void> _consumo(BuildContext context) async {
    final porciones = TextEditingController(text: cantidadSocial(estado.consumoPorciones));
    final litros = TextEditingController(text: cantidadSocial(estado.consumoLitros));
    // Dos campos: hoja de abajo (regla de edición, Victor 18-12-2026).
    final ok = await hojaFormulario(
      context,
      // Título corto: el largo se cortaba en la barra (Victor, 2026-12-15).
      titulo: 'Porciones',
      accion: 'Guardar',
      contenido: (d, set) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Explicación en tarjeta, con el mismo formato que las ayudas (Victor, 2026-12-15).
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: PivotExpresivo.informativa(d.pivot), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Symbols.info_rounded, size: 20, color: d.pivot.sobreSuave),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Con esto se calcula cuánto pedir según cuántas personas asisten. Si se suma alguien, se ajusta solo para que no falte nada.',
                    style: TextStyle(fontSize: 13.5, height: 1.35, color: d.pivot.sobreSuave),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: porciones,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Porciones del plato principal por persona', suffixText: 'porciones'),
          ),
          const SizedBox(height: 6),
          Text('Los acompañamientos se piden igual. Las entradas, snacks y postres, la mitad.', style: TextStyle(fontSize: 13, color: d.pivot.textoSecundario)),
          const SizedBox(height: 16),
          TextField(
            controller: litros,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Bebida por persona', suffixText: 'litros'),
          ),
        ],
      ),
    );
    final po = num.tryParse(porciones.text.replaceAll(',', '.')), li = num.tryParse(litros.text.replaceAll(',', '.'));
    Future.delayed(const Duration(milliseconds: 400), () {
      porciones.dispose();
      litros.dispose();
    });
    if (ok != true || !context.mounted) return;
    try {
      await repo.editarConsumo(porciones: po, litros: li);
      alCambiar();
    } catch (e) {
      if (context.mounted) avisarSocial(context, e.toString());
    }
  }

  Future<void> _editar(BuildContext context, [CategoriaComida? c]) async {
    final nombre = TextEditingController(text: c?.nombre ?? '');
    final ideas = TextEditingController(text: (c?.sugerencias ?? const []).join(', '));
    // Tipo de la sección (comida, bebida o cosas).
    var tipo = c == null ? 'comida' : (c.enPorciones ? 'comida' : (c.liquida ? 'bebida' : 'cosas'));
    // Tipo de plato: null = lo deduce el servidor del nombre.
    var plato = c?.tipoPlato;
    // Cosas: 'libre' | 'hasta' | 'cada'.
    var limite = c == null || c.modo == 'libre' || c.modo == 'cada' ? 'libre' : (c.modo == 'total' ? 'hasta' : 'cada');
    final hasta = TextEditingController(text: c?.modo == 'total' && c?.total != null ? cantidadSocial(c!.total!) : '');
    final cadaX = TextEditingController(
      text: c != null && c.modo == 'meta' && !c.enPorciones && !c.liquida && c.porPersona > 0 ? cantidadSocial(1 / c.porPersona) : '',
    );
    const espacio = SizedBox(height: 16);
    final ok = await pantallaFormulario(
      context,
      titulo: c == null ? 'Agregar sección' : 'Editar ${c.nombre}',
      accion: 'Guardar',
      contenido: (d, set) {
        final secundario = TextStyle(fontSize: 13, color: d.pivot.textoSecundario);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: nombre,
              autofocus: c == null,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nombre de la sección', counterText: ''),
            ),
            espacio,
            const Text('¿Qué es?', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: GrupoConectado<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'comida', label: Text('Comida'), icon: Icon(Symbols.restaurant_rounded)),
                  ButtonSegment(value: 'bebida', label: Text('Bebida'), icon: Icon(Symbols.local_drink_rounded)),
                  ButtonSegment(value: 'cosas', label: Text('Cosas'), icon: Icon(Symbols.inventory_2_rounded)),
                ],
                selected: {tipo},
                onSelectionChanged: (x) => set(() => tipo = x.first),
              ),
            ),
            const SizedBox(height: 8),
            if (tipo == 'comida') ...[
              espacio,
              const Text('¿Qué tipo de plato es?', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (v, t, _) in tiposPlato) ChoiceChip(label: Text(t), selected: plato == v, onSelected: (on) => set(() => plato = on ? v : null)),
                ],
              ),
              const SizedBox(height: 8),
              Text(() {
                final f = tiposPlato.where((x) => x.$1 == plato).firstOrNull?.$3;
                final base = estado.consumoPorciones;
                if (f == null)
                  return 'Si no eliges, Pivot lo deduce del nombre. El plato principal va en ${cantidadSocial(base)} ${unidadSocial('porciones', base)} por persona; los acompañamientos igual y las entradas, snacks y postres, la mitad.';
                final n = base * f;
                return 'Se pide según cuántas personas asisten: ${cantidadSocial(n)} ${unidadSocial('porciones', n)} por persona${f < 1 ? ', la mitad que el plato principal' : ''}. Lo cambias con el lápiz de la tarjeta.';
              }(), style: secundario),
            ],
            if (tipo == 'bebida')
              Text(
                'Se pide según cuántas personas asisten: ${cantidadSocial(estado.consumoLitros)} ${unidadSocial('litros', estado.consumoLitros)} por persona (lo cambias con el lápiz de la tarjeta).',
                style: secundario,
              ),
            if (tipo == 'cosas') ...[
              espacio,
              const Text('¿Cuántas se necesitan?', style: TextStyle(fontWeight: FontWeight.w700)),
              RadioGroup<String>(
                groupValue: limite,
                onChanged: (v) => set(() => limite = v ?? 'libre'),
                child: Column(
                  children: [
                    const RadioListTile(
                      contentPadding: EdgeInsets.zero,
                      value: 'libre',
                      title: Text('Sin límite'),
                      subtitle: Text('Cada quien lleva lo que quiera.'),
                    ),
                    RadioListTile(
                      contentPadding: EdgeInsets.zero,
                      value: 'hasta',
                      title: const Text('Hasta un número de cosas'),
                      subtitle: limite == 'hasta'
                          ? TextField(
                              controller: hasta,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'Máximo', suffixText: 'cosas'),
                            )
                          : null,
                    ),
                    RadioListTile(
                      contentPadding: EdgeInsets.zero,
                      value: 'cada',
                      title: const Text('1 cosa por cada cierto número de personas'),
                      subtitle: limite == 'cada'
                          ? TextField(
                              controller: cadaX,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: '1 cosa por cada…', suffixText: 'personas'),
                            )
                          : const Text('Se ajusta sola con quienes asisten.'),
                    ),
                  ],
                ),
              ),
            ],
            espacio,
            TextField(
              controller: ideas,
              maxLines: null,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Ejemplos para quien se anota (opcional)'),
            ),
            const SizedBox(height: 6),
            Text('Separados por comas. Aparecen como sugerencias para anotarse (ej. en Postres: torta, flan).', style: secundario),
          ],
        );
      },
    );
    final n = nombre.text.trim();
    final h = num.tryParse(hasta.text.replaceAll(',', '.')), x = num.tryParse(cadaX.text.replaceAll(',', '.'));
    final sug = [
      for (final s in ideas.text.split(','))
        if (s.trim().isNotEmpty) s.trim(),
    ];
    Future.delayed(const Duration(milliseconds: 400), () {
      for (final t in [nombre, ideas, hasta, cadaX]) {
        t.dispose();
      }
    });
    if (ok != true || !context.mounted) return;
    if (n.isEmpty) return avisarSocial(context, 'Escribe el nombre de la sección.');
    if (tipo == 'cosas' && limite == 'hasta' && (h == null || h <= 0)) return avisarSocial(context, 'Indica el máximo.');
    if (tipo == 'cosas' && limite == 'cada' && (x == null || x <= 0)) return avisarSocial(context, 'Indica cada cuántas personas.');
    try {
      await repo.editarComida(
        categoriaId: c?.id,
        nombre: n,
        unidad: switch (tipo) {
          'comida' => 'porciones',
          'bebida' => 'litros',
          _ => 'cosas',
        },
        porPersona: switch (tipo) {
          'comida' => estado.consumoPorciones,
          'bebida' => estado.consumoLitros,
          _ => limite == 'cada' ? 1 / x! : 1,
        },
        tipoPlato: tipo == 'comida' ? plato : null,
        modo: tipo != 'cosas' ? 'meta' : (limite == 'libre' ? 'libre' : (limite == 'hasta' ? 'total' : 'meta')),
        total: tipo == 'cosas' && limite == 'hasta' ? h : null,
        sugerencias: sug,
        cupoTipo: '',
        cupo: 0,
      );
      alCambiar();
    } catch (e) {
      if (context.mounted) avisarSocial(context, e.toString());
    }
  }

  Future<void> _accionSeccion(BuildContext context, CategoriaComida c, String accion) async {
    try {
      switch (accion) {
        case 'editar':
          return await _editar(context, c);
        case 'falta':
          await repo.editarComida(categoriaId: c.id, falta: !c.falta);
        case 'borrar':
          final si = await mostrarDialogo<bool>(
            context: context,
            builder: (d) => AlertDialog(
              title: Text('¿Quitar ${c.nombre}?'),
              content: const Text('Solo se puede si nadie se anotó todavía.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Volver')),
                FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Quitar')),
              ],
            ),
          );
          if (si != true) return;
          await repo.editarComida(categoriaId: c.id, borrar: true);
      }
      alCambiar();
    } catch (e) {
      if (context.mounted) avisarSocial(context, e.toString());
    }
  }

  /// Para el resumen de la tarjeta (Victor, 2026-11-21: quitar con un "−").
  Future<void> quitarAporte(BuildContext context, String id) => _quitar(context, id);

  Future<void> _quitar(BuildContext context, String id) async {
    try {
      await repo.quitarAporte(id);
      alCambiar();
    } catch (e) {
      if (context.mounted) avisarSocial(context, e.toString());
    }
  }

  // Sin "para todxs" (Victor, 2026-11-22): es lo normal; solo se aclara lo que es solo para sí.
  static String _para(Object? v) => v == false ? 'solo para sí' : '';

  @override
  Widget build(BuildContext context) => _ListaQueLleva(t: this);
}

/// Rediseño de "Qué lleva cada quien" (Victor, 2026-11-20): cada sección es
/// una fila compacta (nombre, barra fina y un indicador) que se despliega con
/// quién lleva qué. Abiertas solo las que hacen falta y las que te faltan;
/// las completas van al final, agrupadas.
class _ListaQueLleva extends StatefulWidget {
  const _ListaQueLleva({required this.t});
  final ComidaTarjeta t;

  @override
  State<_ListaQueLleva> createState() => _ListaQueLlevaState();
}

class _ListaQueLlevaState extends State<_ListaQueLleva> {
  final Map<String, bool> _abierta = {};
  bool _verCompletadas = false;

  EstadoSocial get _e => widget.t.estado;

  bool _teFalta(CategoriaComida c) => _e.asiste && c.modo == 'cada' && !c.cerrada && c.mias < c.porPersona;
  bool _abiertaPorDefecto(CategoriaComida c) => !c.cerrada && (c.falta || _teFalta(c));

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final t = widget.t;
    final e = _e;
    final admin = e.puedeComida;
    final abiertas = e.comida.where((c) => !c.cerrada).toList()..sort((a, b) => (b.falta ? 1 : 0) - (a.falta ? 1 : 0));
    final completas = e.comida.where((c) => c.cerrada).toList();
    // Lo que todavía le falta al grupo, con cuánto (Victor, 2026-11-20: "más directo").
    // Las libres o sin meta no cuentan (Victor, 2026-12-16): no hace falta llevar nada.
    final faltan = [
      for (final c in abiertas)
        if (c.faltaTraer) c,
    ];
    final resto = [
      for (final c in abiertas)
        if (!c.faltaTraer) c,
    ];
    final mias = [
      for (final c in e.comida)
        for (final a in c.aportes)
          if (a['mio'] == true) (c, a),
    ];
    if (t.vista == 'unica') return _vistaUnica(context, p, mias);
    if (t.vista == 'mio') return _vistaMia(context, p, mias);
    if (t.vista == 'resto') return _vistaResto(context, p);
    return TarjetaSocial(
      titulo: 'Qué llevar',
      icono: Symbols.restaurant_rounded,
      // Quien organiza edita con el botón flotante «Editar» de la pestaña Falta
      // (Victor, 2026-12-05); fuera de la subsección siguen los íconos.
      accion: admin && !SinMarcoSocial.de(context)
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                botonRedondoSocial(icono: Symbols.edit_rounded, alTocar: () => t._consumo(context), tooltip: 'Cuánto come y toma cada persona'),
                botonRedondoSocial(icono: Symbols.add_rounded, alTocar: () => t._agregar(context), tooltip: 'Agregar sección'),
              ],
            )
          : null,
      fab: admin
          ? FloatingActionButton.extended(
              onPressed: () async {
                final op = await abrirHoja<String>(
                  context,
                  builder: (h) => SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          leading: const Icon(Symbols.tune_rounded),
                          title: const Text('Porciones'),
                          subtitle: const Text('Cuánto come y toma cada persona'),
                          onTap: () => Navigator.pop(h, 'porciones'),
                        ),
                        ListTile(leading: const Icon(Symbols.add_rounded), title: const Text('Agregar una sección'), onTap: () => Navigator.pop(h, 'seccion')),
                      ],
                    ),
                  ),
                );
                if (!context.mounted) return;
                if (op == 'porciones') t._consumo(context);
                if (op == 'seccion') t._agregar(context);
              },
              icon: const Icon(Symbols.edit_rounded),
              label: const Text('Editar'),
            )
          : null,
      children: [
        // Sin "Asisten N personas" (Victor, 2026-12-06); solo el aviso si no confirmó.
        if (!e.asiste) Text('Confirma tu asistencia para anotarte.', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
        // Tiene dieta o alergias en Salud sin prender para eventos (solo lo ve esa persona).
        if (e.yo['comidaSinUsar'] == true)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              'Tienes alergias en Salud que no se están tomando en cuenta. Si quieres que se avisen (sin tu nombre), '
              'agrégalas en Mi perfil, en Salud y emergencia, en Restricciones alimentarias.',
              style: TextStyle(fontSize: 13, color: p.textoSecundario),
            ),
          ),
        // Alergias e intolerancias de quienes van, sin nombres (Victor, 2026-11-20).
        if (e.comidaAlergias.isNotEmpty)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Symbols.warning_amber_rounded, size: 20, color: p.sobreSuave),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Ten en cuenta: entre quienes van hay estas alergias o restricciones: ${e.comidaAlergias.join(', ')}.',
                    style: TextStyle(color: p.sobreSuave),
                  ),
                ),
              ],
            ),
          ),
        // Tu parte (Victor, 2026-11-20): el termómetro siempre a la vista;
        // la frase y lo que llevas, plegados.
        if (t.vista == 'todo' && ((e.asiste && e.hayParte) || mias.isNotEmpty))
          _TuParte(
            valor: e.asiste && e.hayParte ? e.miParte : null,
            secciones: e.seccionesParte.isNotEmpty ? e.seccionesParte.length : e.seccionesLibres.length,
            abierta: _tuParteAbierta,
            alTocar: () => setState(() => _tuParteAbierta = !_tuParteAbierta),
            lleva: [
              for (final (c, a) in mias)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        [
                          '${a['detalle'] ?? ''}'.isEmpty ? c.nombre : '${a['detalle']}',
                          if (!c.porCosa) '${cantidadSocial(a['cantidad'] as num)} ${unidadSocial(c.unidad, a['cantidad'] as num)}',
                          if (ComidaTarjeta._para(a['paraTodxs']).isNotEmpty) ComidaTarjeta._para(a['paraTodxs']),
                        ].join(' · '),
                        style: TextStyle(color: p.sobreSuave),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Quitar',
                      icon: Icon(Symbols.close_rounded, size: 18, color: p.sobreSuave),
                      onPressed: () => t._quitar(context, '${a['id']}'),
                    ),
                  ],
                ),
            ],
          ),
        if (e.comida.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              admin ? 'Todavía no hay secciones. Toca + para agregar la primera.' : 'Quien organiza todavía no armó la lista.',
              style: TextStyle(color: p.textoSecundario),
            ),
          ),
        const SizedBox(height: 4),
        // Falta (Victor, 2026-11-22): todo lo que falta a la vista, sin
        // desplegables ni las completadas. Las libres o sin meta no van acá:
        // no hace falta llevar nada (Victor, 2026-12-16).
        if (t.vista == 'falta') ...[
          if (faltan.isEmpty && e.comida.isNotEmpty) _sinFaltas(p),
          for (final c in faltan) _seccion(context, p, c, admin, fija: true),
        ] else ...[
          // Mismo formato en los tres grupos (Victor, 2026-11-20); solo "Falta aún" en rojo.
          if (faltan.isNotEmpty)
            _grupo(
              p,
              icono: Symbols.error_outline_rounded,
              titulo: 'Sugerido: falta para el evento (${faltan.length})',
              color: p.marcaTexto,
              abierto: _verFaltan,
              alTocar: () => setState(() => _verFaltan = !_verFaltan),
              hijos: [for (final c in faltan) _seccion(context, p, c, admin)],
            ),
          if (resto.isNotEmpty)
            _grupo(
              p,
              icono: Symbols.add_circle_outline_rounded,
              titulo: 'Abiertas (${resto.length})',
              color: p.textoSecundario,
              abierto: _verResto,
              alTocar: () => setState(() => _verResto = !_verResto),
              hijos: [for (final c in resto) _seccion(context, p, c, admin)],
            ),
          if (completas.isNotEmpty)
            _grupo(
              p,
              icono: Symbols.check_circle_rounded,
              titulo: 'Completadas (${completas.length})',
              color: p.textoSecundario,
              abierto: _verCompletadas,
              alTocar: () => setState(() => _verCompletadas = !_verCompletadas),
              hijos: [for (final c in completas) _seccion(context, p, c, admin)],
            ),
        ],
      ],
    );
  }

  bool _tuParteAbierta = false, _verFaltan = true, _verResto = true;

  // ─── Qué llevar en una sola pantalla (Victor, 17-12-2026) ───────────────
  // Sin pestañas ni «Falta»: la app sugiere qué llevar para equilibrar la
  // mesa, «Me anoto con algo» está siempre a mano y, en lugar de porcentajes,
  // se dice en qué se anotó cada persona y en qué puede sumar.

  /// Cuánto de lo necesario ya se lleva en una sección medida (0 si nadie).
  static double _cubierto(CategoriaComida c) => c.meta > 0 ? c.aportado / c.meta : 0;

  /// Secciones de comida o bebida que se calculan según quienes van.
  List<CategoriaComida> get _medibles => [
    for (final c in _e.comida)
      if (!c.porCosa && c.meta > 0) c,
  ];

  /// Lo que más hace falta, o null si no hay nada medible.
  CategoriaComida? get _masFalta {
    final l = _medibles;
    if (l.isEmpty) return null;
    l.sort((a, b) => _cubierto(a).compareTo(_cubierto(b)));
    return l.first;
  }

  /// Sugerencia en una frase: qué conviene llevar según lo que ya hay.
  String _sugerencia() {
    final l = _medibles;
    final falta = _masFalta;
    if (falta == null) return 'Anótate con lo que quieras llevar.';
    if (_cubierto(falta) >= 1) return 'Ya alcanza para quienes van. Si quieres llevar algo más, ${falta.nombre.toLowerCase()} siempre suma.';
    final sobra = [
      for (final c in l)
        if (c != falta && _cubierto(c) >= 1) c,
    ]..sort((a, b) => _cubierto(b).compareTo(_cubierto(a)));
    if (sobra.isNotEmpty) return 'Ya hay bastante en ${sobra.first.nombre.toLowerCase()}. Lo que más se necesita: ${falta.nombre.toLowerCase()}.';
    return 'Lo que más se necesita: ${falta.nombre.toLowerCase()}.';
  }

  /// Pill de una sección (Victor, 17-12-2026): solo si puede faltar o sobrar;
  /// si está bien, nada. (texto, ¿falta?) o null.
  (String, bool)? _estado(CategoriaComida c) {
    if (c.porCosa || c.meta <= 0 || c.aportes.isEmpty) return null;
    final r = _cubierto(c);
    if (r < 0.8) return ('Puede que falte', true);
    if (r > 1.5) return ('Puede que sobre', false);
    return null;
  }

  /// Lleva comida: algo en porciones (Victor, 17-12-2026: solo bebida o cosas
  /// del súper no alcanza si otras personas cocinan).
  static bool _esComida(CategoriaComida c) => c.enPorciones;

  /// Qué puede sumar alguien que solo llevó bebida o cosas, o nada.

  /// La comida que más se necesita (sin contar bebidas).
  CategoriaComida? get _masComida {
    final l = [
      for (final c in _medibles)
        if (_esComida(c)) c,
    ]..sort((a, b) => _cubierto(a).compareTo(_cubierto(b)));
    return l.firstOrNull;
  }

  /// Hoja «Me anoto con algo»: primero lo sugerido, después lo que más hace
  /// falta y al final lo demás. Elegir la sección pone lo que llevas en su lugar.
  Future<void> _meAnoto(BuildContext context) async {
    final e = _e;
    if (!e.asiste) {
      avisarSocial(context, 'Confirma tu asistencia para anotarte.');
      return;
    }
    final sug = _masFalta;
    final abiertas =
        [
          for (final c in e.comida)
            if (!c.llena) c,
        ]..sort((a, b) {
          if (a == sug) return -1;
          if (b == sug) return 1;
          final ma = a.porCosa || a.meta <= 0, mb = b.porCosa || b.meta <= 0;
          if (ma != mb) return ma ? 1 : -1;
          return _cubierto(a).compareTo(_cubierto(b));
        });
    if (abiertas.isEmpty) {
      avisarSocial(context, 'Quien organiza todavía no armó la lista.');
      return;
    }
    final elegida = await abrirHoja<CategoriaComida>(
      context,
      builder: (h) {
        final p = h.pivot;
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            children: [
              Text(
                '¿Qué vas a llevar?',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.texto),
              ),
              const SizedBox(height: 4),
              Text(_sugerencia(), style: TextStyle(height: 1.35, color: p.textoSecundario)),
              const SizedBox(height: 12),
              for (final c in abiertas)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  leading: Icon(ComidaTarjeta.iconoPara(c), color: p.marcaTexto),
                  title: Text(c.nombre, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    c == sug && _cubierto(c) < 1
                        ? 'Sugerido: es lo que más se necesita'
                        : (c.aportes.isEmpty ? 'Nadie se anotó todavía' : (_estado(c)?.$1 ?? 'Anótate si quieres')),
                  ),
                  trailing: const Icon(Symbols.chevron_right_rounded),
                  onTap: () => Navigator.pop(h, c),
                ),
            ],
          ),
        );
      },
    );
    if (elegida == null || !context.mounted) return;
    widget.t.anotarEn(context, elegida);
  }

  // ─── Tu parte (Victor, 18-12-2026) ──────────────────────────────────────
  // Cumple quien lleva algo de comer y algo de tomar, con comida que rinda
  // para un cuarto de quienes van; o solo comida que rinda para la mitad.
  // Solo bebida o cosas (los adornos no se comen ni se toman), no.
  int get _total =>
      math.max(1, ((_e.conteo['comen'] as num?) ?? (_e.conteo['total'] as num?) ?? (widget.t.asisten.length + _e.invitadosAsistencia.length)).toInt());

  (num, bool) _lleva(bool Function(Map a) de) {
    num porciones = 0;
    var tomar = false;
    for (final c in _e.comida) {
      for (final a in c.aportes) {
        if (!de(a)) continue;
        if (c.enPorciones) porciones += (a['cantidad'] as num?) ?? 0;
        if (c.liquida) tomar = true;
      }
    }
    return (porciones, tomar);
  }

  /// [cb]: si come y bebe (Victor, 18-12-2026). Quien no come o no bebe
  /// aporta menos, pero siempre algo.
  bool _cumple(bool Function(Map a) de, [ComeBebe cb = const ComeBebe(true, true)]) {
    final (po, tomar) = _lleva(de);
    if (!cb.come && !cb.bebe) return po > 0 || tomar || _e.comida.any((c) => c.aportes.any(de));
    if (!cb.come) return tomar || po > 0;
    if (!cb.bebe) return po >= (_total / 4).ceil();
    if (po <= 0) return false;
    return tomar ? po >= (_total / 4).ceil() : po >= (_total / 2).ceil();
  }

  /// Sugerencia en tono suave: «Sugerido: aportar con…» o «Podrías llevar…».
  String _sugerirA(bool Function(Map a) de, {bool yo = true, ComeBebe cb = const ComeBebe(true, true)}) {
    if (!cb.come && !cb.bebe) return 'Sugerido: algo chico para compartir, como algo para brindar, hielo o un adorno.';
    if (!cb.come) return 'Sugerido: aportar con algo de tomar o algo para picar.';
    final (po, tomar) = _lleva(de);
    final f = _masComida?.nombre.toLowerCase();
    if (po <= 0) return f == null ? 'Sugerido: aportar con algo de comer.' : 'Sugerido: aportar con algo de $f.';
    if (!tomar) return yo ? 'Podrías llevar algo de tomar o un poco más de comida.' : 'Podría llevar algo de tomar o un poco más de comida.';
    return f == null ? 'Sugerido: aportar con un poco más de comida.' : 'Sugerido: aportar con algo más de $f.';
  }

  /// Mover lo que alguien anotó a otra sección (quien organiza).
  /// Quien organiza: cambiar de sección o quitar (Victor, 18-12-2026).
  Future<void> _organizar(BuildContext context, CategoriaComida desde, Map a) async {
    final que = '${a['detalle'] ?? ''}'.trim().isEmpty ? desde.nombre : '${a['detalle']}'.trim();
    final accion = await abrirHoja<String>(
      context,
      builder: (h) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                que,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: h.pivot.texto),
              ),
              const SizedBox(height: 4),
              Text('Lo lleva ${a['mio'] == true ? 'tú' : _e.nombreAporte(a)}.', style: TextStyle(color: h.pivot.textoSecundario)),
              const SizedBox(height: 8),
              ListTile(leading: const Icon(Symbols.drive_file_move_rounded), title: const Text('Cambiar de sección'), onTap: () => Navigator.pop(h, 'mover')),
              ListTile(
                leading: Icon(Symbols.delete_outline_rounded, color: h.pivot.marcaTexto),
                title: Text('Quitar', style: TextStyle(color: h.pivot.marcaTexto)),
                subtitle: a['mio'] == true ? null : const Text('Le avisamos a quien lo iba a llevar.'),
                onTap: () => Navigator.pop(h, 'quitar'),
              ),
            ],
          ),
        ),
      ),
    );
    if (accion == null || !context.mounted) return;
    if (accion == 'mover') return _mover(context, desde, a);
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('¿Quitar?'),
        content: Text(a['mio'] == true ? 'Se quita $que de lo que llevas.' : 'Se quita $que de ${_e.nombreAporte(a)}. ¿Seguro?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Quitar')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await widget.t._quitar(context, '${a['id']}');
  }

  Future<void> _mover(BuildContext context, CategoriaComida desde, Map a) async {
    final destino = await abrirHoja<CategoriaComida>(
      context,
      builder: (h) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          children: [
            Text(
              '¿A qué sección lo pasamos?',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: h.pivot.texto),
            ),
            const SizedBox(height: 4),
            Text('${a['nombre']} lleva ${_linea(desde, a)}.', style: TextStyle(color: h.pivot.textoSecundario)),
            const SizedBox(height: 8),
            for (final c in _e.comida)
              if (c.id != desde.id)
                ListTile(
                  leading: Icon(ComidaTarjeta.iconoPara(c), color: h.pivot.marcaTexto),
                  title: Text(c.nombre),
                  onTap: () => Navigator.pop(h, c),
                ),
          ],
        ),
      ),
    );
    if (destino == null || !context.mounted) return;
    try {
      await widget.t.repo.moverAporte('${a['id']}', destino.id);
      widget.t.alCambiar();
      if (context.mounted) avisarSocial(context, 'Pasó a ${destino.nombre}.');
    } catch (e) {
      if (context.mounted) avisarSocial(context, e.toString());
    }
  }

  // ─── Así va la comida (Victor, 18-12-2026) ──────────────────────────────
  // Un anillo por sección arriba de todo: de lo que más falta a lo que sobra.
  // Tocarlo lleva a esa sección para anotarse.
  final Map<String, GlobalKey> _claves = {};
  GlobalKey _claveSeccion(String id) => _claves.putIfAbsent(id, GlobalKey.new);

  void _irASeccion(CategoriaComida c) {
    final ctx = _claves[c.id]?.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(ctx, duration: Movimiento.pantalla, curve: Movimiento.curva, alignment: 0.08);
  }

  Widget _anillos(BuildContext context, PivotPaleta p) {
    final l = _medibles..sort((a, b) => _cubierto(a).compareTo(_cubierto(b)));
    if (l.isEmpty) return const SizedBox.shrink();
    final falta = l.where((c) => _cubierto(c) < 1).firstOrNull;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Así va la comida',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
          ),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(
              children: falta == null
                  ? [const TextSpan(text: 'Ya está todo cubierto. Igual puedes llevar más.')]
                  : [
                      const TextSpan(text: 'Lo que más falta: '),
                      TextSpan(
                        text: falta.nombre,
                        style: TextStyle(fontWeight: FontWeight.w700, color: p.marcaTexto),
                      ),
                      const TextSpan(text: '. Toca un anillo para ir a esa sección.'),
                    ],
            ),
            style: TextStyle(fontSize: 13, height: 1.35, color: p.textoSecundario),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final c in l) _anillo(p, c)]),
          ),
        ],
      ),
    );
  }

  Widget _anillo(PivotPaleta p, CategoriaComida c) {
    final r = _cubierto(c);
    final (texto, color) = c.aportes.isEmpty
        ? ('Nadie todavía', p.marcaTexto)
        : r < 0.8
        ? ('Puede que falte', p.marcaTexto)
        : r < 1
        ? ('Casi listo', p.marcaTexto)
        : r > 1.5
        ? ('Puede que sobre', p.apagado)
        : ('Cubierto', p.texto);
    final completo = r >= 1;
    return InkWell(
      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
      onTap: () => _irASeccion(c),
      child: SizedBox(
        width: 84,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              SizedBox(
                width: 60,
                height: 60,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: r.clamp(0, 1).toDouble()),
                  duration: Movimiento.cambioFondo,
                  curve: Movimiento.curva,
                  builder: (_, v, _) => Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(
                        child: CircularProgressIndicator(
                          value: v,
                          strokeWidth: 6,
                          strokeCap: StrokeCap.round,
                          color: color,
                          backgroundColor: completo ? color : p.suave,
                        ),
                      ),
                      Icon(completo && r <= 1.5 ? Symbols.check_rounded : ComidaTarjeta.iconoPara(c), size: 24, color: color),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                c.nombre,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.texto),
              ),
              Text(
                texto,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, color: color == p.texto ? p.textoSecundario : color),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _vistaUnica(BuildContext context, PivotPaleta p, List<(CategoriaComida, Map<String, dynamic>)> mias) {
    final e = _e, t = widget.t;
    final admin = e.puedeComida;
    bool esMio(Map a) => a['mio'] == true;
    final idsMisInv = {for (final i in e.misInvitados) '${i['id']}'};
    final deMisInvitadxs = [
      for (final c in e.comida)
        for (final a in c.aportes)
          if (idsMisInv.contains('${a['invitadoId'] ?? ''}')) (c, a),
    ];
    final cumplo = _cumple(esMio, e.miComeBebe);
    // Quien organiza: a quién le falta completar su parte, también lxs
    // invitadxs (Victor, 17-12-2026 y 18-12-2026).
    final puedenSumar = <(String, String, String)>[];
    if (e.organiza) {
      String enQue(bool Function(Map a) esDe, ComeBebe cb) {
        if (_cumple(esDe, cb)) return '';
        final secciones = [
          for (final c in e.comida)
            if (c.aportes.any((a) => esDe(a))) c.nombre.toLowerCase(),
        ].toSet();
        final sugerido = _sugerirA(esDe, yo: false, cb: cb);
        return secciones.isEmpty ? 'Todavía no se anotó. $sugerido' : 'Lleva ${secciones.join(', ')}. $sugerido';
      }

      for (final (u, n) in t.asisten) {
        final txt = enQue((a) => '${a['usuario'] ?? ''}'.toLowerCase() == u.toLowerCase(), e.comeBebeDe(u));
        if (txt.isNotEmpty) puedenSumar.add((n, txt, ''));
      }
      for (final i in e.invitadosAsistencia) {
        if (i['confirmado'] != true || (i['asiste'] is bool && i['asiste'] != true)) continue;
        final txt = enQue((a) => '${a['invitadoId'] ?? ''}' == '${i['id']}', e.comeBebeDe('inv:${i['id']}'));
        if (txt.isNotEmpty) puedenSumar.add(('${i['nombre']}', txt, 'invitadx de ${i['anfitrion'] ?? ''}'));
      }
    }
    final titulo = TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto);
    final secundario = TextStyle(fontSize: 14, height: 1.35, color: p.textoSecundario);
    // Card con el mismo estilo para Lo que llevo y Quiénes pueden sumar algo.
    Widget card({required IconData icono, required String texto, Widget? contador, required List<Widget> hijos}) => Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: PivotExpresivo.secundaria(p), borderRadius: BorderRadius.circular(PivotRadios.grande)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconoTarjetaSocial(icono: icono),
              const SizedBox(width: 10),
              Expanded(child: Text(texto, style: titulo)),
              ?contador,
            ],
          ),
          ...hijos,
        ],
      ),
    );
    Widget fila({required Widget inicio, required String arriba, String? medio, required String abajo, Widget? fin}) => Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
      decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Row(
        children: [
          inicio,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  arriba,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.texto),
                ),
                if (medio != null && medio.isNotEmpty) Text(medio, style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
                if (abajo.isNotEmpty) ...[const SizedBox(height: 2), Text(abajo, style: secundario)],
              ],
            ),
          ),
          ?fin,
        ],
      ),
    );
    return TarjetaSocial(
      titulo: 'Qué llevar',
      icono: Symbols.restaurant_rounded,
      // Porciones arriba, en la barra (Victor, 18-12-2026).
      accion: admin ? IconButton(tooltip: 'Porciones', icon: const Icon(Symbols.tune_rounded), onPressed: () => t._consumo(context)) : null,
      fab: e.asiste
          ? FloatingActionButton.extended(onPressed: () => _meAnoto(context), icon: const Icon(Symbols.add_rounded), label: const Text('Me anoto con algo'))
          : null,
      children: [
        _anillos(context, p),
        if (!e.asiste) Text('Confirma tu asistencia para anotarte.', style: secundario),
        if (e.comidaAlergias.isNotEmpty)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
            child: Text(
              'Ten en cuenta: entre quienes van hay estas alergias o restricciones: ${e.comidaAlergias.join(', ')}.',
              style: TextStyle(color: p.sobreSuave),
            ),
          ),
        if (e.comida.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(admin ? 'Todavía no hay secciones. Agrega la primera abajo.' : 'Quien organiza todavía no armó la lista.', style: secundario),
          )
        else if (!e.asiste || !cumplo)
          // Te sugerimos llevar: a quien todavía no completó su parte.
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: PivotExpresivo.informativa(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Symbols.lightbulb_rounded, color: p.sobreSuave),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Te sugerimos llevar',
                        style: TextStyle(fontWeight: FontWeight.w800, color: p.sobreSuave),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _sugerirA(esMio, cb: e.miComeBebe),
                        style: TextStyle(height: 1.35, color: p.sobreSuave),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        // Lo que llevo, con el mismo estilo que Quiénes pueden sumar algo.
        // También lo que anotaste por tus invitadxs (Victor, 18-12-2026).
        if (e.asiste && (mias.isNotEmpty || deMisInvitadxs.isNotEmpty))
          card(
            icono: Symbols.shopping_bag_rounded,
            texto: 'Lo que llevo',
            hijos: [
              for (final (c, a) in [...mias, ...deMisInvitadxs])
                fila(
                  inicio: Icon(ComidaTarjeta.iconoPara(c), size: 26, color: p.marcaTexto),
                  arriba: '${a['detalle'] ?? ''}'.isEmpty ? c.nombre : '${a['detalle']}',
                  medio: a['mio'] == true ? c.nombre : 'Para ${a['nombre']} · ${c.nombre}',
                  abajo: c.porCosa ? '' : '${cantidadSocial(a['cantidad'] as num)} ${unidadSocial(c.unidad, a['cantidad'] as num)}',
                  fin: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(tooltip: 'Editar', icon: const Icon(Symbols.edit_rounded), onPressed: () => t.editarMio(context, c, a)),
                      IconButton(tooltip: 'Quitar', icon: const Icon(Symbols.close_rounded), onPressed: () => t._quitar(context, '${a['id']}')),
                    ],
                  ),
                ),
            ],
          ),
        // Quiénes pueden sumar algo (quien organiza).
        if (puedenSumar.isNotEmpty)
          card(
            icono: Symbols.volunteer_activism_rounded,
            texto: 'Sugerencias para aportar',
            contador: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: PivotExpresivo.activo(p), borderRadius: BorderRadius.circular(PivotRadios.chip)),
              child: Text(
                '${puedenSumar.length}',
                style: TextStyle(fontWeight: FontWeight.w800, color: PivotExpresivo.sobreActivo(p)),
              ),
            ),
            hijos: [
              for (final (n, txt, extra) in puedenSumar)
                fila(
                  inicio: AvatarPersona(nombre: n, foto: '', tamano: 38),
                  arriba: n,
                  medio: extra,
                  abajo: txt,
                ),
            ],
          ),
        // Lo que ya se lleva, por sección y sin cuentas exactas.
        if (e.comida.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text('Lo que ya se lleva', style: titulo),
          for (final c in e.comida)
            KeyedSubtree(
              key: _claveSeccion(c.id),
              child: Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                decoration: BoxDecoration(color: PivotExpresivo.secundaria(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(ComidaTarjeta.iconoPara(c), size: 22, color: p.marcaTexto),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            c.nombre,
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                          ),
                        ),
                        if (_estado(c) case final (String, bool) st)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: st.$2 ? PivotExpresivo.activo(p) : p.suave, borderRadius: BorderRadius.circular(PivotRadios.chip)),
                            child: Text(
                              st.$1,
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: st.$2 ? PivotExpresivo.sobreActivo(p) : p.sobreSuave),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    // Sección vacía con aire (Victor, 17-12-2026: no aplastada).
                    if (c.aportes.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            Expanded(child: Text('Nadie se anotó todavía.', style: secundario)),
                            if (e.asiste)
                              OutlinedButton.icon(
                                onPressed: () => t.anotarEn(context, c),
                                icon: const Icon(Symbols.add_rounded, size: 18),
                                label: const Text('Me anoto'),
                              ),
                          ],
                        ),
                      ),
                    for (final a in c.aportes)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            AvatarPersona(nombre: '${a['nombre'] ?? ''}', foto: '${a['foto'] ?? ''}', tamano: 32),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: a['mio'] == true ? 'Tú' : e.nombreAporte(a),
                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                    TextSpan(text: ' · ${_linea(c, a)}'),
                                  ],
                                ),
                                style: TextStyle(fontSize: 14, color: p.texto),
                              ),
                            ),
                            // Quien organiza la pasa a otra sección o la quita
                            // (Victor, 18-12-2026).
                            if (admin)
                              IconButton(
                                tooltip: 'Reordenar o quitar',
                                visualDensity: VisualDensity.compact,
                                icon: Icon(Symbols.drive_file_move_rounded, size: 18, color: p.textoSecundario),
                                onPressed: () => _organizar(context, c, a),
                              ),
                          ],
                        ),
                      ),
                    if (admin)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(onPressed: () => t._editar(context, c), child: const Text('Editar sección')),
                      ),
                  ],
                ),
              ),
            ),
        ],
        if (admin) ...[
          const SizedBox(height: 16),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: () => t._agregar(context),
            icon: const Icon(Symbols.add_rounded),
            label: const Text('Agregar una sección'),
          ),
        ],
        // Aire para que el botón flotante no tape lo último (Victor, 18-12-2026).
        const SizedBox(height: 88),
      ],
    );
  }

  /// Falta vacía (Victor, 2026-12-16): una card con ícono y texto corto, del
  /// mismo estilo que las cards de la fiesta, en lugar de un hueco.
  Widget _sinFaltas(PivotPaleta p) => Container(
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.grande)),
    child: Row(
      children: [
        const IconoTarjetaSocial(icono: Symbols.check_circle_rounded),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ya no falta nada',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.texto),
              ),
              const SizedBox(height: 2),
              Text('Todo lo que se necesita ya está cubierto.', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
            ],
          ),
        ),
      ],
    ),
  );

  String _linea(CategoriaComida c, Map a) => [
    '${a['detalle'] ?? ''}'.isEmpty ? c.nombre : '${a['detalle']}',
    if (!c.porCosa) '${cantidadSocial(a['cantidad'] as num)} ${unidadSocial(c.unidad, a['cantidad'] as num)}',
    if (ComidaTarjeta._para(a['paraTodxs']).isNotEmpty) ComidaTarjeta._para(a['paraTodxs']),
  ].join(' · ');

  /// Yo llevo: tu parte, lo que llevas (con quitar) y "Agregar algo".
  Widget _vistaMia(BuildContext context, PivotPaleta p, List<(CategoriaComida, Map<String, dynamic>)> mias) {
    final e = _e, t = widget.t;
    final v = e.asiste && e.hayParte ? e.miParte.clamp(0, 1).toDouble() : null;
    return TarjetaSocial(
      titulo: 'Yo llevo',
      children: [
        if (v != null) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'Tu parte',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.texto),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _TermometroAvance(valor: v, fondo: PivotExpresivo.secundaria(p)),
              ),
              const SizedBox(width: 12),
              Text(
                v >= 1 ? 'Listo' : (v > 0 ? 'Algo anotado' : 'Sin anotar'),
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.marcaTexto),
              ),
            ],
          ),
          if (v < 1) ...[
            const SizedBox(height: 8),
            Text('Con comida o bebida en cualquier sección cubres tu parte.', style: TextStyle(fontSize: 14, color: p.textoSecundario)),
          ],
          const SizedBox(height: 14),
        ],
        if (!e.asiste)
          Text('Confirma tu asistencia para anotarte.', style: TextStyle(fontSize: 15, color: p.textoSecundario))
        else if (mias.isEmpty)
          Text('Todavía no te anotaste en ninguna sección.', style: TextStyle(fontSize: 15, color: p.textoSecundario))
        else
          for (final (c, a) in mias)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
              decoration: BoxDecoration(color: PivotExpresivo.secundaria(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
              child: Row(
                children: [
                  // Ícono según lo que se lleva (Victor, 2026-12-15).
                  Icon(ComidaTarjeta.iconoPara(c), size: 24, color: p.marcaTexto),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.nombre, style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                        Text(
                          _linea(c, a),
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: p.texto),
                        ),
                      ],
                    ),
                  ),
                  IconButton(tooltip: 'Quitar', icon: const Icon(Symbols.close_rounded), onPressed: () => t._quitar(context, '${a['id']}')),
                ],
              ),
            ),
        if (e.asiste) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: t.alAgregar,
            icon: const Icon(Symbols.add_rounded),
            label: const Text('Agregar algo'),
          ),
        ],
      ],
    );
  }

  /// El resto lleva: por sección, quién lleva qué. Quien organiza ve además a
  /// quién le falta completar su parte.
  /// El resto lleva (Victor, 2026-11-22): más grande y claro. Arriba, a quién
  /// le falta completar su parte y cuánto; después cada sección en su
  /// recuadro, con quién lleva qué.
  Widget _vistaResto(BuildContext context, PivotPaleta p) {
    final e = _e;
    final secciones = [
      for (final c in e.comida)
        if (c.aportes.any((a) => a['mio'] != true)) c,
    ];
    // Secciones libres abiertas que todavía no tienen aportes de otras
    // personas: van al final como opcionales para anotarse (Victor, 2026-12-16).
    final opcionales = [
      for (final c in e.comida)
        if (c.modo == 'libre' && !c.cerrada && !c.aportes.any((a) => a['mio'] != true)) c,
    ];
    final faltaA = e.organiza && e.hayParte
        ? [
            for (final (u, n) in widget.t.asisten)
              if (e.parteDeUsuario(u) < 1) (u, n, e.parteDeUsuario(u)),
          ]
        : const <(String, String, double)>[];
    final fotos = {
      for (final c in e.comida)
        for (final a in c.aportes) '${a['usuario'] ?? ''}'.toLowerCase(): '${a['foto'] ?? ''}',
    };
    return TarjetaSocial(
      titulo: 'El resto lleva',
      children: [
        if (faltaA.isNotEmpty) ...[
          Text(
            'A ${faltaA.length} ${unidadSocial('personas', faltaA.length)} ${faltaA.length == 1 ? 'le' : 'les'} falta completar su parte',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.marcaTexto),
          ),
          const SizedBox(height: 10),
          for (final (u, n, parte) in faltaA)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  AvatarPersona(nombre: n, foto: fotos[u.toLowerCase()] ?? '', tamano: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                n,
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.texto),
                              ),
                            ),
                            Text(
                              parte <= 0 ? 'Sin anotar' : 'Puede sumar algo más',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.marcaTexto),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _TermometroAvance(valor: parte.clamp(0, 1).toDouble(), fondo: PivotExpresivo.secundaria(p)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
        ],
        if (secciones.isEmpty) Text('Nadie más se anotó todavía.', style: TextStyle(fontSize: 15, color: p.textoSecundario)),
        for (final c in secciones)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
            decoration: BoxDecoration(color: PivotExpresivo.secundaria(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Ícono según lo que se lleva (Victor, 2026-12-15).
                    Icon(ComidaTarjeta.iconoPara(c), size: 24, color: p.marcaTexto),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        c.nombre,
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.texto),
                      ),
                    ),
                    // La libre muestra cuántas otras personas llevan algo, como
                    // las demás secciones (Victor, 2026-12-16).
                    Text(
                      '${c.aportes.where((a) => a['mio'] != true).length}',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.textoSecundario),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                for (final a in c.aportes)
                  if (a['mio'] != true)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          AvatarPersona(nombre: '${a['nombre'] ?? ''}', foto: '${a['foto'] ?? ''}', tamano: 38),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${a['nombre']}',
                                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.texto),
                                ),
                                Text(_linea(c, a), style: TextStyle(fontSize: 14, color: p.textoSecundario)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        AnimatedSize(
          duration: Movimiento.medio,
          curve: Movimiento.curva,
          alignment: Alignment.topCenter,
          child: opcionales.isEmpty
              ? const SizedBox(width: double.infinity)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 16),
                    Text(
                      'Opcionales',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                    ),
                    const SizedBox(height: 2),
                    Text('Secciones libres: anótate si quieres llevar algo.', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                    for (final c in opcionales)
                      Container(
                        margin: const EdgeInsets.only(top: 10),
                        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                        decoration: BoxDecoration(color: PivotExpresivo.secundaria(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
                        child: Row(
                          children: [
                            Icon(ComidaTarjeta.iconoPara(c), size: 24, color: p.marcaTexto),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.nombre,
                                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.texto),
                                  ),
                                  if (c.aportes.isEmpty)
                                    Text('Libre', style: TextStyle(fontSize: 13, color: p.textoSecundario))
                                  else
                                    // La cantidad en vez de decir Cubierto (Victor, 2026-12-16).
                                    Text(
                                      '${c.aportes.length}',
                                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.marcaTexto),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Tooltip(
                              message: 'Me anoto',
                              child: OutlinedButton.icon(
                                onPressed: e.asiste ? () => widget.t.anotarEn(context, c) : null,
                                icon: const Icon(Symbols.add_rounded, size: 18),
                                label: const Text('Me anoto'),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _grupo(
    PivotPaleta p, {
    required IconData icono,
    required String titulo,
    required Color color,
    required bool abierto,
    required VoidCallback alTocar,
    required List<Widget> hijos,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      InkWell(
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Icon(icono, size: 22, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  titulo,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: color),
                ),
              ),
              AnimatedRotation(
                turns: abierto ? 0.5 : 0,
                duration: Movimiento.corto,
                child: Icon(Symbols.expand_more_rounded, color: color),
              ),
            ],
          ),
        ),
      ),
      AnimatedSize(
        duration: Movimiento.medio,
        curve: Movimiento.curva,
        alignment: Alignment.topCenter,
        child: abierto ? Column(children: hijos) : const SizedBox(width: double.infinity),
      ),
    ],
  );

  Widget _seccion(BuildContext context, PivotPaleta p, CategoriaComida c, bool admin, {bool fija = false}) {
    final t = widget.t;
    final abierta = fija || (_abierta[c.id] ?? _abiertaPorDefecto(c));
    final teFalta = _teFalta(c);
    final pide = switch (c.modo) {
      'cada' => 'Cada persona lleva ${cantidadSocial(c.porPersona)}',
      'total' => '${cantidadSocial(c.meta)} ${unidadSocial(c.unidad, c.meta)} en total',
      'libre' => 'Libre',
      _ => '${cantidadSocial(c.porPersona)} ${unidadSocial(c.unidad, c.porPersona)} por persona',
    }; // Cupo de las cosas: "· Cupo: 5". Las de dieta dicen de dónde salen.
    final pideConCupo = c.dieta ? '$pide · por la dieta de quienes van' : (c.limite > 0 ? '$pide · Cupo: ${cantidadSocial(c.limite)}' : pide);
    // Las secciones libres muestran la cantidad de aportes, como las demás
    // (Victor, 2026-12-16).
    // Un solo indicador a la derecha.
    final Widget indicador = c.cerrada
        ? Icon(Symbols.check_circle_rounded, size: 22, color: p.marcaTexto)
        : c.falta
        ? Etiqueta(texto: 'Hace falta', icono: Symbols.priority_high_rounded)
        : teFalta
        ? Text(
            'Te ${(c.porPersona - c.mias).ceil() == 1 ? 'falta 1' : 'faltan ${(c.porPersona - c.mias).ceil()}'}',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.marcaTexto),
          )
        : c.modo == 'libre'
        ? Text(c.aportes.isEmpty ? 'Nadie aún' : '${c.aportes.length}', style: TextStyle(fontSize: 14, color: p.textoSecundario))
        : Text(
            c.limite > 0
                ? '${cantidadSocial(c.aportado)} de ${cantidadSocial(c.limite)}'
                : c.meta > 0
                ? '${cantidadSocial(c.aportado)} de ${cantidadSocial(c.meta)}'
                : (c.aportes.isEmpty ? 'Nadie aún' : '${c.aportes.length}'),
            style: TextStyle(fontSize: 14, color: p.textoSecundario),
          );

    // Solo las ideas que escribió quien organiza (Victor, 2026-12-16): ya no
    // se arman ideas automáticas según la categoría o la festividad.
    final tomadas = {for (final a in c.aportes) '${a['detalle'] ?? ''}'.trim().toLowerCase()};
    final ideas = [
      for (final s in c.sugerencias)
        if (!tomadas.contains(s.trim().toLowerCase())) s,
    ];
    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        // Sin bordes (estilo expresivo): lo que falta va en el tono informativo.
        color: c.falta && !c.cerrada ? PivotExpresivo.informativa(p) : PivotExpresivo.secundaria(p),
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
            onTap: fija ? null : () => setState(() => _abierta[c.id] = !abierta),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
              child: Row(
                children: [
                  // Ícono según lo que se lleva (Victor, 2026-12-15).
                  Icon(ComidaTarjeta.iconoPara(c), size: 22, color: p.marcaTexto),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.nombre,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.texto),
                        ),
                        Text(pideConCupo, style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                      ],
                    ),
                  ),
                  indicador,
                  // Siempre se puede llevar de más, salvo las cosas con el cupo lleno (Victor, 2026-11-20).
                  // Botones compactos: con el ícono de la sección, el título
                  // tiene más lugar en pantallas angostas (Victor, 2026-12-15).
                  if (!c.llena)
                    IconButton(
                      tooltip: c.cerrada ? 'Llevar más' : 'Me anoto',
                      style: IconButton.styleFrom(minimumSize: const Size(40, 40), padding: EdgeInsets.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                      icon: Icon(Symbols.add_circle_outline_rounded, color: _e.asiste ? p.marcaTexto : p.textoSecundario),
                      onPressed: _e.asiste ? () => t._anotar(context, c) : null,
                    ),
                  if (admin)
                    PopupMenuButton<String>(
                      tooltip: 'Opciones',
                      style: IconButton.styleFrom(minimumSize: const Size(40, 40), padding: EdgeInsets.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                      iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
                      position: PopupMenuPosition.under,
                      onSelected: (a) => t._accionSeccion(context, c, a),
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'editar', child: Text('Editar')),
                        PopupMenuItem(value: 'falta', child: Text(c.falta ? 'Ya no hace falta' : 'Hace falta')),
                        const PopupMenuItem(value: 'borrar', child: Text('Quitar')),
                      ],
                    ),
                ],
              ),
            ),
          ),
          if (c.meta > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              // Termómetro como el de Progreso › Resumen (Victor, 2026-12-15);
              // completo se ve como barra llena de Material You.
              child: _TermometroAvance(valor: c.avance, fondo: c.falta && !c.cerrada ? p.tarjeta : p.suave),
            ),
          AnimatedSize(
            duration: Movimiento.medio,
            curve: Movimiento.curva,
            alignment: Alignment.topCenter,
            child: !abierta
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (c.aportes.isEmpty) Text('Nadie se anotó todavía.', style: TextStyle(fontSize: 14, color: p.textoSecundario)),
                        // Quién lleva qué, con su avatar.
                        for (final a in c.aportes)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Row(
                              children: [
                                AvatarPersona(nombre: '${a['nombre'] ?? ''}', foto: '${a['foto'] ?? ''}', tamano: 30),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    [
                                      a['mio'] == true ? 'Tú' : '${a['nombre']}',
                                      if ('${a['detalle'] ?? ''}'.isNotEmpty) '${a['detalle']}',
                                      if (!c.porCosa) '${cantidadSocial(a['cantidad'] as num)} ${unidadSocial(c.unidad, a['cantidad'] as num)}',
                                      if (ComidaTarjeta._para(a['paraTodxs']).isNotEmpty) ComidaTarjeta._para(a['paraTodxs']),
                                    ].join(' · '),
                                    style: TextStyle(fontSize: 14, color: p.texto),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        // Solo las ideas que nadie tomó todavía.
                        if (ideas.isNotEmpty && !c.cerrada) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final s in ideas)
                                ActionChip(
                                  avatar: const Icon(Symbols.add_rounded, size: 16),
                                  label: Text(s),
                                  onPressed: _e.asiste ? () => t._anotar(context, c, sugerencia: s) : null,
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Regalo robado: tope y recordatorio.
class RegaloRobadoTarjeta extends StatelessWidget {
  const RegaloRobadoTarjeta({super.key, required this.estado, this.simbolo, this.repo, this.alCambiar});
  final EstadoSocial estado;
  final String? simbolo;

  /// Para el juego en vivo (sin repo, solo la información).
  final SocialRepo? repo;
  final VoidCallback? alCambiar;

  /// "Jugar al regalo robado" (Victor, 2026-11-20): quien dirige lo activa el
  /// día del evento; si ya empezó, todxs entran a verlo en vivo.
  Future<void> _jugar(BuildContext context) async {
    final r = repo;
    if (r == null) return;
    final j = estado.juegoRobado;
    if (j['fase'] == null) {
      final si = await mostrarDialogo<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('¿Empezamos el regalo robado?'),
          content: const Text(
            'Todas las personas que van verán el juego en vivo en la app. Te guiamos paso a paso: '
            'regalos a la pila, sorteo del orden y turnos.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Todavía no')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Empezar')),
          ],
        ),
      );
      if (si != true || !context.mounted) return;
      try {
        await r.juego('iniciar');
      } catch (e) {
        if (context.mounted) avisarSocial(context, e.toString());
        return;
      }
    }
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RegaloRobadoJuegoScreen(repo: r)));
    alCambiar?.call();
  }

  Widget _boton(BuildContext context, PivotPaleta p) {
    final j = estado.juegoRobado;
    final fase = j['fase'];
    final dirige = j['dirige'] == true, hoy = j['hoy'] == true;
    final activo = repo != null && (fase != null || (dirige && hoy));
    final nota = fase == 'terminado'
        ? 'El juego terminó: mira quién se llevó qué.'
        : fase != null
        ? 'El juego está en vivo: entra para ver los turnos.'
        : !hoy
        ? 'Se activa el día del evento.'
        : dirige
        ? 'Tú diriges el juego: actívalo cuando estén listxs.'
        : 'Quien dirige el juego todavía no lo activa.';
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (repo != null && estado.asiste && !estado.participaRobado) ...[
            Text(
              estado.inscripcionAbierta ? 'Elegiste no jugar al regalo robado. Para cambiarlo, toca el lápiz.' : 'Elegiste no jugar al regalo robado.',
              style: TextStyle(fontSize: 13, color: p.textoSecundario),
            ),
            const SizedBox(height: 6),
          ],
          FilledButton.icon(
            onPressed: activo ? () => _jugar(context) : null,
            icon: const Icon(Symbols.casino_rounded),
            label: const Text('Jugar al regalo robado'),
          ),
          const SizedBox(height: 6),
          Text(
            nota,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: p.textoSecundario),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return TarjetaSocial(
      titulo: 'Regalo robado',
      icono: Symbols.card_giftcard_rounded,
      estado: estado.asiste ? (estado.participaRobado ? 'Participas' : 'No participas') : null,
      estadoActivo: estado.participaRobado,
      accion: repo != null && estado.puedeArea('amigo')
          ? EditarTarjetas.boton(() => EditarTarjetas(context, repo!, estado, alCambiar ?? () {}).robado())
          : repo != null && estado.asiste && estado.inscripcionAbierta
          ? EditarTarjetas.boton(() => EditarTarjetas(context, repo!, estado, alCambiar ?? () {}).participacion(amigo: false))
          : null,
      children: [
        if (estado.topeRobado != null) ...[
          BannerTopeRegalo(
            monto: montoSocial(estado.topeRobado, simbolo),
            gradiente: PivotPaleta.festivo('navidad').$1,
            texto: 'Lleva un regalo envuelto de hasta este valor.',
          ),
          const SizedBox(height: 12),
        ] else
          Text('Lleva un regalo para el juego del regalo robado.', style: TextStyle(color: p.texto)),
        if (estado.recordatorioRobado.isNotEmpty) ...[const SizedBox(height: 6), Text(estado.recordatorioRobado, style: TextStyle(color: p.textoSecundario))],
        // Reglas del juego siempre a la vista, en pasos numerados (Victor, 2026-11-22).
        // Salen de la plantilla con las opciones del evento, o de lo que escribió
        // quien organiza: cada línea es un paso.
        if (estado.reglasRobado.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'Reglas del juego',
            style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
          ),
          const SizedBox(height: 8),
          for (final (i, paso) in pasosReglas(
            estado.reglasRobado.replaceAll('{tope}', estado.topeRobado != null ? montoSocial(estado.topeRobado, simbolo) : 'el tope acordado'),
          ).indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: p.suave, shape: BoxShape.circle),
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.sobreSuave),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(paso, style: TextStyle(height: 1.35, color: p.texto)),
                  ),
                ],
              ),
            ),
        ],
        _boton(context, p),
      ],
    );
  }
}

/// Reglas en pasos: una por línea, sin la numeración o viñeta que traiga.
List<String> pasosReglas(String texto) => [
  for (final l in texto.split(RegExp(r'\n+')))
    if (l.trim().replaceFirst(RegExp(r'^(\d+[.)]|[-•*])\s*'), '').isNotEmpty) l.trim().replaceFirst(RegExp(r'^(\d+[.)]|[-•*])\s*'), ''),
];

String _aCargoDe(Map<String, dynamic> x) {
  if (x['organiza'] == true) return 'Organiza todo el evento';
  final de = [for (final a in (x['aCargoDe'] as List? ?? const [])) '$a'];
  // «Organizan» en lugar de «Encargadxs» (Victor, 2026-12-05).
  if (de.isEmpty) return 'Ayuda a organizar';
  final lista = de.length == 1 ? de.first : '${de.sublist(0, de.length - 1).join(', ')} y ${de.last}';
  return 'A cargo de $lista';
}

/// Personas a cargo del evento con botones de contacto.
class ACargoTarjeta extends StatelessWidget {
  const ACargoTarjeta({super.key, required this.personas, this.redes = const [], this.alEditar, this.alTocarPersona, this.grupos = const []});
  final List<Map<String, dynamic>> personas;

  /// Grupos de WhatsApp de la liga (Comunidad): nombre y enlace (Victor, 2026-12-05).
  final List<(String, String)> grupos;

  /// Quien organiza toca a unx encargadx para cambiar de qué está a cargo (Victor, 2026-11-22).
  final void Function(String usuario)? alTocarPersona;

  /// Quien creó el evento (o un Pivot) cambia responsables y responsabilidades.
  final VoidCallback? alEditar;

  /// Apps de mensajería de la liga (Comunidad en Equipo): solo esas se ofrecen.
  final List<String> redes;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return TarjetaSocial(
      titulo: 'Organizan',
      icono: Symbols.support_agent_rounded,
      accion: alEditar == null ? null : botonRedondoSocial(icono: Symbols.edit_rounded, alTocar: alEditar, tooltip: 'Cambiar responsables'),
      children: [
        for (final x in personas)
          Builder(
            builder: (context) {
              final completo = telefonoInternacional('${x['telefono'] ?? ''}', prefijo: '${x['prefijo'] ?? ''}');
              final canales = canalesPara(completo, redes).where((c) => c.$1 != 'Mensaje de texto');
              final email = '${x['email'] ?? ''}';
              final yo = x['yo'] == true;
              final tocar = alTocarPersona != null && x['organiza'] != true ? () => alTocarPersona!('${x['username']}') : null;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: tocar,
                leading: AvatarPersona(nombre: '${x['nombre'] ?? ''}', foto: '${x['foto'] ?? ''}', tamano: 40),
                title: Text('${x['nombre'] ?? ''}${yo ? ' (tú)' : ''}', style: TextStyle(color: p.texto)),
                // De qué está a cargo cada quien, para saber a quién preguntar (Victor, 2026-11-20).
                subtitle: Text(_aCargoDe(x)),
                trailing: yo
                    ? null
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final (nombre, icono, uri) in canales)
                            IconButton(
                              tooltip: nombre,
                              icon: Icon(icono),
                              onPressed: () => launchUrl(uri, mode: LaunchMode.externalApplication),
                            ),
                          if (completo.isNotEmpty)
                            IconButton(tooltip: 'Llamar', icon: const Icon(Symbols.call_rounded), onPressed: () => launchUrl(Uri.parse('tel:+$completo'))),
                          if (completo.isEmpty && email.contains('@'))
                            IconButton(
                              tooltip: 'Correo',
                              icon: const Icon(Symbols.mail_outline_rounded),
                              onPressed: () => launchUrl(Uri(scheme: 'mailto', path: email)),
                            ),
                        ],
                      ),
              );
            },
          ),
        // Abajo de la lista: los grupos de WhatsApp de la liga para elegir uno.
        if (grupos.isNotEmpty) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Symbols.forum_rounded),
            label: Text(grupos.length == 1 ? grupos.first.$1 : 'Grupos de WhatsApp'),
            onPressed: () async {
              if (grupos.length == 1) {
                await launchUrl(Uri.parse(grupos.first.$2), mode: LaunchMode.externalApplication);
                return;
              }
              final url = await abrirHoja<String>(
                context,
                builder: (h) => SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final (nombre, url) in grupos)
                        ListTile(leading: const Icon(Symbols.forum_rounded), title: Text(nombre), onTap: () => Navigator.pop(h, url)),
                    ],
                  ),
                ),
              );
              if (url != null) await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
            },
          ),
        ],
      ],
    );
  }
}

/// − [número] + para anotarse.
class _Contador extends StatelessWidget {
  const _Contador({required this.controller, required this.paso, required this.sufijo, required this.alCambiar});
  final TextEditingController controller;
  final num paso;
  final String sufijo;
  final VoidCallback alCambiar;

  void _mover(int dir) {
    final v = num.tryParse(controller.text.replaceAll(',', '.')) ?? 0;
    final n = math.max(paso, v + dir * paso);
    controller.text = ComidaTarjeta._num(n);
    alCambiar();
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton.outlined(tooltip: 'Menos', icon: const Icon(Symbols.remove_rounded), onPressed: () => _mover(-1)),
      const SizedBox(width: 8),
      Expanded(
        child: TextField(
          controller: controller,
          textAlign: TextAlign.center,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(suffixText: sufijo, isDense: true),
          onChanged: (_) => alCambiar(),
        ),
      ),
      const SizedBox(width: 8),
      IconButton.outlined(tooltip: 'Más', icon: const Icon(Symbols.add_rounded), onPressed: () => _mover(1)),
    ],
  );
}

/// Cuánto cubriste de lo que te toca llevar.
class _TuParte extends StatelessWidget {
  const _TuParte({required this.valor, required this.secciones, required this.abierta, required this.alTocar, required this.lleva});

  /// Cuánto cubriste (0 a 1); null si no cuenta (sin secciones de comida o bebida).
  final double? valor;

  /// Secciones de comida y bebida que cuentan: tu parte es 1 persona en cada una.
  final int secciones;
  final bool abierta;
  final VoidCallback alTocar;

  /// Lo que llevas (filas con "Quitar").
  final List<Widget> lleva;

  int _personas(double v) => math.max(1, ((1 - v) * secciones).ceil());

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final v = valor;
    final lista = v != null && v >= 1;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 10),
      decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
            onTap: alTocar,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tu parte',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.sobreSuave),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (lista)
                    Icon(Symbols.check_circle_rounded, size: 20, color: p.marcaTexto)
                  else if (v != null)
                    Text(
                      v >= 1 ? 'Listo' : (v > 0 ? 'Algo anotado' : 'Sin anotar'),
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.marcaTexto),
                    ),
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: abierta ? 0.5 : 0,
                    duration: Movimiento.corto,
                    child: Icon(Symbols.expand_more_rounded, color: p.sobreSuave),
                  ),
                ],
              ),
            ),
          ),
          if (v != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              // Termómetro como el de Progreso › Resumen (Victor, 2026-12-15).
              child: _TermometroAvance(valor: v, fondo: p.tarjeta),
            ),
          AnimatedSize(
            duration: Movimiento.medio,
            curve: Movimiento.curva,
            alignment: Alignment.topCenter,
            child: !abierta
                ? const SizedBox(width: double.infinity)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (v != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(0, 8, 8, 4),
                          // En una frase, qué te toca (Victor, 2026-11-20).
                          child: Text(
                            lista
                                ? 'Ya cubriste tu parte ✓ Si quieres, puedes llevar más.'
                                : v <= 0
                                ? 'Te toca llevar algo: con comida o bebida para ${_personas(v)} ${unidadSocial('personas', _personas(v))} en cualquier sección cubres tu parte.'
                                : 'Te falta poco: con comida o bebida para ${_personas(v)} ${unidadSocial('personas', _personas(v))} más cubres tu parte.',
                            style: TextStyle(fontSize: 14, color: p.sobreSuave),
                          ),
                        ),
                      if (lleva.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'Tú llevas',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.sobreSuave),
                          ),
                        ),
                        ...lleva,
                        Text('Te lo recordamos el día anterior.', style: TextStyle(fontSize: 13, color: p.sobreSuave)),
                      ] else
                        Text('Todavía no te anotaste en ninguna sección.', style: TextStyle(fontSize: 13, color: p.sobreSuave)),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

// ─── A quién le regalas (Victor, 2026-12-05) ─────────────────────────────

/// Si el nombre de tu amigo secreto se ve, por evento. Es el mismo en la
/// tarjeta de la portada y en la vista detallada, y se recuerda en el teléfono.
final _amigoVisible = <String, ValueNotifier<bool>>{};

ValueNotifier<bool> amigoVisible(String idEvento) => _amigoVisible.putIfAbsent(idEvento, () {
  final v = ValueNotifier<bool>(false);
  SharedPreferences.getInstance().then((pr) => v.value = pr.getBool('amigo_visible_$idEvento') ?? false, onError: (_) {});
  v.addListener(() => SharedPreferences.getInstance().then((pr) => pr.setBool('amigo_visible_$idEvento', v.value), onError: (_) {}));
  return v;
});

/// Ojo para mostrar u ocultar a quién le regalas. Va en un círculo de 44×44
/// (Victor, 2026-12-11: en la barra se veía ovalado) y, como implementa
/// [AccionRedonda], la barra lo deja solo en su círculo.
class OjoAmigo extends StatelessWidget implements AccionRedonda {
  const OjoAmigo({super.key, required this.visible, this.color});
  final ValueNotifier<bool> visible;
  final Color? color;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: visible,
    builder: (_, v, _) => IconButton(
      tooltip: v ? 'Ocultar el nombre' : 'Mostrar el nombre',
      onPressed: () => visible.value = !v,
      style: IconButton.styleFrom(
        shape: const CircleBorder(),
        fixedSize: const Size.square(44),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: AnimatedSwitcher(
        duration: Movimiento.medio,
        transitionBuilder: Movimiento.fundido,
        child: Icon(v ? Symbols.visibility_rounded : Symbols.visibility_off_rounded, key: ValueKey(v), color: color),
      ),
    ),
  );
}

/// Tarjeta con lo básico de la persona que te toca; al tocarla se abre el detalle.
/// Abre la ficha de tu amigo secreto (pistas, deseos y preguntas).
Future<void> abrirAmigoDetalle(
  BuildContext context, {
  required FichaAmigo ficha,
  required String idEvento,
  num? tope,
  String? simbolo,
  SocialRepo? repo,
  VoidCallback? alCambiar,
}) {
  final visible = amigoVisible(idEvento);
  // Al abrir la ficha, las respuestas quedan vistas (Victor, 2026-12-06).
  RuletasPendientes.verRespuestas(idEvento, estadosSociales[idEvento]);
  return Navigator.of(context).push(
    RutaPivot<void>(
      builder: (_) => _AmigoDetalleScreen(ficha: ficha, visible: visible, tope: tope, simbolo: simbolo, idEvento: idEvento, repo: repo, alCambiar: alCambiar),
    ),
  );
}

/// Una sola tarjeta para el amigo secreto (Victor, 2026-12-06): antes del
/// sorteo dice cómo vas; con la ruleta lista, la giras aquí; después muestra
/// a quién le regalas, con el ojo para ocultarlo. Mismo estilo que Mis pistas.
class AmigoSecretoUnaTarjeta extends StatelessWidget {
  const AmigoSecretoUnaTarjeta({
    super.key,
    required this.titulo,
    required this.texto,
    this.ficha,
    this.idEvento = '',
    this.tope,
    this.simbolo,
    this.alGirar,
    this.alAbrir,
    this.alGestionar,
    this.repo,
    this.alCambiar,
  });

  final String titulo;

  /// Cómo vas antes del sorteo (sin ruleta ni amigo todavía).
  final String texto;

  /// Ya giraste: a quién le regalas.
  final FichaAmigo? ficha;
  final String idEvento;
  final num? tope;
  final String? simbolo;

  /// La ruleta está lista para girar.
  final VoidCallback? alGirar;

  /// Abre la subsección del amigo secreto (antes del sorteo).
  final VoidCallback? alAbrir;

  /// Quien organiza: inscripción, sorteo y exclusiones.
  final VoidCallback? alGestionar;
  final SocialRepo? repo;
  final VoidCallback? alCambiar;

  @override
  Widget build(BuildContext context) {
    const t = PivotPaleta.sobreSeccion;
    final f = ficha;
    final visible = f == null ? null : amigoVisible(idEvento);
    void tocar() {
      if (f != null) {
        abrirAmigoDetalle(context, ficha: f, idEvento: idEvento, tope: tope, simbolo: simbolo, repo: repo, alCambiar: alCambiar);
      } else if (alGirar != null) {
        alGirar!();
      } else {
        alAbrir?.call();
      }
    }

    Widget cuerpo() {
      if (f != null) {
        final pf = f.perfil;
        final pistas = pf.gustos.length + pf.sobreMi.length + pf.noRegalar.length;
        final resumen = [
          if (pistas > 0) pistas == 1 ? '1 pista' : '$pistas pistas',
          if (pf.wishlist.isNotEmpty) pf.wishlist.length == 1 ? '1 deseo' : '${pf.wishlist.length} deseos',
        ];
        return ValueListenableBuilder<bool>(
          key: const ValueKey('amigo'),
          valueListenable: visible!,
          builder: (_, v, _) => Row(
            children: [
              AnimatedSwitcher(
                duration: Movimiento.medio,
                transitionBuilder: Movimiento.fundido,
                child: v
                    ? AvatarPersona(key: const ValueKey('si'), nombre: f.nombre, foto: f.foto, tamano: 44)
                    : CircleAvatar(
                        key: const ValueKey('no'),
                        radius: 22,
                        backgroundColor: t.withValues(alpha: 0.18),
                        child: const Icon(Symbols.redeem_rounded, color: t),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Le regalas a', style: TextStyle(fontSize: 12, color: t.withValues(alpha: 0.85))),
                    AnimatedSwitcher(
                      duration: Movimiento.medio,
                      transitionBuilder: Movimiento.fundido,
                      child: Text(
                        v ? f.nombre : '••••••',
                        key: ValueKey(v),
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: t),
                      ),
                    ),
                    Text(
                      resumen.isEmpty ? 'Todavía no agregó pistas' : resumen.join(' · '),
                      style: TextStyle(fontSize: 12.5, color: t.withValues(alpha: 0.85)),
                    ),
                  ],
                ),
              ),
              OjoAmigo(visible: visible, color: t),
            ],
          ),
        );
      }
      if (alGirar != null) {
        return Row(
          key: const ValueKey('girar'),
          children: [
            const Icon(Symbols.casino_rounded, color: t, size: 30),
            const SizedBox(width: 12),
            const Expanded(
              child: Text('Tu ruleta está lista. Gírala para descubrir a quién le regalas.', style: TextStyle(height: 1.35, color: t)),
            ),
            const SizedBox(width: 8),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: t, foregroundColor: context.pivot.marcaTexto),
              onPressed: alGirar,
              child: const Text('Girar'),
            ),
          ],
        );
      }
      return Text(
        texto,
        key: ValueKey('texto$texto'),
        style: TextStyle(fontSize: 13.5, height: 1.35, color: t.withValues(alpha: 0.92)),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Container(
        decoration: BoxDecoration(gradient: PivotPaleta.degradadoMarca, borderRadius: BorderRadius.circular(PivotRadios.grande)),
        clipBehavior: Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: tocar,
            child: Stack(
              children: [
                Positioned(right: -10, top: -16, child: Icon(Symbols.redeem_rounded, size: 110, color: t.withValues(alpha: 0.12))),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Symbols.redeem_rounded, color: t),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              titulo,
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: t),
                            ),
                          ),
                          if (tope != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(color: t.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(PivotRadios.boton)),
                              child: Text(
                                'Tope ${montoSocial(tope, simbolo)}',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: t),
                              ),
                            ),
                          if (alGestionar != null)
                            IconButton(
                              tooltip: 'Organizar el amigo secreto',
                              icon: const Icon(Symbols.tune_rounded, color: t),
                              onPressed: alGestionar,
                            )
                          else
                            const Padding(
                              padding: EdgeInsets.all(8),
                              child: Icon(Symbols.chevron_right_rounded, color: t),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      AnimatedSwitcher(
                        duration: Movimiento.largo,
                        switchInCurve: Movimiento.curva,
                        transitionBuilder: Movimiento.plegable,
                        layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topLeft, children: [...previos, ?actual]),
                        child: cuerpo(),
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

class AmigoAsignadoTarjeta extends StatelessWidget {
  const AmigoAsignadoTarjeta({
    super.key,
    required this.ficha,
    required this.idEvento,
    this.tope,
    this.simbolo,
    this.margen = EdgeInsets.zero,
    this.repo,
    this.alCambiar,
  });
  final FichaAmigo ficha;

  /// Para las preguntas anónimas en el detalle.
  final SocialRepo? repo;
  final VoidCallback? alCambiar;
  final String idEvento;
  final num? tope;
  final String? simbolo;
  final EdgeInsets margen;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final visible = amigoVisible(idEvento);
    final pf = ficha.perfil;
    final pistas = pf.gustos.length + pf.sobreMi.length + pf.noRegalar.length;
    final resumen = [
      if (pistas > 0) pistas == 1 ? '1 pista' : '$pistas pistas',
      if (pf.wishlist.isNotEmpty) pf.wishlist.length == 1 ? '1 deseo' : '${pf.wishlist.length} deseos',
      if (tope != null) 'tope ${montoSocial(tope, simbolo)}',
    ];
    return Padding(
      padding: margen,
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.grande),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => abrirAmigoDetalle(context, ficha: ficha, idEvento: idEvento, tope: tope, simbolo: simbolo, repo: repo, alCambiar: alCambiar),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
            child: ValueListenableBuilder<bool>(
              valueListenable: visible,
              builder: (_, v, _) => Row(
                children: [
                  AnimatedSwitcher(
                    duration: Movimiento.medio,
                    transitionBuilder: Movimiento.fundido,
                    child: v
                        ? AvatarPersona(key: const ValueKey('si'), nombre: ficha.nombre, foto: ficha.foto, tamano: 44)
                        : CircleAvatar(
                            key: const ValueKey('no'),
                            radius: 22,
                            backgroundColor: p.suave,
                            child: Icon(Symbols.redeem_rounded, color: p.sobreSuave),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('A quién le regalas', style: TextStyle(fontSize: 12, color: p.textoSecundario)),
                        AnimatedSwitcher(
                          duration: Movimiento.medio,
                          transitionBuilder: Movimiento.fundido,
                          child: Text(
                            v ? ficha.nombre : '••••••',
                            key: ValueKey(v),
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                          ),
                        ),
                        Text(resumen.isEmpty ? 'Todavía no agregó pistas' : resumen.join(' · '), style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
                      ],
                    ),
                  ),
                  OjoAmigo(visible: visible, color: p.textoSecundario),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cabecera de "Tu amigo secreto": el ojo oculta solo el avatar y el nombre;
/// las pistas, los deseos y las preguntas se ven siempre (Victor, 2026-12-17).
class CabeceraAmigo extends StatelessWidget {
  const CabeceraAmigo({super.key, required this.ficha, required this.visible, this.tope, this.simbolo});
  final FichaAmigo ficha;
  final ValueNotifier<bool> visible;
  final num? tope;
  final String? simbolo;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return ValueListenableBuilder<bool>(
      valueListenable: visible,
      builder: (_, v, _) => Row(
        children: [
          AnimatedSwitcher(
            duration: Movimiento.medio,
            transitionBuilder: Movimiento.fundido,
            child: v
                ? AvatarPersona(key: const ValueKey('si'), nombre: ficha.nombre, foto: ficha.foto, tamano: 52)
                : CircleAvatar(
                    key: const ValueKey('no'),
                    radius: 26,
                    backgroundColor: p.suave,
                    child: Icon(Symbols.redeem_rounded, color: p.sobreSuave),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedSwitcher(
                  duration: Movimiento.medio,
                  transitionBuilder: Movimiento.fundido,
                  child: Text(
                    v ? ficha.nombre : '••••••',
                    key: ValueKey(v),
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.texto),
                  ),
                ),
                if (ficha.invitadxDe != null) Text('Invitadx de ${ficha.invitadxDe}', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                if (tope != null) ...[const SizedBox(height: 6), Etiqueta(texto: 'Tope ${montoSocial(tope, simbolo)}')],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AmigoDetalleScreen extends StatelessWidget {
  const _AmigoDetalleScreen({required this.ficha, required this.visible, this.tope, this.simbolo, required this.idEvento, this.repo, this.alCambiar});
  final FichaAmigo ficha;
  final String idEvento;
  final SocialRepo? repo;
  final VoidCallback? alCambiar;
  final ValueNotifier<bool> visible;
  final num? tope;
  final String? simbolo;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // El contenido pasa por detrás de la barra (Victor, 2026-12-11).
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: const Text('Tu amigo secreto'),
        actions: [
          OjoAmigo(visible: visible),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
        children: [
          // El ojo oculta el avatar y el nombre, pero todo lo demás se ve
          // siempre, sin nombre ni foto (Victor, 2026-12-17).
          CabeceraAmigo(ficha: ficha, visible: visible, tope: tope, simbolo: simbolo),
          FichaAmigoVista(ficha: ficha, tope: tope, simbolo: simbolo, cabecera: false),
          // Preguntas anónimas (Victor, 2026-12-06), al día con el evento.
          if (repo != null && alCambiar != null)
            ValueListenableBuilder<int>(
              valueListenable: versionSocial,
              builder: (_, _, _) {
                final e = estadosSociales[idEvento];
                return e == null ? const SizedBox.shrink() : PreguntasAmigoTarjeta(repo: repo!, estado: e, alCambiar: alCambiar!);
              },
            ),
        ],
      ),
    );
  }
}

/// Abre la ruleta del amigo secreto (desde la tarjeta o desde la portada del evento).
Future<void> girarRuletaAmigo(
  BuildContext context, {
  required SocialRepo repo,
  required EstadoSocial estado,
  String? simbolo,
  required VoidCallback alCambiar,
}) async {
  final ficha = await Navigator.of(context).push<FichaAmigo>(
    RutaPivot(
      builder: (_) => RuletaScreen(repo: repo, tope: estado.topeAmigo, simbolo: simbolo),
    ),
  );
  if (ficha != null) {
    // Ya la giró: se apagan el punto de Novedades y el botón (Victor, 2026-12-05).
    final id = estado.idEvento;
    if (id.isNotEmpty) RuletasPendientes.marcar(id, false);
    alCambiar();
  }
}

/// En la portada del evento: la ruleta lista para girar, sin entrar a Amigo secreto.
class GirarRuletaTarjeta extends StatelessWidget {
  const GirarRuletaTarjeta({super.key, required this.alGirar});
  final VoidCallback alGirar;

  @override
  Widget build(BuildContext context) {
    const t = PivotPaleta.sobreSeccion;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Movimiento.largo,
        curve: Movimiento.curva,
        builder: (_, v, hijo) => Opacity(
          opacity: v,
          child: Transform.translate(offset: Offset(0, 10 * (1 - v)), child: hijo),
        ),
        child: Container(
          decoration: BoxDecoration(gradient: PivotPaleta.degradadoMarca, borderRadius: BorderRadius.circular(PivotRadios.grande)),
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: alGirar,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Symbols.casino_rounded, color: t, size: 32),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tu ruleta está lista',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: t),
                          ),
                          Text('Gírala para descubrir a quién le regalas.', style: TextStyle(color: t)),
                        ],
                      ),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: t, foregroundColor: context.pivot.marcaTexto),
                      onPressed: alGirar,
                      child: const Text('Girar'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Preguntas anónimas al amigo secreto (Victor, 2026-12-06) ─────────────

/// Escribir una pregunta o una respuesta en una ventana (no en una hoja de abajo).
Future<String?> escribirTextoAmigo(BuildContext context, {required String titulo, String? arriba, required String pista, required String boton}) async {
  final r = await mostrarDialogo<String>(
    context: context,
    builder: (_) => _VentanaEscribirTextoAmigo(titulo: titulo, arriba: arriba, pista: pista, boton: boton),
  );
  return (r == null || r.isEmpty) ? null : r;
}

/// La ventana de [escribirTextoAmigo] con su propio controlador: se libera
/// cuando la ventana termina de salir, no antes (Victor, 2026-12-16).
class _VentanaEscribirTextoAmigo extends StatefulWidget {
  const _VentanaEscribirTextoAmigo({required this.titulo, this.arriba, required this.pista, required this.boton});
  final String titulo;
  final String? arriba, pista;
  final String boton;

  @override
  State<_VentanaEscribirTextoAmigo> createState() => _VentanaEscribirTextoAmigoState();
}

class _VentanaEscribirTextoAmigoState extends State<_VentanaEscribirTextoAmigo> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.titulo),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.arriba != null) ...[Text(widget.arriba!, style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 10)],
          TextField(
            controller: _c,
            autofocus: true,
            maxLength: 300,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(hintText: widget.pista),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(context, _c.text.trim()), child: Text(widget.boton)),
      ],
    );
  }
}

/// Lo que le preguntaste a quien te tocó, con sus respuestas, y el botón
/// para preguntar algo más. Nunca se dice quién pregunta.
class PreguntasAmigoTarjeta extends StatefulWidget {
  const PreguntasAmigoTarjeta({super.key, required this.repo, required this.estado, required this.alCambiar});
  final SocialRepo repo;
  final EstadoSocial estado;
  final VoidCallback alCambiar;

  @override
  State<PreguntasAmigoTarjeta> createState() => _PreguntasAmigoTarjetaState();
}

class _PreguntasAmigoTarjetaState extends State<PreguntasAmigoTarjeta> {
  bool _ocupado = false;

  Future<void> _preguntar() async {
    final t = await escribirTextoAmigo(
      context,
      titulo: 'Pregunta anónima',
      arriba: 'Tu amigo secreto no sabrá quién pregunta.',
      pista: 'Por ejemplo: ¿prefieres algo para entrenar o para la casa?',
      boton: 'Enviar',
    );
    if (t == null || !mounted) return;
    setState(() => _ocupado = true);
    final m = Avisos(context);
    try {
      await widget.repo.preguntarAmigo(t);
      m.mostrar('Pregunta enviada. Te avisamos cuando responda.');
      widget.alCambiar();
    } catch (e) {
      m.mostrar('$e', error: true);
    }
    if (mounted) setState(() => _ocupado = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final l = widget.estado.preguntasHechas;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('PREGUNTAS ANÓNIMAS', style: PivotEstilos.tituloSeccion(p)),
          const SizedBox(height: 6),
          if (l.isEmpty) Text('Pregúntale lo que quieras para acertar con el regalo. No sabrá que eres tú.', style: TextStyle(color: p.textoSecundario)),
          for (final x in l)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${x['pregunta']}',
                    style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                  ),
                  Text(
                    '${x['respuesta'] ?? ''}'.isEmpty ? 'Sin respuesta todavía' : '${x['respuesta']}',
                    style: TextStyle(color: '${x['respuesta'] ?? ''}'.isEmpty ? p.textoSecundario : p.marcaTexto),
                  ),
                ],
              ),
            ),
          // Con más énfasis: pastilla del color de la marca (Victor, 2026-12-06).
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: _ocupado ? null : _preguntar,
                icon: const Icon(Symbols.help_outline_rounded),
                label: const Text('Hacer una pregunta'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Texto del aviso de preguntas recibidas sin responder, con el número
/// (Victor, 2026-12-16).
String textoPreguntasSinResponder(int n) =>
    n == 1 ? 'Tienes 1 pregunta de tu amigo secreto sin responder' : 'Tienes $n preguntas de tu amigo secreto sin responder';

/// Texto del aviso para el anfitrión de unx invitadx con preguntas sin
/// responder (Victor, 2026-12-16).
String textoInvitadxPreguntas(String nombre) {
  final n = nombre.trim();
  return '${n.isEmpty ? 'Tu invitadx' : n} tiene preguntas sin responder';
}

/// Preguntas que te hizo tu amigo secreto, para responder. La card va arriba
/// de todo en la fiesta y abre la ventana de responder (Victor, 2026-12-16).
class PreguntasRecibidasTarjeta extends StatelessWidget {
  const PreguntasRecibidasTarjeta({super.key, required this.repo, required this.estado, required this.alCambiar});
  final SocialRepo repo;
  final EstadoSocial estado;
  final VoidCallback alCambiar;

  /// Abre la ventana de responder una pregunta recibida. Devuelve true si se
  /// respondió (Victor, 2026-12-16).
  static Future<bool> responder(BuildContext context, SocialRepo repo, Map<String, dynamic> x, VoidCallback alCambiar) async {
    final t = await escribirTextoAmigo(context, titulo: 'Tu amigo secreto pregunta', arriba: '${x['pregunta']}', pista: 'Tu respuesta', boton: 'Responder');
    if (t == null || !context.mounted) return false;
    final m = Avisos(context);
    try {
      await repo.responderAmigo('${x['id']}', t);
      m.mostrar('Respuesta enviada.');
      alCambiar();
      return true;
    } catch (e) {
      m.mostrar('$e', error: true);
      return false;
    }
  }

  /// Responde las preguntas recibidas pendientes, una por una, con el mismo
  /// flujo de [responder]. Se detiene si se cancela o si alguna falla
  /// (Victor, 2026-12-16).
  static Future<void> responderPendientes(BuildContext context, SocialRepo repo, EstadoSocial estado, VoidCallback alCambiar) async {
    final quedan = [
      for (final x in estado.preguntasRecibidas)
        if ('${x['respuesta'] ?? ''}'.trim().isEmpty) x,
    ];
    for (final x in quedan) {
      if (!context.mounted) break;
      final ok = await responder(context, repo, x, alCambiar);
      if (!ok) break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final n = estado.preguntasSinResponder;
    if (n == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(gradient: PivotExpresivo.tarjetaDestacada(p), borderRadius: BorderRadius.circular(PivotRadios.grande)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Symbols.help_outline_rounded, color: p.marcaTexto),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    textoPreguntasSinResponder(n),
                    style: TextStyle(fontSize: 15, height: 1.3, fontWeight: FontWeight.w800, color: p.texto),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => responderPendientes(context, repo, estado, alCambiar), child: const Text('Responder')),
          ],
        ),
      ),
    );
  }
}

/// Arriba de todo en la fiesta (Victor, 2026-12-07): ¿participas del amigo
/// secreto? Sale a quien va y aún no respondió, hasta el sorteo.
class PreguntaAmigoTarjeta extends StatelessWidget {
  const PreguntaAmigoTarjeta({super.key, required this.repo, required this.estado, required this.alCambiar});
  final SocialRepo repo;
  final EstadoSocial estado;
  final VoidCallback alCambiar;

  static bool aplica(EstadoSocial e) => e.modulo('amigoSecreto') && e.asiste && e.inscripcionAbierta && !e.sorteado && !e.respondioParticipa;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    Future<void> responder(bool si) async {
      await repo.participar(amigo: si);
      alCambiar();
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Symbols.redeem_rounded, color: p.marcaTexto),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '¿Participas del amigo secreto?',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.sobreSuave),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('Si no participas, igual vienes a la fiesta. Lo puedes cambiar hasta el sorteo.', style: TextStyle(color: p.sobreSuave)),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(onPressed: () => responder(false), child: const Text('Esta vez no')),
              const SizedBox(width: 8),
              FilledButton(onPressed: () => responder(true), child: const Text('Sí, participo')),
            ],
          ),
        ],
      ),
    );
  }
}

/// Termómetro de Qué llevar (Victor, 2026-12-15): como el avance de
/// Progreso › Resumen (`OndaAvance`, línea más ancha y en movimiento mientras
/// está en curso); completo se ve como barra llena redondeada, al estilo
/// Material You de las barras de progreso.
class _TermometroAvance extends StatelessWidget {
  const _TermometroAvance({required this.valor, required this.fondo});
  final double valor;
  final Color fondo;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final v = valor.clamp(0, 1).toDouble();
    return AnimatedSize(
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: Movimiento.medio,
        switchInCurve: Movimiento.curva,
        switchOutCurve: Movimiento.curvaSalida,
        transitionBuilder: Movimiento.fundido,
        layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
        child: v >= 1
            ? LinearProgressIndicator(
                key: const ValueKey('completo'),
                value: 1,
                minHeight: 10,
                color: p.marca,
                backgroundColor: fondo,
                borderRadius: BorderRadius.circular(PivotRadios.chip),
              )
            : OndaAvance(key: const ValueKey('onda'), valor: v, color: p.marca, fondo: fondo),
      ),
    );
  }
}
