import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../ajustes/herramientas_liga.dart' show FuncionesLiga, TarjetaFuncionActiva;

import '../core/banner_ayuda.dart';

import '../core/sincroniza.dart';

import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/config_liga.dart';
import '../core/fechas.dart';
import '../core/tema.dart';
import '../ajustes/ajustes_screen.dart' show textoEquipamiento;
import '../ajustes/componentes.dart' show GrupoAjustes, SubAjustes;
import '../ajustes/datos_screens.dart' show EquipamientoScreen;
import '../eventos/widgets_comunes.dart';
import '../sesion/sesion.dart';
import '../eventos/eventos_repo.dart';
import 'cosas_para_llevar.dart';
import 'equipo_repo.dart';
import 'inventario_asistentes.dart';
import 'inventario_modelos.dart';
import '../core/vidrio.dart';
import '../core/esqueleto.dart';
import '../pivots/categorias_screen.dart' show elegirYSubirLogo;
import '../core/movimiento.dart';
import '../core/encabezado_seccion.dart' show EncabezadoSeccion, IconoRecuadro, TarjetaCrear;
import '../core/hoja_vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/dialogo.dart';
import '../core/espacio_barra.dart';
import '../core/toast.dart';

/// El equipamiento no se cobra aparte si la liga cobra (Victor, 2026-12-17):
/// si cobra por clase se mantiene el texto de siempre; si cobra solo por mes,
/// se habla de la cuota; si no cobra, no se menciona el pago.
String? _textoPagoEquipamiento(ConfigLiga c, Iterable<String> equipos) {
  final nombres = <String>{...equipos, for (final e in ((c.reglas['cobroEquipos'] as Map?) ?? const {}).entries) '${e.key}'};
  var porClase = false, porMes = false;
  for (final e in nombres) {
    final x = c.cobroEquipo(e);
    final modo = '${x['modo']}';
    if (modo == 'sin_cobro') continue;
    final precioClase = (x['precioClase'] as num?) ?? c.precioPorClase ?? 0;
    final precioMes = (x['precioMensual'] as num?) ?? c.precioMensual ?? 0;
    final cobraClase = const {'clase', 'elige', 'segun_equipamiento'}.contains(modo) && precioClase > 0;
    final cobraMes = const {'mes', 'elige', 'segun_equipamiento'}.contains(modo) && precioMes > 0;
    if (cobraClase) porClase = true;
    if (cobraMes) porMes = true;
  }
  if (nombres.isEmpty) {
    // Sin equipos cargados, mandan los precios base de la liga.
    porClase = (c.precioPorClase ?? 0) > 0;
    porMes = (c.precioMensual ?? 0) > 0;
  }
  if (porClase) return 'El pago de la clase ya incluye el equipamiento: no se cobra aparte.';
  if (porMes) return 'La cuota mensual ya incluye el equipamiento: no se cobra aparte.';
  return null;
}

/// Inventario del equipo (Victor, 2026-11-13): listas personalizables
/// (con tallas, sets de piezas, unidades o insumos), quién tiene qué
/// (temporal con recordatorio cada 7 días o permanente) y pedidos para usar
/// equipamiento. Pivots crean listas y registran; todos ven y avisan.
class InventarioScreen extends StatefulWidget {
  const InventarioScreen({super.key, required this.sesion, this.embebida = false, this.pedirAlAbrir = false});
  final Sesion sesion;

  /// Desde la tarjeta de Liga: abre directo «Pedir equipamiento».
  final bool pedirAlAbrir;

  /// Dentro de la pestaña Inventario de Liga: sin barra propia.
  final bool embebida;

  /// Si esta persona debe ver la sección Inventario (Victor, 2026-12-15):
  /// para Pivots siempre; para el resto, si tiene un préstamo activo propio o
  /// si su equipo presta equipamiento. Si no se pudo cargar, se deja visible.
  static Future<bool> visiblePara(Sesion sesion, {bool forzar = false}) async {
    // Apagado por la liga: nadie lo ve (Victor, 18-12-2026).
    if (!FuncionesLiga.inventario(sesion)) return false;
    if (sesion.esAdmin && sesion.adminToken != null) return true;
    final repo = await LoQueTienesDeLaLiga.cargar(sesion, forzar: forzar);
    return repo?.visible ?? true;
  }

  @override
  State<InventarioScreen> createState() => _InventarioScreenState();
}

class _InventarioScreenState extends State<InventarioScreen> {
  late final InventarioRepo repo = InventarioRepo(widget.sesion);
  bool _pedidoHecho = false;
  bool _cargado = false;
  String? _error;
  bool _guardando = false;
  List<Map<String, dynamic>> _reservas = const [];

  bool get _pivot => repo.esPivot;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      await repo.cargar();
      final res = _pivot
          ? await widget.sesion.api.getLista('adminGetQueLlevar', {'adminToken': widget.sesion.adminToken}).catchError((_) => <dynamic>[])
          : const <dynamic>[];
      if (!mounted) return;
      setState(() {
        _cargado = true;
        _error = null;
        _reservas = res.whereType<Map<String, dynamic>>().toList();
      });
      if (widget.pedirAlAbrir && !_pedidoHecho) {
        _pedidoHecho = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _prestamo(ModoPrestamo.uso);
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.');
    }
  }

  Future<void> _hacer(Future<void> Function() f, {String? ok}) async {
    setState(() => _guardando = true);
    final m = Avisos(context);
    try {
      await f();
      await _cargar();
      if (ok != null) m.mostrar(ok);
    } catch (e) {
      m.mostrar(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.', error: true);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _abrir(Widget pantalla, String ok) async {
    final r = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => pantalla));
    if (r == true && mounted) {
      await _cargar();
      if (mounted) Avisos(context).mostrar(ok);
    }
  }

  void _prestamo(ModoPrestamo modo) => _abrir(PrestamoAsistente(repo: repo, equipo: EquipoRepo.de(widget.sesion), modo: modo), switch (modo) {
    ModoPrestamo.registrar => 'Registrado',
    ModoPrestamo.salida => 'Aviso enviado. Un Pivot lo aprobará.',
    ModoPrestamo.uso => 'Pedido enviado. Un Pivot decidirá por cuánto tiempo.',
  });

  /// Atajos de la portada: lo que antes estaba en el "+".
  /// Qué es Inventario y cómo pedir equipamiento según la regla del equipo
  /// de la persona; para Pivots, cómo se gestiona.
  Widget _ayuda() {
    final equipo = '${widget.sesion.datos['categoria'] ?? ''}'.trim();
    if (_pivot) {
      return const BannerAyuda(
        clave: 'inventario_pivot',
        titulo: 'Cómo funciona Inventario',
        texto: 'Aquí está todo lo que es de la liga: equipamiento para prestar, botiquín e insumos, cada uno en su lista.',
        pasos: [
          (
            Symbols.rule_rounded,
            'En "Reglas" decides, por equipo, si el equipamiento se presta, solo en casos excepcionales o no se presta. Sin reglas, se presta solo en casos excepcionales.',
          ),
          (Symbols.notifications_active_rounded, 'Los pedidos excepcionales te llegan para aprobar o rechazar; los préstamos activos aparecen abajo.'),
          (Symbols.assignment_ind_rounded, 'Con "Retenido" registras que alguien se llevó algo. La app le pregunta cada cierto tiempo si ya lo devolvió.'),
          (Symbols.medical_services_rounded, 'En el botiquín, "Se usó" descuenta lo que se gastó para saber qué reponer.'),
        ],
      );
    }
    final (titulo, como) = switch (repo.reglaPrestamo) {
      'si' => ('Se presta', 'Pídelo en "Pedir equipamiento" y úsalo ese mismo día, sin esperar aprobación.'),
      'no' => ('No se presta', 'Por ahora tu equipo no puede pedir equipamiento de la liga.'),
      _ => (
        'Solo en casos excepcionales',
        'Por ejemplo, si olvidaste el casco o tus rodilleras están mojadas. Pídelo en "Pedir equipamiento" y un Pivot lo aprueba.',
      ),
    };
    final config = ConfigLiga.de(widget.sesion);
    return ListenableBuilder(
      listenable: config,
      builder: (context, _) {
        final pago = _textoPagoEquipamiento(config, [equipo]);
        return BannerAyuda(
          clave: 'inventario_persona',
          titulo: 'Cómo pedir equipamiento',
          texto: '${equipo.isEmpty ? 'En tu equipo' : 'En $equipo'}: $titulo. $como',
          pasos: [
            (Symbols.back_hand_rounded, '"Me llevé algo": avisa si te llevaste algo de la liga, así queda registrado y nadie lo busca.'),
            (Symbols.inventory_2_rounded, '"Pedir equipamiento" aparece cuando tienes equipamiento propio registrado y tu equipo presta.'),
            if (pago != null) (Symbols.payments_rounded, pago),
            (Symbols.replay_rounded, 'Si tienes algo prestado, la app te pregunta cada cierto tiempo si ya lo devolviste.'),
          ],
        );
      },
    );
  }

  Widget _atajos(BuildContext context) {
    final p = context.pivot;
    final l = <(IconData, String, VoidCallback, String?)>[
      if (_pivot) ...[
        (Symbols.assignment_ind_rounded, 'Retenido', () => _prestamo(ModoPrestamo.registrar), 'Registra si alguien tiene algo del equipo'),
        (Symbols.rule_rounded, 'Reglas', () => _abrir(ReglasPrestamoScreen(repo: repo), 'Guardado'), 'Reglas de préstamo del equipamiento de la liga'),
      ] else ...[
        (Symbols.back_hand_rounded, 'Me llevé algo', () => _prestamo(ModoPrestamo.salida), null),
        if (repo.reglaPrestamo != 'no' && tieneEquipoPropio(widget.sesion.datos))
          (Symbols.inventory_2_rounded, 'Pedir equipamiento', () => _prestamo(ModoPrestamo.uso), null),
      ],
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      // Atajos del mismo alto aunque uno tenga subtítulo más largo (QA 2026-11-18).
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < l.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: Material(
                  color: p.tarjeta,
                  borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _guardando ? null : l[i].$3,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(l[i].$1, color: p.marcaTexto),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  l[i].$2,
                                  style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                                ),
                              ),
                            ],
                          ),
                          if (l[i].$4 != null) ...[
                            const SizedBox(height: 6),
                            Text(l[i].$4!, style: TextStyle(fontSize: 12, height: 1.3, color: p.textoSecundario)),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _opcionesPrestamo(Prestamo pr) async {
    final a = await abrirHoja<String>(
      context,
      builder: (h) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('${pr.nombreMostrar} · ${pr.texto}', style: Theme.of(h).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ),
            ListTile(leading: const Icon(Symbols.assignment_return_rounded), title: const Text('Ya lo devolvió'), onTap: () => Navigator.of(h).pop('devolver')),
            ListTile(
              leading: const Icon(Symbols.edit_calendar_rounded),
              title: const Text('Cambiar plazo o entrega'),
              subtitle: const Text('Se le avisa a la persona.'),
              onTap: () => Navigator.of(h).pop('plazo'),
            ),
            if (!pr.esUso)
              ListTile(
                leading: Icon(pr.permanente ? Symbols.timelapse_rounded : Symbols.all_inclusive_rounded),
                title: Text(pr.permanente ? 'Cambiar a temporal' : 'Cambiar a permanente'),
                onTap: () => Navigator.of(h).pop('permanente'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (a == 'devolver') {
      await _hacer(() => repo.accion(pr, 'devolver'), ok: 'Marcado como devuelto');
    } else if (a == 'permanente') {
      await _hacer(() => repo.accion(pr, 'permanente', extra: {'valor': !pr.permanente}), ok: pr.permanente ? 'Ahora es temporal' : 'Ahora es permanente');
    } else if (a == 'plazo') {
      final c = await elegirPlazoPrestamo(
        context,
        titulo: 'Plazo de ${pr.nombreMostrar}',
        textoBoton: 'Guardar y avisar',
        plazo: pr.plazo,
        hasta: pr.hasta,
        recordarCada: pr.recordarCada,
        entrega: pr.entrega.isEmpty ? 'casa' : pr.entrega,
      );
      if (c != null && mounted) await _hacer(() => repo.accion(pr, 'editar', extra: c), ok: 'Guardado. Se le avisó a ${pr.nombreMostrar}.');
    }
  }

  /// Interruptor de la tarjeta: apagar pide confirmación; no se borra nada.
  Future<void> _activar(ListaInventario l, bool activa) async {
    if (!activa) {
      final ok = await mostrarDialogo<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text('¿Ocultar ${l.nombre}?'),
          content: Text(
            l.sistema != null
                ? 'Deja de aparecer en el Inventario y no se podrá reservar ni pedir. Nada se borra: puedes volver a encenderla cuando quieras.'
                : 'Deja de aparecer en el Inventario para el equipo. Nada se borra: puedes volver a encenderla cuando quieras.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Volver')),
            FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Ocultar')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    await _hacer(() => repo.activarLista(l, activa), ok: activa ? '${l.nombre} visible' : '${l.nombre} oculta');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    Widget cuerpo;
    if (!_cargado) {
      cuerpo = _error != null ? Center(key: const ValueKey('e'), child: Text(_error!)) : const Esqueleto(forma: FormaEsqueleto.tarjetas, key: ValueKey('c'));
    } else {
      final activos = repo.prestamos.where((x) => x.activo).toList();
      final misPendientes = repo.prestamos.where((x) => x.pendiente && x.mio).toList();
      final preguntarme = activos.where((x) => x.preguntarme).toList();
      final preguntar = _pivot ? activos.where((x) => x.preguntar).toList() : const <Prestamo>[];
      Text seccion(String t) => Text(t, style: PivotEstilos.tituloSeccion(p));
      cuerpo = Sincroniza(
        key: const ValueKey('lista'),
        onRefresh: _cargar,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
          children: [
            // Interruptor del Inventario aquí dentro (Victor, 19-12-2026).
            if (_pivot)
              TarjetaFuncionActiva(
                sesion: widget.sesion,
                clave: 'inventarioActivo',
                nombre: 'Inventario',
                texto: 'Equipamiento y préstamos visibles para la liga.',
                alCambiar: () => setState(() {}),
              ),
            if (FuncionesLiga.inventario(widget.sesion)) ...[
              // Desplegable informativo (Victor, QA 2026-11-26).
              _ayuda(),
              // Atajos en la portada en vez del "+" (Victor, 2026-11-17).
              _atajos(context),
              // Cosas para llevar hoy o mañana, también aquí (Victor, 2026-11-22).
              if (_pivot && EventosRepo.actual != null)
                AvisoCosasParaLlevar(eventos: EventosRepo.actual!, equipo: EquipoRepo.de(widget.sesion), margen: const EdgeInsets.only(bottom: 12)),
              // Recordatorio a la persona: "¿Ya lo devolviste?" (se renueva cada 7 días).
              for (final pr in preguntarme)
                _Aviso(
                  icono: Symbols.help_outline_rounded,
                  texto: '¿Ya devolviste ${pr.texto}?',
                  no: ('Aún no', () => _hacer(() => repo.responder(pr, devuelto: false), ok: 'Te lo recordamos en 7 días')),
                  si: ('Ya lo devolví', () => _hacer(() => repo.responder(pr, devuelto: true), ok: 'Gracias, se avisó a los Pivots')),
                  ocupado: _guardando,
                ),
              for (final pr in preguntar)
                _Aviso(
                  icono: Symbols.help_outline_rounded,
                  texto: '¿${pr.nombreMostrar} aún tiene ${pr.texto}?',
                  no: ('No', () => _hacer(() => repo.accion(pr, 'devolver'), ok: 'Marcado como devuelto')),
                  si: ('Aún lo tiene', () => _hacer(() => repo.accion(pr, 'sigue'), ok: 'Anotado: aún lo tiene')),
                  ocupado: _guardando,
                ),
              // Tu equipamiento (antes en Mi perfil, Victor 2026-11-13).
              // Una sola tarjeta según la persona (Victor, 2026-11-14): sin
              // equipamiento propio, "Tu equipamiento" (talla y protecciones);
              // con equipamiento propio, la roja de emergencia.
              // La tarjeta de tu equipamiento ahora está arriba de todo en Liga (Victor, 2026-12-05).
              for (final e in seccionesInventario.entries)
                if (repo.listas.any((l) => l.seccion == e.key)) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                    child: Row(
                      children: [
                        Icon(e.value.$3, size: 18, color: p.marcaTexto),
                        const SizedBox(width: 8),
                        seccion(e.value.$1.toUpperCase()),
                      ],
                    ),
                  ),
                  for (final l in repo.listas.where((l) => l.seccion == e.key))
                    _TarjetaLista(
                      lista: l,
                      conPrestamos: activos.where((x) => x.lista == l.nombre).length,
                      alTocar: () => _abrir(ListaInventarioScreen(repo: repo, lista: l), 'Guardado'),
                      alActivar: _pivot ? (v) => _activar(l, v) : null,
                    ),
                ],
              // Sin listas, la tarjeta de crear, como Cursos cuando no hay
              // cursos (Victor, 2026-12-13). Quien no es Pivot no puede crear:
              // la tarjeta va sin botón.
              if (repo.listas.isEmpty)
                TarjetaCrear(
                  icono: Symbols.inventory_2_rounded,
                  seccion: 'equipamiento',
                  titulo: _pivot ? 'Todavía no hay listas' : 'Todavía no hay equipamiento registrado',
                  texto: _pivot
                      ? 'Crea la primera lista para anotar qué tiene la liga y quién lo tiene.'
                      : 'Cuando la liga registre su equipamiento, lo verás aquí.',
                  boton: _pivot ? 'Crear una lista' : null,
                  alTocar: _pivot && !_guardando ? () => _abrir(NuevaListaAsistente(repo: repo), 'Lista creada') : null,
                ),
              if (activos.isNotEmpty || misPendientes.isNotEmpty) ...[
                const SizedBox(height: 8),
                seccion('QUIÉN TIENE COSAS DEL EQUIPO'),
                const SizedBox(height: 8),
                GrupoAjustes(
                  filas: [
                    for (final pr in [...misPendientes, ...activos])
                      ListTile(
                        leading: AvatarPersona(nombre: pr.nombreMostrar, foto: pr.foto, tamano: 40),
                        title: Text(
                          '${pr.texto[0].toUpperCase()}${pr.texto.substring(1)}',
                          style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Align(alignment: Alignment.centerLeft, child: _etiqueta(pr)),
                        ),
                        trailing: _pivot && pr.activo ? const Icon(Symbols.more_vert_rounded) : null,
                        onTap: _pivot && pr.activo ? () => _opcionesPrestamo(pr) : null,
                      ),
                  ],
                ),
              ],
              if (_pivot && _reservas.isNotEmpty) ...[
                const SizedBox(height: 16),
                seccion('RESERVADO PARA LOS PRÓXIMOS ENTRENAMIENTOS'),
                const SizedBox(height: 8),
                GrupoAjustes(
                  filas: [
                    for (final r in _reservas)
                      ListTile(
                        title: Text('${r['nombre']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                          [
                            '${r['fecha']}',
                            if ('${r['patines']}'.isNotEmpty && r['patines'] != 'No') 'Patines ${r['patines']}',
                            if ('${r['protecciones']}'.isNotEmpty && r['protecciones'] != 'No')
                              r['protecciones'] == 'Sí' ? 'Protecciones' : '${r['protecciones']}',
                          ].join(' · '),
                        ),
                        trailing: '${r['waLink'] ?? ''}'.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Escribir',
                                icon: Icon(ConfigLiga.de(widget.sesion).icono),
                                onPressed: () => launchUrl(Uri.parse('${r['waLink']}'), mode: LaunchMode.externalApplication),
                              ),
                      ),
                  ],
                ),
              ],
            ],
          ],
        ),
      );
    }
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: widget.embebida
          ? null
          : BarraPivot(
              title: const Text('Inventario', style: TextStyle(fontWeight: FontWeight.w700)),
              ocupado: _guardando,
            ),
      // Pivots: «Nueva lista» como FAB (Victor, 2026-11-28). Sin listas, el
      // botón va dentro de la tarjeta de crear, como en Cursos.
      floatingActionButton: _pivot && repo.listas.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: _guardando ? null : () => _abrir(NuevaListaAsistente(repo: repo), 'Lista creada'),
              icon: const Icon(Symbols.playlist_add_rounded),
              label: const Text('Nueva lista'),
            )
          : null,
      body: AnimatedSwitcher(duration: Movimiento.medio, child: cuerpo),
    );
  }

  Widget _etiqueta(Prestamo pr) {
    if (pr.pendiente) return const Etiqueta(texto: 'Esperando aprobación', icono: Symbols.hourglass_top_rounded);
    if (pr.plazo == 'dia') return Etiqueta(texto: '${pr.nombreMostrar} · solo hoy', icono: Symbols.today_rounded);
    if (pr.plazo == 'fecha' && pr.hasta != null) {
      return Etiqueta(
        texto: '${pr.nombreMostrar} · hasta el ${Fechas.corta(pr.hasta!)}${pr.entrega == 'pivot' ? ' · lo trae un Pivot' : ''}',
        icono: Symbols.event_available_rounded,
      );
    }
    if (pr.permanente) return Etiqueta(texto: '${pr.nombreMostrar} · permanente', icono: Symbols.all_inclusive_rounded);
    return Etiqueta(
      texto: '${pr.nombreMostrar} · ${pr.dias == 0 ? 'desde hoy' : 'hace ${pr.dias} ${pr.dias == 1 ? 'día' : 'días'}'}',
      icono: Symbols.inventory_2_rounded,
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso({required this.icono, required this.texto, required this.no, required this.si, required this.ocupado});
  final IconData icono;
  final String texto;
  final (String, VoidCallback) no, si;
  final bool ocupado;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: PivotExpresivo.informativa(p),
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icono, color: p.sobreSuave),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      texto,
                      style: TextStyle(fontWeight: FontWeight.w600, color: p.sobreSuave),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: ocupado ? null : no.$2, child: Text(no.$1)),
                  const SizedBox(width: 6),
                  FilledButton.tonal(onPressed: ocupado ? null : si.$2, child: Text(si.$1)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TarjetaLista extends StatelessWidget {
  const _TarjetaLista({required this.lista, required this.conPrestamos, required this.alTocar, this.alActivar});
  final ListaInventario lista;
  final int conPrestamos;
  final VoidCallback alTocar;

  /// Pivots: interruptor para ocultar o mostrar la lista.
  final void Function(bool)? alActivar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final l = lista;
    // Lo libre de un vistazo: tallas y piezas como pills.
    final pills = <String>[
      if (l.esTallas)
        for (final f in l.stock)
          if (f.cantidad > 0) '${f.variante}: ${f.libres}/${f.cantidad}',
      if (l.esSet)
        for (final pz in l.piezas) '${pz.nombre}: ${l.fila(pz.nombre)?.libres ?? 0}',
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        child: InkWell(
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
          onTap: alTocar,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (l.foto.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(PivotRadios.chip + 2),
                        // Foto en caché de disco (Victor, 2026-12-17).
                        child: CachedNetworkImage(
                          imageUrl: l.foto,
                          width: 40,
                          height: 40,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => Icon(l.iconoData, color: p.marcaTexto),
                          fadeInDuration: Duration.zero,
                        ),
                      )
                    else
                      Icon(l.iconoData, color: p.marcaTexto),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.nombre,
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                          ),
                          Text(
                            [
                              l.resumen,
                              if (l.esSet) '${l.setsLibres} libres' else if (!l.esTallas && !l.porRenglones) '${l.libresTotal} libres',
                              if (conPrestamos > 0) '$conPrestamos con personas',
                            ].join(' · '),
                            style: TextStyle(fontSize: 13, color: p.textoSecundario),
                          ),
                        ],
                      ),
                    ),
                    if (alActivar != null) Switch(value: l.activa, onChanged: alActivar) else Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
                  ],
                ),
                if (pills.isNotEmpty && l.activa) ...[
                  const SizedBox(height: 10),
                  Wrap(spacing: 6, runSpacing: 6, children: [for (final t in pills) Etiqueta(texto: t)]),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Una lista: su stock (Pivots lo cambian con − y +), nombre, ícono,
/// piezas de cada set y quién tiene cosas de ella.
class ListaInventarioScreen extends StatefulWidget {
  const ListaInventarioScreen({super.key, required this.repo, required this.lista});
  final InventarioRepo repo;
  final ListaInventario lista;

  @override
  State<ListaInventarioScreen> createState() => _ListaInventarioScreenState();
}

class _ListaInventarioScreenState extends State<ListaInventarioScreen> {
  late ListaInventario l = widget.lista;
  // Cantidades editadas (variante → cantidad); se guardan con "Guardar".
  late final Map<String, int> _stock = {for (final f in l.stock) f.variante: f.cantidad};
  late int _sets = l.setsCompletos;
  late bool _paraEntrenar = l.paraEntrenar;
  // Etiquetas editadas (variante → texto), Victor 2026-11-16.
  final Map<String, String> _etiquetas = {};
  // Botiquín e insumos: un renglón por cosa (Victor, 2026-11-13).
  late final List<RenglonInventario> _renglones = [
    for (final f in l.stock) RenglonInventario(nombre: f.variante, cantidad: f.cantidad, vence: f.vence, minimo: f.minimo),
  ];
  bool _cambio = false, _ocupado = false;

  InventarioRepo get repo => widget.repo;

  Future<void> _guardar() async {
    setState(() => _ocupado = true);
    try {
      if (l.porRenglones) {
        await repo.guardarRenglones(l, [for (final r in _renglones.where((r) => r.nombre.trim().isNotEmpty)) r.json]);
      } else {
        final stock = l.esSet ? [for (final pz in l.piezas) (pz.nombre, _stock[pz.nombre] ?? 0)] : [for (final e in _stock.entries) (e.key, e.value)];
        await repo.editarLista(l, stock: stock, etiquetas: _etiquetas);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _ocupado = false);
      Avisos(context).mostrar(e is ApiException ? e.message : 'No se pudo guardar.', error: true);
    }
  }

  Future<void> _renombrar() async {
    final c = TextEditingController(text: l.nombre);
    final n = await mostrarDialogo<String>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        title: const Text('Nombre de la lista'),
        content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.sentences),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(d).pop(c.text.trim()), child: const Text('Guardar')),
        ],
      ),
    );
    if (n == null || n.isEmpty || n == l.nombre || !mounted) return;
    try {
      await repo.editarLista(l, nombre: n);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) Avisos(context).mostrar(e is ApiException ? e.message : 'No se pudo guardar.', error: true);
    }
  }

  Future<void> _foto() async {
    final url = await elegirYSubirLogo(context, repo.sesion, 'inv-${l.id}');
    if (url != null && mounted) Navigator.of(context).pop(true);
  }

  Future<void> _fotoArticulo(String clave) async {
    final url = await elegirYSubirLogo(context, repo.sesion, 'invf-${l.id}:$clave');
    if (url != null && mounted) Navigator.of(context).pop(true);
  }

  void _verFoto(String url) => mostrarDialogo<void>(
    context: context,
    builder: (d) => Dialog(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(d).pop(),
        // Foto en caché de disco (Victor, 2026-12-17).
        child: CachedNetworkImage(imageUrl: url, fit: BoxFit.contain, errorWidget: (_, _, _) => const SizedBox.shrink(), fadeInDuration: Duration.zero),
      ),
    ),
  );

  /// Etiqueta de una talla o pieza: número, caja o marca.
  Future<void> _etiqueta(String clave, String titulo) async {
    final c = TextEditingController(text: _etiquetas[clave] ?? l.fila(clave)?.etiqueta ?? '');
    final t = await mostrarDialogo<String>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        title: Text('Etiqueta · $titulo'),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: 60,
          decoration: const InputDecoration(hintText: 'Ej. caja 2, números 10 al 14'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(d).pop(c.text.trim()), child: const Text('Listo')),
        ],
      ),
    );
    if (t == null) return;
    setState(() {
      _etiquetas[clave] = t;
      _cambio = true;
    });
  }

  Future<void> _borrar() async {
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('¿Borrar "${l.nombre}"?'),
        content: const Text('Se borra la lista y sus cantidades. No se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Borrar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await repo.borrarLista(l);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) Avisos(context).mostrar(e is ApiException ? e.message : 'No se pudo borrar.', error: true);
    }
  }

  Future<void> _nuevaTalla() async {
    final c = TextEditingController();
    final t = await mostrarDialogo<String>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        title: const Text('Nueva talla'),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Ej. 38 o M'),
          onSubmitted: (v) => Navigator.of(d).pop(v.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(d).pop(c.text.trim()), child: const Text('Agregar')),
        ],
      ),
    );
    if (t == null || t.isEmpty || _stock.containsKey(t)) return;
    setState(() {
      _stock[t] = 1;
      _cambio = true;
    });
  }

  /// "Se usó": descuenta del botiquín o de los insumos y avisa si falta.
  Future<void> _seUso(StockFila f) async {
    var n = 1;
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
                Text('Se usó ${f.variante}', style: Theme.of(h).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('Quedan ${f.cantidad}. Si baja del mínimo, se avisa a los Pivots.', style: TextStyle(color: h.pivot.textoSecundario)),
                const SizedBox(height: 16),
                Center(
                  child: Contador(valor: n, min: 1, max: f.cantidad < 1 ? 1 : f.cantidad, alCambiar: (v) => set(() => n = v)),
                ),
                const SizedBox(height: 16),
                FilledButton(onPressed: () => Navigator.of(h).pop(true), child: const Text('Registrar uso')),
              ],
            ),
          ),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await repo.registrarUso(l, f.variante, n);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) Avisos(context).mostrar(e is ApiException ? e.message : 'No se pudo registrar.', error: true);
    }
  }

  Widget _filaRenglon(StockFila f) {
    final p = context.pivot;
    final hoy = Fechas.hoy();
    final vencido = f.vence != null && !f.vence!.isAfter(hoy);
    final porVencer = f.vence != null && !vencido && f.vence!.difference(hoy).inDays <= 30;
    final falta = f.minimo != null && f.cantidad <= f.minimo!;
    return ListTile(
      title: Text(f.variante, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        [
          '${f.cantidad}${(l.unidad ?? '').isNotEmpty ? ' ${l.unidad}' : ''}',
          if (f.vence != null) vencido ? 'venció el ${Fechas.corta(f.vence!)}' : 'vence el ${Fechas.corta(f.vence!)}',
          if (falta) 'hay que reponer',
        ].join(' · '),
        style: TextStyle(color: vencido || falta || porVencer ? p.marcaTexto : p.textoSecundario, fontWeight: vencido || falta ? FontWeight.w700 : null),
      ),
      trailing: TextButton(onPressed: f.cantidad > 0 ? () => _seUso(f) : null, child: const Text('Se usó')),
    );
  }

  void _cambiarSets(int v) => setState(() {
    _sets = v;
    for (final pz in l.piezas) {
      _stock[pz.nombre] = v * pz.cantidad;
    }
    _cambio = true;
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final pivot = repo.esPivot;
    final tienen = repo.prestamos.where((x) => x.activo && x.lista == l.nombre).toList();
    Widget fila(String titulo, String? sub, String clave) {
      final f = l.fila(clave);
      final n = _stock[clave] ?? 0;
      final etiqueta = _etiquetas[clave] ?? f?.etiqueta ?? '';
      final foto = f?.foto ?? '';
      return ListTile(
        onTap: pivot ? () => _etiqueta(clave, titulo) : null,
        // Foto de cada artículo (Victor, 2026-11-26): un Pivot la cambia tocándola.
        leading: foto.isEmpty && !(pivot && f != null)
            ? null
            : InkWell(
                borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                onTap: pivot && f != null ? () => _fotoArticulo(clave) : (foto.isEmpty ? null : () => _verFoto(foto)),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: foto.isEmpty
                        ? ColoredBox(
                            color: p.suave,
                            child: Icon(Symbols.add_a_photo_rounded, size: 20, color: p.sobreSuave),
                          )
                        // Foto en caché de disco (Victor, 2026-12-17).
                        : CachedNetworkImage(
                            imageUrl: foto,
                            fit: BoxFit.cover,
                            errorWidget: (_, _, _) => Icon(Symbols.image_not_supported_rounded, color: p.textoSecundario),
                            fadeInDuration: Duration.zero,
                          ),
                  ),
                ),
              ),
        title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          [
            sub ?? '${f?.libres ?? n} libres${(f?.enUso ?? 0) > 0 ? ' · ${f!.enUso} en uso' : ''}',
            if (etiqueta.isNotEmpty) etiqueta else if (pivot) 'Toca para agregar una etiqueta',
          ].join('\n'),
        ),
        trailing: pivot
            ? Contador(
                valor: n,
                max: 100000,
                alCambiar: (v) => setState(() {
                  _stock[clave] = v;
                  _cambio = true;
                }),
              )
            : Text(
                '$n',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.texto),
              ),
      );
    }

    final variantes = l.esTallas ? (_stock.keys.toList()..sort((a, b) => (double.tryParse(a) ?? 0).compareTo(double.tryParse(b) ?? 0))) : <String>[];
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: Text(l.nombre, style: const TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          if (pivot)
            PopupMenuButton<String>(
              tooltip: 'Opciones',
              onSelected: (a) => switch (a) {
                'nombre' => _renombrar(),
                'foto' => _foto(),
                _ => _borrar(),
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'nombre', child: Text('Cambiar nombre')),
                PopupMenuItem(value: 'foto', child: Text(l.foto.isEmpty ? 'Agregar foto' : 'Cambiar foto')),
                if (l.sistema == null) const PopupMenuItem(value: 'borrar', child: Text('Borrar lista')),
              ],
            ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
        children: [
          // Foto de la lista (Victor, 2026-11-16).
          if (l.foto.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  // Foto en caché de disco (Victor, 2026-12-17).
                  child: CachedNetworkImage(
                    imageUrl: l.foto,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) => const SizedBox.shrink(),
                    fadeInDuration: Duration.zero,
                  ),
                ),
              ),
            ),
          // Para entrenar (Victor, 2026-11-17): cada liga decide qué listas
          // usan las personas de la liga para entrenar.
          if (pivot && l.seccion == 'equipamiento')
            Material(
              color: p.tarjeta,
              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
              clipBehavior: Clip.antiAlias,
              child: SwitchListTile(
                title: const Text('Se presta para entrenar', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Cada persona dice en "Mi equipamiento" si la usa de la liga, y cada equipo puede pedirla propia.'),
                value: _paraEntrenar,
                onChanged: (v) async {
                  final m = Avisos(context);
                  setState(() => _paraEntrenar = v);
                  try {
                    await repo.paraEntrenar(l, v);
                  } catch (e) {
                    if (!mounted) return;
                    setState(() => _paraEntrenar = !v);
                    m.mostrar(e is ApiException ? e.message : 'No se pudo guardar.', error: true);
                  }
                },
              ),
            )
          else if (l.paraEntrenar)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text('Se puede usar de la liga para entrenar.', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
            ),
          if (pivot && l.seccion == 'equipamiento') const SizedBox(height: 12),
          // Lista vacía y sin poder agregar (no Pivot): tarjeta sin botón,
          // como las demás listas vacías (Victor, 2026-12-17).
          if (l.porRenglones && !pivot && l.stock.isEmpty)
            const TarjetaCrear(
              icono: Symbols.inventory_2_rounded,
              seccion: 'equipamiento',
              titulo: 'Todavía no hay nada registrado',
              texto: 'Cuando se agregue equipamiento a esta lista, lo verás aquí.',
            )
          else
            Material(
              color: p.tarjeta,
              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  if (l.porRenglones && pivot)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: EditorRenglones(renglones: _renglones, botiquin: l.seccion == 'botiquin', alCambiar: () => setState(() => _cambio = true)),
                    )
                  else if (l.porRenglones) ...[
                    for (final f in l.stock) _filaRenglon(f),
                  ] else if (l.esTallas) ...[
                    for (final v in variantes) fila('Talla $v', null, v),
                    if (pivot)
                      ListTile(
                        leading: Icon(Symbols.add_rounded, color: p.marcaTexto),
                        title: Text(
                          'Agregar talla',
                          style: TextStyle(color: p.marcaTexto, fontWeight: FontWeight.w600),
                        ),
                        onTap: _nuevaTalla,
                      ),
                  ] else if (l.esSet) ...[
                    if (pivot)
                      ListTile(
                        title: const Text('Sets completos', style: TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: const Text('Cambia todas las piezas a la vez'),
                        trailing: Contador(valor: _sets, max: 999, alCambiar: _cambiarSets),
                      ),
                    for (final pz in l.piezas) fila(pz.nombre, '${pz.cantidad} por set · ${l.fila(pz.nombre)?.libres ?? 0} libres', pz.nombre),
                  ] else
                    fila(l.esInsumo && (l.unidad ?? '').isNotEmpty ? l.unidad![0].toUpperCase() + l.unidad!.substring(1) : 'En total', null, ''),
                ],
              ),
            ),
          if (l.porRenglones && pivot && l.stock.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('REGISTRAR USO', style: PivotEstilos.tituloSeccion(p)),
            const SizedBox(height: 8),
            Material(
              color: p.tarjeta,
              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
              clipBehavior: Clip.antiAlias,
              child: Column(children: [for (final f in l.stock) _filaRenglon(f)]),
            ),
          ],
          if (tienen.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('LO TIENEN', style: PivotEstilos.tituloSeccion(p)),
            const SizedBox(height: 8),
            for (final pr in tienen)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: AvatarPersona(nombre: pr.nombreMostrar, foto: pr.foto, tamano: 36),
                title: Text(pr.nombreMostrar),
                subtitle: Text('${pr.texto}${pr.permanente ? ' · permanente' : ''}'),
              ),
          ],
        ],
      ),
      floatingActionButton: AnimatedScale(
        scale: _cambio ? 1 : 0,
        duration: Movimiento.corto,
        child: FloatingActionButton.extended(
          onPressed: _ocupado ? null : _guardar,
          icon: _ocupado ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Symbols.check_rounded),
          label: const Text('Guardar'),
        ),
      ),
    );
  }
}

/// "Tu equipamiento" arriba del Inventario (sale de Mi perfil, Victor
/// 2026-11-13). Con equipamiento propio: pedir prestado por un tiempo. Sin
/// él: cambiar talla o protecciones, o declarar el propio.
/// Tiene patines y protecciones propias (no usa las del equipo).
bool tieneEquipoPropio(Map<String, dynamic> d) {
  if (d['equipoLiga'] is Map) return (d['equipoLiga'] as Map).isEmpty;
  final pro = '${d['necesitaProtecciones'] ?? ''}'.trim();
  return '${d['necesitaPatines'] ?? ''}' != 'Sí' && (pro.isEmpty || pro == 'No');
}

/// Tu equipamiento y «Solicitar equipamiento de emergencia»: arriba de todo en
/// Liga, para que se vea siempre (Victor, 2026-12-05).
class TuEquipamiento extends StatelessWidget {
  const TuEquipamiento({super.key, required this.sesion, required this.regla, required this.alPedir});
  final Sesion sesion;
  final String regla;
  final VoidCallback alPedir;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final d = sesion.datos;
    // Quien tiene equipamiento propio puede pedir el del equipo en una
    // emergencia; quien usa el del equipo (Mirlxs) solo cambia su talla o
    // qué protecciones necesita (Victor, 2026-11-13).
    final propio = tieneEquipoPropio(d);
    final emergencia = propio && regla != 'no';
    return Padding(
      // Más pegada a lo de abajo (Victor, 2026-12-07).
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!propio)
            Material(
              color: p.tarjeta,
              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
              child: InkWell(
                borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                onTap: () => SubAjustes.abrir(context, EquipamientoScreen(sesion: sesion, conPedido: false)),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                  child: Row(
                    children: [
                      Icon(Symbols.person_outline_rounded, color: p.marcaTexto),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tu equipamiento',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                            ),
                            Text(textoEquipamiento(d), style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                            if (!propio) Text('Toca para cambiar qué usas de la liga o tu talla.', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                          ],
                        ),
                      ),
                      Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
                    ],
                  ),
                ),
              ),
            ),
          // Con su regla cargada aparece o desaparece con fundido (Victor,
          // 2026-12-16: la sección abre al instante y la regla llega después).
          AnimatedSwitcher(
            duration: Movimiento.medio,
            transitionBuilder: Movimiento.fundido,
            child: emergencia
                ? Material(
                    key: const ValueKey('emergencia'),
                    color: p.marca,
                    borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                      onTap: alPedir,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                        child: Row(
                          children: [
                            Icon(Symbols.inventory_2_rounded, color: p.sobreMarca),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Solicitar equipamiento de emergencia',
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.sobreMarca),
                                  ),
                                  Text(
                                    'Si se te rompió o estás haciendo mantenimiento a tu equipamiento.',
                                    style: TextStyle(fontSize: 13, color: p.sobreMarca),
                                  ),
                                ],
                              ),
                            ),
                            Icon(Symbols.chevron_right_rounded, color: p.sobreMarca),
                          ],
                        ),
                      ),
                    ),
                  )
                : const SizedBox(key: ValueKey('sin-emergencia')),
          ),
        ],
      ),
    );
  }
}

/// Reglas de préstamo por equipo (Victor, 2026-11-13): como la asistencia
/// anticipada, con fechas o sin fin; gana la más específica.
class ReglasPrestamoScreen extends StatefulWidget {
  const ReglasPrestamoScreen({super.key, required this.repo});
  final InventarioRepo repo;

  @override
  State<ReglasPrestamoScreen> createState() => _ReglasPrestamoScreenState();
}

class _ReglasPrestamoScreenState extends State<ReglasPrestamoScreen> {
  List<ReglaPrestamo>? _reglas;
  List<String> _equipos = const [];
  String? _error;
  bool _cambio = false;

  InventarioRepo get repo => widget.repo;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final r = await Future.wait([
        repo.reglas(),
        repo.sesion.api.get('getTiers', {'adminToken': repo.sesion.adminToken}).catchError((_) => <String, dynamic>{}),
      ]);
      final tiers = [
        for (final t in ((r[1] as Map)['tiers'] as List? ?? const []))
          if (t is Map) t,
      ]..sort((a, b) => ((a['orden'] as num?) ?? 0).compareTo((b['orden'] as num?) ?? 0));
      if (!mounted) return;
      setState(() {
        _reglas = r[0] as List<ReglaPrestamo>;
        _equipos = [for (final t in tiers) '${t['nombre']}'];
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'No se pudo cargar.');
    }
  }

  String _vigencia(ReglaPrestamo r) {
    if (r.desde == null && r.hasta == null) return 'Sin fecha de fin';
    if (r.hasta == null) return 'Desde el ${Fechas.corta(r.desde!)}';
    if (r.desde == null) return 'Hasta el ${Fechas.corta(r.hasta!)}';
    return 'Del ${Fechas.corta(r.desde!)} al ${Fechas.corta(r.hasta!)}';
  }

  String? _nombreLista(String? id) => id == null ? null : repo.listas.where((l) => l.id == id).firstOrNull?.nombre;

  Future<void> _editar([ReglaPrestamo? r]) async {
    String equipo = r?.equipo ?? '';
    String presta = r?.presta ?? 'excepcional';
    String? lista = r?.listaId;
    DateTimeRange? fechas = r?.desde != null && r?.hasta != null ? DateTimeRange(start: r!.desde!, end: r.hasta!) : null;
    bool activa = r?.activa ?? true;
    final listas = repo.listas.where((l) => l.seccion == 'equipamiento').toList();
    String iso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final res = await abrirHoja<String>(
      context,
      builder: (h) => StatefulBuilder(
        builder: (h, set) {
          final p = h.pivot;
          Widget titulo(String t) => Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 8),
            child: Text(
              t,
              style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
            ),
          );
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(r == null ? 'Nueva regla' : 'Editar regla', style: Theme.of(h).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  titulo('¿Para quién?'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(label: const Text('Todos'), selected: equipo.isEmpty, onSelected: (_) => set(() => equipo = '')),
                      for (final e in _equipos) ChoiceChip(label: Text(e), selected: equipo == e, onSelected: (_) => set(() => equipo = e)),
                    ],
                  ),
                  titulo('¿Se presta?'),
                  for (final o in ReglaPrestamo.opciones.entries)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      color: presta == o.key ? PivotExpresivo.activo(p) : p.tarjeta,
                      child: ListTile(
                        leading: Icon(o.value.$3, color: presta == o.key ? p.sobreSuave : p.textoSecundario),
                        title: Text(o.value.$1, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(o.value.$2),
                        onTap: () => set(() => presta = o.key),
                      ),
                    ),
                  if (listas.length > 1) ...[
                    titulo('¿Qué se presta?'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(label: const Text('Todo'), selected: lista == null, onSelected: (_) => set(() => lista = null)),
                        for (final l in listas) ChoiceChip(label: Text(l.nombre), selected: lista == l.id, onSelected: (_) => set(() => lista = l.id)),
                      ],
                    ),
                  ],
                  titulo('¿Cuándo?'),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(label: const Text('Sin fecha de fin'), selected: fechas == null, onSelected: (_) => set(() => fechas = null)),
                      ChoiceChip(
                        label: Text(fechas == null ? 'Entre fechas' : 'Del ${Fechas.corta(fechas!.start)} al ${Fechas.corta(fechas!.end)}'),
                        selected: fechas != null,
                        onSelected: (_) async {
                          final hoy = Fechas.hoy();
                          final f = await elegirRangoFechas(
                            context: h,
                            firstDate: hoy.subtract(const Duration(days: 365)),
                            lastDate: hoy.add(const Duration(days: 730)),
                            initialDateRange: fechas,
                          );
                          if (f != null) set(() => fechas = f);
                        },
                      ),
                    ],
                  ),
                  if (r != null) ...[
                    const SizedBox(height: 8),
                    SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Activa'), value: activa, onChanged: (v) => set(() => activa = v)),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(onPressed: () => Navigator.of(h).pop('guardar'), child: const Text('Guardar')),
                  if (r != null) TextButton(onPressed: () => Navigator.of(h).pop('borrar'), child: const Text('Borrar regla')),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (!mounted || res == null) return;
    try {
      if (res == 'borrar') {
        final ok = await mostrarDialogo<bool>(
          context: context,
          builder: (d) => AlertDialog(
            title: const Text('¿Borrar la regla?'),
            content: const Text('Se vuelve a aplicar la regla general.'),
            actions: [
              TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Volver')),
              FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Borrar')),
            ],
          ),
        );
        if (ok != true) return;
        await repo.borrarRegla(r!);
      } else {
        // Reglas repetidas o que se contradicen (Victor, 2026-12-06): mismo
        // equipo, misma lista y fechas que se cruzan.
        bool cruza(ReglaPrestamo o) {
          if (o.id == r?.id || !o.activa || !activa) return false;
          if ((o.equipo ?? '') != equipo || (o.listaId ?? '') != (lista ?? '')) return false;
          final d1 = fechas?.start, h1 = fechas?.end, d2 = o.desde, h2 = o.hasta;
          if (d1 == null || d2 == null) return true;
          return !(h1!.isBefore(d2) || h2!.isBefore(d1));
        }

        final choca = (_reglas ?? const <ReglaPrestamo>[]).where(cruza).toList();
        if (choca.isNotEmpty) {
          final o = choca.first;
          final igual = o.presta == presta;
          final ok = await mostrarDialogo<bool>(
            context: context,
            builder: (d) => AlertDialog(
              title: Text(igual ? 'Ya existe esa regla' : 'Esta regla choca con otra'),
              content: Text(
                igual
                    ? 'Hay otra para ${equipo.isEmpty ? 'todos' : equipo} que dice lo mismo en esas fechas. No hace falta otra.'
                    : 'Ya existe una regla para ${equipo.isEmpty ? 'todos' : equipo} que dice "${ReglaPrestamo.opciones[o.presta]?.$1 ?? o.presta}" en esas fechas. '
                          'Si guardas esta, la otra se desactiva para que no se contradigan.',
              ),
              actions: [
                TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Volver')),
                if (!igual) FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Guardar y desactivar la otra')),
              ],
            ),
          );
          if (ok != true) return;
          for (final x in choca) {
            await repo.guardarRegla({
              'equipo': x.equipo ?? '',
              'presta': x.presta,
              'listaId': x.listaId ?? '',
              'desde': x.desde == null ? '' : iso(x.desde!),
              'hasta': x.hasta == null ? '' : iso(x.hasta!),
              'activa': false,
            }, id: x.id);
          }
        }
        await repo.guardarRegla({
          'equipo': equipo,
          'presta': presta,
          'listaId': lista ?? '',
          'desde': fechas == null ? '' : iso(fechas!.start),
          'hasta': fechas == null ? '' : iso(fechas!.end),
          'activa': activa,
        }, id: r?.id);
      }
      _cambio = true;
      await _cargar();
    } catch (e) {
      if (mounted) Avisos(context).mostrar(e is ApiException ? e.message : 'No se pudo guardar.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final reglas = _reglas;
    final config = ConfigLiga.de(repo.sesion);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (hecho, _) {
        if (!hecho) Navigator.of(context).pop(_cambio);
      },
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: BarraPivot(
          title: const Text('Reglas de préstamo', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        body: AnimatedSwitcher(
          duration: Movimiento.medio,
          child: reglas == null
              ? (_error != null ? Center(child: Text(_error!)) : const Esqueleto(forma: FormaEsqueleto.ajustes))
              : ListView(
                  key: const ValueKey('l'),
                  padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
                  children: [
                    ListenableBuilder(
                      listenable: config,
                      builder: (context, _) {
                        final pago = _textoPagoEquipamiento(config, _equipos);
                        return BannerAyuda(
                          clave: 'reglas_prestamo',
                          titulo: 'Cómo funcionan las reglas',
                          texto: 'Sin reglas, el equipamiento se presta solo en casos excepcionales.',
                          pasos: [if (pago != null) (Symbols.payments_rounded, pago)],
                        );
                      },
                    ),
                    for (final r in reglas)
                      Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: Icon(ReglaPrestamo.opciones[r.presta]?.$3 ?? Symbols.rule_rounded, color: r.activa ? p.marcaTexto : p.apagado),
                          title: Text(
                            '${r.equipo ?? 'Todos'} · ${ReglaPrestamo.opciones[r.presta]?.$1 ?? r.presta}',
                            style: TextStyle(fontWeight: FontWeight.w600, color: r.activa ? p.texto : p.apagado),
                          ),
                          subtitle: Text([_nombreLista(r.listaId) ?? 'Todo el equipamiento', _vigencia(r), if (!r.activa) 'Apagada'].join(' · ')),
                          trailing: const Icon(Symbols.chevron_right_rounded),
                          onTap: () => _editar(r),
                        ),
                      ),
                  ],
                ),
        ),
        floatingActionButton: FloatingActionButton(tooltip: 'Nueva regla', onPressed: reglas == null ? null : _editar, child: const Icon(Symbols.add_rounded)),
      ),
    );
  }
}

/// Lo que tienes de la liga (Victor, 2026-12-07): conos, botas, protecciones…
/// En Mi perfil, todo lo que tienes; en Novedades, solo lo que toca devolver
/// o lo que la liga te pregunta si ya devolviste.
class LoQueTienesDeLaLiga extends StatefulWidget {
  const LoQueTienesDeLaLiga({super.key, required this.sesion, this.soloAvisos = false});
  final Sesion sesion;
  final bool soloAvisos;

  static InventarioRepo? _repo;
  static String? _clave;
  static Future<InventarioRepo?>? _cargando;

  static String _claveDe(Sesion s) => '${s.nombre ?? ''}|${s.api.token ?? ''}';

  /// Carga una vez para todas las pantallas (Victor, 2026-12-16): si ya está
  /// cargado para esta sesión devuelve la copia sin pedir de nuevo, y si hay un
  /// pedido en curso todos esperan ese mismo (sin pedidos duplicados). [forzar]
  /// pide de nuevo pero solo cuando no hay nada en curso; se usa al guardar o
  /// al deslizar para actualizar.
  static Future<InventarioRepo?> cargar(Sesion s, {bool forzar = false}) {
    final clave = _claveDe(s);
    if (clave != _clave) {
      _clave = clave;
      _repo = null;
      _cargando = null;
    }
    final enCurso = _cargando;
    if (enCurso != null) return enCurso;
    if (!forzar && _repo != null) return Future.value(_repo);
    final repo = _repo ?? InventarioRepo(s);
    late final Future<InventarioRepo?> f;
    f = () async {
      try {
        await repo.cargar();
        if (clave == _clave) _repo = repo;
      } catch (_) {
        // Se conserva lo último bueno; si no hay, se reintenta la próxima vez.
      } finally {
        if (identical(_cargando, f)) _cargando = null;
      }
      return clave == _clave ? _repo : null;
    }();
    _cargando = f;
    return f;
  }

  @override
  State<LoQueTienesDeLaLiga> createState() => _LoQueTienesDeLaLigaState();
}

class _LoQueTienesDeLaLigaState extends State<LoQueTienesDeLaLiga> {
  InventarioRepo? _repo = LoQueTienesDeLaLiga._repo;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    // Ya viene precargado de Mi perfil o de Novedades: no se pide otra vez
    // (Victor, 2026-12-16).
    LoQueTienesDeLaLiga.cargar(widget.sesion).then((r) {
      if (mounted) setState(() => _repo = r);
    });
  }

  bool _vencido(Prestamo pr) {
    final h = pr.hasta;
    return pr.plazo == 'dia' || (h != null && !h.isAfter(Fechas.hoy()));
  }

  String _plazo(Prestamo pr) {
    if (pr.preguntarme) return '¿Ya lo devolviste?';
    if (pr.permanente) return 'Lo tienes mientras lo necesites.';
    if (pr.plazo == 'dia') return 'Devuélvelo al terminar el entrenamiento.';
    final h = pr.hasta;
    if (h == null) return 'Devuélvelo cuando ya no lo uses.';
    return h.isAfter(Fechas.hoy()) ? 'Devuélvelo hasta el ${Fechas.corta(h)}.' : 'Toca devolverlo: era hasta el ${Fechas.corta(h)}.';
  }

  Future<void> _responder(Prestamo pr, bool devuelto) async {
    final repo = _repo;
    if (repo == null || _guardando) return;
    setState(() => _guardando = true);
    try {
      await repo.responder(pr, devuelto: devuelto);
      final actualizado = await LoQueTienesDeLaLiga.cargar(widget.sesion, forzar: true);
      if (mounted) {
        setState(() => _repo = actualizado);
        Avisos(context).mostrar(devuelto ? 'Gracias, se avisó a los Pivots' : 'Te lo recordamos en 7 días');
      }
    } catch (e) {
      if (mounted) Avisos(context).mostrar('$e', error: true);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final todos = (_repo?.prestamos ?? const <Prestamo>[]).where((x) => x.mio && x.activo).toList();
    final l = widget.soloAvisos ? todos.where((x) => x.preguntarme || (!x.permanente && _vencido(x))).toList() : todos;
    return AnimatedSize(
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      alignment: Alignment.topCenter,
      child: l.isEmpty
          ? const SizedBox(width: double.infinity)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.soloAvisos)
                  const EncabezadoSeccion(titulo: 'Para devolver a la liga', icono: Symbols.assignment_return_rounded)
                else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
                    child: Text('LO QUE TIENES DE LA LIGA', style: PivotEstilos.tituloSeccion(p)),
                  ),
                for (final pr in l)
                  Card(
                    margin: const EdgeInsets.only(top: 8),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ListTile(
                            leading: Icon(iconoInventario(pr.icono), color: p.marcaTexto),
                            title: Text(
                              pr.texto,
                              style: TextStyle(fontWeight: FontWeight.w600, color: p.texto),
                            ),
                            subtitle: Text(_plazo(pr), style: TextStyle(color: _vencido(pr) && !pr.permanente ? p.marcaTexto : p.textoSecundario)),
                            trailing: pr.preguntarme ? null : Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
                            onTap: pr.preguntarme ? null : () => SubAjustes.abrir<void>(context, InventarioScreen(sesion: widget.sesion)),
                          ),
                          if (pr.preguntarme)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton(onPressed: _guardando ? null : () => _responder(pr, false), child: const Text('Aún no')),
                                  const SizedBox(width: 8),
                                  FilledButton(onPressed: _guardando ? null : () => _responder(pr, true), child: const Text('Ya lo devolví')),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
              ],
            ),
    );
  }
}

/// Mi perfil › Equipamiento (Victor, 2026-12-07): adentro, tu equipamiento (o
/// la tarjeta roja para pedir el de emergencia si tienes propio) y lo que
/// tienes de la liga, para saber si toca devolver algo.
class MiEquipamientoScreen extends StatefulWidget {
  const MiEquipamientoScreen({super.key, required this.sesion});
  final Sesion sesion;

  /// Para la fila de Mi perfil: si hay algo que devolver o responder.
  static bool hayPendiente() => (LoQueTienesDeLaLiga._repo?.prestamos ?? const <Prestamo>[]).any(
    (x) => x.mio && x.activo && (x.preguntarme || (!x.permanente && (x.plazo == 'dia' || (x.hasta != null && !x.hasta!.isAfter(Fechas.hoy()))))),
  );

  @override
  State<MiEquipamientoScreen> createState() => _MiEquipamientoScreenState();
}

class _MiEquipamientoScreenState extends State<MiEquipamientoScreen> {
  InventarioRepo? _repo = LoQueTienesDeLaLiga._repo;

  @override
  void initState() {
    super.initState();
    // Lo ya cargado por Mi perfil se muestra al instante; no se vuelve a pedir
    // (Victor, 2026-12-16).
    LoQueTienesDeLaLiga.cargar(widget.sesion).then((r) {
      if (mounted) setState(() => _repo = r);
    });
  }

  /// Pedir equipamiento de emergencia sin pasar por Inventario (Victor,
  /// 2026-12-11): al cerrar el asistente se vuelve aquí, a Mi perfil ›
  /// Equipamiento. Desde Inventario, en cambio, se vuelve a Inventario.
  Future<void> _pedirPrestamo() async {
    final repo = _repo ?? InventarioRepo(widget.sesion);
    if (repo.listas.isEmpty) {
      try {
        await repo.cargar();
      } catch (_) {}
    }
    if (!mounted) return;
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PrestamoAsistente(repo: repo, equipo: EquipoRepo.de(widget.sesion), modo: ModoPrestamo.uso),
      ),
    );
    if (ok != true || !mounted) return;
    Avisos(context).mostrar('Pedido enviado. Un Pivot decidirá por cuánto tiempo.');
    LoQueTienesDeLaLiga.cargar(widget.sesion, forzar: true).then((r) {
      if (mounted) setState(() => _repo = r);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final repo = _repo;
    // Lo que ya está en la sesión se muestra al instante (Victor, 2026-12-16):
    // tu equipamiento sale de tus datos y lo demás aparece con fundido cuando
    // llega, sin esqueleto.
    final nada = repo != null && !repo.prestamos.any((x) => x.mio && x.activo);
    return Scaffold(
      // El contenido pasa por detrás de la barra (Victor, 2026-12-11).
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(title: const Text('Equipamiento')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 32 + MediaQuery.paddingOf(context).bottom),
        children: [
          TuEquipamiento(
            sesion: widget.sesion,
            // Hasta que llegue la regla no se ofrece pedir equipamiento de
            // emergencia; si corresponde, aparece con fundido.
            regla: repo?.reglaPrestamo ?? 'no',
            alPedir: _pedirPrestamo,
          ),
          LoQueTienesDeLaLiga(sesion: widget.sesion),
          AnimatedSwitcher(
            duration: Movimiento.medio,
            transitionBuilder: Movimiento.fundido,
            child: nada
                ? Container(
                    key: const ValueKey('nada'),
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
                    decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.grande)),
                    child: Column(
                      children: [
                        const IconoRecuadro(icono: Symbols.roller_skating_rounded, seccion: 'equipamiento'),
                        const SizedBox(height: 14),
                        Text(
                          'Sin equipamiento de la liga',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.texto),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'No tienes nada de equipamiento de la liga. Si usas equipamiento de la liga, aquí aparecerá la talla que usas y si necesitas protecciones. Si tienes algo del equipo, como insumos, también aparecerá aquí.',
                          textAlign: TextAlign.center,
                          style: TextStyle(height: 1.4, color: p.textoSecundario),
                        ),
                      ],
                    ),
                  )
                : const SizedBox(key: ValueKey('sin-nada'), width: double.infinity),
          ),
        ],
      ),
    );
  }
}
