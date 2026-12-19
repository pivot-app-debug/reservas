import '../core/plan_pro.dart';

import 'dart:async';

import '../core/navegacion.dart';
import '../ajustes/componentes.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/pronombres.dart';
import '../core/sincroniza.dart';

import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/banner_ayuda.dart';
import '../core/config_liga.dart';
import '../core/fechas.dart';
import '../core/paises.dart';
import '../core/tema.dart';
import '../eventos/widgets_comunes.dart';
import '../pivots/cobro_equipo_screen.dart' show cfgEstado;
import '../pivots/pivots_screen.dart';
import 'emergencia_screen.dart';
import 'equipo_modelos.dart';
import 'equipo_repo.dart';
import 'registrar_pago_screen.dart';
import '../core/vidrio.dart';
import '../core/hoja_vidrio.dart';
import '../core/esqueleto.dart';
import '../core/movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/dialogo.dart';
import '../core/espacio_barra.dart';
import '../core/toast.dart';

/// Ficha de una persona del equipo (web: `_eqRenderPerfil()`): encabezado,
/// acciones (WhatsApp, llamar, favorito y, para admins, Emergencia), datos de
/// la persona, las funciones de Pivot siempre a la vista (deshabilitadas si
/// quien mira no es Pivot) y a quién preguntar. Las estadísticas salieron de
/// la ficha (Victor, 2026-12-09): viven en Progreso › Resumen.
/// Se abre desde la lista de Equipo o tocando un avatar en un evento.
class PersonaScreen extends StatelessWidget {
  const PersonaScreen({super.key, required this.repo, required this.username});
  final EquipoRepo repo;
  final String username;

  static Future<void> abrir(BuildContext context, EquipoRepo repo, String username) {
    repo.cargar();
    // La hoja "Consultas o dudas" sale de esta ficha: se adelanta la lista de
    // Pivots para que abra sin esperar al servidor (Victor, 2026-12-16).
    unawaited(PivotsRepo.precargarConsultas(repo.sesion));
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PersonaScreen(repo: repo, username: username),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        final per = repo.persona(username);
        if (per == null) {
          return Scaffold(
            // El cuerpo pasa por detrás de la barra (Victor, 2026-12-11).
            extendBodyBehindAppBar: true,
            appBar: BarraPivot(),
            body: repo.personas == null ? const Esqueleto(forma: FormaEsqueleto.ajustes) : const Center(child: Text('No se encontró a esta persona.')),
          );
        }
        return _Ficha(repo: repo, p: per);
      },
    );
  }
}

class _Ficha extends StatefulWidget {
  const _Ficha({required this.repo, required this.p});
  final EquipoRepo repo;
  final Integrante p;

  @override
  State<_Ficha> createState() => _FichaState();
}

class _FichaState extends State<_Ficha> {
  EquipoRepo get repo => widget.repo;
  Integrante get p => widget.p;

  // Tour de la ficha de una persona (Victor, 2026-11-15).
  bool _tituloEnBarra = false;
  final _kPivot = GlobalKey(debugLabel: 'tour-ficha-pivot');

  @override
  void initState() {
    super.initState();
    // Sin tour en la ficha (Victor, 2026-11-17).
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pivot;
    final t = Theme.of(context).textTheme;
    final yo = repo.esYo(p);
    final fav = repo.favoritos.contains(p.username);
    final estado = datosRelevantes(p, Fechas.hoy()).where((d) => d.fijo).firstOrNull;
    // Puede no haber acciones (tu propia ficha, sin teléfono): así no deja aire de más.
    final acciones = _acciones(context, pal, yo);
    // «En la liga desde» y «Editar mi perfil» (Victor, 2026-12-15): si no se ve
    // ninguno, no queda un grupo vacío con aire de más.
    final filasFicha = [
      if (p.fechaIngreso != null)
        // "En la liga": la persona puede cambiar de equipo (Victor, 2026-11-17).
        FilaAjuste(icono: Symbols.event_available_rounded, seccion: 'ingreso', titulo: 'En la liga desde', valor: Fechas.corta(p.fechaIngreso!)),
      // Tu perfil se edita en Ajustes (Victor, 2026-11-17).
      if (yo)
        FilaAjuste(
          icono: Symbols.edit_rounded,
          seccion: 'cuenta',
          titulo: 'Editar mi perfil',
          valor: 'Foto, nombre, número, roles y más',
          // Se abre como una subsección, deslizando (Victor, 2026-11-17).
          // Bug del QA (2026-11-26): abría Ajustes encima de Liga y te
          // dejaba ahí. Ahora cierra tu ficha y va a la pestaña Mi perfil.
          alTocar: () {
            Navigator.of(context).maybePop();
            Navegacion.ir.value = Pestana.perfil;
          },
        ),
    ];
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: _PillPersona(nombre: p.nombreMostrar, foto: p.foto, visible: _tituloEnBarra),
        actions: [
          if (!yo)
            IconButton(
              tooltip: fav ? 'Quitar de favoritos' : 'Agregar a favoritos',
              onPressed: () => repo.alternarFavorito(p.username),
              icon: AnimatedSwitcher(
                duration: Movimiento.medio,
                transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                // Estrella redondeada, como la del jammer (Victor, 2026-11-07).
                child: Icon(Symbols.star_rounded, fill: fav ? 1 : 0, key: ValueKey(fav), size: 28, color: fav ? pal.marca : null),
              ),
            ),
        ],
      ),
      body: Sincroniza(
        onRefresh: () => repo.cargar(forzar: true),
        child: NotificationListener<ScrollNotification>(
          // Al desplazar, el nombre y la foto pasan a la barra (Victor, 2026-11-17).
          onNotification: (n) {
            final ver = n.metrics.axis == Axis.vertical && n.metrics.pixels > 150;
            if (ver != _tituloEnBarra) setState(() => _tituloEnBarra = ver);
            return false;
          },
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 40 + MediaQuery.paddingOf(context).bottom),
            children: [
              // Ficha como Ajustes (Victor, 2026-11-17, opción A): lo esencial
              // centrado, acciones redondas, roles deslizables y filas.
              Center(
                child: HeroAvatar(
                  tag: 'avatar-${p.username}',
                  child: AvatarPersona(nombre: p.nombreMostrar, foto: p.foto, tamano: 96),
                ),
              ),
              const SizedBox(height: 12),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: p.nombreMostrar),
                    if (p.numero.isNotEmpty)
                      TextSpan(
                        text: ' #${p.numero}',
                        style: TextStyle(color: pal.textoSecundario),
                      ),
                  ],
                ),
                textAlign: TextAlign.center,
                style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800, height: 1.1),
              ),
              const SizedBox(height: 4),
              Text(
                ['@${p.username}', if (p.pronombres.isNotEmpty) p.pronombres].join(' · '),
                textAlign: TextAlign.center,
                style: TextStyle(color: pal.textoSecundario),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  Etiqueta(texto: p.personalLiga ? p.etiquetaPersonal : p.categoria),
                  if (estado != null) Etiqueta(texto: estado.texto),
                ],
              ),
              const SizedBox(height: 18),
              if (acciones != null) ...[
                acciones,
                // Aire entre los botones de contacto y los pills de roles, que
                // quedaban pegados (Victor, 2026-12-11).
                if (p.roles.isNotEmpty) const SizedBox(height: 18),
              ],
              if (p.roles.isNotEmpty) ...[
                SizedBox(
                  height: 44,
                  // Se desvanece en los bordes y llega al borde de la pantalla (Victor, 2026-12-09).
                  child: BordesDifuminados(
                    sangria: 16,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: p.roles.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: pal.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
                        child: Text(
                          nombreRol(p.roles[i]),
                          style: TextStyle(fontWeight: FontWeight.w700, color: pal.texto),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              // Las estadísticas salieron de la ficha (Victor, 2026-12-09): ahora
              // viven en Progreso › Resumen («Yo» y «La liga»). La ficha queda
              // para los datos de la persona y lo que se gestiona desde acá.
              if (filasFicha.isNotEmpty) ...[GrupoAjustes(filas: filasFicha), const SizedBox(height: 18)],
              // Siempre abierto y visible para cualquier persona; los controles
              // solo se pueden tocar si quien mira es Pivot (Victor, 2026-12-09).
              KeyedSubtree(
                key: _kPivot,
                child: _FuncionesPivot(repo: repo, p: p),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget? _acciones(BuildContext context, PivotPaleta pal, bool yo) {
    final canal = ConfigLiga.de(repo.sesion);

    final tel = p.telefono;
    final completo = tel.isEmpty
        ? ''
        : '+${p.prefijo.isEmpty ? Paises.porCodigo(canal.pais).prefijo : p.prefijo}${tel.startsWith('0') ? tel.substring(1) : tel}';
    final botones = <Widget>[
      if (!yo && tel.isNotEmpty)
        // Con la app que use la liga (Ajustes de la liga → Canal de comunicación).
        // Botón rápido de mensajería: solo con Pro (Victor, 19-12-2026).
        _Accion(
          icono: canal.icono,
          texto: canal.nombreCanalCorto,
          alTocar: () => esPro(repo.sesion) ? canal.escribir(completo) : abrirCandadoPro(context, FuncionPro.whatsapp, sesion: repo.sesion),
        ),
      if (!yo && tel.isNotEmpty) _Accion(icono: Symbols.call_rounded, texto: 'Llamar', alTocar: () => launchUrl(Uri.parse('tel:$completo'))),
      // En Equipo, Emergencia está siempre disponible para admins (Victor, 2026-11-07).
      if (repo.esAdmin && !yo && !kIsWeb)
        _Accion(icono: Symbols.emergency_rounded, texto: 'Emergencia', roja: true, alTocar: () => EmergenciaScreen.abrir(context, repo, p)),
    ];
    if (botones.isEmpty) return null;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [for (final b in botones) Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: b)],
    );
  }
}

class _Accion extends StatelessWidget {
  const _Accion({required this.icono, required this.texto, required this.alTocar, this.roja = false});
  final bool roja;
  final IconData icono;
  final String texto;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Column(
      children: [
        Material(
          color: roja ? p.marca : p.suave,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: alTocar,
            child: SizedBox(width: 56, height: 56, child: Icon(icono, color: roja ? p.sobreMarca : p.sobreSuave)),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          texto,
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.texto),
        ),
      ],
    );
  }
}

/// Si la liga tiene reglas para subir o bajar de equipo (Victor,
/// 2026-12-15): algún equipo pide clases, puntos, un curso aprobado o
/// equipamiento propio. Sin reglas, el selector de equipo no ofrece
/// «Automático»: solo se elige a qué equipo va la persona.
bool _ligaConReglasDeEquipo(Iterable<Map<String, dynamic>> tiers) {
  for (final t in tiers) {
    int n(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
    if (n(t['min_clases']) > 0 || n(t['min_puntos']) > 0) return true;
    final req = t['requisitos'];
    if (req is Map) {
      if ('${req['cursoId'] ?? ''}'.trim().isNotEmpty) return true;
      final propio = req['propio'];
      if (propio is List && propio.isNotEmpty) return true;
    }
  }
  return false;
}

/// Avatar y nombre en un pill al scrollear la ficha (Victor, 2026-12-15).
/// El avatar va a la izquierda y el nombre a la derecha; si el nombre no
/// entra en el ancho disponible, queda solo el avatar.
class _PillPersona extends StatelessWidget {
  const _PillPersona({required this.nombre, required this.foto, required this.visible});
  final String nombre;
  final String foto;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: Movimiento.corto,
      child: LayoutBuilder(
        builder: (context, c) {
          const tamano = 42.0;
          const izquierda = 8.0, derecha = 18.0, separacion = 10.0;
          final estilo = TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.texto);
          final tp = TextPainter(
            text: TextSpan(text: nombre, style: estilo),
            maxLines: 1,
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout();
          final anchoNombre = tp.width;
          final conNombre = izquierda + tamano + separacion + anchoNombre + derecha <= c.maxWidth;
          return Align(
            alignment: AlignmentDirectional.centerStart,
            child: PillFlotante(
              padding: EdgeInsets.only(left: izquierda, right: conNombre ? derecha : izquierda),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AvatarPersona(nombre: nombre, foto: foto, tamano: tamano),
                  if (conNombre) ...[const SizedBox(width: separacion), Text(nombre, maxLines: 1, style: estilo)],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Sección de administración (web `_eqAdminBloqueHtml()`). En la ficha se ve
/// siempre abierta y la puede leer cualquier persona; si quien mira no es
/// Pivot, los controles quedan deshabilitados (Victor, 2026-12-09).
class _Administracion extends StatefulWidget {
  const _Administracion({required this.repo, required this.p, this.soloVer = false});
  final EquipoRepo repo;
  final Integrante p;

  /// Solo lectura: la persona no es Pivot. Se ve todo, no se toca nada.
  final bool soloVer;

  @override
  State<_Administracion> createState() => _AdministracionState();
}

class _AdministracionState extends State<_Administracion> {
  bool _ocupado = false;
  bool? _cupon;
  List<PivotInfo>? _consultasPivots;

  @override
  void initState() {
    super.initState();
    final cargadas = PivotsRepo.consultasCargadas(widget.repo.sesion);
    if (cargadas != null) {
      _consultasPivots = cargadas.$1;
    } else {
      _cargarConsultasPivots();
    }
  }

  Future<void> _cargarConsultasPivots() async {
    try {
      final (l, _) = await PivotsRepo.consultas(widget.repo.sesion);
      if (mounted) setState(() => _consultasPivots = l);
    } catch (_) {}
  }

  /// ¿Queda algún Pivot a quien escribir? (Victor, 2026-12-16): no se sugiere
  /// a quien mira ni a la persona cuya ficha se está viendo.
  bool get _hayConsultas {
    final l = _consultasPivots;
    if (l == null) return false;
    final yo = (widget.repo.sesion.nombre ?? '').toLowerCase();
    final viendo = widget.p.username.toLowerCase();
    return l.any((x) {
      final u = x.username.toLowerCase();
      return u != yo && u != viendo;
    });
  }

  Future<void> _hacer(Future<void> Function() f, String ok) async {
    setState(() => _ocupado = true);
    final m = Avisos(context);
    try {
      await f();
      m.mostrar(ok);
    } catch (e) {
      m.mostrar(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  String _textoViaje(Integrante p) {
    final d = p.viajeDesde, h = p.viajeHasta;
    if (d == null && h == null) return 'De viaje';
    if (d == null) return 'De viaje hasta el ${Fechas.corta(h!)}';
    if (h == null) return 'De viaje desde el ${Fechas.corta(d)}';
    return 'De viaje del ${Fechas.corta(d)} al ${Fechas.corta(h)}';
  }

  /// Automático (según puntos) o fijo en un equipo de la liga.
  Future<void> _elegirEquipo() async {
    final p = widget.p;
    // Equipos de la liga con sus reglas: sin reglas no existe «Automático»
    // (Victor, 2026-12-15).
    List<Map<String, dynamic>> filas = const [];
    try {
      final r = await widget.repo.sesion.api.get('getTiers', {'adminToken': widget.repo.sesion.adminToken});
      filas = [
        for (final t in ((r['tiers'] as List?) ?? const []))
          if (t is Map) Map<String, dynamic>.from(t),
      ];
    } catch (_) {}
    if (filas.isEmpty) {
      filas = [for (final t in widget.repo.tiers.values) Map<String, dynamic>.from(t)];
    }
    if (!mounted) return;
    final equipos = [for (final t in filas) '${t['nombre']}'];
    if (equipos.isEmpty) {
      Avisos(context).mostrar('No se pudieron cargar los equipos. Revisa tu conexión.', error: true);
      return;
    }
    final conReglas = _ligaConReglasDeEquipo(filas);
    final v = await abrirHoja<String>(
      context,
      builder: (h) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Equipo de ${p.nombreMostrar}', style: Theme.of(h).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            ),
            if (conReglas)
              ListTile(
                leading: const Icon(Symbols.auto_mode_rounded),
                title: const Text('Automático'),
                subtitle: const Text('Sube o baja según los requisitos de cada equipo'),
                trailing: p.tierModo == 'auto' ? Icon(Symbols.check_rounded, color: h.pivot.marcaTexto) : null,
                onTap: () => Navigator.of(h).pop(''),
              ),
            for (final e in equipos)
              ListTile(
                leading: const Icon(Symbols.push_pin_rounded),
                title: Text(conReglas ? 'Fijo en $e' : 'En $e'),
                trailing: (conReglas ? (p.tierModo != 'auto' && p.categoria == e) : p.categoria == e)
                    ? Icon(Symbols.check_rounded, color: h.pivot.marcaTexto)
                    : null,
                onTap: () => Navigator.of(h).pop(e),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (v == null || !mounted) return;
    await _hacer(() => widget.repo.cambiarTier(p, v.isEmpty ? 'auto' : 'fijo', equipo: v), 'Equipo actualizado');
  }

  /// Cupón manual: elegir el % o quitarlo.
  Future<void> _elegirDescuento(Integrante p) async {
    final pct = await abrirHoja<int>(
      context,
      builder: (h) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Descuento para ${p.nombreMostrar}', style: Theme.of(h).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('Se aplica solo en su próximo pago y se usa una vez. Le llega un aviso.', style: TextStyle(color: h.pivot.textoSecundario)),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final n in const [10, 15, 25, 50, 100])
                    ChoiceChip(label: Text(n == 100 ? 'Gratis' : '$n %'), selected: p.cuponDescuento == n, onSelected: (_) => Navigator.of(h).pop(n)),
                ],
              ),
              if (p.cuponDescuento != null) ...[
                const SizedBox(height: 8),
                TextButton(onPressed: () => Navigator.of(h).pop(0), child: const Text('Quitar descuento')),
              ],
            ],
          ),
        ),
      ),
    );
    if (pct == null) return;
    await _hacer(() => widget.repo.cuponDescuento(p, pct), pct == 0 ? 'Descuento quitado' : 'Descuento de $pct % listo');
  }

  /// Subsección propia (Victor, 2026-11-21): abre al instante y registra la
  /// mensualidad de uno o varios meses (Victor, 2026-12-12).
  Future<void> _registrarPago() async {
    final ok = await SubAjustes.abrir<bool>(context, RegistrarPagoScreen(repo: widget.repo, persona: widget.p));
    if (ok == true && mounted) Avisos(context).mostrar('Pago registrado');
  }

  Future<void> _noPagaMes() async {
    final p = widget.p;
    // Subsección en vez de panel (QA Victor, 2026-12-03): en el teléfono los
    // meses de abajo quedaban fuera de vista.
    final mes = await SubAjustes.abrir<DateTime>(context, _NoPagaMesScreen(repo: widget.repo, p: p));
    if (mes == null || !mounted) return;
    if (!await _confirmar(
      '¿No paga ${Fechas.mes(mes)} ${mes.year}?',
      '${p.nombreMostrar} no deberá la cuota de ese mes. Queda registrado en su historial.',
      'Confirmar',
    )) {
      return;
    }
    await _hacer(() => widget.repo.noPagaMes(p, mes), 'Listo: no paga ${Fechas.mes(mes)} ${mes.year}');
  }

  Future<void> _marcarViaje() async {
    final hoy = Fechas.hoy();
    // Como pantalla en el mismo navegador (Victor, 2026-11-21): el gesto de
    // volver cierra el calendario y deja la ficha donde estaba.
    final r = await Navigator.of(context).push<DateTimeRange>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => DateRangePickerDialog(
          firstDate: hoy.subtract(const Duration(days: 60)),
          lastDate: hoy.add(const Duration(days: 365)),
          initialDateRange: DateTimeRange(start: hoy, end: hoy.add(const Duration(days: 7))),
          helpText: 'Fechas del viaje',
          saveText: 'Guardar',
        ),
      ),
    );
    if (r == null || !mounted) return;
    setState(() => _ocupado = true);
    final m = Avisos(context);
    try {
      final aviso = await widget.repo.marcarViaje(widget.p, r.start, r.end);
      m.mostrar(aviso ?? 'Viaje guardado');
    } catch (e) {
      m.mostrar(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  static const _estados = {
    'Activx': (Symbols.directions_run_rounded, 'Entrena con normalidad.'),
    'Ausente': (Symbols.event_busy_rounded, 'Fuera por un tiempo.'),
    'Lesionadx': (Symbols.healing_rounded, 'En recuperación de una lesión.'),
    'Enfermedad': (Symbols.sick_rounded, 'Fuera por enfermedad.'),
    'Situación personal': (Symbols.support_rounded, 'Situación personal o fuerza mayor.'),
    'Otro': (Symbols.more_horiz_rounded, 'Fuera por otro motivo.'),
  };

  Future<void> _elegirEstado() async {
    final p = widget.p;
    // Solo los estados encendidos y el texto de congelar según Reglas → Estados,
    // lo mismo que lee el servidor (Victor, 2026-12-10).
    final cfg = ConfigLiga.de(widget.repo.sesion);
    final visibles = [
      for (final x in _estados.entries)
        if (cfgEstado(cfg, x.key)['activo'] != false || x.key == p.estado) x,
    ];
    // Según si la liga usa reglas para subir o bajar de equipo (Victor,
    // 2026-12-15): la explicación de abajo cambia con eso.
    if (widget.repo.tiers.isEmpty) {
      await widget.repo.cargarEquipos();
      if (!mounted) return;
    }
    final conReglas = _ligaConReglasDeEquipo(widget.repo.tiers.values);
    final e = await abrirHoja<String>(
      context,
      builder: (c) {
        final pal = c.pivot;
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text('Estado de ${p.nombreMostrar}', style: Theme.of(c).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                ),
                for (final x in visibles)
                  ListTile(
                    leading: Icon(x.value.$1, color: x.key == p.estado ? pal.marcaTexto : pal.textoSecundario),
                    title: Text(conPronombres(x.key, p.pronombres), style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(x.value.$2),
                    trailing: x.key == p.estado ? Icon(Symbols.check_rounded, color: pal.marcaTexto) : null,
                    onTap: () => Navigator.of(c).pop(x.key),
                  ),
                // El viaje va dentro de Estado, con sus fechas (Victor, 2026-12-09).
                const SizedBox(height: 8),
                ListTile(
                  leading: Icon(Symbols.flight_takeoff_rounded, color: p.deViaje ? pal.marcaTexto : pal.textoSecundario),
                  title: Text(p.deViaje ? 'Cambiar las fechas del viaje' : 'De viaje', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('De viaje por un tiempo definido'),
                  trailing: p.deViaje ? Icon(Symbols.check_rounded, color: pal.marcaTexto) : null,
                  onTap: () => Navigator.of(c).pop('__viaje__'),
                ),
                // Los estados y el cambio de equipo (Victor, 2026-12-15): antes
                // era un párrafo suelto debajo de la lista; ahora va en tarjeta.
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: BannerAyuda(
                    clave: 'ficha_estados',
                    titulo: '¿Cómo funcionan los estados?',
                    texto: conReglas
                        ? 'Mientras la persona tenga un estado distinto de Activx y de Ausente, su equipo no cambia. Ausente es el único estado en el que el equipo puede cambiar.'
                        : 'Esta liga no usa reglas para subir o bajar de equipo, así que estos estados no cambian el equipo de la persona.',
                    pasos: const [
                      (
                        Symbols.directions_run_rounded,
                        'Sin importar su estado, si la persona asiste a un evento tarde o a horario pasa automáticamente a Activx.',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (e == null || !mounted) return;
    if (e == '__viaje__') {
      await _marcarViaje();
      return;
    }
    if (e == p.estado) return;
    if (!await _confirmar('¿Cambiar el estado?', '${p.nombreMostrar} pasa de ${p.estadoMostrar} a ${conPronombres(e, p.pronombres)}.', 'Cambiar')) return;
    await _hacer(() => widget.repo.cambiarEstado(p, e), 'Estado actualizado');
  }

  Future<void> _cambiarPersonal(bool si) async {
    final p = widget.p;
    // Sin "a pagar cuota" si su equipo no cobra cuota mensual (Victor, 2026-12-10).
    final pagaCuota = !const {'clase', 'sin_cobro'}.contains('${ConfigLiga.de(widget.repo.sesion).cobroEquipo(p.categoria)['modo']}');
    final ok = await _confirmar(
      si ? '¿Pasar a Personal de liga?' : '¿Quitar de Personal de liga?',
      si
          ? '${p.nombreMostrar} deja de estar en un equipo, no paga cuota y no suma puntos. Sus puntos ya ganados no cambian.'
          : '${p.nombreMostrar} vuelve a su equipo${pagaCuota ? ', a pagar cuota' : ''} y a sumar puntos.',
      si ? 'Pasar' : 'Quitar',
    );
    if (!ok) return;
    await _hacer(() => widget.repo.cambiarPersonalLiga(p, si), si ? 'Ahora es Personal de liga' : 'Ya no es Personal de liga');
  }

  Future<bool> _confirmar(String titulo, String texto, String si) async {
    final r = await mostrarDialogo<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: Text(si)),
        ],
      ),
    );
    return r == true;
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pivot;
    final p = widget.p;
    final repo = widget.repo;
    // Con soloVer (no es Pivot) todo se ve igual, pero nada se puede tocar
    // (Victor, 2026-12-09).
    final puede = !widget.soloVer && !_ocupado;
    // Los equipos que cobran por mes (o que no cobran) no usan la clase gratis
    // suelta: el cupón no aplica (Victor, 2026-12-09).
    final cfg = ConfigLiga.de(repo.sesion);
    final modo = '${cfg.cobroEquipo(p.categoria)['modo']}';
    final pagaPorMes = const {'mes', 'elige', 'segun_equipamiento', 'sin_cobro'}.contains(modo);
    // Cuota, descuento y pagos según el cobro de su equipo (Victor, 2026-12-10):
    // sin cobro o personal de liga no pagan cuota.
    final sinCobro = modo == 'sin_cobro';
    final cuotaAplica = !sinCobro && !p.personalLiga;
    // "Equipo congelado" solo si la liga deja ese estado congelando (Victor, 2026-12-10).
    final congelado = p.estado != 'Activx' && cfgEstado(cfg, p.estado)['congela'] == true;
    // Sin reglas de subir o bajar de equipo no se muestra «Automático»
    // (Victor, 2026-12-15).
    final conReglasEquipo = _ligaConReglasDeEquipo(widget.repo.tiers.values);
    return Material(
      color: pal.tarjeta,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      clipBehavior: Clip.antiAlias,
      // Siempre abierta y sin título (Victor, 2026-11-07).
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: AnimatedOpacity(
          duration: Movimiento.corto,
          opacity: _ocupado ? 0.5 : 1,
          child: IgnorePointer(
            ignoring: _ocupado,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.soloVer)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Symbols.lock_outline_rounded, size: 16, color: pal.textoSecundario),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Solo un Pivot puede cambiar esto. Habla con quien gestiona la liga.',
                            style: TextStyle(fontSize: 12.5, height: 1.3, color: pal.textoSecundario),
                          ),
                        ),
                      ],
                    ),
                  ),
                // Personal de liga (Victor, 2026-11-27): sin equipo, cuota ni puntos.
                Text('Equipo', style: TextStyle(fontSize: 13, color: pal.textoSecundario)),
                const SizedBox(height: 6),
                // Equipos de la liga, no fijos (Victor, 2026-11-17).
                Material(
                  color: pal.suave,
                  borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                    onTap: puede ? _elegirEquipo : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          Icon(p.tierModo == 'auto' && conReglasEquipo ? Symbols.auto_mode_rounded : Symbols.push_pin_rounded, color: pal.sobreSuave),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              conReglasEquipo
                                  ? (p.tierModo == 'auto' ? 'Automático · ahora en ${p.categoria}' : 'Fijo en ${p.categoria}')
                                  : 'En ${p.categoria}',
                              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: pal.sobreSuave),
                            ),
                          ),
                          Icon(Symbols.unfold_more_rounded, color: pal.sobreSuave),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Selector tipo desplegable (más claro que las pills) y con
                // confirmación: no se cambia por accidente (Victor, 2026-11-07).
                // "De viaje" se marca abajo con fechas.
                Text('Estado', style: TextStyle(fontSize: 13, color: pal.textoSecundario)),
                const SizedBox(height: 6),
                Material(
                  color: pal.suave,
                  borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                    onTap: puede ? _elegirEstado : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          Icon(_estados[p.estado]?.$1 ?? Symbols.flight_takeoff_rounded, color: pal.sobreSuave),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              p.estadoMostrar,
                              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: pal.sobreSuave),
                            ),
                          ),
                          Icon(Symbols.unfold_more_rounded, color: pal.sobreSuave),
                        ],
                      ),
                    ),
                  ),
                ),
                // Sin "vuelve sola" y solo con estados que congelan (Victor, 2026-12-10).
                AnimatedSize(
                  duration: Movimiento.medio,
                  curve: Movimiento.curva,
                  alignment: Alignment.topCenter,
                  child: congelado
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Symbols.ac_unit_rounded, size: 16, color: pal.textoSecundario),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Equipo congelado: no sube ni baja mientras dure. Si viene a un entrenamiento, vuelve a Activx de forma automática.',
                                  style: TextStyle(fontSize: 12.5, height: 1.35, color: pal.textoSecundario),
                                ),
                              ),
                            ],
                          ),
                        )
                      : const SizedBox(width: double.infinity),
                ),
                const SizedBox(height: 4),
                // Paga cuota y descuento solo si su equipo cobra y no es personal
                // de liga (Victor, 2026-12-10).
                AnimatedSize(
                  duration: Movimiento.medio,
                  curve: Movimiento.curva,
                  alignment: Alignment.topCenter,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (p.personalLiga)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text('El personal de liga no paga cuota.', style: TextStyle(fontSize: 13.5, color: pal.textoSecundario)),
                        ),
                      if (cuotaAplica)
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Paga cuota'),
                          value: !p.exentaCuota,
                          onChanged: puede ? (v) => _hacer(() => repo.cambiarPagaCuota(p, v), v ? 'Ahora paga cuota' : 'Ya no paga cuota') : null,
                        ),
                      // Descuento, después de Paga cuota (Victor, 2026-12-09).
                      if (cuotaAplica && !p.exentaCuota)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Symbols.local_offer_rounded, color: pal.marcaTexto),
                          title: Text(p.cuponDescuento == null ? 'Dar un descuento' : 'Descuento de ${p.cuponDescuento} %'),
                          subtitle: Text(p.cuponDescuento == null ? 'Para su próximo pago, una sola vez' : 'Se aplica en su próximo pago'),
                          trailing: const Icon(Symbols.chevron_right_rounded),
                          onTap: puede ? () => _elegirDescuento(p) : null,
                        ),
                    ],
                  ),
                ),
                // Fondos de viaje: solo si su equipo los recibe o es personal de
                // liga con fondos activados; un Pivot marca si no los quiere
                // (Victor, 2026-12-10). Rige desde hoy.
                if (repo.tiers[p.categoria]?['califica_fondos_viaje'] == true || (p.personalLiga && periodoActivo(cfg.reglas['personalFondos'])))
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: !p.sinFondosViaje,
                    onChanged: puede
                        ? (v) => _hacer(() => repo.cambiarFondosViaje(p, v), v ? 'Vuelve a recibir fondos de viaje' : 'Ya no recibe fondos de viaje')
                        : null,
                    secondary: Icon(Symbols.flight_takeoff_rounded, color: pal.marcaTexto),
                    title: const Text('Recibe fondos de viaje'),
                    subtitle: const Text('Desde hoy; los fondos ya armados no cambian'),
                  ),
                // Sin Pro: personal de liga, equipo técnico y más Pivots con
                // candado (Victor, 19-12-2026).
                if (!esPro(repo.sesion))
                  for (final f in const [FuncionPro.roles, FuncionPro.pivots])
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(f.icono, color: pal.marcaTexto),
                      title: Text(f == FuncionPro.roles ? 'Personal de liga y equipo técnico' : 'Nombrar Pivot'),
                      trailing: const EtiquetaPro(),
                      onTap: () => abrirCandadoPro(context, f, sesion: repo.sesion),
                    ),
                // Personal de liga junto a Nombrar Pivot (Victor, 2026-12-09).
                if (esPro(repo.sesion))
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: p.personalLiga,
                    onChanged: puede ? _cambiarPersonal : null,
                    secondary: Icon(Symbols.badge_rounded, color: pal.marcaTexto),
                    title: const Text('Personal de liga'),
                    subtitle: Text(
                      periodoActivo(cfg.reglas['personalPuntos'])
                          ? 'No juega: sin equipo y sin cuota. Suma puntos por asistencia y puede confirmar asistencia.'
                          : 'No juega: sin equipo, sin cuota y sin puntos. Puede confirmar asistencia.',
                    ),
                  ),
                // Personal técnico, junto a Nombrar Pivot (Victor, 2026-12-09).
                if (esPro(repo.sesion))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Symbols.sports_rounded, color: pal.marcaTexto),
                    title: Text(p.funcionesTecnicas.isNotEmpty ? 'Personal técnico' : 'Nombrar personal técnico'),
                    subtitle: Text(p.funcionesTecnicas.isNotEmpty ? 'Entrena, evalúa y arma planes de su equipo' : 'Podrá evaluar y armar planes'),
                    trailing: Switch(
                      value: p.funcionesTecnicas.isNotEmpty,
                      onChanged: puede ? (v) => _hacer(() => repo.cambiarTecnico(p, v), v ? 'Ahora es personal técnico' : 'Ya no es personal técnico') : null,
                    ),
                  ),
                // Acceso de Pivot (Victor, 2026-11-13): se gestiona en Mi Liga →
                // Pivots y permisos; aquí queda solo un atajo.
                if (esPro(repo.sesion))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Symbols.admin_panel_settings_rounded, color: pal.marcaTexto),
                    title: Text(p.esAdminMiembro ? 'Pivot' : 'Nombrar Pivot'),
                    subtitle: Text(
                      p.esAdminMiembro ? 'Ver sus áreas y permisos' : (p.email.isEmpty ? 'Necesita un correo para ser Pivot' : 'Elegir qué áreas gestiona'),
                    ),
                    trailing: const Icon(Symbols.chevron_right_rounded),
                    enabled: puede && (p.esAdminMiembro || p.email.isNotEmpty),
                    onTap: puede
                        ? () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => PivotsScreen(sesion: repo.sesion, persona: p),
                              ),
                            );
                            repo.cargar(forzar: true);
                          }
                        : null,
                  ),

                // Viaje: se marca desde Estado; acá solo queda cancelarlo si
                // está de viaje (Victor, 2026-12-09).
                if (p.deViaje)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Symbols.flight_takeoff_rounded, color: pal.marcaTexto),
                    title: Text(_textoViaje(p)),
                    trailing: TextButton(
                      onPressed: puede
                          ? () async {
                              if (!await _confirmar(
                                '¿Cancelar el viaje?',
                                conPronombres('${p.nombreMostrar} vuelve a quedar Activx.', p.pronombres),
                                'Cancelar viaje',
                              )) {
                                return;
                              }
                              await _hacer(() => repo.cancelarViaje(p), 'Viaje cancelado');
                            }
                          : null,
                      child: const Text('Cancelar'),
                    ),
                  ),
                // Pagos desde la ficha (etapa 3, Victor 2026-11-12). Sin cobro no
                // hay pagos; "No paga un mes" solo con cuota mensual (Victor, 2026-12-10).
                if (!p.exentaCuota && !sinCobro) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Symbols.payments_rounded, color: pal.marcaTexto),
                    title: const Text('Registrar pago'),
                    subtitle: const Text('Cuota pagada en efectivo, De Una o transferencia.'),
                    onTap: puede ? _registrarPago : null,
                  ),
                  if (!p.personalLiga && const {'mes', 'elige', 'segun_equipamiento'}.contains(modo))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Symbols.event_busy_rounded, color: pal.marcaTexto),
                      title: const Text('No paga un mes'),
                      subtitle: const Text('Excepción de ese mes. Queda en su historial.'),
                      onTap: puede ? _noPagaMes : null,
                    ),
                ],
                // Ver y registrar en una subsección (Victor, 2026-11-21).
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Symbols.add_task_rounded, color: pal.marcaTexto),
                  title: const Text('Asistencias externas'),
                  // El personal de liga no suma puntos (Victor, 2026-12-10).
                  subtitle: Text(p.personalLiga ? 'Entrenamientos fuera de la liga.' : 'Entrenamientos fuera de la liga. Suman puntos de asistencia.'),
                  trailing: const Icon(Symbols.chevron_right_rounded),
                  onTap: puede ? () => SubAjustes.abrir<void>(context, _ExternasScreen(repo: widget.repo, p: widget.p)) : null,
                ),
                // Consultas o dudas (Victor, 2026-12-09): siempre activo, para
                // cualquier persona; abre la lista de Pivots con sus áreas.
                // Sin nadie a quien escribir no se muestra (Victor, 2026-12-16).
                Plegable(
                  abierto: _hayConsultas,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 4),
                    child: Material(
                      color: pal.suave,
                      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: Icon(Symbols.help_outline_rounded, color: pal.marcaTexto),
                        title: const Text('¿Consultas o dudas?', style: TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: const Text('Si crees que algo está mal o necesitas ayuda con algún ajuste, puedes contactar al Pivot que corresponda.'),
                        trailing: const Icon(Symbols.chevron_right_rounded),
                        onTap: () => _abrirConsultas(context, repo, widget.p.username),
                      ),
                    ),
                  ),
                ),
                // Clase gratis de bienvenida (web "Cupones", Victor 2026-11-14).
                // Ni personal de liga, ni exentx, ni con el cupón apagado en la liga (Victor, 2026-12-10).
                // Con el cupón apagado se ve si ya tiene una: las ya dadas se conservan (Victor, 2026-12-11).
                if (!pagaPorMes && !p.personalLiga && !p.exentaCuota && (cfg.cuponBienvenida || p.cuponDisponible))
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(Symbols.local_activity_rounded, color: pal.marcaTexto),
                    title: const Text('Clase gratis disponible'),
                    subtitle: const Text('Cupón de bienvenida para reservar una clase sin pagar.'),
                    // Cambia al instante y se guarda detrás (Victor, 2026-11-21: tardaba).
                    value: _cupon ?? p.cuponDisponible,
                    onChanged: puede
                        ? (v) async {
                            setState(() => _cupon = v);
                            final m = Avisos(context);
                            try {
                              await repo.cambiarCupon(p, v);
                              m.mostrar(v ? 'Tiene una clase gratis' : 'Ya no tiene clase gratis');
                            } catch (e) {
                              if (mounted) setState(() => _cupon = !v);
                              m.mostrar(e.toString(), error: true);
                            }
                          }
                        : null,
                  ),
                // Archivar solo con inactividad (Victor, 2026-11-07); el
                // servidor además lo impide con reservas o cuotas activas.
                if (p.inactivx && !repo.esYo(p))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Symbols.archive_rounded, color: pal.marcaTexto),
                    title: Text('Archivar a ${p.nombreMostrar}', style: TextStyle(color: pal.marcaTexto)),
                    subtitle: const Text('Deja de aparecer en Liga. Su historial se conserva y, si vuelve a ingresar, sale de archivo y queda activx.'),
                    onTap: puede
                        ? () async {
                            final nav = Navigator.of(context);
                            if (!await _confirmar('¿Archivar?', 'No se puede archivar si tiene reservas activas o cuotas pendientes.', 'Archivar')) return;
                            await _hacer(() => repo.archivar(p), conPronombres('Archivadx', p.pronombres));
                            if (repo.persona(p.username) == null) nav.pop();
                          }
                        : null,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Asistencias externas de una persona: la lista (con borrar) y registrar
/// una nueva, en la misma subsección (Victor, 2026-11-21).
class _ExternasScreen extends StatefulWidget {
  const _ExternasScreen({required this.repo, required this.p});
  final EquipoRepo repo;
  final Integrante p;

  @override
  State<_ExternasScreen> createState() => _ExternasScreenState();
}

class _ExternasScreenState extends State<_ExternasScreen> {
  List<Map<String, dynamic>>? _l;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final l = await widget.repo.asistenciasExternas(widget.p);
      if (mounted) setState(() => _l = l);
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'No se pudieron cargar. Revisa tu conexión.');
    }
  }

  void _aviso(String t, {bool error = false}) => Avisos(context).mostrar(t, error: error);

  Future<void> _nueva() async {
    final res = await abrirFormulario<(DateTime, String)>(context, builder: (_) => const _HojaAsistenciaExterna());
    if (res == null) return;
    try {
      await widget.repo.registrarAsistenciaExterna(widget.p, res.$1, res.$2);
      _aviso('Asistencia externa registrada');
      await _cargar();
    } catch (e) {
      _aviso(e.toString(), error: true);
    }
  }

  Future<void> _borrar(Map<String, dynamic> x) async {
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('¿Borrar esta asistencia externa?'),
        content: const Text('Se le restan los puntos de asistencia de ese mes.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Borrar')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.repo.eliminarAsistenciaExterna('${x['idEvento']}');
      setState(() => _l?.remove(x));
      _aviso('Asistencia externa borrada');
    } catch (e) {
      _aviso(e is ApiException ? e.message : 'No se pudo borrar.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final l = _l;
    return Scaffold(
      // El contenido pasa por detrás de la barra (Victor, 2026-12-11).
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(title: const Text('Asistencias externas')),
      body: SafeArea(
        top: false,
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, aireArriba(context), 20, aireAbajo(context)),
          children: [
            Text(
              'Entrenamientos de ${widget.p.nombreMostrar} fuera de la liga. Borrar una le resta los puntos de ese mes.',
              style: TextStyle(color: p.textoSecundario),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: _nueva,
              icon: const Icon(Symbols.add_rounded),
              label: const Text('Registrar asistencia externa'),
            ),
            const SizedBox(height: 12),
            if (_error != null)
              Text(_error!, style: TextStyle(color: p.marcaTexto))
            else if (l == null)
              const Padding(padding: EdgeInsets.all(8), child: EsqueletoFilas(filas: 3))
            else if (l.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text('No tiene asistencias externas.', style: TextStyle(color: p.textoSecundario)),
              )
            else
              for (final x in l)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Symbols.event_available_rounded, color: p.marcaTexto),
                  title: Text(DateTime.tryParse('${x['fecha']}') == null ? '${x['fecha']}' : Fechas.corta(DateTime.parse('${x['fecha']}'))),
                  subtitle: '${x['lugar'] ?? ''}'.isEmpty ? null : Text('${x['lugar']}'),
                  trailing: IconButton(tooltip: 'Borrar', icon: const Icon(Symbols.delete_outline_rounded), onPressed: () => _borrar(x)),
                ),
          ],
        ),
      ),
    );
  }
}

/// Fecha (hasta hoy) y lugar (opcional, 60 caracteres) de una asistencia externa.
class _HojaAsistenciaExterna extends StatefulWidget {
  const _HojaAsistenciaExterna();

  @override
  State<_HojaAsistenciaExterna> createState() => _HojaAsistenciaExternaState();
}

class _HojaAsistenciaExternaState extends State<_HojaAsistenciaExterna> {
  DateTime? _fecha;
  final _lugar = TextEditingController();

  @override
  void dispose() {
    _lugar.dispose();
    super.dispose();
  }

  Future<void> _elegirFecha() async {
    final hoy = Fechas.hoy();
    final f = await elegirFecha(context: context, firstDate: DateTime(hoy.year - 1, hoy.month, hoy.day), lastDate: hoy, initialDate: _fecha);
    if (f != null) setState(() => _fecha = f);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Asistencia externa', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _elegirFecha,
            icon: const Icon(Symbols.calendar_today_rounded, size: 18),
            label: Text(_fecha == null ? 'Elegir fecha' : Fechas.corta(_fecha!)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _lugar,
            maxLength: 60,
            decoration: const InputDecoration(labelText: 'Lugar (opcional)'),
          ),
          const SizedBox(height: 8),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: _fecha == null ? null : () => Navigator.of(context).pop((_fecha!, _lugar.text)),
            child: const Text('Registrar'),
          ),
        ],
      ),
    );
  }
}

/// Elegir el mes que no paga (QA Victor, 2026-12-03): subsección con scroll.
/// Últimos 6 meses, este y los próximos 6, con su estado: un mes pagado no se
/// puede elegir. Sin pregunta ni subtítulo (Victor, 2026-12-17); debajo de cada
/// mes ya cerrado y que se puede elegir va la guía de si corresponde pagar.
class _NoPagaMesScreen extends StatelessWidget {
  const _NoPagaMesScreen({required this.repo, required this.p});
  final EquipoRepo repo;
  final Integrante p;

  /// Texto de la guía que devuelve `adminMesesCuota` (Victor, 2026-12-17).
  static String _textoGuia(String guia) => switch (guia) {
    'no_asistio' => 'No asistió',
    'gracia' => 'Usó clase de gracia pero no vino el resto del mes',
    'debe' => 'Debe pagar',
    _ => '',
  };

  @override
  Widget build(BuildContext context) {
    final pal = context.pivot;
    final hoy = Fechas.hoy();
    final mesActual = DateTime(hoy.year, hoy.month);
    String clave(DateTime m) => '${m.year}-${m.month.toString().padLeft(2, '0')}';
    Widget subtitulo(MesCuota? d, DateTime m) {
      final estado = switch (d?.estado) {
        'pagado' => 'Pagado',
        'no_paga' => 'No paga',
        'en_revision' => 'En revisión',
        _ => null,
      };
      // La guía solo va en meses ya cerrados que se pueden elegir (Victor, 2026-12-17).
      final puedeGuia = m.isBefore(mesActual) && d?.estado != 'pagado' && d?.estado != 'no_paga';
      final guia = puedeGuia ? _textoGuia(d?.guia ?? '') : '';
      if (estado == null && guia.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (estado != null) Text(estado),
          if (guia.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(guia, style: TextStyle(fontSize: 12.5, height: 1.3, color: pal.textoSecundario)),
            ),
        ],
      );
    }

    return Scaffold(
      // El contenido pasa por detrás de la barra (Victor, 2026-12-11).
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(title: const Text('No paga un mes')),
      body: SafeArea(
        top: false,
        bottom: false,
        child: FutureBuilder<Map<String, MesCuota>>(
          future: repo.mesesCuotaDetalle(p),
          builder: (context, f) {
            if (f.connectionState != ConnectionState.done) {
              return Esqueleto(forma: FormaEsqueleto.ajustes, arriba: aireArriba(context));
            }
            final meses = f.data ?? const <String, MesCuota>{};
            return ListView(
              padding: EdgeInsets.fromLTRB(20, aireArriba(context), 20, aireAbajo(context)),
              children: [
                if (f.hasError)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('No se pudo ver qué meses tiene pagados.', style: TextStyle(color: pal.textoSecundario)),
                  ),
                for (final m in RegistrarPagoScreen.meses())
                  switch (meses[clave(m)]?.estado) {
                    'pagado' => ListTile(
                      contentPadding: EdgeInsets.zero,
                      enabled: false,
                      leading: const Icon(Symbols.check_rounded),
                      title: Text(Fechas.mesAnio(m)),
                      subtitle: subtitulo(meses[clave(m)], m),
                    ),
                    'no_paga' => ListTile(
                      contentPadding: EdgeInsets.zero,
                      enabled: false,
                      leading: const Icon(Symbols.event_busy_rounded),
                      title: Text(Fechas.mesAnio(m)),
                      subtitle: subtitulo(meses[clave(m)], m),
                    ),
                    _ => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Symbols.calendar_month_rounded, color: pal.marcaTexto),
                      title: Text(Fechas.mesAnio(m)),
                      subtitle: subtitulo(meses[clave(m)], m),
                      trailing: const Icon(Symbols.chevron_right_rounded),
                      onTap: () => Navigator.of(context).pop(m),
                    ),
                  },
              ],
            );
          },
        ),
      ),
    );
  }
}

/// «Funciones de Pivot» siempre abierto dentro de la ficha (Victor, 2026-12-09):
/// cualquier persona ve qué se puede gestionar de esta ficha y quién lo hace;
/// si quien mira no es Pivot, los controles quedan deshabilitados. Antes era un
/// acordeón que solo veían los Pivots, y al salir las estadísticas de la ficha
/// el bloque tenía que quedar a la vista de todxs.
class _FuncionesPivot extends StatelessWidget {
  const _FuncionesPivot({required this.repo, required this.p});
  final EquipoRepo repo;
  final Integrante p;

  @override
  Widget build(BuildContext context) {
    // Sin título ni subtítulo (Victor, 2026-12-09): la ficha ya se entiende.
    return _Administracion(repo: repo, p: p, soloVer: !repo.esAdmin);
  }
}

/// A quién preguntar (Victor, 2026-12-09): una tarjeta por cada Pivot de la liga
/// con lo que gestiona y cómo escribirle. Los Pivots salen de
/// `PivotsRepo.listar()`, la misma consulta de `PivotsScreen` (no hay otra); el
/// teléfono y el correo, de su ficha en la lista de equipo que ya está cargada.
/// Lista de Pivots para preguntar, en una hoja (Victor, 2026-12-09). Solo
/// opciones: no se escribe nada.
void _abrirConsultas(BuildContext context, EquipoRepo repo, String excluir) {
  final p = context.pivot;
  abrirHoja<void>(
    context,
    builder: (c) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('¿Consultas o dudas?', style: Theme.of(c).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('Escríbele al Pivot que tenga el área que necesitas.', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: _ContactoPivots(repo: repo, enHoja: true, excluir: excluir),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ContactoPivots extends StatefulWidget {
  const _ContactoPivots({required this.repo, this.enHoja = false, this.excluir});
  final EquipoRepo repo;

  /// Dentro de la hoja de consultas: sin el título ni el texto de arriba.
  final bool enHoja;

  /// Usuario de la persona cuya ficha se está viendo: no se sugiere a sí misma
  /// (Victor, 2026-12-16).
  final String? excluir;

  @override
  State<_ContactoPivots> createState() => _ContactoPivotsState();
}

class _ContactoPivotsState extends State<_ContactoPivots> {
  List<PivotInfo>? _pivots;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    widget.repo.addListener(_refrescar);
    // Si la lista de equipo todavía no está, se pide acá; EquipoRepo la guarda.
    widget.repo.cargar();
    final cargadas = PivotsRepo.consultasCargadas(widget.repo.sesion);
    if (cargadas != null) {
      _pivots = cargadas.$1;
    } else {
      _cargar();
    }
  }

  @override
  void dispose() {
    widget.repo.removeListener(_refrescar);
    super.dispose();
  }

  void _refrescar() {
    if (mounted) setState(() {});
  }

  Future<void> _cargar() async {
    try {
      final (l, _) = await PivotsRepo.consultas(widget.repo.sesion);
      if (mounted) setState(() => _pivots = l);
    } catch (_) {
      // Sin esto la ficha se ve igual: las tarjetas de contacto son un extra.
      if (mounted) setState(() => _error = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pivot;
    final s = widget.repo.sesion;
    final l = _pivots;
    if (_error || (l != null && l.isEmpty)) return const SizedBox.shrink();
    // Sin tarjeta para quien mira ni para la persona que se está viendo
    // (Victor, 2026-12-16): a sí mismx no hace falta escribirle.
    final yo = (s.nombre ?? '').toLowerCase();
    final excluir = (widget.excluir ?? '').toLowerCase();
    final otros = l == null
        ? null
        : [
            for (final x in l)
              if (x.username.toLowerCase() != yo && x.username.toLowerCase() != excluir) x,
          ];
    if (otros != null && otros.isEmpty) return const SizedBox.shrink();
    final canal = ConfigLiga.de(s);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.enHoja)
          // Título y explicación en una tarjeta informativa (Victor, 2026-12-17).
          Padding(
            padding: const EdgeInsets.only(top: 22),
            child: const BannerAyuda(
              clave: 'ficha.a_quien_preguntar',
              titulo: 'A quién preguntar',
              texto: 'Quienes gestionan la liga, con lo que puede resolver cada persona. Escríbele a la que tenga el área que necesitas.',
            ),
          ),
        if (otros == null)
          // Skeleton en vez de la rueda de carga (Victor, 2026-12-17).
          const EsqueletoFilas(filas: 2)
        else
          for (final x in otros) _tarjeta(context, pal, canal, x),
      ],
    );
  }

  Widget _tarjeta(BuildContext context, PivotPaleta pal, ConfigLiga canal, PivotInfo x) {
    final per = widget.repo.persona(x.username);
    final tel = per?.telefono ?? '';
    final completo = tel.isEmpty
        ? ''
        : '+${(per!.prefijo.isEmpty ? Paises.porCodigo(canal.pais).prefijo : per.prefijo)}${tel.startsWith('0') ? tel.substring(1) : tel}';
    final correo = per?.email ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: pal.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  AvatarPersona(nombre: x.nombre, foto: x.foto, tamano: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          x.nombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: pal.texto),
                        ),
                        Text(
                          x.principal ? 'Pivot principal · todas las áreas' : textoAreas(x.areas),
                          style: TextStyle(fontSize: 12.5, color: pal.textoSecundario),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (completo.isEmpty && correo.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 4),
                  child: Text('Su ficha no tiene teléfono ni correo.', style: TextStyle(fontSize: 12.5, color: pal.textoSecundario)),
                )
              else
                Wrap(
                  spacing: 4,
                  children: [
                    if (completo.isNotEmpty)
                      TextButton.icon(
                        style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                        onPressed: () =>
                            esPro(widget.repo.sesion) ? canal.escribir(completo) : abrirCandadoPro(context, FuncionPro.whatsapp, sesion: widget.repo.sesion),
                        icon: Icon(canal.icono, size: 18),
                        label: Text(canal.nombreCanalCorto),
                      ),
                    if (correo.isNotEmpty)
                      TextButton.icon(
                        style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                        onPressed: () => launchUrl(Uri.parse('mailto:$correo')),
                        icon: const Icon(Symbols.mail_outline_rounded, size: 18),
                        label: const Text('Correo'),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
