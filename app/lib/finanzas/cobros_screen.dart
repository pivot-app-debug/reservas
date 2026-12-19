import 'package:flutter/material.dart';

import '../ajustes/componentes.dart';
import '../core/banner_ayuda.dart';
import '../core/config_liga.dart';
import '../core/dialogo.dart';
import '../core/tema.dart';
import '../core/vidrio.dart';
import '../pivots/buscador_liga.dart';
import '../pivots/editores_liga.dart';
import '../pivots/formas_pago_screen.dart';
import '../pivots/vencimiento_screen.dart';
import '../sesion/sesion.dart';
import 'planes_screen.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/espacio_barra.dart';

/// Tesorería → Cobros (Victor, 2026-11-14): todo lo que se cobra en un solo
/// lugar. Cada modalidad dice a quién aplica (hoy fijo, como en la web; se
/// podrá cambiar con el asistente de reglas).
class CobrosScreen extends StatefulWidget {
  const CobrosScreen({super.key, required this.sesion, this.resaltar});
  final Sesion sesion;
  final String? resaltar;

  @override
  State<CobrosScreen> createState() => _CobrosScreenState();
}

class _CobrosScreenState extends State<CobrosScreen> {
  final _resaltado = ValueNotifier<String?>(null);

  @override
  void initState() {
    super.initState();
    final x = widget.resaltar;
    if (x != null) WidgetsBinding.instance.addPostFrameCallback((_) => _resaltado.value = x);
  }

  @override
  void dispose() {
    _resaltado.dispose();
    super.dispose();
  }

  /// Qué equipos pagan así, en una ventana (Victor, 18-12-2026: con muchos
  /// equipos o nombres largos el texto se hacía eterno).
  Future<void> _verEquipos(String titulo, Set<String> modos) async {
    final c = ConfigLiga.de(widget.sesion);
    List<String> nombres = const [];
    try {
      final r = await widget.sesion.api.get('getTiers', {'adminToken': widget.sesion.adminToken});
      final ce = c.reglas['cobroEquipos'];
      final gracia = c.reglas['graciaClases'];
      nombres = [
        for (final t in (r['tiers'] as List? ?? const []))
          if (() {
            final n = '${(t as Map)['nombre']}';
            final guardado = ce is Map && ce[n] is Map ? '${(ce[n] as Map)['modo'] ?? ''}' : '';
            final modo = guardado.isNotEmpty ? guardado : (n == 'Quindes' || (gracia is Map && gracia.containsKey(n)) ? 'mes' : 'segun_equipamiento');
            return modos.contains(modo);
          }())
            '${(t as Map)['nombre']}',
      ];
    } catch (_) {}
    if (!mounted) return;
    await mostrarDialogo<void>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(titulo),
        content: Text(nombres.isEmpty ? 'Ningún equipo paga así por ahora.' : nombres.join('\n')),
        actions: [TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Listo'))],
      ),
    );
  }

  Widget _modalidad(BuildContext context, String id, String nombre, num? precio, String aQuien, VoidCallback editar, {Set<String> modos = const {}}) {
    final p = context.pivot;
    return Resaltable(
      id: id,
      resaltado: _resaltado,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: p.tarjeta,
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
          child: InkWell(
            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
            onTap: editar,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          nombre,
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                        ),
                      ),
                      Text(
                        plataLiga(precio),
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: p.texto),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Flexible(
                        child: Text(aQuien, style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                      ),
                      if (modos.isNotEmpty)
                        IconButton(
                          tooltip: 'Qué equipos',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _verEquipos(nombre, modos),
                          icon: Icon(Symbols.info_rounded, size: 18, color: p.textoSecundario),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Toca para cambiar el precio',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.marcaTexto),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final c = ConfigLiga.de(widget.sesion);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: const Text('Cobros', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [LupaSeccion(seccion: 'cobros', donde: 'cobros', resaltado: _resaltado)],
      ),
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) => ListView(
          padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
          children: [
            // Una sola tarjeta informativa arriba (Victor, 2026-12-11): dónde
            // se cambia cada cobro, sin repetir los montos.
            BannerAyuda(
              clave: 'reglas_cobros_liga',
              titulo: '¿Dónde se cambia cada cobro?',
              texto: 'Toca una modalidad para cambiar su precio. Las formas de pago y la fecha límite están abajo.',
              pasos: [
                (Symbols.payments_rounded, 'Mensualidad: la paga quien está en un equipo que cobra por mes; cada equipo puede tener su precio.'),
                (Symbols.confirmation_number_rounded, 'Valor por clase: lo paga quien reserva y paga cada clase; cada equipo puede tener su precio.'),
                (Symbols.event_busy_rounded, 'La fecha límite y el recargo se cambian en Fecha límite de pago.'),
              ],
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text('MODALIDADES', style: PivotEstilos.tituloSeccion(p)),
            ),
            _modalidad(
              context,
              'mensualidad',
              'Mensualidad',
              c.precioMensual,
              'Algunos equipos cobran por mes.',
              () => precioLiga(context, c, 'Mensualidad', c.precioMensual, 'precioMensual'),
              modos: const {'mes', 'elige', 'segun_equipamiento'},
            ),
            _modalidad(
              context,
              'clase',
              'Valor por clase',
              c.precioPorClase,
              'Algunos equipos cobran por clase.',
              () => precioLiga(context, c, 'Valor por clase', c.precioPorClase, 'precioPorClase'),
              modos: const {'clase', 'elige', 'segun_equipamiento'},
            ),
            const SizedBox(height: 8),
            GrupoAjustes(
              titulo: 'Cómo y hasta cuándo',
              filas: [
                Resaltable(
                  id: 'formas',
                  resaltado: _resaltado,
                  child: FilaAjuste(
                    icono: Symbols.credit_card_rounded,
                    seccion: 'cuota',
                    titulo: 'Formas de pago',
                    valor: c.mediosActivos.isEmpty ? 'Sin medios de pago' : c.mediosActivos.map((m) => m.nombre).join(' · '),
                    alTocar: () => SubAjustes.abrir(context, FormasPagoScreen(config: c)),
                  ),
                ),
                Resaltable(
                  id: 'planes',
                  resaltado: _resaltado,
                  child: FilaAjuste(
                    icono: Symbols.inventory_rounded,
                    seccion: 'cuota',
                    titulo: 'Planes de pago',
                    valor: 'Paquetes de meses o clases con precio propio',
                    alTocar: () => SubAjustes.abrir(context, PlanesScreen(sesion: widget.sesion)),
                  ),
                ),

                Resaltable(
                  id: 'vencimiento',
                  resaltado: _resaltado,
                  child: FilaAjuste(
                    icono: Symbols.event_busy_rounded,
                    seccion: 'cuota',
                    titulo: 'Fecha límite de pago',
                    valor: textoVencimiento(c),
                    alTocar: () => SubAjustes.abrir(context, VencimientoScreen(config: c)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
