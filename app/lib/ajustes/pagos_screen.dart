import 'package:flutter/material.dart';

import '../core/banner_ayuda.dart';

import '../core/fechas.dart';
import '../core/tema.dart';
import '../eventos/anticipada.dart';
import '../eventos/eventos_repo.dart';
import '../reservas/comprobante.dart';
import '../reservas/gestionar_reserva.dart';
import '../reservas/reserva_screen.dart';
import '../reservas/reservas_repo.dart';
import '../sesion/sesion.dart';
import 'componentes.dart';
import '../core/vidrio.dart';
import '../core/moneda.dart';
import '../core/esqueleto.dart';
import '../core/movimiento.dart';
import '../core/hoja_vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/espacio_barra.dart';

/// "Mis pagos y reservas" (Victor, 2026-11-08): reemplaza a "Mis reservas".
/// Solo aparece en Ajustes si la persona tiene algo que mostrar (reservas,
/// pagos o la cuota pendiente; `PagosScreen.tieneAlgo`). Arriba el estado de
/// la cuota y lo que está en revisión; después las reservas activas (cancelar
/// o reagendar) y el historial como recibos por mes, con el detalle de cada
/// uno (tipo, talla, protecciones, cupón, monto y estado).
class PagosScreen extends StatefulWidget {
  const PagosScreen({super.key, required this.repo, this.embebida = false});

  /// Dentro de una pestaña de Actividad: sin barra propia.
  final bool embebida;
  final EventosRepo repo;

  /// ¿Mostrar la fila en Ajustes?
  static bool tieneAlgo(Cuota? c) => c != null && (c.reservas.isNotEmpty || (c.pagaCuotaMensual && !c.alDia));

  // Saldo a favor (Victor, 2026-12-04) y su carga al abrir Mi perfil (Victor,
  // 2026-12-16): la pantalla lo muestra al instante, sin pedirlo de nuevo.
  static double? _cacheSaldo;
  static String? _cacheClave;
  static Future<void>? _cargandoSaldo;

  static String _claveDe(Sesion s) => '${s.nombre ?? ''}|${s.api.token ?? ''}';

  /// Se llama al abrir Mi perfil. Un solo pedido a la vez; si ya está, no
  /// repite.
  static Future<void> precargar(Sesion s) {
    final clave = _claveDe(s);
    if (clave != _cacheClave) {
      _cacheClave = clave;
      _cacheSaldo = null;
      _cargandoSaldo = null;
    }
    if (_cacheSaldo != null) return Future.value();
    final enCurso = _cargandoSaldo;
    if (enCurso != null) return enCurso;
    late final Future<void> f;
    f = () async {
      try {
        final r = await s.api.get('getMiSaldo');
        if (clave == _cacheClave) _cacheSaldo = ((r['saldo'] as num?) ?? 0).toDouble();
      } catch (_) {
        // Sin saldo: la pantalla sigue funcionando como antes.
      } finally {
        if (identical(_cargandoSaldo, f)) _cargandoSaldo = null;
      }
    }();
    _cargandoSaldo = f;
    return f;
  }

  @override
  State<PagosScreen> createState() => _PagosScreenState();
}

class _PagosScreenState extends State<PagosScreen> {
  /// Saldo a favor (Victor, 2026-12-04): p. ej. por una clase cancelada.
  double _saldo = 0;

  @override
  void initState() {
    super.initState();
    // La cuota ya viene precargada de Mi perfil o del Calendario (Victor,
    // 2026-12-16): solo se pide si todavía no está, sin borrar la que hay.
    if (widget.repo.cuota == null) widget.repo.recargarCuota();
    final s = widget.repo.sesion;
    final listo = PagosScreen._cacheClave == PagosScreen._claveDe(s) ? PagosScreen._cacheSaldo : null;
    _saldo = listo ?? 0;
    if (listo == null) {
      PagosScreen.precargar(s).then((_) {
        if (!mounted) return;
        final nuevo = PagosScreen._cacheSaldo;
        if (nuevo != null && PagosScreen._cacheClave == PagosScreen._claveDe(s)) setState(() => _saldo = nuevo);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: widget.embebida
          ? null
          : BarraPivot(
              title: const Text('Mis pagos y reservas', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
      body: ListenableBuilder(
        listenable: widget.repo,
        builder: (context, _) {
          final c = widget.repo.cuota;
          return AnimatedSwitcher(
            duration: Movimiento.medio,
            child: c == null ? const Esqueleto(forma: FormaEsqueleto.tarjetas, key: ValueKey('cargando')) : _contenido(context, c),
          );
        },
      ),
    );
  }

  Widget _contenido(BuildContext context, Cuota c) {
    final p = context.pivot;
    // Lo que de verdad puede pagar según el cobro de su equipo (Victor, 2026-12-10).
    final ops = ReservasRepo(widget.repo.sesion).opciones;
    final paraSaldo = [if (ops.contains(TipoReserva.clase)) 'una clase', if (ops.contains(TipoReserva.mes)) 'tu cuota'];
    final activas = ReservasRepo.activas(c);
    final historial = [...c.reservas]..sort((a, b) => _fechaDe(b).compareTo(_fechaDe(a)));
    final pendientes = c.reservas.where((r) => r['estado'] == 'Pendiente');
    final enRevision = pendientes.fold<double>(0, (s, r) => s + ((r['monto'] as num?)?.toDouble() ?? 0));
    // Agrupado por mes del pago.
    final porMes = <String, List<Map<String, dynamic>>>{};
    for (final r in historial) {
      final f = _fechaDe(r);
      (porMes[Fechas.mesAnio(f)] ??= []).add(r);
    }
    return ListView(
      key: const ValueKey('lista'),
      padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
      children: [
        // Cómo funcionan los pagos (Victor, 2026-11-20).
        BannerAyuda(
          clave: 'ayuda.pagos',
          titulo: '¿Cómo funcionan los pagos?',
          texto: 'Aquí ves tu cuota, tus reservas y suscripciones, y el recibo de cada pago.',
          pasos: const [
            (Symbols.receipt_long_rounded, 'Después de cada pago, adjunta siempre tu comprobante.'),
            (
              Symbols.fact_check_rounded,
              'Un Pivot de finanzas lo revisa: lo aprueba si el monto y el comprobante coinciden con lo que se pagó, o lo rechaza y te dice por qué.',
            ),
            (Symbols.notifications_rounded, 'Si se rechaza, te llega una notificación con el motivo; si se aprueba, aquí aparece como Pagado.'),
          ],
          boton: ReservasRepo(widget.repo.sesion).opciones.isEmpty
              ? null
              : FilledButton.icon(onPressed: () => _pagarOReservar(context), icon: const Icon(Symbols.add_card_rounded), label: const Text('Pagar o reservar')),
        ),
        // Cuánto se cobra por mes (info preliminar para no-pivots que no entran al wizard).
        if (c.pagaCuotaMensual && c.datos['precioMensual'] != null) ...[
          const SizedBox(height: 16),
          GrupoAjustes(
            filas: [
              FilaAjuste(
                icono: Symbols.calendar_month_rounded,
                seccion: 'precio',
                titulo: 'Cuota mensual',
                valor: '${Moneda.s}${double.tryParse('${c.datos['precioMensual']}')?.toStringAsFixed(2) ?? '0,00'}',
              ),
            ],
          ),
        ],
        if (_saldo > 0) ...[
          const SizedBox(height: 16),
          GrupoAjustes(
            filas: [FilaAjuste(icono: Symbols.savings_rounded, seccion: 'saldo', titulo: 'Saldo a favor', valor: ReservasRepo.dinero(_saldo))],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            // Texto según lo que paga (Victor, 2026-12-10).
            child: Text(
              paraSaldo.isEmpty ? 'Consulta a un Pivot de finanzas cómo usarlo.' : 'Puedes usarlo al pagar ${paraSaldo.join(' o ')}.',
              style: TextStyle(fontSize: 12.5, color: context.pivot.textoSecundario),
            ),
          ),
        ],
        // "Pagar la cuota" solo si su equipo cobra por mes (Victor, 2026-12-10).
        _Estado(
          cuota: c,
          enRevision: enRevision,
          cantidadRevision: pendientes.length,
          alPagar: ops.contains(TipoReserva.mes) ? () => _pagarCuota(context) : null,
        ),
        if (activas.isNotEmpty) ...[
          const SizedBox(height: 22),
          _titulo(p, 'Reservas activas'),
          for (final r in activas)
            _Activa(
              r: r,
              alGestionar: r.gestionable ? () => gestionarReserva(context, widget.repo, r) : null,
              comprobante: ComprobanteFaltante(r: r, repo: ReservasRepo(widget.repo.sesion), alSubir: () => widget.repo.recargarCuota()),
            ),
        ],
        const SizedBox(height: 22),
        _titulo(p, 'Historial'),
        if (historial.isEmpty) Text('Todavía no hay pagos registrados.', style: TextStyle(color: p.textoSecundario)),
        for (final e in porMes.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
            child: Text(
              e.key,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 0.3, color: p.textoSecundario),
            ),
          ),
          GrupoAjustes(
            filas: [for (final r in e.value) _Recibo(r: r, alTocar: () => _detalle(context, r))],
          ),
        ],
      ],
    );
  }

  Widget _titulo(PivotPaleta p, String t) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
    child: Text(
      t,
      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.texto),
    ),
  );

  static DateTime _fechaDe(Map<String, dynamic> r) =>
      DateTime.tryParse('${r['fecha_pago'] ?? ''}') ?? DateTime.tryParse('${r['created_at'] ?? ''}')?.toLocal() ?? DateTime(2000);

  /// Reservar una clase o pagar una mensualidad (otros meses incluidos).
  Future<void> _pagarOReservar(BuildContext context) async {
    final ops = ReservasRepo(widget.repo.sesion).opciones;
    final nav = Navigator.of(context);
    TipoReserva? t = ops.length == 1 ? ops.first : null;
    t ??= await abrirHoja<TipoReserva>(
      context,
      builder: (h) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final o in ops)
              ListTile(
                leading: Icon(o == TipoReserva.clase ? Symbols.event_available_rounded : Symbols.calendar_month_rounded),
                title: Text(o == TipoReserva.clase ? 'Reservar una clase' : 'Pagar una mensualidad'),
                subtitle: Text(o == TipoReserva.clase ? 'Pagas solo las clases que tomas.' : 'Este mes u otros meses, con tu suscripción.'),
                onTap: () => Navigator.pop(h, o),
              ),
          ],
        ),
      ),
    );
    if (t == null) return;
    await nav.push(
      MaterialPageRoute<void>(
        builder: (_) => ReservaScreen(repo: widget.repo, tipo: t!),
      ),
    );
    await widget.repo.recargarCuota();
  }

  void _pagarCuota(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReservaScreen(repo: widget.repo, tipo: TipoReserva.mes),
      ),
    );
  }

  void _detalle(BuildContext context, Map<String, dynamic> r) {
    final p = context.pivot;
    final filas = <(String, String)>[
      ('Concepto', _Recibo.titulo(r)),
      ('Estado', _Recibo.estado(r)),
      ('Monto', _Recibo.monto(r)),
      ('Fecha de pago', Fechas.corta(_fechaDe(r))),
      if ('${r['talla'] ?? ''}'.trim().isNotEmpty) ('Patines', 'Talla ${r['talla']}'),
      if ('${r['protecciones'] ?? ''}'.trim().isNotEmpty && '${r['protecciones']}' != 'No')
        ('Protecciones', '${r['protecciones']}' == 'Sí' ? 'Todas del equipo' : '${r['protecciones']}'),
      if (r['uso_cupon'] == true) ('Descuento', 'Cupón aplicado'),
      if (r['tipo'] == 'mensual' && '${r['validezHasta'] ?? ''}'.isNotEmpty) ('Vigente hasta', '${r['validezHasta']}'),
    ];
    abrirHoja<void>(
      context,
      builder: (c) => HojaBase(
        titulo: 'Recibo',
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
          child: Column(
            children: [
              for (final (i, f) in filas.indexed) ...[
                if (i > 0) const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Text(f.$1, style: TextStyle(fontSize: 13.5, color: p.textoSecundario)),
                    ),
                    Flexible(
                      child: Text(
                        f.$2,
                        textAlign: TextAlign.right,
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: p.texto),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Tarjeta de estado: cuota al día o pendiente, y pagos en revisión.
class _Estado extends StatelessWidget {
  const _Estado({required this.cuota, required this.enRevision, required this.cantidadRevision, required this.alPagar});
  final Cuota cuota;
  final double enRevision;
  final int cantidadRevision;
  final VoidCallback? alPagar;

  @override
  Widget build(BuildContext context) {
    const sobre = PivotPaleta.sobreSeccion;
    final hoy = Fechas.hoy();
    final debe = cuota.pagaCuotaMensual && !cuota.alDia;
    // Sin cuota mensual: "por clase" solo si de verdad paga clases (Victor, 2026-11-20).
    final porClase = cuota.reservas.any((r) => r['tipo'] != 'mensual');
    final (String titulo, String texto) = !cuota.pagaCuotaMensual
        ? (porClase ? ('Pagas por clase', 'Aquí ves tus reservas y recibos.') : ('No pagas cuota mensual', 'Aquí ves tus pagos y recibos con el equipo.'))
        : debe
        ? ('Debes la cuota de ${Fechas.mesNombre(hoy).toLowerCase()}', 'Págala para seguir marcando asistencia sin límites.')
        : ('Tu cuota está al día', 'Gracias por sostener al equipo.');
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: PivotPaleta.degradadoMarca, borderRadius: BorderRadius.circular(PivotRadios.grande)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(debe ? Symbols.error_outline_rounded : Symbols.verified_rounded, color: sobre),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  titulo,
                  style: TextStyle(color: sobre, fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(texto, style: TextStyle(color: sobre.withValues(alpha: 0.88), fontSize: 13.5)),
          if (cantidadRevision > 0) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: sobre.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(PivotRadios.chip)),
              child: Text(
                '$cantidadRevision ${cantidadRevision == 1 ? 'pago' : 'pagos'} en revisión · ${Moneda.s}${enRevision.toStringAsFixed(2)}',
                style: TextStyle(color: sobre, fontWeight: FontWeight.w700, fontSize: 13.5),
              ),
            ),
          ],
          if (debe && alPagar != null) ...[
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: sobre, foregroundColor: PivotPaleta.seccionSalud),
              onPressed: alPagar,
              child: const Text('Pagar la cuota'),
            ),
          ],
        ],
      ),
    );
  }
}

class _Activa extends StatelessWidget {
  const _Activa({required this.r, required this.alGestionar, this.comprobante});
  final ReservaActiva r;
  final VoidCallback? alGestionar;
  final Widget? comprobante;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        child: InkWell(
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
          onTap: alGestionar,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Row(
              children: [
                Icon(r.mensual ? Symbols.calendar_month_rounded : Symbols.roller_skating_rounded, color: p.marcaTexto),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.titulo,
                        style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: p.texto),
                      ),
                      if (r.detalle.isNotEmpty) Text(r.detalle, style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                      ?comprobante,
                      if (alGestionar != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Cancelar o reagendar',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.marcaTexto),
                          ),
                        ),
                    ],
                  ),
                ),
                EstadoReserva(estado: r.estado),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Un pago del historial como fila de recibo.
class _Recibo extends StatelessWidget {
  const _Recibo({required this.r, required this.alTocar});
  final Map<String, dynamic> r;
  final VoidCallback alTocar;

  static String titulo(Map<String, dynamic> r) {
    if (r['tipo'] == 'mensual') return 'Cuota de ${'${r['mes_texto'] ?? r['fecha'] ?? ''}'.toLowerCase()}';
    final f = DateTime.tryParse('${r['fechaEvento'] ?? ''}');
    return f == null ? 'Clase' : 'Clase del ${Fechas.corta(f)}';
  }

  static String estado(Map<String, dynamic> r) => switch ('${r['estado'] ?? ''}') {
    'Confirmada' => 'Pagado',
    'Pendiente' => 'En revisión',
    'Cancelada' => 'Cancelado',
    'Reagendar' => 'Clase a favor',
    'Crédito usado' => 'Crédito usado',
    final x => x,
  };

  static String monto(Map<String, dynamic> r) {
    final m = (r['monto'] as num?)?.toDouble() ?? 0;
    return m == 0 ? 'Sin costo' : '${Moneda.s}${m.toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final detalle = [
      if ('${r['talla'] ?? ''}'.trim().isNotEmpty) 'Patines ${r['talla']}',
      if ('${r['protecciones'] ?? ''}'.trim().isNotEmpty && '${r['protecciones']}' != 'No') 'Protecciones',
      if (r['uso_cupon'] == true) 'Cupón',
    ].join(' · ');
    final cancelado = r['estado'] == 'Cancelada';
    return InkWell(
      onTap: alTocar,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(r['tipo'] == 'mensual' ? Symbols.calendar_month_rounded : Symbols.receipt_long_rounded, color: p.marcaTexto),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo(r),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: cancelado ? p.textoSecundario : p.texto),
                  ),
                  Text([estado(r), if (detalle.isNotEmpty) detalle].join(' · '), style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
                ],
              ),
            ),
            Text(
              monto(r),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: cancelado ? p.textoSecundario : p.texto,
                decoration: cancelado ? TextDecoration.lineThrough : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
