import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/fechas.dart';
import '../core/movimiento.dart';
import '../core/tema.dart';
import '../equipo/equipo_modelos.dart' show Integrante;
import '../equipo/equipo_repo.dart';
import '../sesion/sesion.dart';
import 'niveles_coach.dart';

/// Piezas de Mi progreso (Victor, 2026-12-05, mockup de la tanda 2): la curva
/// de los últimos meses, por qué avanzas lento y cada grupo con lo que falta.

DateTime? _fecha(Map<String, dynamic> h) => DateTime.tryParse('${h['fecha'] ?? ''}')?.toLocal();

/// Curva: habilidades logradas acumuladas, comparada con el mismo periodo del
/// año anterior (punteada). Solo se muestra con datos de al menos 3 meses, y
/// se elige 3, 6 o 12 meses según los datos que haya (Victor, 2026-12-06).
class CurvaProgreso extends StatefulWidget {
  const CurvaProgreso({super.key, required this.habs});
  final List<Map<String, dynamic>> habs;

  @override
  State<CurvaProgreso> createState() => _CurvaProgresoState();
}

class _CurvaProgresoState extends State<CurvaProgreso> {
  int? _meses;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final logradas = [for (final h in widget.habs.where((h) => h['nivel'] == 'logrado')) ?_fecha(h)]..sort();
    final hoy = DateTime.now();
    if (logradas.isEmpty) return const SizedBox.shrink();
    final dias = hoy.difference(logradas.first).inDays;
    final opciones = [if (dias >= 85) 3, if (dias >= 175) 6, if (dias >= 355) 12];
    if (opciones.isEmpty) return const SizedBox.shrink();
    final meses = opciones.contains(_meses) ? _meses! : (opciones.contains(6) ? 6 : opciones.last);
    int hasta(DateTime fin) => logradas.where((f) => !f.isAfter(fin)).length;
    final fines = [for (var i = meses - 1; i >= 0; i--) DateTime(hoy.year, hoy.month - i + 1, 0, 23, 59)];
    final esteAnio = [for (final f in fines) hasta(f).toDouble()];
    final anterior = [for (final f in fines) hasta(DateTime(f.year - 1, f.month + 1, 0, 23, 59)).toDouble()];
    final esteMes = logradas.where((f) => f.year == hoy.year && f.month == hoy.month).length;
    final pasado = DateTime(hoy.year, hoy.month - 1);
    final mesPasado = logradas.where((f) => f.year == pasado.year && f.month == pasado.month).length;
    final dif = esteMes - mesPasado;
    final hayAnterior = anterior.any((x) => x > 0);
    const nombres = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
    final cada = meses == 12 ? 2 : 1;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Tu curva',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                ),
              ),
              if (opciones.length > 1)
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(visualDensity: VisualDensity.compact, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  segments: [for (final o in opciones) ButtonSegment(value: o, label: Text(o == 12 ? '1 año' : '$o meses'))],
                  selected: {meses},
                  onSelectionChanged: (x) => setState(() => _meses = x.first),
                )
              else
                Text('Últimos 3 meses', style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 90,
            child: TweenAnimationBuilder<double>(
              key: ValueKey(meses),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Movimiento.curva,
              builder: (_, t, _) => CustomPaint(
                size: Size.infinite,
                painter: _Curva(esteAnio, hayAnterior ? anterior : const [], p.marca, p.textoSecundario.withValues(alpha: 0.5), t),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final (i, f) in fines.indexed)
                Text(i % cada == (fines.length - 1) % cada ? nombres[f.month - 1] : '', style: TextStyle(fontSize: 11, color: p.textoSecundario)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            [
              esteMes == 1 ? '1 habilidad este mes' : '$esteMes habilidades este mes',
              if (dif > 0) '$dif más que el mes pasado' else if (dif < 0) '${-dif} menos que el mes pasado' else 'igual que el mes pasado',
              if (hayAnterior) 'punteada: el año pasado',
            ].join(' · '),
            style: TextStyle(fontSize: 12.5, color: p.textoSecundario),
          ),
        ],
      ),
    );
  }
}

class _Curva extends CustomPainter {
  _Curva(this.valores, this.anterior, this.color, this.colorAnterior, this.t);
  final List<double> valores, anterior;
  final Color color, colorAnterior;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final todos = [...valores, ...anterior];
    final maximo = todos.fold<double>(1, (a, x) => x > a ? x : a);
    Path camino(List<double> v) {
      final path = Path();
      for (var i = 0; i < v.length; i++) {
        final x = v.length == 1 ? 0.0 : size.width * i / (v.length - 1);
        final y = size.height - 4 - (size.height - 8) * (v[i] / maximo) * t;
        i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      return path;
    }

    if (anterior.isNotEmpty) {
      final pincel = Paint()
        ..color = colorAnterior
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      for (final m in camino(anterior).computeMetrics()) {
        for (double d = 0; d < m.length; d += 8) {
          canvas.drawPath(m.extractPath(d, d + 4), pincel);
        }
      }
    }
    canvas.drawPath(
      camino(valores),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Curva v) => v.t != t || v.valores != valores;
}

/// Por qué avanzas lento: si vienes poco, si hace tiempo no te evalúan o si
/// vienes y te evalúan pero no sumas habilidades. Con atajos para escribirle
/// al equipo técnico.
class PorQueAvanzas extends StatelessWidget {
  const PorQueAvanzas({super.key, required this.d, required this.habs, required this.sesion});
  final Map<String, dynamic> d;
  final List<Map<String, dynamic>> habs;
  final Sesion sesion;

  Future<void> _escribir(BuildContext context, String texto) async {
    final repo = EquipoRepo.de(sesion);
    if (repo.personas == null) await repo.cargar().catchError((_) {});
    final coaches = [
      for (final x in repo.personas ?? const <Integrante>[])
        if (x.esCoach && x.telefono.isNotEmpty) x,
    ];
    if (!context.mounted) return;
    if (coaches.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nadie del equipo técnico tiene WhatsApp en su perfil todavía.')));
      return;
    }
    var elegido = coaches.length == 1 ? coaches.first : null;
    elegido ??= await showModalBottomSheet<Integrante>(
      context: context,
      showDragHandle: true,
      builder: (h) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('¿A quién del equipo técnico?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ),
            for (final c in coaches) ListTile(title: Text(c.nombreMostrar), onTap: () => Navigator.pop(h, c)),
          ],
        ),
      ),
    );
    if (elegido == null) return;
    final n = elegido.prefijo.isEmpty ? elegido.telefono : '${elegido.prefijo}${elegido.telefono.replaceFirst(RegExp(r'^0+'), '')}';
    await launchUrl(Uri.parse('https://wa.me/$n?text=${Uri.encodeComponent(texto)}'), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final asist = (d['asistencias30'] as num?)?.toInt() ?? 0;
    final fechas = [for (final h in habs) ?_fecha(h)]..sort();
    final ultima = fechas.isEmpty ? null : fechas.last;
    final dias = ultima == null ? null : Fechas.diasEntre(ultima, Fechas.hoy());
    final hace90 = DateTime.now().subtract(const Duration(days: 90));
    final nuevas = habs.where((h) => h['nivel'] == 'logrado' && (_fecha(h)?.isAfter(hace90) ?? false)).length;
    final String titulo, texto;
    final List<(String, String)> botones;
    if (habs.isEmpty) return const SizedBox.shrink();
    if (asist < 3) {
      titulo = 'Vienes poco a entrenar';
      texto = 'En los últimos 30 días viniste ${asist == 1 ? '1 vez' : '$asist veces'}. Sin venir es difícil avanzar.';
      botones = const [];
    } else if (dias == null || dias > 30) {
      titulo = 'Hace tiempo no te evalúan';
      texto = dias == null ? 'Vienes seguido, pero todavía no tienes evaluaciones.' : 'Vienes seguido, pero tu última evaluación fue hace $dias días.';
      botones = const [
        ('Pedir evaluación', 'Hola, ¿me puedes evaluar en el próximo entrenamiento?'),
        ('Escribir a mi coach', 'Hola, quería preguntarte sobre mi progreso.'),
      ];
    } else if (nuevas == 0) {
      titulo = 'Estás en un tramo difícil';
      texto = 'Vienes y te evalúan, pero no sumaste habilidades en 3 meses. Pregúntale a tu coach qué practicar.';
      botones = const [('Escribir a mi coach', 'Hola, ¿qué me recomiendas practicar para avanzar?')];
    } else {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titulo,
              style: TextStyle(fontWeight: FontWeight.w800, color: p.sobreSuave),
            ),
            const SizedBox(height: 4),
            Text(texto, style: TextStyle(height: 1.35, color: p.sobreSuave)),
            if (botones.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (i, b) in botones.indexed)
                    i == 0
                        ? FilledButton(onPressed: () => _escribir(context, b.$2), child: Text(b.$1))
                        : OutlinedButton(onPressed: () => _escribir(context, b.$2), child: Text(b.$1)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Un grupo de habilidades que todavía no está completo: lo que falta a la
/// vista y lo logrado plegado, con animación.
class GrupoFicha extends StatefulWidget {
  const GrupoFicha({super.key, required this.titulo, required this.habs, required this.fila, this.subtitulo, this.plano = false});

  /// Dentro de otra tarjeta: sin fondo propio (Victor, 2026-12-06).
  final bool plano;
  final String titulo;
  final String? subtitulo;
  final List<Map<String, dynamic>> habs;
  final Widget Function(Map<String, dynamic> h) fila;

  @override
  State<GrupoFicha> createState() => _GrupoFichaState();
}

class _GrupoFichaState extends State<GrupoFicha> {
  bool _logradas = false;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final faltan = widget.habs.where((h) => h['nivel'] != 'logrado').toList();
    final logradas = widget.habs.where((h) => h['nivel'] == 'logrado').toList();
    return Padding(
      padding: EdgeInsets.only(top: widget.plano ? 6 : 10),
      child: Material(
        color: widget.plano ? Colors.transparent : p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        // Plano no recorta: sin padding, el recorte se comía el borde de la E (Victor, 2026-12-07).
        clipBehavior: widget.plano ? Clip.none : Clip.antiAlias,
        child: Padding(
          padding: widget.plano ? EdgeInsets.zero : const EdgeInsets.fromLTRB(14, 12, 10, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.titulo,
                          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: p.texto),
                        ),
                        if (widget.subtitulo != null) Text(widget.subtitulo!, style: TextStyle(fontSize: 12, color: p.textoSecundario)),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                    decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.chip)),
                    child: Text(
                      '${logradas.length} de ${widget.habs.length}',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.sobreSuave),
                    ),
                  ),
                ],
              ),
              if (faltan.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(faltan.length == 1 ? 'Te falta' : 'Te faltan', style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
                for (final h in faltan) widget.fila(h),
              ],
              if (logradas.isNotEmpty) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(PivotRadios.chip),
                  onTap: () => setState(() => _logradas = !_logradas),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Text(
                          'Logradas (${logradas.length})',
                          style: TextStyle(fontWeight: FontWeight.w700, color: p.marcaTexto),
                        ),
                        AnimatedRotation(
                          turns: _logradas ? 0.5 : 0,
                          duration: Movimiento.medio,
                          child: Icon(Icons.expand_more_rounded, color: p.marcaTexto),
                        ),
                      ],
                    ),
                  ),
                ),
                Plegable(
                  abierto: _logradas,
                  child: Column(children: [for (final h in logradas) widget.fila(h)]),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Primer nivel sin completar: qué habilidades faltan, con sus nombres.
String? faltaParaNivel(List<Map<String, dynamic>> habs, Set<String> logros) {
  for (final n in NivelesCoach.lista) {
    final hs = habs.where((h) => '${h['tipo'] ?? NivelesCoach.primero}' == n.clave).toList();
    if (hs.isEmpty || logros.contains(n.clave)) continue;
    final faltan = hs.where((h) => h['nivel'] != 'logrado').map((h) => '${h['nombre']}').toList();
    if (faltan.isEmpty) continue;
    final lista = faltan.take(4).join(', ');
    return 'Para completar ${n.nombre} te ${faltan.length == 1 ? 'falta' : 'faltan'}: $lista${faltan.length > 4 ? ' y ${faltan.length - 4} más' : ''}.';
  }
  return null;
}

/// En lo que estás trabajando (Victor, 2026-12-06): todos los grupos que
/// todavía no completas, de todos los niveles, en una sola tarjeta. Cada uno
/// con lo que falta a la vista y lo logrado plegado.
class EnLoQueTrabajas extends StatelessWidget {
  const EnLoQueTrabajas({super.key, required this.habs, required this.completos, required this.fila, this.abierto = true, this.alAbrir});

  /// Abierta o plegada, como los logros (uno a la vez; Victor, 2026-12-06).
  final bool abierto;
  final VoidCallback? alAbrir;
  final List<Map<String, dynamic>> habs;

  /// Niveles y grupos ya completos ('nivel' o 'nivel|grupo').
  final Map<String, String> completos;
  final Widget Function(Map<String, dynamic> h) fila;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    if (habs.isEmpty) return const SizedBox.shrink();
    final grupos = <(String, String, List<Map<String, dynamic>>)>[];
    for (final n in NivelesCoach.lista) {
      if (completos.containsKey(n.clave)) continue;
      final g = <String, List<Map<String, dynamic>>>{};
      for (final h in habs.where((h) => '${h['tipo'] ?? NivelesCoach.primero}' == n.clave)) {
        (g['${h['categoria']}'] ??= []).add(h);
      }
      for (final e in g.entries) {
        if (completos.containsKey('${n.clave}|${e.key}')) continue;
        if (e.value.every((h) => h['nivel'] == 'logrado')) continue;
        grupos.add((e.key, n.nombre, e.value));
      }
    }
    // Estilo de logro (Victor, 2026-12-06): sin el fondo de color, con el
    // ícono que palpita suave para que se sienta que está en curso.
    final (degradado, sobre) = PivotPaleta.seccion('entrenamientos', Theme.of(context).brightness);
    final faltan = [for (final (_, _, hs) in grupos) ...hs.where((h) => h['nivel'] != 'logrado')].length;
    // Una sola tarjeta, igual a la de los logros: arriba el resumen y, al
    // abrirla, cada grupo adentro (Victor, 2026-12-06).
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: grupos.isEmpty ? null : alAbrir,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    _Palpita(
                      activo: grupos.isNotEmpty,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(gradient: degradado, borderRadius: BorderRadius.circular(PivotRadios.chip + 2)),
                        child: Icon(grupos.isEmpty ? Icons.military_tech_rounded : Icons.trending_up_rounded, color: sobre),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            grupos.isEmpty ? 'Completaste todos los niveles' : 'Estás trabajando',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.marcaTexto),
                          ),
                          Text(
                            grupos.isEmpty
                                ? 'Sigue sumando habilidades'
                                : grupos.length == 1
                                ? grupos.first.$1
                                : '${grupos.length} grupos en curso',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                          ),
                          if (grupos.isNotEmpty)
                            Text(
                              faltan == 1 ? 'Te falta 1 habilidad' : 'Te faltan $faltan habilidades',
                              style: TextStyle(fontSize: 12.5, color: p.textoSecundario),
                            ),
                        ],
                      ),
                    ),
                    if (grupos.isNotEmpty)
                      AnimatedRotation(
                        turns: abierto ? 0.5 : 0,
                        duration: Movimiento.medio,
                        child: Icon(Icons.expand_more_rounded, color: p.textoSecundario),
                      ),
                  ],
                ),
              ),
            ),
            Plegable(
              abierto: abierto && grupos.isNotEmpty,
              child: Padding(
                // Aire arriba y abajo para que no se corten las letras (Victor, 2026-12-06).
                padding: const EdgeInsets.fromLTRB(14, 6, 10, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, (grupo, nivel, hs)) in grupos.indexed) ...[
                      if (i > 0) Divider(height: 16, color: p.suave),
                      GrupoFicha(titulo: grupo, subtitulo: grupos.length > 1 ? nivel : null, habs: hs, fila: fila, plano: true),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Un latido suave y lento, para lo que está en curso.
class _Palpita extends StatefulWidget {
  const _Palpita({required this.child, this.activo = true});
  final Widget child;
  final bool activo;

  @override
  State<_Palpita> createState() => _PalpitaState();
}

class _PalpitaState extends State<_Palpita> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void initState() {
    super.initState();
    if (widget.activo) _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.activo) return widget.child;
    return ScaleTransition(
      scale: Tween(begin: 1.0, end: 1.07).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
      child: widget.child,
    );
  }
}

/// Tarjeta con lo último (nota o feedback) que abre su historial al tocarla.
class TarjetaUltimo extends StatelessWidget {
  const TarjetaUltimo({
    super.key,
    required this.texto,
    required this.pie,
    required this.icono,
    required this.alTocar,
    this.titulo,
    this.etiqueta,
    this.cantidad = 1,
    this.textoCantidad,
  });
  final String texto, pie;

  /// Etiqueta chica arriba, en lugar de un título de sección afuera (Victor, 2026-12-06).
  final String? etiqueta;
  final String? titulo, textoCantidad;
  final IconData icono;
  final int cantidad;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Material(
      color: p.tarjeta,
      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Builder(
                builder: (context) {
                  final (degradado, sobre) = PivotPaleta.seccion('entrenamientos', Theme.of(context).brightness);
                  return Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(gradient: degradado, borderRadius: BorderRadius.circular(PivotRadios.chip + 2)),
                    child: Icon(icono, color: sobre),
                  );
                },
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (etiqueta != null)
                      Text(
                        etiqueta!,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.marcaTexto),
                      ),
                    if (titulo != null && titulo!.isNotEmpty)
                      Text(
                        titulo!,
                        style: TextStyle(fontWeight: FontWeight.w800, color: p.texto),
                      ),
                    if (texto.isNotEmpty)
                      Text(
                        texto,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(height: 1.35, color: p.texto),
                      ),
                    const SizedBox(height: 4),
                    Text(pie, style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
                    if (cantidad > 1)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Ver el historial (${textoCantidad ?? cantidad})',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.marcaTexto),
                        ),
                      ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: p.textoSecundario),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cursos de la persona en Mi progreso (Victor, 2026-12-06): cada curso con
/// su resultado. Sin cursos, no se muestra nada.
class CursosDePersona extends StatefulWidget {
  const CursosDePersona({super.key, required this.sesion, this.username});
  final Sesion sesion;

  /// Null: los míos.
  final String? username;

  @override
  State<CursosDePersona> createState() => _CursosDePersonaState();
}

class _CursosDePersonaState extends State<CursosDePersona> {
  List<Map<String, dynamic>> _cursos = const [];

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final r = await widget.sesion.api.post('cursosDePersona', {
        if (widget.username != null) 'username': widget.username,
        if (widget.username != null) 'adminToken': widget.sesion.adminToken,
      });
      if (!mounted || r['exito'] == false) return;
      setState(() => _cursos = [for (final x in (r['cursos'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)]);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final (degradado, sobre) = PivotPaleta.seccion('entrenamientos', Theme.of(context).brightness);
    return AnimatedSize(
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      alignment: Alignment.topCenter,
      child: _cursos.isEmpty
          ? const SizedBox(width: double.infinity)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final c in _cursos)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Material(
                      color: p.tarjeta,
                      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(gradient: degradado, borderRadius: BorderRadius.circular(PivotRadios.chip + 2)),
                              child: Icon(c['resultado'] == 'aprobado' ? Icons.workspace_premium_rounded : Icons.school_rounded, color: sobre),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(switch (c['resultado']) {
                                    'aprobado' => 'Curso aprobado',
                                    'no_aprobado' => 'Curso terminado',
                                    _ => c['terminado'] == true ? 'Curso terminado' : 'Curso en marcha',
                                  }, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.marcaTexto)),
                                  Text(
                                    '${c['nombre']}',
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                                  ),
                                  Text(
                                    [
                                      if (c['resultado'] == 'aprobado' && c['equipo'] != null) 'Pasaste a ${c['equipo']}',
                                      if (c['resultado'] == 'aprobado' && c['equipo'] == null) 'Aprobaste la evaluación final',
                                      if (c['resultado'] == 'no_aprobado') 'Sin aprobar la evaluación final esta vez',
                                      if (c['hasta'] != null && DateTime.tryParse('${c['hasta']}') != null)
                                        (c['terminado'] == true ? 'Terminó el ' : 'Termina el ') + Fechas.corta(DateTime.parse('${c['hasta']}')),
                                    ].join(' · '),
                                    style: TextStyle(fontSize: 12.5, color: p.textoSecundario),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// Progreso por rol de jugador (Victor, 2026-12-09): una tarjeta por cada rol
/// de la persona con lo logrado de sus habilidades. Sale de la ficha: cada
/// habilidad trae sus `roles`, su `nivel` y los `logros` ya completos.
class ProgresoPorRol extends StatelessWidget {
  const ProgresoPorRol({super.key, required this.habs, required this.logros, required this.roles});
  final List<Map<String, dynamic>> habs;
  final List<Map<String, dynamic>> logros;
  final List<String> roles;

  static List<String> _rolesDe(Map<String, dynamic> h) => [for (final r in (h['roles'] as List? ?? const [])) '$r'];

  /// Logros completos (nivel o grupo) cuyas habilidades son todas de este rol.
  int _logrosDe(String rol) {
    var n = 0;
    for (final x in logros) {
      final partes = '${x['clave']}'.split('|');
      final nivel = partes.first;
      final grupo = partes.length > 1 ? partes[1] : null;
      final hs = habs
          .where((h) => '${h['tipo'] ?? NivelesCoach.primero}' == nivel && (grupo == null || '${h['categoria']}' == grupo))
          .toList();
      if (hs.isEmpty) continue;
      if (hs.every((h) => _rolesDe(h).any((r) => r.toLowerCase() == rol.toLowerCase()))) n++;
    }
    return n;
  }

  @override
  Widget build(BuildContext context) {
    if (roles.isEmpty) return const SizedBox.shrink();
    final p = context.pivot;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
          child: Text('POR ROL', style: PivotEstilos.tituloSeccion(p)),
        ),
        for (final rol in roles)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
            child: Builder(
              builder: (context) {
                final propias = habs
                    .where((h) => _rolesDe(h).any((r) => r.toLowerCase() == rol.toLowerCase()))
                    .toList();
                final total = propias.length;
                final logradas = propias.where((h) => h['nivel'] == 'logrado').length;
                final nLogros = _logrosDe(rol);
                final pie = [
                  if (total == 0) 'Todavía no hay habilidades de este rol' else if (logradas == total) 'Completo' else 'Te ${total - logradas == 1 ? 'falta 1' : 'faltan ${total - logradas}'}',
                  if (nLogros > 0) nLogros == 1 ? '1 logro' : '$nLogros logros',
                ].join(' · ');
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(rol, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto)),
                        ),
                        Text(
                          total == 0 ? 'Sin habilidades' : '$logradas de $total',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textoSecundario),
                        ),
                      ],
                    ),
                    if (total > 0) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(PivotRadios.chip),
                        child: LinearProgressIndicator(
                          value: logradas / total,
                          minHeight: 8,
                          backgroundColor: p.suave,
                          color: p.marca,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(pie, style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}
