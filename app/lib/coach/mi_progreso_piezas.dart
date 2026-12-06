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

/// Curva: habilidades logradas acumuladas en los últimos 6 meses, comparada
/// con los mismos meses del año anterior (línea punteada).
class CurvaProgreso extends StatelessWidget {
  const CurvaProgreso({super.key, required this.habs});
  final List<Map<String, dynamic>> habs;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final logradas = [for (final h in habs.where((h) => h['nivel'] == 'logrado')) ?_fecha(h)];
    final hoy = DateTime.now();
    int hasta(DateTime fin) => logradas.where((f) => !f.isAfter(fin)).length;
    final fines = [for (var i = 5; i >= 0; i--) DateTime(hoy.year, hoy.month - i + 1, 0, 23, 59)];
    final esteAnio = [for (final f in fines) hasta(f).toDouble()];
    final anterior = [for (final f in fines) hasta(DateTime(f.year - 1, f.month + 1, 0, 23, 59)).toDouble()];
    final esteMes = logradas.where((f) => f.year == hoy.year && f.month == hoy.month).length;
    final mesPasado = logradas.where((f) => f.year == DateTime(hoy.year, hoy.month - 1).year && f.month == DateTime(hoy.year, hoy.month - 1).month).length;
    final dif = esteMes - mesPasado;
    final hayAnterior = anterior.any((x) => x > 0);
    const meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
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
              Text('Últimos 6 meses', style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 90,
            child: TweenAnimationBuilder<double>(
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
            children: [for (final f in fines) Text(meses[f.month - 1], style: TextStyle(fontSize: 11, color: p.textoSecundario))],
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
  const GrupoFicha({super.key, required this.titulo, required this.habs, required this.fila});
  final String titulo;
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
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.titulo,
                      style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: p.texto),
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
                AnimatedSwitcher(
                  duration: Movimiento.medio,
                  switchInCurve: Movimiento.curva,
                  switchOutCurve: Movimiento.curvaSalida,
                  transitionBuilder: Movimiento.plegable,
                  layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
                  child: _logradas
                      ? Column(key: const ValueKey('si'), children: [for (final h in logradas) widget.fila(h)])
                      : const SizedBox(key: ValueKey('no'), width: double.infinity),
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
