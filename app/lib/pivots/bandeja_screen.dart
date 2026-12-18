import 'dart:convert';

import 'package:flutter/material.dart';

import '../coach/tus_ingresos.dart';
import '../finanzas/pago_coaches_screen.dart' show PagoCoachesScreen;

import '../eventos/encuentro.dart' show TarjetaInvitacionesTorneo;

import '../core/deporte.dart';

import '../core/encabezado_seccion.dart';

import '../coach/coach_screen.dart';
import '../coach/por_evaluar.dart';
import '../cursos/cursos_screen.dart' show CursosScreen;
import '../core/sincroniza.dart';

import '../core/config_liga.dart';
import '../core/api.dart';
import '../core/banner_ayuda.dart';
import '../core/fechas.dart';
import '../core/tema.dart';
import '../core/navegacion.dart';
import '../eventos/widgets_comunes.dart';
import '../ajustes/ajustes_screen.dart';
import '../ajustes/componentes.dart';
import '../ajustes/contacto_screen.dart';
import '../ajustes/datos_screens.dart';
import '../ajustes/identidad_screen.dart';
import '../ajustes/notificaciones_screen.dart';
import '../equipo/equipo_repo.dart';
import '../equipo/inventario_asistentes.dart' show elegirPlazoPrestamo;
import '../finanzas/cierre_anual_screen.dart';
import '../finanzas/tesoreria_repo.dart';
import '../equipo/persona_screen.dart';
import 'bandeja_repo.dart';
import '../reservas/comprobante.dart';
import '../reservas/reservas_repo.dart';
import '../core/vidrio.dart';
import '../core/moneda.dart';
import '../core/esqueleto.dart';
import '../core/movimiento.dart';
import '../core/hoja_vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/grupo_conectado.dart';
import '../core/flotante.dart';
import '../core/dialogo.dart';
import '../core/espacio_barra.dart';
import '../core/toast.dart';

/// Bandeja de Pivots (etapa 3, Victor 2026-11-12): todo lo que espera una
/// decisión, agrupado. Aprobar o rechazar quita la tarjeta con una
/// animación; si falla, vuelve y se avisa. Nada de esto se guarda en el
/// teléfono.
class BandejaPivotsScreen extends StatefulWidget {
  const BandejaPivotsScreen({super.key, required this.repo, this.embebida = false, this.encabezado});

  /// Arriba de todo (Novedades: los próximos eventos).
  final Widget? encabezado;

  /// Dentro de una pestaña de Actividad: sin barra propia.
  final bool embebida;
  final BandejaRepo repo;

  @override
  State<BandejaPivotsScreen> createState() => _BandejaPivotsScreenState();
}

class _BandejaPivotsScreenState extends State<BandejaPivotsScreen> {
  BandejaRepo get repo => widget.repo;
  final _saliendo = <String>{};
  final _novSaliendo = <String>{};
  final _recomSaliendo = <String>{};

  /// X en un aviso "Del equipo": sale con fundido y deslizamiento, luego se quita.
  Future<void> _descartarNovedad(Map<String, dynamic> n) async {
    final c = BandejaRepo.claveNovedad(n);
    if (_novSaliendo.contains(c)) return;
    setState(() => _novSaliendo.add(c));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await repo.descartarNovedad(n);
    if (mounted) setState(() => _novSaliendo.remove(c));
  }

  /// Clave con que se recuerda una recomendación oculta. La `clave` de cada
  /// recomendación ya es estable (`foto`, `contacto`, `equipamiento`…); se le
  /// antepone el prefijo para no mezclarla con las tarjetas informativas
  /// (Victor, 2026-12-16).
  static String _claveRecomendacion(Recomendacion r) => 'recomendacion.${r.clave}';

  /// X en una recomendación: se oculta con el mismo patrón de las tarjetas
  /// informativas (`TarjetasOcultas`: teléfono y servidor) y no vuelve a
  /// aparecer hasta restablecer las tarjetas informativas (Victor, 2026-12-16).
  Future<void> _ocultarRecomendacion(Recomendacion r) async {
    if (_recomSaliendo.contains(r.clave)) return;
    final si = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('¿Ocultar esta recomendación?'),
        content: const Text('Deja de aparecer. Si después la quieres de vuelta, ve a Mi perfil, Cuenta y acceso, y toca Restablecer tarjetas informativas.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Ocultar')),
        ],
      ),
    );
    if (si != true || !mounted) return;
    setState(() => _recomSaliendo.add(r.clave));
    await Future<void>.delayed(Movimiento.largo);
    await TarjetasOcultas.instancia.ocultar(_claveRecomendacion(r));
    if (mounted) setState(() => _recomSaliendo.remove(r.clave));
  }

  static String _clave(Pedido x) => '${x.tipo.name}-${x.id}';

  /// Excepciones de cuota aprobadas y vigentes (carrusel al final).
  List<ExcepcionVigente> _vigentes = const [];

  @override
  void initState() {
    super.initState();
    TarjetasOcultas.instancia.cargar();
    _recargar();
  }

  Future<void> _recargar() async {
    await Future.wait([repo.cargar(forzar: true), repo.cargarMia(), if (repo.esPivot) _cargarVigentes()]);
    // Al verla, lo de ahora queda visto: la campana vuelve a ser bandeja.
    await repo.marcarVista();
  }

  void _abrirRecomendacion(Recomendacion r) {
    final s = repo.sesion;
    switch (r.clave) {
      case 'foto':
        cambiarFoto(context, s);
      case 'contacto':
        SubAjustes.abrir(context, ContactoScreen(sesion: s, n: '1'));
      case 'identidad':
        SubAjustes.abrir(context, IdentidadScreen(sesion: s));
      case 'equipamiento':
        SubAjustes.abrir(context, EquipamientoScreen(sesion: s));
      case 'notificaciones':
        SubAjustes.abrir(context, NotificacionesScreen(sesion: s));
      case 'equipo_riesgo':
        // Podrías cambiar de equipo (Victor, 17-12-2026): abre Progreso.
        Navegacion.pantalla.value = 'progreso';
      case 'social_llevar':
        // Qué llevar a una fiesta (Victor, 17-12-2026): abre el evento.
        Navegacion.pantalla.value = r.pantalla;
      case 'suscripcion_sin_terminar':
        // Suscripción a medias (Victor, 2026-11-27): se retoma donde quedó.
        Navegacion.pantalla.value = r.pantalla ?? 'pagos';
      case 'curso_borrador':
        // Curso a medio armar (Victor, 2026-11-27): abre Cursos y el asistente.
        if (s.adminToken != null) SubAjustes.abrir(context, CursosScreen(sesion: s, reanudar: true)).then((_) => repo.cargarMia());
      case 'pago_coach_confirmar':
        SubAjustes.abrir<void>(context, TusIngresosScreen(sesion: s)).then((_) => repo.cargarMia());
      case 'pago_coach_pivot':
        SubAjustes.abrir<void>(context, PagoCoachesScreen(sesion: s)).then((_) => repo.cargarMia());
      case 'cierre_anual':
        // Cierre anual (Victor, 2026-12-16): la pantalla trae el año con la
        // forma `cierre:2025`.
        final y = int.tryParse((r.pantalla ?? '').split(':').last);
        if (y != null) SubAjustes.abrir<void>(context, CierreAnualScreen(repo: TesoreriaRepo(s), anio: y));
    }
  }

  Future<void> _cargarVigentes() async {
    try {
      final l = await repo.excepcionesVigentes();
      if (mounted) setState(() => _vigentes = l);
    } catch (_) {
      // El carrusel es secundario: si falla, la Bandeja sigue funcionando.
    }
  }

  Future<void> _editarExcepcion(ExcepcionVigente e) async {
    final cambios = await elegirDuracionExcepcion(context, Pedido(TipoPedido.excepcion, {...e.m, 'mesAplicacion': e.desde}), editar: true);
    if (cambios == null || !mounted) return;
    final m = Avisos(context);
    try {
      await repo.editarExcepcion(e, cambios);
      m.mostrar('Guardado. Se le avisó a ${e.nombreMostrar}.');
      await _cargarVigentes();
    } catch (x) {
      m.mostrar(x is ApiException ? x.message : 'No se pudo guardar.', error: true);
    }
  }

  Future<void> _cancelarExcepcion(ExcepcionVigente e) async {
    final h = Fechas.hoy();
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('¿Cancelar la excepción de ${e.nombreMostrar}?'),
        content: Text('Sigue vigente hasta el fin de ${Fechas.mes(h)}. Desde el mes que viene paga la cuota normal. Se le avisará.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Cancelar excepción')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final m = Avisos(context);
    try {
      await repo.cancelarExcepcion(e);
      m.mostrar('Cancelada. Termina el fin de ${Fechas.mes(h)}.');
      await _cargarVigentes();
    } catch (x) {
      m.mostrar(x is ApiException ? x.message : 'No se pudo cancelar.', error: true);
    }
  }

  Future<void> _pasarADeuda(Pedido x) async {
    final monto = (x.m['monto'] as num? ?? 0).toDouble();
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('¿Pasar a deuda de ${x.nombreMostrar}?'),
        content: Text(
          'La reserva se cierra y ${x.nombreMostrar} queda debiendo ${plata(monto)}. '
          'Cuando vuelva a reservar, la app le suma esa deuda al pago. Se le avisa.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Pasar a deuda')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final m = Avisos(context);
    try {
      await repo.pasarADeuda(x);
      m.mostrar('${x.nombreMostrar} queda debiendo ${plata(monto)}.');
    } catch (e) {
      m.mostrar(e is ApiException ? e.message : 'No se pudo. Revisa tu conexión.', error: true);
    }
  }

  Future<void> _pedirComprobante(Pedido x) async {
    final m = Avisos(context);
    try {
      await repo.pedirComprobante(x);
      m.mostrar('Le pedimos el comprobante a ${x.nombreMostrar}. Tiene 24 h para adjuntarlo.');
    } catch (e) {
      m.mostrar(e is ApiException ? e.message : 'No se pudo avisar. Revisa tu conexión.', error: true);
    }
  }

  /// Cambiar la clase de una reserva o el motivo de una solicitud propia.
  Future<void> _editarMio(MiPedido x) async {
    final m = Avisos(context);
    try {
      if (x.m['editable'] == 'clase') {
        final ops = await repo.opcionesCambio(x);
        if (!mounted) return;
        if (ops.isEmpty) {
          m.mostrar('No hay otras clases próximas para cambiar.');
          return;
        }
        final p = context.pivot;
        final elegida = await abrirHoja<String>(
          context,
          builder: (h) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(h).height * 0.7),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                children: [
                  Text('¿A qué clase la cambias?', style: Theme.of(h).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('El pago y el comprobante pasan a la clase nueva.', style: TextStyle(color: p.textoSecundario)),
                  const SizedBox(height: 8),
                  for (final o in ops)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Symbols.event_rounded, color: p.marcaTexto),
                      title: Text(_fechaClase(o)),
                      subtitle: Text([o['tipo'], o['donde']].where((v) => '${v ?? ''}'.isNotEmpty).join(' · ')),
                      onTap: () => Navigator.of(h).pop('${o['idEvento']}'),
                    ),
                ],
              ),
            ),
          ),
        );
        if (elegida == null || !mounted) return;
        await repo.editarMio(x, idEvento: elegida);
        m.mostrar('Listo: tu reserva cambió de clase.');
      } else {
        final v = await editarTexto(context, titulo: 'Motivo', valor: '${x.m['motivo'] ?? ''}', maxLength: 500, lineas: 4);
        if (v == null || v.trim().isEmpty || !mounted) return;
        await repo.editarMio(x, motivo: v.trim());
        m.mostrar('Motivo actualizado.');
      }
    } catch (e) {
      m.mostrar(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.', error: true);
    }
  }

  static String _fechaClase(Map<String, dynamic> o) {
    final d = DateTime.tryParse('${o['fecha']}');
    final h = '${o['inicia'] ?? ''}';
    final hora = h.length >= 5 ? h.substring(0, 5) : h; // `inicia` es time: 19:10:00
    return '${d == null ? o['fecha'] : '${Fechas.dia(d)} ${Fechas.corta(d)}'}${hora.isEmpty ? '' : ' · $hora'}';
  }

  /// Cancelar un pedido propio pendiente.
  Future<void> _cancelarMio(MiPedido x) async {
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('¿Cancelar esta solicitud?'),
        content: Text('"${x.titulo}" deja de llegarles a los Pivots.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Cancelar solicitud')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final m = Avisos(context);
    try {
      await repo.cancelarMio(x);
      m.mostrar('Solicitud cancelada.');
    } catch (e) {
      m.mostrar(e is ApiException ? e.message : 'No se pudo cancelar. Revisa tu conexión.', error: true);
    }
  }

  static const _grupos = [
    (TipoPedido.reserva, 'Pagos y reservas', Symbols.receipt_long_rounded),
    (TipoPedido.rectificacion, 'Rectificaciones de asistencia', Symbols.fact_check_rounded),
    (TipoPedido.excepcion, 'Excepciones de cuota', Symbols.volunteer_activism_rounded),
    (TipoPedido.lesion, 'Cambios de estado', Symbols.healing_rounded),
    (TipoPedido.tarea, 'Tareas por validar', Symbols.task_alt_rounded),
    (TipoPedido.prestamo, 'Equipamiento', Symbols.content_paste_rounded),
    (TipoPedido.equipo, 'Cambios de equipo', Symbols.swap_vert_rounded),
    (TipoPedido.revisionEquipo, 'Revisión de cambios de equipo', Symbols.rate_review_rounded),
    (TipoPedido.coach, 'Pedidos para sumarse al equipo técnico', Symbols.sports_rounded),
    (TipoPedido.social, 'Social o fiesta por aprobar', Symbols.celebration_rounded),
  ];

  Future<void> _resolver(Pedido p, bool aprobar) async {
    var nota = '';
    // Al rechazar una tarea o una excepción se puede explicar por qué.
    if (!aprobar && (p.tipo == TipoPedido.tarea || p.tipo == TipoPedido.excepcion || p.tipo == TipoPedido.social)) {
      final n = await _pedirNota(p);
      if (n == null || !mounted) return;
      nota = n;
    }
    // Al aprobar una excepción, el Pivot decide cuánto dura (y, si es por
    // dificultad económica, si paga media cuota o nada).
    var extra = const <String, Object?>{};
    // Rechazar un pago o reserva: motivo de una lista (o uno propio) y aviso
    // inmediato a la persona (Victor, 2026-11-13).
    if (!aprobar && p.tipo == TipoPedido.reserva) {
      final r = await _motivoRechazo(p);
      if (r == null || !mounted) return;
      extra = r;
    }
    if (aprobar && p.tipo == TipoPedido.excepcion) {
      final r = await elegirDuracionExcepcion(context, p);
      if (r == null || !mounted) return;
      extra = r;
    }
    // Pago: el Pivot confirma a qué cuenta entró de verdad (Tesorería).
    if (aprobar && p.tipo == TipoPedido.reserva && (p.m['monto'] as num? ?? 0) > 0 && p.m['usoCupon'] != true && repo.sesion.tieneArea('finanzas')) {
      final c = await _elegirCuenta(p);
      if (c == false || !mounted) return;
      if (c is String) extra = {'cuentaId': c};
    }
    // Coach: el Pivot elige qué equipos lleva (Victor, 2026-11-16).
    if (aprobar && p.tipo == TipoPedido.coach) {
      final eq = await elegirEquiposCoach(context, repo.sesion, const []);
      if (eq == null || !mounted) return;
      extra = {'equipos': jsonEncode(eq)};
    }
    // Pedido para usar equipamiento: cuánto tiempo y cómo se entrega.
    if (aprobar && p.tipo == TipoPedido.prestamo && p.m['tipo'] == 'uso') {
      final r = await elegirPlazoPrestamo(context, titulo: '¿Por cuánto tiempo?');
      if (r == null || !mounted) return;
      extra = r;
    }
    if (!mounted) return;
    final m = Avisos(context);
    // La tarjeta se cierra con una animación antes de salir de la lista.
    setState(() => _saliendo.add(_clave(p)));
    await Future<void>.delayed(const Duration(milliseconds: 260));
    try {
      await repo.resolver(p, aprobar: aprobar, nota: nota, extra: extra);
      m.mostrar(
        p.tipo == TipoPedido.revisionEquipo
            ? (aprobar ? 'Se mantiene el cambio' : 'Vuelve a su equipo anterior')
            : (aprobar
                  ? (p.tipo == TipoPedido.social ? 'Publicado en el calendario' : 'Aprobado')
                  : (p.tipo == TipoPedido.equipo
                        ? 'Se queda en su equipo este mes'
                        : p.tipo == TipoPedido.social
                        ? 'Se pidieron cambios'
                        : 'Rechazado')),
      );
    } catch (e) {
      m.mostrar(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.', error: true);
    } finally {
      if (mounted) setState(() => _saliendo.remove(_clave(p)));
    }
  }

  /// Cuentas de Tesorería: elegir a cuál entró el pago. Devuelve el id, null
  /// si no hay cuentas (sigue sin Tesorería) o false si se cancela.
  Future<Object?> _elegirCuenta(Pedido p) async {
    List<Map<String, dynamic>> cuentas;
    try {
      final r = await TesoreriaRepo(repo.sesion).accion('resumen');
      cuentas = [
        for (final c in (r['cuentas'] as List? ?? const []))
          if ((c as Map)['activa'] != false) c as Map<String, dynamic>,
      ];
    } catch (_) {
      return null;
    }
    if (cuentas.isEmpty || !mounted) return null;
    final medioId = '${p.m['medio'] ?? ''}';
    final medio = nombreMedio(p.m);
    // El medio puede decir a qué cuenta entra; si no, se busca por tipo.
    final m = ConfigLiga.de(repo.sesion).medios.where((x) => x.id == medioId).firstOrNull;
    final t = m?.tipo ?? medioId;
    final tipoMedio = t == 'deuna' || t == 'billetera' || t == 'enlace'
        ? 'deuna'
        : (t == 'transferencia' || t == 'banco' ? 'banco' : (t == 'efectivo' ? 'efectivo' : ''));
    String? elegida =
        (m?.cuentaId != null && cuentas.any((c) => c['id'] == m!.cuentaId) ? m!.cuentaId : null) ??
        cuentas.where((c) => c['tipo'] == tipoMedio).map((c) => c['id'] as String).firstOrNull ??
        cuentas.first['id'] as String;
    final ok = await abrirHoja<bool>(
      context,
      builder: (h) => StatefulBuilder(
        builder: (h, set) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('¿A qué cuenta entró?', style: Theme.of(h).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  medio.isEmpty ? 'La persona no dijo dónde pagó.' : 'Dijo que pagó con $medio. Confírmalo.',
                  style: TextStyle(color: h.pivot.textoSecundario),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in cuentas)
                      ChoiceChip(label: Text('${c['nombre']}'), selected: elegida == c['id'], onSelected: (_) => set(() => elegida = c['id'] as String)),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton(onPressed: () => Navigator.of(h).pop(true), child: const Text('Aprobar')),
              ],
            ),
          ),
        ),
      ),
    );
    return ok == true ? elegida : false;
  }

  static const _motivos = {
    'Falta el comprobante': 'No recibimos el comprobante de tu pago. Envíalo y vuelve a reservar.',
    'No encontramos el pago': 'No encontramos tu pago en nuestras cuentas. Revisa el comprobante y vuelve a reservar.',
    'La clase está llena o cancelada': 'La clase está llena o se canceló. Elige otra fecha para reservar.',
    'El monto no coincide': 'El monto que pagaste no coincide con el de la reserva. Escríbenos para resolverlo.',
  };

  /// Motivo del rechazo y mensaje que recibe la persona. null si se cancela.
  Future<Map<String, Object?>?> _motivoRechazo(Pedido p) async {
    final r = await Navigator.of(context).push<Map<String, Object?>>(
      MaterialPageRoute(
        builder: (_) => MotivoRechazoScreen(p: p, motivos: _motivos, alGuardar: (resultado) => Navigator.of(context).pop(resultado)),
      ),
    );
    return r;
  }

  Future<String?> _pedirNota(Pedido p) {
    final c = TextEditingController();
    return mostrarDialogo<String>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        title: Text(p.tipo == TipoPedido.social ? '¿Qué hay que cambiar?' : '¿Por qué se rechaza?'),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLines: 3,
          minLines: 1,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: p.tipo == TipoPedido.tarea ? 'Ej. Falta la foto del resultado' : 'Opcional'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(d).pop(c.text), child: Text(p.tipo == TipoPedido.social ? 'Pedir cambios' : 'Rechazar')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: widget.embebida
          ? null
          : BarraPivot(
              title: const Text('Notificaciones', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
      body: ListenableBuilder(
        listenable: Listenable.merge([repo, TarjetasOcultas.instancia]),
        builder: (context, _) {
          if (!repo.cargado && repo.cargando) return const Esqueleto(forma: FormaEsqueleto.lista);
          if (!repo.cargado && repo.error != null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(repo.error!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    OutlinedButton(onPressed: () => repo.cargar(forzar: true), child: const Text('Reintentar')),
                  ],
                ),
              ),
            );
          }
          final hijos = <Widget>[];
          // Pagos y reservas van arriba de todo (QA 2026-11-27).
          final pagos = <Widget>[];
          for (final (tipo, titulo, icono) in _grupos) {
            final l = repo.pedidos.where((x) => x.tipo == tipo).toList();
            if (l.isEmpty) continue;
            final destino = tipo == TipoPedido.reserva ? pagos : hijos;
            final enc = _Encabezado(titulo: titulo, icono: icono, cantidad: l.length);
            destino.add(enc);
            // Cambios de equipo: cuenta regresiva hasta el corte (Victor, 2026-11-13).
            if (tipo == TipoPedido.equipo) destino.add(_CuentaCorte(corte: DateTime.tryParse('${l.first.m['corte'] ?? ''}')));
            for (final x in l) {
              final c = _clave(x);
              destino.add(
                AnimatedSize(
                  key: ValueKey(c),
                  duration: Movimiento.medio,
                  curve: Movimiento.curva,
                  child: AnimatedOpacity(
                    opacity: _saliendo.contains(c) ? 0 : 1,
                    duration: Movimiento.corto,
                    child: _saliendo.contains(c)
                        ? const SizedBox(width: double.infinity)
                        : _TarjetaPedido(
                            pedido: x,
                            alPedirComprobante: () => _pedirComprobante(x),
                            alDeuda: () => _pasarADeuda(x),
                            alResolver: _saliendo.isEmpty ? (a) => _resolver(x, a) : null,
                            alAbrirFicha: () => PersonaScreen.abrir(context, EquipoRepo.de(repo.sesion), x.nombre),
                          ),
                  ),
                ),
              );
            }
          }
          // Del equipo: asistencia de hoy y mañana, cumpleaños y comunicados
          // (Victor, 2026-11-17). Se van solos cuando dejan de tener sentido.
          // Del equipo va siempre arriba de todo (Victor, 2026-11-20).
          final delEquipo = <Widget>[];
          if (repo.novedades.isNotEmpty) {
            delEquipo.add(_Encabezado(titulo: 'Del equipo', icono: Symbols.campaign_rounded, cantidad: repo.novedades.length));
            for (final n in repo.novedades.take(30)) {
              final c = BandejaRepo.claveNovedad(n);
              final sale = _novSaliendo.contains(c);
              delEquipo.add(
                // Sale deslizándose y desvaneciéndose mientras se cierra su
                // lugar, sin que la lista salte (Victor, 2026-11-22).
                ClipRect(
                  key: ValueKey('nov-$c'),
                  child: AnimatedAlign(
                    alignment: Alignment.topCenter,
                    heightFactor: sale ? 0 : 1,
                    duration: Movimiento.largo,
                    curve: Curves.easeInOutCubic,
                    child: AnimatedSlide(
                      offset: sale ? const Offset(0.12, 0) : Offset.zero,
                      duration: Movimiento.medio,
                      curve: Movimiento.curva,
                      child: AnimatedOpacity(
                        opacity: sale ? 0 : 1,
                        duration: Movimiento.corto,
                        child: _TarjetaNovedad(
                          n: n,
                          alTocar: n['tipo'] == 'cumple' ? () => PersonaScreen.abrir(context, EquipoRepo.de(repo.sesion), '${n['usuario']}') : null,
                          alDescartar: sale ? null : () => _descartarNovedad(n),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }
          }
          // Lo de cada persona: sus pedidos y lo que la app recomienda.
          if (repo.misPedidos.isNotEmpty) {
            hijos.add(_Encabezado(titulo: 'Tus pedidos', icono: Symbols.send_rounded, cantidad: repo.misPedidos.length));
            for (final x in repo.misPedidos.take(20)) {
              hijos.add(
                _TarjetaMiPedido(
                  x: x,
                  alCancelar: () => _cancelarMio(x),
                  alEditar: x.estado == 'pendiente' && x.m['editable'] != null ? () => _editarMio(x) : null,
                  alSubir: x.m['faltaComprobante'] == true
                      ? () async {
                          if (await subirComprobante(context, ReservasRepo(repo.sesion), ['${x.m['id']}'])) await repo.cargarMia();
                        }
                      : null,
                ),
              );
            }
          }
          // Las recomendaciones que la persona ocultó con la X no se muestran
          // y no cuentan en el título (Victor, 2026-12-16).
          final recomendaciones = [
            for (final r in repo.recomendaciones)
              if (!TarjetasOcultas.instancia.oculta(_claveRecomendacion(r))) r,
          ];
          if (recomendaciones.isNotEmpty) {
            hijos.add(_Encabezado(titulo: 'Te recomendamos', icono: Symbols.lightbulb_outline_rounded, cantidad: recomendaciones.length));
            for (final r in recomendaciones) {
              final sale = _recomSaliendo.contains(r.clave);
              hijos.add(
                // Sale deslizándose y desvaneciéndose mientras se cierra su
                // lugar, como los avisos "Del equipo" (Victor, 2026-12-16).
                ClipRect(
                  key: ValueKey('recom-${r.clave}'),
                  child: AnimatedAlign(
                    alignment: Alignment.topCenter,
                    heightFactor: sale ? 0 : 1,
                    duration: Movimiento.largo,
                    curve: Curves.easeInOutCubic,
                    child: AnimatedSlide(
                      offset: sale ? const Offset(0.12, 0) : Offset.zero,
                      duration: Movimiento.medio,
                      curve: Movimiento.curva,
                      child: AnimatedOpacity(
                        opacity: sale ? 0 : 1,
                        duration: Movimiento.corto,
                        child: _TarjetaRecomendacion(r: r, alTocar: () => _abrirRecomendacion(r), alOcultar: sale ? null : () => _ocultarRecomendacion(r)),
                      ),
                    ),
                  ),
                ),
              );
            }
          }
          final vacia = hijos.isEmpty && delEquipo.isEmpty && pagos.isEmpty && repo.sinTerminar.isEmpty;
          // Clases por evaluar (sale de Coach, Victor 2026-11-19): se ve 3 días; si no hay nada, no ocupa lugar.
          // Para coaches, lo que falta evaluar vive en Entrenamiento (Victor, 2026-11-26).
          // Pagos sin terminar: quién salió a pagar o dejó la suscripción a medias.
          if (repo.sinTerminar.isNotEmpty) {
            pagos.add(_Encabezado(titulo: 'Pagos sin terminar', icono: Symbols.hourglass_bottom_rounded, cantidad: repo.sinTerminar.length));
            // Qué significa (QA Victor, 2026-12-04).
            pagos.add(
              const BannerAyuda(
                clave: 'ayuda.pagos_sin_terminar',
                titulo: '¿Qué son los pagos sin terminar?',
                texto: 'Personas que empezaron a pagar una clase o una cuota y no terminaron. Es solo informativo: no hay nada que aprobar.',
                pasos: [
                  (Symbols.hourglass_bottom_rounded, '"Dejó la suscripción a medias": eligió una clase o un mes para pagar y salió sin elegir cómo pagar.'),
                  (
                    Symbols.receipt_long_rounded,
                    '"Salió a pagar y falta el comprobante": fue a pagar (por ejemplo con DeUna) y no subió el comprobante. Puede que no haya pagado o que le falte subirlo.',
                  ),
                  (Symbols.close_rounded, 'Puedes quitarlo con la X. Igual desaparece solo a los 7 días.'),
                ],
              ),
            );
            for (final x in repo.sinTerminar) {
              final desde = DateTime.tryParse('${x['desde'] ?? ''}')?.toLocal();
              final pago = x['pagoEn'] != null;
              pagos.add(
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: AvatarPersona(nombre: '${x['nombreMostrar']}', foto: '${x['foto'] ?? ''}'),
                    title: Text('${x['nombreMostrar']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                      [
                        pago ? 'Salió a pagar${'${x['medio']}'.isEmpty ? '' : ' con ${x['medio']}'} y falta el comprobante' : 'Empezó a pagar y no terminó',
                        if ('${x['detalle']}'.isNotEmpty) 'Era para: ${x['detalle']}',
                        if (desde != null) 'El ${Fechas.corta(desde)} a las ${Fechas.hora(desde)}',
                      ].join('\n'),
                    ),
                    onTap: () => PersonaScreen.abrir(context, EquipoRepo.de(repo.sesion), '${x['nombre']}'),
                    // Se puede quitar, como los avisos del equipo (Victor, 2026-11-28).
                    trailing: IconButton(
                      tooltip: 'Quitar',
                      icon: Icon(Symbols.close_rounded, size: 20, color: context.pivot.textoSecundario),
                      onPressed: () => repo.descartarSinTerminar(x),
                    ),
                  ),
                ),
              );
            }
          }
          final arriba = <Widget>[
            // Invitaciones a torneos de otras ligas (parte 4, 2026-11-28; solo roller derby).
            if (Deporte.esDerby && repo.sesion.adminToken != null) TarjetaInvitacionesTorneo(sesion: repo.sesion),
            ...pagos,
            ...delEquipo,
            if (!repo.sesion.esCoach) TarjetasPorEvaluar(sesion: repo.sesion),
          ];
          if (_vigentes.isNotEmpty) {
            hijos.add(_Encabezado(titulo: 'Excepciones vigentes', icono: Symbols.event_repeat_rounded, cantidad: _vigentes.length));
            hijos.add(
              SizedBox(
                height: 150,
                // Se desvanece en los bordes y llega al borde de la pantalla (Victor, 2026-12-09).
                child: BordesDifuminados(
                  sangria: 16,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _vigentes.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (_, i) =>
                        _TarjetaExcepcion(e: _vigentes[i], alCancelar: () => _cancelarExcepcion(_vigentes[i]), alEditar: () => _editarExcepcion(_vigentes[i])),
                  ),
                ),
              ),
            );
          }
          return Sincroniza(
            onRefresh: _recargar,
            child: AnimatedSwitcher(
              duration: Movimiento.medio,
              child: vacia
                  ? ListView(
                      key: const ValueKey('vacia'),
                      padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
                      children: [
                        // La tarjeta y lo de Novedades va arriba de todo, antes
                        // de «Del equipo» (Victor, 2026-12-11).
                        if (widget.encabezado != null) widget.encabezado!,
                        ...arriba,
                        // En Novedades, sin notificaciones no se muestra nada de más (Victor, 2026-11-20).
                        if (widget.encabezado == null) ...[
                          const SizedBox(height: 120),
                          Icon(Symbols.inbox_rounded, size: 56, color: p.textoSecundario),
                          const SizedBox(height: 12),
                          Text(
                            'No hay nada pendiente',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: p.texto),
                          ),
                        ],
                        if (hijos.isNotEmpty) const SizedBox(height: 24),
                        ...hijos,
                      ],
                    )
                  : ListView(
                      key: const ValueKey('lista'),
                      padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
                      children: [
                        // Igual que en la lista vacía: primero Novedades
                        // (Victor, 2026-12-11).
                        if (widget.encabezado != null) widget.encabezado!,
                        ...arriba,
                        ...hijos,
                      ],
                    ),
            ),
          );
        },
      ),
    );
  }
}

class _Encabezado extends StatelessWidget {
  const _Encabezado({required this.titulo, required this.icono, required this.cantidad});
  final String titulo;
  final IconData icono;
  final int cantidad;

  @override
  Widget build(BuildContext context) => EncabezadoSeccion(titulo: titulo, icono: icono, cantidad: cantidad);
}

/// "Se aplicarán automáticamente el 1 de diciembre · faltan 3 días".
class _CuentaCorte extends StatelessWidget {
  const _CuentaCorte({required this.corte});
  final DateTime? corte;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final c = corte;
    if (c == null) return const SizedBox.shrink();
    final dias = Fechas.diasEntre(Fechas.hoy(), c);
    final falta = dias <= 0 ? 'hoy' : (dias == 1 ? 'mañana' : 'en $dias días');
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
      child: Text(
        'Lo que no revises se aplicará automáticamente el ${Fechas.corta(c)} ($falta).',
        style: TextStyle(fontSize: 13, color: dias <= 1 ? p.marcaTexto : p.textoSecundario, fontWeight: dias <= 1 ? FontWeight.w700 : null),
      ),
    );
  }
}

/// Qué pide cada tarjeta, en una o dos líneas.
(String, String?) describirPedido(Pedido x) {
  final m = x.m;
  final f = x.fechaEvento;
  final cuando = f == null ? '' : Fechas.corta(f);
  String v(String k) => '${m[k] ?? ''}'.trim();
  String plata(Object? v) => '${Moneda.s}${((v as num?) ?? 0).toStringAsFixed(2)}';
  switch (x.tipo) {
    case TipoPedido.reserva:
      final equipo = [
        if (v('talla').isNotEmpty && v('talla') != 'No') 'Patines ${v('talla')}',
        if (v('protecciones').isNotEmpty && v('protecciones') != 'No')
          v('protecciones') == 'Sí' ? 'todas las protecciones' : 'protecciones: ${v('protecciones').toLowerCase()}',
      ].join(' · ');
      // Qué reservó y cuándo, y dónde dice que pagó (Victor, 2026-11-13).
      final ev = x.evento;
      final que = m['tipo'] == 'mensual'
          ? 'Mensualidad ${m['mesTexto'] ?? ''}'.trim()
          : m['tipo'] == 'plan'
          ? 'Plan ${m['mesTexto'] ?? ''}'.trim()
          : m['tipo'] == 'curso'
          ? 'Curso ${m['mesTexto'] ?? ''}'.trim()
          : [
              '${ev?['tipo'] ?? ''}'.isEmpty ? 'Clase' : '${ev!['tipo']}',
              if (f != null) 'del ${Fechas.corta(f)}',
              if ('${ev?['hora'] ?? ''}'.isNotEmpty) 'a las ${ev!['hora']}',
              if ('${ev?['lugar'] ?? ''}'.isNotEmpty) '· ${ev!['lugar']}',
            ].join(' ');
      final n = nombreMedio(m);
      final medio = n.isNotEmpty ? 'Pagó con $n' : (m['usoCupon'] == true || (m['monto'] as num? ?? 0) == 0 ? '' : 'No dijo dónde pagó');
      final saldo = (m['saldoAplicado'] as num? ?? 0).toDouble();
      final detalles = [
        if (medio.isNotEmpty) medio,
        if (saldo > 0) 'Usó ${plata(saldo)} de su saldo a favor (ya descontado)',
        if (saldo < 0) 'Incluye ${plata(-saldo)} que debía al equipo',
        // Tenía saldo a favor y no lo usó (Victor, 2026-12-06): revisar antes de aprobar.
        if ((m['saldoSinUsar'] as num? ?? 0) > 0)
          'Atención: tiene ${plata(m['saldoSinUsar'] as num)} a favor que no usó. Revisa que no esté pagando dos veces antes de aprobar.',
        if (equipo.isNotEmpty) 'Equipamiento del equipo: $equipo',
      ];
      return ('$que · ${m['usoCupon'] == true ? 'con cupón' : plata(m['monto'])}', detalles.isEmpty ? null : detalles.join('\n'));
    case TipoPedido.rectificacion:
      return ('Pide corregir su asistencia del $cuando', 'Debería decir: ${m['estadoSolicitado'] ?? ''}');
    case TipoPedido.excepcion:
      final mes = DateTime.tryParse('${m['mesAplicacion'] ?? ''}-01');
      final d = m['datos'];
      final datos = d is Map ? d : const {};
      if (m['tipo'] == 'ausencias') {
        return (
          'Media cuota por ausencias justificadas${mes == null ? '' : ' · ${Fechas.mesNombre(mes)}'}',
          '${datos['motivo'] ?? ''}'.trim().isEmpty ? null : 'Motivo: ${datos['motivo']}',
        );
      }
      final partes = [
        if ('${datos['nivelIngreso'] ?? ''}'.isNotEmpty) 'Ingresos: ${datos['nivelIngreso']}',
        if ('${datos['situacionEconomica'] ?? ''}'.trim().isNotEmpty) '${datos['situacionEconomica']}'.trim(),
        if ('${datos['compromiso'] ?? ''}'.isNotEmpty) 'Compromiso: ${datos['compromiso']}',
      ];
      return ('Subvención por dificultad económica${mes == null ? '' : ' · ${Fechas.mesNombre(mes)}'}', partes.isEmpty ? null : partes.join('\n'));
    case TipoPedido.prestamo:
      final que = v('detalle').isEmpty ? 'equipamiento del equipo' : v('detalle');
      if (m['tipo'] == 'uso') {
        return ('Pide usar $que', v('motivo').isEmpty ? 'Al aprobarlo eliges por cuánto tiempo y cómo lo usa.' : 'Motivo: ${v('motivo')}');
      }
      return (
        'Avisa que se llevó $que${m['permanente'] == true ? ' (permanente)' : ''}',
        v('motivo').isEmpty ? 'Al aprobarlo, se ve en Inventario.' : 'Motivo: ${v('motivo')}',
      );
    case TipoPedido.lesion:
      // Pedidos de estado (Victor, 2026-11-16): Lesionadx, Enfermedad,
      // Situación personal u Otro. El motivo solo lo ven los Pivots.
      final e = m['estado'] == null ? 'Lesionadx' : v('estado');
      return ('Pidió pasar a $e', 'Al aprobarlo cambia su estado. Si viene a entrenar, vuelve a Activx.');
    case TipoPedido.equipo:
      return (
        m['sube'] == true ? 'Sube de ${v('de')} a ${v('a')}' : 'Baja de ${v('de')} a ${v('a')}',
        'Aprobar lo aplica ahora. "Dejar como está" lo mantiene este mes.',
      );
    case TipoPedido.revisionEquipo:
      return (
        'Pide revisar su cambio de ${v('de')} a ${v('a')}',
        v('mensaje').isEmpty ? 'Mantener deja el cambio. Devolver lo regresa y queda fijo hasta el próximo corte.' : 'Mensaje: ${v('mensaje')}',
      );
    case TipoPedido.coach:
      return (
        'Pidió sumarse al equipo técnico',
        v('mensaje').isEmpty
            ? 'Al aprobarlo eliges qué equipos lleva y le aparecen las herramientas del equipo técnico en Progreso.'
            : 'Mensaje: ${v('mensaje')}',
      );
    case TipoPedido.social:
      final ev = x.evento;
      final piezas = [for (final x in (m['piezas'] as List? ?? const [])) '$x'];
      return (
        '${v('titulo')}${f == null ? '' : ' · $cuando'}${'${ev?['hora'] ?? ''}'.isEmpty ? '' : ' · ${ev!['hora']}'}',
        [
          if ('${ev?['lugar'] ?? ''}'.isNotEmpty) 'Lugar: ${ev!['lugar']}',
          'Invita a: ${v('para')}',
          if (piezas.isNotEmpty) 'Piezas: ${piezas.join(', ')}',
          if (v('sorpresa').isNotEmpty) '${v('sorpresa')}: no le cuentes.',
          'Al aprobarlo se publica en el calendario de quienes están invitadxs.',
        ].join('\n'),
      );
    case TipoPedido.tarea:
      final t = x.tarea;
      return (
        t == null ? 'Envió una tarea para revisión' : '${t['titulo']}',
        t == null ? null : '${t['puntos']} puntos · ${t['area'] ?? ''}'.replaceAll(RegExp(r' · $'), ''),
      );
  }
}

class _TarjetaPedido extends StatelessWidget {
  const _TarjetaPedido({required this.pedido, required this.alResolver, this.alAbrirFicha, this.alPedirComprobante, this.alDeuda});
  final Pedido pedido;
  final VoidCallback? alPedirComprobante;
  final VoidCallback? alDeuda;

  /// Clase con monto cuya fecha ya pasó: se puede pasar a deuda.
  bool get _puedeDeuda {
    if (pedido.tipo != TipoPedido.reserva || pedido.m['tipo'] == 'mensual' || ((pedido.m['monto'] as num?) ?? 0) <= 0) return false;
    final f = DateTime.tryParse('${(pedido.m['evento'] as Map?)?['fecha'] ?? ''}');
    return f != null && f.isBefore(Fechas.hoy());
  }

  final void Function(bool aprobar)? alResolver;
  final VoidCallback? alAbrirFicha;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final (linea, detalle) = describirPedido(pedido);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _Entrar(
        child: Material(
          color: p.tarjeta,
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Tocar el avatar o el nombre abre su ficha (contacto y datos).
                    InkWell(
                      customBorder: const CircleBorder(),
                      onTap: alAbrirFicha,
                      child: AvatarPersona(nombre: pedido.nombreMostrar, foto: pedido.foto, tamano: 40),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          GestureDetector(
                            onTap: alAbrirFicha,
                            child: Text(
                              pedido.nombreMostrar,
                              style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(linea, style: TextStyle(fontSize: 14, color: p.texto)),
                          if (detalle != null) ...[const SizedBox(height: 4), Text(detalle, style: TextStyle(fontSize: 13, color: p.textoSecundario))],
                        ],
                      ),
                    ),
                  ],
                ),
                if (pedido.tipo == TipoPedido.reserva) _Comprobante(pedido: pedido),
                const SizedBox(height: 8),
                LayoutBuilder(
                  builder: (context, c) {
                    final pedir = _faltaComprobante(pedido)
                        ? TextButton.icon(
                            onPressed: alPedirComprobante,
                            icon: const Icon(Symbols.receipt_long_rounded, size: 18),
                            label: Text(_esperando(pedido) == null ? 'Pedir comprobante (24 h)' : 'Recordar comprobante'),
                          )
                        : null;
                    final decision = _decision();
                    // En un teléfono angosto no entran los tres: "Pedir comprobante" arriba a la izquierda y la decisión abajo a la derecha.
                    if (pedir != null && c.maxWidth < 360) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            children: [
                              pedir,
                              if (_puedeDeuda) TextButton(onPressed: alResolver == null ? null : alDeuda, child: const Text('Pasar a deuda')),
                            ],
                          ),
                          Row(mainAxisAlignment: MainAxisAlignment.end, children: decision),
                        ],
                      );
                    }
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (pedir != null) ...[pedir, const Spacer()],
                        if (_puedeDeuda) ...[TextButton(onPressed: alResolver == null ? null : alDeuda, child: const Text('Pasar a deuda')), const Spacer()],
                        ...decision,
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _decision() => [
    TextButton(
      onPressed: alResolver == null ? null : () => alResolver!(false),
      child: Text(switch (pedido.tipo) {
        TipoPedido.equipo => 'Dejar como está',
        TipoPedido.revisionEquipo => 'Devolver a ${pedido.m['de'] ?? 'su equipo'}',
        TipoPedido.social => 'Pedir cambios',
        _ => 'Rechazar',
      }),
    ),
    const SizedBox(width: 8),
    FilledButton(
      onPressed: alResolver == null ? null : () => alResolver!(true),
      child: Text(pedido.tipo == TipoPedido.revisionEquipo ? 'Mantener' : 'Aprobar'),
    ),
  ];
}

/// Entrada suave de cada tarjeta.
class _Entrar extends StatelessWidget {
  const _Entrar({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: Movimiento.medio,
    curve: Movimiento.curva,
    builder: (context, v, hijo) => Opacity(
      opacity: v,
      child: Transform.translate(offset: Offset(0, 8 * (1 - v)), child: hijo),
    ),
    child: child,
  );
}

/// Duración (y efecto) de una excepción al aprobarla.
Future<Map<String, Object?>?> elegirDuracionExcepcion(BuildContext context, Pedido p, {bool editar = false}) {
  final desde = DateTime.tryParse('${p.m['mesAplicacion'] ?? ''}-01') ?? DateTime(Fechas.hoy().year, Fechas.hoy().month);
  final meses = [for (var i = 1; i <= 12; i++) DateTime(desde.year, desde.month + i)];
  var duracion = 'mes';
  var hasta = meses[1];
  var efecto = 'media';
  final economica = p.m['tipo'] != 'ausencias';
  String clave(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';
  return abrirHoja<Map<String, Object?>>(
    context,
    builder: (hoja) => StatefulBuilder(
      builder: (hoja, refrescar) {
        final pal = hoja.pivot;
        Text titulo(String t) => Text(
          t,
          style: TextStyle(fontWeight: FontWeight.w700, color: pal.texto),
        );
        final resumen = duracion == 'mes'
            ? 'Solo ${Fechas.mes(desde)}.'
            : duracion == 'hasta'
            ? 'De ${Fechas.mes(desde)} a ${Fechas.mes(hasta)} de ${hasta.year}.'
            : 'Desde ${Fechas.mes(desde)}, hasta que la canceles.';
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  editar ? 'Excepción de ${p.nombreMostrar}' : 'Aprobar excepción de ${p.nombreMostrar}',
                  style: Theme.of(hoja).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 16),
                if (economica) ...[
                  titulo('Cuánto paga'),
                  const SizedBox(height: 8),
                  GrupoConectado<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 'media', label: Text('Media cuota')),
                      ButtonSegment(value: 'exenta', label: Text('No paga')),
                    ],
                    selected: {efecto},
                    onSelectionChanged: (s) => refrescar(() => efecto = s.first),
                  ),
                  const SizedBox(height: 16),
                ],
                titulo('Cuánto dura'),
                const SizedBox(height: 8),
                GrupoConectado<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'mes', label: Text('Este mes')),
                    ButtonSegment(value: 'hasta', label: Text('Hasta…')),
                    ButtonSegment(value: 'indefinida', label: Text('Indefinida')),
                  ],
                  selected: {duracion},
                  onSelectionChanged: (s) => refrescar(() => duracion = s.first),
                ),
                AnimatedSize(
                  duration: Movimiento.medio,
                  curve: Movimiento.curva,
                  child: duracion != 'hasta'
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: SizedBox(
                            height: 40,
                            // Se desvanece en los bordes en vez de cortarse (Victor, 2026-12-09).
                            // Sin sangria: el AnimatedSize de arriba recorta en su borde.
                            child: BordesDifuminados(
                              child: ListView(
                                scrollDirection: Axis.horizontal,
                                children: [
                                  for (final m in meses)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: ChoiceChip(
                                        showCheckmark: false,
                                        label: Text(m.year == desde.year ? Fechas.mesNombre(m) : Fechas.mesAnio(m)),
                                        selected: m == hasta,
                                        onSelected: (_) => refrescar(() => hasta = m),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                ),
                const SizedBox(height: 12),
                Text(
                  '$resumen Puedes cancelarla cuando quieras desde Excepciones vigentes; si la cancelas, dura hasta el fin del mes en curso.',
                  style: TextStyle(fontSize: 13, color: pal.textoSecundario),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () =>
                      Navigator.of(hoja).pop({'duracion': duracion, if (duracion == 'hasta') 'hasta': clave(hasta), if (economica) 'efecto': efecto}),
                  child: Text(editar ? 'Guardar cambios' : 'Aprobar'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Excepción vigente como tarjeta del carrusel (Victor, 2026-11-13: dentro
/// de la Bandeja, deslizable de lado para no ocupar espacio vertical).
class _TarjetaExcepcion extends StatelessWidget {
  const _TarjetaExcepcion({required this.e, required this.alCancelar, required this.alEditar});
  final ExcepcionVigente e;
  final VoidCallback alCancelar;
  final VoidCallback alEditar;

  static String mes(String clave) {
    final d = DateTime.tryParse('$clave-01');
    return d == null ? clave : (d.year == Fechas.hoy().year ? Fechas.mes(d) : '${Fechas.mes(d)} de ${d.year}');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return SizedBox(
      width: 270,
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AvatarPersona(nombre: e.nombreMostrar, foto: e.foto, tamano: 34),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      e.nombreMostrar,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${e.exenta ? 'No paga' : 'Media cuota'} · ${e.tipo == 'ausencias' ? 'ausencias' : 'dificultad económica'}',
                style: TextStyle(fontSize: 13.5, color: p.texto),
              ),
              Text(
                e.hasta == null ? 'Desde ${mes(e.desde)}, indefinida' : 'De ${mes(e.desde)} a ${mes(e.hasta!)}${e.cancelada ? ' (cancelada)' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: p.textoSecundario),
              ),
              const Spacer(),
              Align(
                alignment: Alignment.centerRight,
                child: e.cancelada
                    ? const SizedBox(height: 40)
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton(onPressed: alEditar, child: const Text('Editar')),
                          TextButton(onPressed: alCancelar, child: const Text('Cancelar')),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Un pedido propio y cómo quedó.
/// Comprobante de una reserva en la Bandeja de Pivots (Victor, 2026-11-14):
/// la captura (enlace firmado, solo en memoria) o "Pedir comprobante".
/// "Pedir comprobante" va en la fila de Rechazar/Aprobar (QA 2026-11-18).
bool _faltaComprobante(Pedido pedido) => pedido.tipo == TipoPedido.reserva && '${pedido.m['comprobante'] ?? ''}'.isEmpty && pedido.m['sinComprobante'] == true;

/// "Esperando comprobante" (Victor, 2026-11-19): hasta cuándo tiene para
/// adjuntarlo; después la solicitud se descarta sola. null = sin plazo.
DateTime? _esperando(Pedido pedido) => DateTime.tryParse('${pedido.m['comprobanteLimite'] ?? ''}')?.toLocal();

String _textoPlazo(DateTime fin) {
  final hoy = DateTime.now();
  final mismoDia = fin.year == hoy.year && fin.month == hoy.month && fin.day == hoy.day;
  return 'se descarta ${mismoDia ? 'hoy' : 'el ${Fechas.corta(fin)}'} a las ${Fechas.hora(fin)} si no llega';
}

class _Comprobante extends StatelessWidget {
  const _Comprobante({required this.pedido});
  final Pedido pedido;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final url = '${pedido.m['comprobante'] ?? ''}';
    if (url.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 10, left: 52),
        child: Align(
          alignment: Alignment.centerLeft,
          child: InkWell(
            borderRadius: BorderRadius.circular(PivotRadios.contador),
            onTap: () => Navigator.of(context).push(
              PageRouteBuilder(
                opaque: false,
                barrierColor: p.texto.withValues(alpha: 0.85),
                transitionDuration: Movimiento.corto,
                pageBuilder: (_, _, _) => GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: SafeArea(
                    child: InteractiveViewer(
                      child: Center(child: Image.network(url, fit: BoxFit.contain)),
                    ),
                  ),
                ),
                transitionsBuilder: (_, a, _, c) => FadeTransition(opacity: a, child: c),
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(PivotRadios.contador),
              child: Stack(
                children: [
                  Image.network(
                    url,
                    height: 120,
                    width: 90,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => SizedBox(height: 120, width: 90, child: Icon(Symbols.broken_image_rounded, color: p.textoSecundario)),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: ColoredBox(
                      color: p.texto.withValues(alpha: 0.6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Text(
                          'Comprobante',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11, color: p.fondo),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (!_faltaComprobante(pedido)) return const SizedBox.shrink();
    final avisos = (pedido.m['comprobanteAvisos'] as num?)?.toInt() ?? 0;
    final fin = _esperando(pedido);
    return Padding(
      padding: const EdgeInsets.only(top: 8, left: 52),
      child: Row(
        children: [
          Icon(Symbols.receipt_long_rounded, size: 18, color: p.marcaTexto),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              fin != null
                  ? 'Esperando comprobante · ${_textoPlazo(fin)}'
                  : avisos == 0
                  ? 'Sin comprobante todavía'
                  : 'Sin comprobante · $avisos ${avisos == 1 ? 'aviso enviado' : 'avisos enviados'}',
              style: TextStyle(fontSize: 13, color: p.marcaTexto),
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaMiPedido extends StatelessWidget {
  const _TarjetaMiPedido({required this.x, required this.alCancelar, this.alSubir, this.alEditar});
  final MiPedido x;
  final VoidCallback alCancelar;
  final VoidCallback? alEditar;
  final VoidCallback? alSubir;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final (icono, texto) = switch (x.estado) {
      'aprobada' => (Symbols.check_circle_rounded, 'Aprobado'),
      'rechazada' => (Symbols.cancel_rounded, 'No aprobado'),
      'vencida' => (Symbols.history_rounded, 'Venció'),
      'cancelada' => (Symbols.block_rounded, 'Cancelado'),
      _ when x.m['comprobanteLimite'] != null => (Symbols.receipt_long_rounded, 'Esperando comprobante'),
      _ => (Symbols.hourglass_top_rounded, 'Pendiente'),
    };
    final cancelable = x.estado == 'pendiente' && const {'reserva', 'rectificacion', 'excepcion', 'prestamo', 'lesion'}.contains(x.tipo);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _Entrar(
        child: Material(
          color: p.tarjeta,
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        x.titulo,
                        style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                      ),
                      if (x.detalle.isNotEmpty) ...[const SizedBox(height: 2), Text(x.detalle, style: TextStyle(fontSize: 13, color: p.textoSecundario))],
                      if (x.fecha != null) ...[
                        const SizedBox(height: 2),
                        Text(Fechas.corta(x.fecha!.toLocal()), style: TextStyle(fontSize: 12, color: p.textoSecundario)),
                      ],
                      if (alSubir != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: FilledButton.tonalIcon(
                            onPressed: alSubir,
                            icon: const Icon(Symbols.add_photo_alternate_rounded, size: 18),
                            label: const Text('Subir comprobante'),
                          ),
                        ),
                      if (cancelable)
                        Wrap(
                          spacing: 12,
                          children: [
                            if (alEditar != null)
                              TextButton.icon(
                                style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                                onPressed: alEditar,
                                icon: const Icon(Symbols.edit_rounded, size: 18),
                                label: Text(x.m['editable'] == 'clase' ? 'Cambiar clase' : 'Editar motivo'),
                              ),
                            TextButton.icon(
                              style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                              onPressed: alCancelar,
                              icon: const Icon(Symbols.close_rounded, size: 18),
                              label: const Text('Cancelar solicitud'),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Etiqueta(texto: texto, icono: icono),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ajuste recomendado: toca y abre la pantalla para completarlo.
class _TarjetaNovedad extends StatelessWidget {
  const _TarjetaNovedad({required this.n, this.alTocar, this.alDescartar});
  final Map<String, dynamic> n;
  final VoidCallback? alTocar;
  final VoidCallback? alDescartar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final icono = switch (n['tipo']) {
      'cumple' => Symbols.cake_rounded,
      'comunicado' => Symbols.campaign_rounded,
      _ => '${n['titulo']}'.contains('no asistirá') ? Symbols.event_busy_rounded : Symbols.event_available_rounded,
    };
    // Ícono en degradado como en Tareas (Victor, 2026-11-22).
    final (degradado, sobre) = PivotPaleta.seccion(switch (n['tipo']) {
      'cumple' => 'pronombres',
      'comunicado' => 'notificaciones',
      _ => 'reservas',
    }, Theme.of(context).brightness);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(gradient: degradado, borderRadius: BorderRadius.circular(PivotRadios.chip + 2)),
            child: Icon(icono, size: 20, color: sobre),
          ),
          title: Text('${n['titulo']}', style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: '${n['detalle'] ?? ''}'.isEmpty ? null : Text('${n['detalle']}', maxLines: 3, overflow: TextOverflow.ellipsis),
          trailing: alDescartar == null
              ? null
              : IconButton(
                  tooltip: 'Descartar aviso',
                  icon: Icon(Symbols.close_rounded, size: 20, color: p.textoSecundario),
                  onPressed: alDescartar,
                ),
          onTap: alTocar,
        ),
      ),
    );
  }
}

/// Tema de una recomendación según su clave (Victor, 2026-12-17): una pill
/// chica que dice de qué trata la tarjeta. Las claves nuevas que lleguen del
/// servidor quedan en «Pivot».
String _temaRecomendacion(String clave) => switch (clave) {
  'foto' || 'contacto' || 'identidad' => 'Tu perfil',
  'equipamiento' => 'Equipamiento',
  'notificaciones' => 'Notificaciones',
  'suscripcion_sin_terminar' => 'Pagos',
  'curso_borrador' => 'Cursos',
  'cierre_anual' => 'Finanzas',
  _ => 'Pivot',
};

class _TarjetaRecomendacion extends StatelessWidget {
  const _TarjetaRecomendacion({required this.r, required this.alTocar, this.alOcultar});
  final Recomendacion r;
  final VoidCallback alTocar;
  final VoidCallback? alOcultar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: PivotExpresivo.informativa(p),
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        child: InkWell(
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
          onTap: alTocar,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Etiqueta(texto: _temaRecomendacion(r.clave), apagada: true),
                      const SizedBox(height: 6),
                      Text(
                        r.titulo,
                        style: TextStyle(fontWeight: FontWeight.w700, color: p.sobreSuave),
                      ),
                      const SizedBox(height: 2),
                      Text(r.texto, style: TextStyle(fontSize: 13, color: p.sobreSuave)),
                    ],
                  ),
                ),
                if (alOcultar != null)
                  IconButton(
                    tooltip: 'Ocultar recomendación',
                    icon: Icon(Symbols.close_rounded, size: 20, color: p.sobreSuave),
                    onPressed: alOcultar,
                  ),
                Icon(Symbols.chevron_right_rounded, color: p.sobreSuave),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Nombre del medio con que dice que pagó (el guardado en la reserva; los
/// pagos anteriores a los medios editables tienen solo la clave).
String nombreMedio(Map<String, dynamic> m) {
  final n = '${m['medioNombre'] ?? ''}'.trim();
  if (n.isNotEmpty) return n;
  return switch ('${m['medio'] ?? ''}') {
    'deuna' => 'billetera virtual',
    'transferencia' => 'transferencia bancaria',
    'efectivo' => 'efectivo',
    '' => '',
    final otro => otro,
  };
}

/// Subsección para rechazar un pedido con motivo y mensaje.
/// Reemplaza el bottom sheet con campos de texto para evitar cierres accidentales al escribir.
class MotivoRechazoScreen extends StatefulWidget {
  const MotivoRechazoScreen({super.key, required this.p, required this.motivos, required this.alGuardar});
  final Pedido p;
  final Map<String, String> motivos;
  final void Function(Map<String, Object?> resultado) alGuardar;

  @override
  State<MotivoRechazoScreen> createState() => _MotivoRechazoScreenState();
}

class _MotivoRechazoScreenState extends State<MotivoRechazoScreen> {
  String? motivo;
  late final razon = TextEditingController();
  late final mensaje = TextEditingController();

  @override
  void dispose() {
    razon.dispose();
    mensaje.dispose();
    super.dispose();
  }

  bool get otro => motivo == 'otro';

  void _rechazar() {
    if (motivo == null) return;
    if (otro && razon.text.trim().isEmpty) return;
    final r = razon.text.trim();
    widget.alGuardar({
      'motivo': otro ? r : motivo!,
      'mensaje': otro ? (mensaje.text.trim().isEmpty ? 'Motivo: $r' : mensaje.text.trim()) : widget.motivos[motivo!],
    });
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pivot;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: const Text('¿Por qué se rechaza?', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${widget.p.nombreMostrar} recibe el aviso al momento y la reserva se cancela.', style: TextStyle(color: pal.textoSecundario)),
              const SizedBox(height: 8),
              for (final e in [...widget.motivos.keys, 'otro'])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    motivo == e ? Symbols.radio_button_checked_rounded : Symbols.radio_button_unchecked_rounded,
                    color: motivo == e ? pal.marcaTexto : pal.textoSecundario,
                  ),
                  title: Text(e == 'otro' ? 'Otro motivo' : e),
                  subtitle: e == 'otro' || motivo != e ? null : Text(widget.motivos[e]!),
                  onTap: () => setState(() => motivo = e),
                ),
              if (otro) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: razon,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Motivo'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: mensaje,
                  minLines: 2,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Mensaje para la persona'),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(onPressed: _rechazar, child: const Text('Rechazar y avisar')),
            ],
          ),
        ),
      ),
    );
  }
}
