import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../finanzas/pago_coaches_screen.dart';

import '../core/banner_ayuda.dart';
import '../core/campo_busqueda.dart';

import '../core/sincroniza.dart';

import 'package:share_plus/share_plus.dart';

import 'cobro_equipo_screen.dart' show modosCobro, CobroEquipoScreen, textoCobroEquipo;
import '../equipo/inventario_modelos.dart';
import '../equipo/inventario_screen.dart';
import '../equipo/equipo_repo.dart';
import '../equipo/buscador_equipo.dart';
import '../ajustes/componentes.dart' show SubAjustes;

import '../core/encabezado_seccion.dart' show IconoRecuadro;
import '../core/config_liga.dart';

import 'editores_liga.dart';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../ajustes/recorte_foto.dart';
import '../core/api.dart';
import '../core/nombre_equipo.dart';
import 'buscador_liga.dart';
import '../core/asistente.dart';
import '../core/fechas.dart';
import '../core/selector_plazo.dart';
import '../core/tema.dart';
import '../equipo/equipo_modelos.dart';
import '../eventos/widgets_comunes.dart';
import '../sesion/sesion.dart';
import '../core/vidrio.dart';
import '../core/moneda.dart';
import '../core/esqueleto.dart';
import '../finanzas/tesoreria_repo.dart';
import '../finanzas/tesoreria_screen.dart' show FondosViajeScreen;
import 'reglas_liga_screen.dart' show ReglasLigaScreen;
import 'recompensas_screen.dart' show RecompensasPagoScreen, textoRecompensa;
import 'vencimiento_screen.dart' show VencimientoScreen;
import '../core/movimiento.dart';
import '../core/hoja_vidrio.dart';
import '../reservas/reservas_repo.dart' show ReservasRepo, TipoReserva;

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/dialogo.dart';
import '../core/espacio_barra.dart';

/// Persona con clases y puntos por mes calendario (`adminDatosCategorias`):
/// índice 0 = mes en curso, 1 = último mes cerrado… hasta 12.
class _Persona {
  _Persona(Map<String, dynamic> m)
    : nombre = '${m['nombre']}',
      nombreMostrar = '${m['nombreMostrar'] ?? m['nombre']}',
      foto = '${m['foto'] ?? ''}',
      categoria = '${m['categoria'] ?? ''}',
      auto = (m['modo'] ?? 'auto') == 'auto',
      estado = '${m['estado'] ?? ''}',
      usaEquipo = m['usaEquipo'] == true,
      clasesMes = [for (final x in (m['clasesMes'] as List? ?? const [])) (x as num)],
      clasesEquipos = {
        for (final e in ((m['clasesEquipos'] as Map?) ?? const {}).entries) '${e.key}': [for (final x in (e.value as List? ?? const [])) (x as num)],
      },
      tareasMes = [for (final x in (m['tareasMes'] as List? ?? const [])) (x as num)],
      puntosMes = [for (final x in (m['puntosMes'] as List? ?? const [])) (x as num)],
      cursosAprobados = {for (final x in (m['cursosAprobados'] as List? ?? const [])) '$x'};
  final String nombre, nombreMostrar, foto, categoria, estado;
  final bool auto, usaEquipo;
  final List<num> clasesMes, tareasMes, puntosMes;
  final Set<String> cursosAprobados;

  /// Clases contadas con la regla propia de un equipo (si tiene).
  final Map<String, List<num>> clasesEquipos;

  /// Entra en el cálculo automático (no fijada a mano, no congelada).
  bool get evaluable => auto && !const ['Lesionadx', 'De viaje', 'Técnico', 'Enfermedad', 'Situación personal'].contains(estado);
  static num _suma(List<num> l, int meses) {
    num t = 0;
    for (var i = 1; i <= meses && i < l.length; i++) {
      t += l[i];
    }
    return t;
  }

  /// Meses cerrados (como el servidor: en noviembre se mira octubre).
  num c(int meses, [String? equipo]) => _suma(clasesEquipos[equipo] ?? clasesMes, meses);
  num p(int meses, String fuente) => _suma(fuente == 'todos' ? puntosMes : tareasMes, meses);
}

/// Lo que pide un equipo (fila de `config_tiers`).
/// Lo que pide un equipo, en una frase (para la tarjeta del equipo en Liga).
String textoRequisitosEquipo(Map<String, dynamic> t) => t['es_default'] == true ? 'No pide un mínimo' : 'Pide ${_Regla.de(t).texto}';

class _Regla {
  _Regla({
    required this.clases,
    required this.puntos,
    required this.logica,
    required this.ventana,
    required this.unidad,
    required this.fuente,
    required this.subir,
    required this.gracia,
    required this.graciaUnidad,
    this.equipo,
  });
  factory _Regla.de(Map<String, dynamic> t) {
    int n(Object? v) => (v as num?)?.toInt() ?? int.tryParse('$v') ?? 0;
    return _Regla(
      clases: n(t['min_clases']),
      puntos: n(t['min_puntos']),
      logica: t['logica'] == 'Y' ? 'Y' : 'O',
      ventana: n(t['ventana_meses']).clamp(1, 99),
      unidad: '${t['periodo_unidad'] ?? 'mes'}',
      fuente: t['puntos_fuente'] == 'todos' ? 'todos' : 'tareas',
      subir: n(t['meses_consecutivos_ascenso']).clamp(1, 24),
      gracia: n(t['meses_gracia_demotion']).clamp(0, 99),
      graciaUnidad: '${t['gracia_unidad'] ?? 'mes'}',
      equipo: t['nombre'] == null ? null : '${t['nombre']}',
    );
  }
  int clases, puntos, ventana, subir, gracia;
  String logica, unidad, fuente, graciaUnidad;

  /// Equipo de la regla: sus clases se cuentan con su "qué cuenta como clase".
  final String? equipo;

  _Regla copia() => _Regla(
    clases: clases,
    puntos: puntos,
    logica: logica,
    ventana: ventana,
    unidad: unidad,
    fuente: fuente,
    subir: subir,
    gracia: gracia,
    graciaUnidad: graciaUnidad,
    equipo: equipo,
  );

  int get meses => mesesDePlazo(ventana, unidad);

  /// 'clases', 'puntos', 'o' (cualquiera) o 'y' (los dos).
  String get modo => clases > 0 && puntos > 0 ? logica.toLowerCase() : (puntos > 0 ? 'puntos' : 'clases');

  /// Igual que el servidor: un mínimo en 0 siempre se cumple.
  bool cumple(_Persona x) {
    final c = x.c(meses, equipo) >= clases, p = x.p(meses, fuente) >= puntos;
    return logica == 'Y' ? c && p : c || p;
  }

  String get periodo => ventana == 1
      ? switch (unidad) {
          'dia' => 'en el último día',
          'semana' => 'por semana',
          'anio' => 'al año',
          _ => 'al mes',
        }
      : 'en ${unidad == 'semana' ? 'las últimas' : 'los últimos'} ${textoPlazo(ventana, unidad)}';

  String get texto {
    final partes = [
      if (clases > 0) clases == 1 ? '1 clase asistida' : '$clases clases asistidas',
      if (puntos > 0) '$puntos puntos${fuente == 'tareas' ? ' por tareas' : ''}',
    ];
    if (partes.isEmpty) return 'No pide un mínimo';
    return '${partes.join(logica == 'Y' ? ' y ' : ' o ')} $periodo';
  }

  String get textoSubir => '$subir ${subir == 1 ? 'mes' : 'meses seguidos'} cumpliéndolo';
  String get textoBajar => gracia == 0 ? 'Baja en el siguiente cálculo' : '${textoPlazo(gracia, graciaUnidad)} para ponerse al día';

  Map<String, Object?> params(Map<String, dynamic> t) => {
    if (t['id'] != null) 'id': t['id'],
    'orden': t['orden'],
    'nombre': t['nombre'],
    'min_clases': clases,
    'min_puntos': puntos,
    'ventana_meses': ventana,
    'logica': logica,
    'es_default': t['es_default'] == true ? 'true' : '',
    'meses_consecutivos_ascenso': subir,
    'meses_gracia_demotion': gracia,
    'dividir_puntos_mitad': t['dividir_puntos_mitad'] == true ? 'true' : '',
    'califica_fondos_viaje': t['califica_fondos_viaje'] == true ? 'true' : '',
    'puntos_fuente': fuente,
    'periodo_unidad': unidad,
    'gracia_unidad': graciaUnidad,
    'requisitos': jsonEncode(t['requisitos'] ?? const {}),
  };
}

/// Guarda un equipo con `upsertTier`. Lanza ApiException si falla.
Future<Map<String, dynamic>> _guardarTier(Sesion s, Map<String, Object?> params) async {
  final r = await s.api.post('upsertTier', {'adminToken': s.adminToken, ...params});
  if (r['error'] != null) throw ApiException('${r['error']}');
  return (r['tier'] as Map<String, dynamic>?) ?? const {};
}

/// Elegir, encuadrar y subir un logo (de la liga o de un equipo).
Future<String?> elegirYSubirLogo(BuildContext context, Sesion s, String destino) async {
  XFile? img;
  try {
    img = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1200, maxHeight: 1200, imageQuality: 92);
  } catch (_) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo abrir la galería.')));
    return null;
  }
  if (img == null || !context.mounted) return null;
  final original = await img.readAsBytes();
  if (!context.mounted) return null;
  final bytes = await RecorteFotoScreen.abrir(context, original);
  if (bytes == null) return null;
  final r = await s.api.post('adminSubirLogo', {'adminToken': s.adminToken, 'destino': destino, 'base64Data': 'data:image/jpeg;base64,${base64Encode(bytes)}'});
  if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo subir.'}');
  return '${r['url'] ?? ''}';
}

/// Logo redondo de un equipo o de la liga; sin logo, la inicial.
class LogoEquipo extends StatelessWidget {
  const LogoEquipo({super.key, required this.nombre, this.url, this.tamano = 44});
  final String nombre;
  final String? url;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final u = url ?? '';
    return ClipOval(
      child: SizedBox(
        width: tamano,
        height: tamano,
        // Guardado en el teléfono como las fotos de perfil: se ve también sin
        // conexión (Victor, 2026-12-11).
        child: u.isNotEmpty
            ? CachedNetworkImage(
                imageUrl: u,
                fit: BoxFit.cover,
                placeholder: (_, _) => _inicial(p),
                errorWidget: (_, _, _) => _inicial(p),
                fadeInDuration: const Duration(milliseconds: 150),
              )
            : _inicial(p),
      ),
    );
  }

  Widget _inicial(PivotPaleta p) => Container(
    color: p.suave,
    alignment: Alignment.center,
    child: Text(
      nombre.isEmpty ? '?' : nombre.characters.first.toUpperCase(),
      style: TextStyle(fontSize: tamano * 0.42, fontWeight: FontWeight.w900, color: p.sobreSuave),
    ),
  );
}

/// Ajustes de la liga → Equipos y puntos (Victor, 2026-11-13). Cada equipo
/// en palabras y con cuántos lo cumplen hoy; tocar uno abre su resumen con
/// filas que se cambian por separado. El asistente es solo para crear.
/// También: cuándo se aplican los cambios, cuánto vale cada marca y qué
/// cuenta como clase.
class CategoriasScreen extends StatefulWidget {
  const CategoriasScreen({super.key, required this.sesion, this.resaltar});
  final Sesion sesion;

  /// Fila a resaltar al abrir (desde el buscador de Mi Liga).
  final String? resaltar;

  @override
  State<CategoriasScreen> createState() => _CategoriasScreenState();
}

class _CategoriasScreenState extends State<CategoriasScreen> {
  final _resaltado = ValueNotifier<String?>(null);
  bool _resaltadoHecho = false;

  @override
  void dispose() {
    _resaltado.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>>? _tiers;
  List<_Persona> _gente = const [];
  String? _error;

  Sesion get s => widget.sesion;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final token = {'adminToken': s.adminToken};
      final r = await Future.wait([s.api.get('getTiers', token), s.api.get('adminDatosCategorias', token), s.api.get('getReglasLiga', token)]);
      final l = [
        for (final t in (r[0]['tiers'] as List? ?? const []))
          if (t is Map<String, dynamic>) t,
      ]..sort((a, b) => ((a['orden'] as num?) ?? 0).compareTo((b['orden'] as num?) ?? 0));
      final g = [
        for (final p in (r[1]['personas'] as List? ?? const []))
          if (p is Map<String, dynamic>) _Persona(p),
      ];
      if (mounted) {
        setState(() {
          _tiers = l;
          _gente = g;

          _error = null;
        });
        final x = widget.resaltar;
        if (x != null && !_resaltadoHecho) {
          _resaltadoHecho = true;
          WidgetsBinding.instance.addPostFrameCallback((_) => x == 'nuevoEquipo' ? _nuevo() : _resaltado.value = x);
        }
      }
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.');
    }
  }

  void _aviso(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  Future<void> _abrirEquipo(int i) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _EquipoScreen(sesion: s, tiers: _tiers!, indice: i, gente: _gente),
      ),
    );
    await _cargar();
  }

  Future<void> _nuevo() async {
    final l = _tiers!;
    final inicial = l.firstWhere((t) => t['es_default'] == true, orElse: () => l.last);
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _NuevoEquipoAsistente(sesion: s, inicial: inicial, gente: _gente, nombres: [for (final t in l) '${t['nombre']}']),
      ),
    );
    if (ok == true) {
      _aviso('Equipo creado. Quedó justo encima de ${inicial['nombre']}.');
      await _cargar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = _tiers;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: const Text('Equipos y puntos', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: AnimatedSwitcher(
        duration: Movimiento.medio,
        child: l == null
            ? _error == null
                  ? const Esqueleto(forma: FormaEsqueleto.tarjetas, key: ValueKey('c'))
                  : Center(key: const ValueKey('e'), child: Text(_error!))
            : Sincroniza(
                key: const ValueKey('l'),
                onRefresh: _cargar,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
                  children: [
                    _Seccion('EQUIPOS'),
                    for (final (i, t) in l.indexed) _tarjeta(context, i, t),
                    // Personal de liga (Victor, 2026-11-27): sin equipo, con su propio enlace.
                    _Fila(
                      icono: Symbols.badge_rounded,
                      titulo: 'Personal de liga',
                      texto: 'Oficiales que no juegan · invitar',
                      alTocar: () => SubAjustes.abrir<void>(context, PersonalLigaScreen(sesion: s)),
                    ),
                    // Cuándo se aplican los cambios y el historial viven en Reglas de la liga (Victor, 2026-12-06).
                  ],
                ),
              ),
      ),
      floatingActionButton: l == null ? null : FloatingActionButton(tooltip: 'Nuevo equipo', onPressed: _nuevo, child: const Icon(Symbols.add_rounded)),
    );
  }

  Widget _tarjeta(BuildContext context, int i, Map<String, dynamic> t) {
    final p = context.pivot;
    final piso = t['es_default'] == true;
    final r = _Regla.de(t);
    final miembros = _gente.where((x) => x.categoria == t['nombre'] && x.evaluable && !x.usaEquipo).toList();
    final cumplen = miembros.where(r.cumple).length;
    final total = _gente.where((x) => x.categoria == t['nombre']).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        child: InkWell(
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
          onTap: () => _abrirEquipo(i),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
            child: Row(
              children: [
                LogoEquipo(nombre: '${t['nombre']}', url: t['logo'] as String?),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${t['nombre']}',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                      ),
                      const SizedBox(height: 2),
                      Text(piso ? 'No pide un mínimo.' : 'Pide ${r.texto}.', style: TextStyle(fontSize: 14, color: p.texto)),
                      const SizedBox(height: 2),
                      Text(
                        piso || miembros.isEmpty ? '$total ${total == 1 ? 'persona' : 'personas'}' : 'Hoy lo cumplen $cumplen de ${miembros.length}.',
                        style: TextStyle(fontSize: 13, color: p.textoSecundario),
                      ),
                    ],
                  ),
                ),
                Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Seccion extends StatelessWidget {
  const _Seccion(this.texto);
  final String texto;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
    child: Text(texto, style: PivotEstilos.tituloSeccion(context.pivot)),
  );
}

class _SoloLectura extends InheritedWidget {
  const _SoloLectura({required super.child});
  static bool de(BuildContext c) => c.dependOnInheritedWidgetOfExactType<_SoloLectura>() != null;
  @override
  bool updateShouldNotify(_SoloLectura old) => false;
}

class _Fila extends StatelessWidget {
  const _Fila({required this.icono, required this.titulo, required this.texto, required this.alTocar, this.final_, this.clave, this.tuCaso});

  /// Tu caso propio de esta regla (en Reglas › Equipos); si no, el general.
  final String? tuCaso;
  final IconData icono;
  final String titulo, texto;

  /// Nombre de la regla para marcarla cuando el título es una pregunta.
  final String? clave;
  final VoidCallback? alTocar;
  final Widget? final_;

  @override
  Widget build(BuildContext context) {
    if (_SoloLectura.de(context)) return _Fila(icono: icono, titulo: titulo, texto: texto, alTocar: null, clave: clave, tuCaso: tuCaso)._dibujar(context);
    return _dibujar(context);
  }

  Widget _dibujar(BuildContext context) {
    final p = context.pivot;
    final est = _EstiloTarjetas.de(context);
    if (est != null) {
      // Reglas del equipo con el estilo de las tarjetas de la liga (Victor, 2026-12-06):
      // título, lo que dice y Cambiar; la que se pidió cambiar, marcada.
      final marcada = est.resaltar != null && '${clave ?? ''} $titulo'.toLowerCase().contains(est.resaltar!);
      final id = clave ?? titulo;
      // Como en la pestaña Liga (Victor, 2026-12-07): se ve qué dice; al abrirla,
      // Tu caso y Cambiar. Una abierta a la vez; la marcada empieza abierta.
      if (marcada && est.abierta.value == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => est.abierta.value ??= id);
      }
      return Padding(
        key: marcada ? est.claveResaltada : null,
        padding: const EdgeInsets.only(bottom: 10),
        child: ValueListenableBuilder<String?>(
          valueListenable: est.abierta,
          builder: (context, a, _) {
            final abierta = a == id;
            return AnimatedContainer(
              duration: Movimiento.largo,
              // Resaltada desde el buscador: tono activo, sin borde rojo.
              decoration: BoxDecoration(color: marcada ? PivotExpresivo.activo(p) : p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                  // Al abrir, la trae a la vista como en Reglas de la liga
                  // (Victor, 2026-12-09).
                  onTap: () {
                    final abrir = !abierta;
                    est.abierta.value = abrir ? id : '';
                    if (abrir) {
                      Future<void>.delayed(Movimiento.medio, () {
                        if (context.mounted) {
                          Scrollable.ensureVisible(context, duration: Movimiento.medio, curve: Movimiento.curva, alignment: 0.1);
                        }
                      });
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(icono, color: p.marcaTexto),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                titulo,
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                              ),
                            ),
                            AnimatedRotation(
                              turns: abierta ? 0.5 : 0,
                              duration: Movimiento.medio,
                              child: Icon(Symbols.expand_more_rounded, color: p.textoSecundario),
                            ),
                            // Tres puntos para cambiar la regla, igual que en las
                            // tarjetas de la liga (Victor, 2026-12-12).
                            if (alTocar != null)
                              IconButton(
                                tooltip: 'Opciones de la regla',
                                icon: Icon(Symbols.more_vert_rounded, color: p.textoSecundario),
                                onPressed: () => _opcionesRegla(context),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(texto, style: TextStyle(height: 1.4, color: p.texto)),
                        Plegable(
                          abierto: abierta,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                margin: const EdgeInsets.only(top: 10),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(color: PivotExpresivo.secundaria(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'TU CASO',
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: p.textoSecundario),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(tuCaso ?? est.tuCaso, style: TextStyle(height: 1.4, color: p.texto)),
                                  ],
                                ),
                              ),
                              if (alTocar != null || final_ != null)
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: final_ ?? TextButton.icon(onPressed: alTocar, icon: const Icon(Symbols.edit_rounded), label: const Text('Cambiar')),
                                  ),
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
          },
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Icon(icono, color: p.marcaTexto),
          title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(texto),
          trailing: final_ ?? (alTocar == null ? null : const Icon(Symbols.chevron_right_rounded)),
          onTap: alTocar,
        ),
      ),
    );
  }

  /// Hoja de opciones de una regla del equipo, como la de la liga
  /// (Victor, 2026-12-12): se puede cambiar, no quitar.
  Future<void> _opcionesRegla(BuildContext context) async {
    final op = await abrirHoja<bool>(
      context,
      builder: (h) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Symbols.tune_rounded), title: const Text('Cambiar esta regla'), onTap: () => Navigator.pop(h, true)),
            const ListTile(
              enabled: false,
              leading: Icon(Symbols.info_rounded),
              title: Text('Esta regla no se puede quitar'),
              subtitle: Text('Es parte de cómo funciona el equipo. Se puede cambiar, no quitar.'),
            ),
          ],
        ),
      ),
    );
    if (op == true && context.mounted) alTocar?.call();
  }
}

/// Dentro de Reglas, pestaña Equipos: las filas se ven como tarjetas.
class _EstiloTarjetas extends InheritedWidget {
  const _EstiloTarjetas({required super.child, required this.abierta, required this.tuCaso, this.resaltar, this.claveResaltada});
  final String? resaltar;
  final GlobalKey? claveResaltada;

  /// Tarjeta abierta (por clave o título); '' = ninguna.
  final ValueNotifier<String?> abierta;

  /// Si la persona que mira es de este equipo.
  final String tuCaso;
  static _EstiloTarjetas? de(BuildContext c) => c.dependOnInheritedWidgetOfExactType<_EstiloTarjetas>();
  @override
  bool updateShouldNotify(_EstiloTarjetas o) => o.resaltar != resaltar;
}

class _Nota extends StatelessWidget {
  const _Nota({super.key, required this.texto});
  final String texto;
  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.tarjeta - 4)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Symbols.info_rounded, size: 20, color: p.sobreSuave),
          const SizedBox(width: 10),
          Expanded(
            child: Text(texto, style: TextStyle(fontSize: 13.5, height: 1.35, color: p.sobreSuave)),
          ),
        ],
      ),
    );
  }
}

/// Historial de cambios en los ajustes de la liga (Victor, 2026-11-13):
/// tarjetas con quién lo hizo, qué cambió en palabras, buscador y filtros.
class HistorialAjustesScreen extends StatefulWidget {
  const HistorialAjustesScreen({super.key, required this.sesion, this.grupo = ''});
  final Sesion sesion;

  /// Filtro con el que abre: desde un equipo, 'equipos' (Victor, 2026-11-16).
  final String grupo;

  @override
  State<HistorialAjustesScreen> createState() => _HistorialAjustesScreenState();
}

class _HistorialAjustesScreenState extends State<HistorialAjustesScreen> {
  List<Map<String, dynamic>>? _items;

  /// Nombre del equipo del cambio, si es de un equipo.
  static String? _equipoDe(Map<String, dynamic> h) {
    for (final k in const ['despues', 'antes']) {
      final v = h[k];
      if (v is Map && '${v['nombre'] ?? ''}'.trim().isNotEmpty && (h['clave'] == 'equipo' || h['clave'] == 'logo')) return '${v['nombre']}'.trim();
    }
    final e = '${h['equipo'] ?? ''}'.trim();
    return e.isEmpty ? null : e;
  }

  int _desdeAnio = DateTime.now().year;
  String _periodo = '6m'; // '6m' | 'mes' | 'anio:<n>' | 'todo' | 'rango'
  DateTimeRange? _rango;
  late String _grupo = widget.grupo;
  String _q = '';
  // Controlador del buscador compartido (Victor, 2026-12-09).
  final _ctlHistorial = TextEditingController();
  String? _error;

  static const _grupos = {
    'equipos': ('Equipos', Symbols.groups_rounded),
    'puntos': ('Puntos y reglas', Symbols.rule_rounded),
    'tesoreria': ('Finanzas', Symbols.account_balance_wallet_rounded),
    'liga': ('Liga', Symbols.stadium_rounded),
  };

  static String _grupoDe(String clave) => switch (clave) {
    'equipo' || 'corte' => 'equipos',
    'puntos' || 'tiposCuentan' || 'tardeCuentaClase' || 'toleranciaMin' || 'rectificacionDias' || 'eventosMinPersonas' || 'inactividadDias' => 'puntos',
    'cuenta' || 'transparencia' => 'tesoreria',
    _ => 'liga',
  };

  static const _nombres = {
    'corte': 'Cuándo se aplican los cambios de equipo',
    'puntos': 'Puntos por asistencia',
    'tiposCuentan': 'Qué cuenta como clase',
    'tardeCuentaClase': 'Llegadas tarde para el equipo',
    'toleranciaMin': 'Tolerancia de llegada',
    'rectificacionDias': 'Días para revisar rectificaciones',
    'eventosMinPersonas': 'Mínimo de personas por evento',
    'inactividadDias': 'Inactividad',
    'equipo': 'Equipos',
    'logo': 'Logo',
    'cuenta': 'Cuenta de Finanzas',
    'transparencia': 'Transparencia de Finanzas',
  };

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  String _iso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  (String?, String?) get _fechas {
    final h = Fechas.hoy();
    if (_periodo == '6m') return (_iso(DateTime(h.year, h.month - 6, h.day)), null);
    if (_periodo == 'mes') return (_iso(DateTime(h.year, h.month, 1)), null);
    if (_periodo.startsWith('anio:')) {
      final a = int.parse(_periodo.substring(5));
      return ('$a-01-01', '$a-12-31');
    }
    if (_periodo == 'rango' && _rango != null) return (_iso(_rango!.start), _iso(_rango!.end));
    return (null, null);
  }

  Future<void> _cargar() async {
    setState(() => _items = null);
    try {
      final (d, h) = _fechas;
      final r = await widget.sesion.api.get('adminHistorialAjustes', {'adminToken': widget.sesion.adminToken, 'desde': ?d, 'hasta': ?h});
      if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo cargar.'}');
      if (!mounted) return;
      setState(() {
        _items = [
          for (final x in (r['historial'] as List? ?? const []))
            if (x is Map<String, dynamic>) x,
        ];
        _desdeAnio = (r['desdeAnio'] as num?)?.toInt() ?? DateTime.now().year;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => (_items = const [], _error = e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.'));
    }
  }

  static String _v(Object? x, [String unidad = '']) {
    if (x == null) return '—';
    if (x is bool) return x ? 'sí' : 'no';
    if (x is num) return '${numero(x).replaceAll('.', ',')}${unidad.isEmpty ? '' : ' $unidad'}';
    if (x is List) return x.isEmpty ? 'todo suma' : x.join(', ');
    return '$x';
  }

  static const _camposEquipo = {
    'nombre': 'nombre',
    'min_clases': 'clases',
    'min_puntos': 'puntos',
    'ventana_meses': 'período',
    'periodo_unidad': 'unidad del período',
    'logica': 'clases y/o puntos',
    'meses_consecutivos_ascenso': 'meses para subir',
    'meses_gracia_demotion': 'margen para bajar',
    'gracia_unidad': 'unidad del margen',
    'dividir_puntos_mitad': 'puntos a la mitad',
    'califica_fondos_viaje': 'fondos de viaje',
    'puntos_fuente': 'qué puntos cuentan',
    'orden': 'orden',
    'requisitos': 'requisitos del enlace',
    'logo': 'logo',
  };

  /// Qué cambió, en palabras.
  /// Una frase por cambio, en lenguaje simple (Victor, 2026-11-14: "las
  /// cards no se entienden mucho").
  static String _frasEquipo(String k, Object? a, Object? d) {
    String n(Object? x) => _v(x);
    String meses(Object? x) => x is num ? '${n(x)} ${x == 1 ? 'mes' : 'meses'}' : n(x);
    const fuente = {'tareas': 'solo los puntos por tareas', 'todos': 'todos los puntos', 'asistencia': 'solo los puntos por asistencia'};
    return switch (k) {
      'min_clases' => 'ahora pide ${n(d)} clases (antes ${n(a)})',
      'min_puntos' => 'ahora pide ${n(d)} puntos (antes ${n(a)})',
      'ventana_meses' => 'revisa cada ${meses(d)} (antes cada ${meses(a)})',
      'periodo_unidad' || 'gracia_unidad' => 'cambió la unidad de tiempo a ${n(d)}',
      'logica' => d == 'Y' ? 'ahora pide clases y puntos a la vez' : 'ahora basta con cumplir clases o puntos',
      'meses_consecutivos_ascenso' => 'para subir hay que cumplir ${meses(d)} seguidos (antes ${meses(a)})',
      'meses_gracia_demotion' => 'margen antes de bajar: ${meses(d)} (antes ${meses(a)})',
      'califica_fondos_viaje' => d == true ? 'ahora participa de los fondos de viaje' : 'ya no participa de los fondos de viaje',
      'puntos_fuente' => 'ahora cuentan ${fuente['$d'] ?? n(d)}',
      'orden' => 'cambió de lugar en la lista de equipos',
      'requisitos' => 'cambió los requisitos del enlace de invitación',
      'logo' => 'cambió su logo',
      'dividir_puntos_mitad' => '',
      _ => '',
    };
  }

  String _detalle(Map<String, dynamic> h) {
    final clave = '${h['clave']}';
    final antes = h['antes'], despues = h['despues'];
    switch (clave) {
      case 'equipo':
        final nombre = despues is Map ? despues['nombre'] : (antes is Map ? antes['nombre'] : 'un equipo');
        if (despues == null) return 'Borró el equipo $nombre.';
        if (antes == null) return 'Creó el equipo $nombre.';
        final cambios = <String>[];
        if (antes is Map && despues is Map) {
          if ('${antes['nombre']}' != '${despues['nombre']}') cambios.add('ahora se llama ${despues['nombre']} (antes ${antes['nombre']})');
          for (final k in _camposEquipo.keys) {
            if (k == 'nombre') continue;
            final a = antes[k], d = despues[k];
            if ('$a' == '$d') continue;
            final f = _frasEquipo(k, a, d);
            if (f.isNotEmpty) cambios.add(f);
          }
        }
        if (cambios.isEmpty) return 'Guardó $nombre sin cambios en sus reglas.';
        final t = cambios.join('; ');
        return 'En $nombre ${t[0].toLowerCase()}${t.substring(1)}.';
      case 'puntos':
        final d = despues is Map ? despues : const {};
        final a = antes is Map ? antes : const {};
        final desde = DateTime.tryParse('${d['desde'] ?? ''}');
        String tarde(Map m) => m['tardeCuenta'] == false ? 'no suma' : 'vale ${_v(m['tarde'])}';
        return 'Ahora llegar a tiempo vale ${_v(d['aTiempo'])} y llegar tarde ${tarde(d)} (antes ${_v(a['aTiempo'])} y ${tarde(a)})'
            '${desde == null ? '' : ', para las clases desde el ${Fechas.corta(desde)}'}. Los puntos ya ganados no cambian.';
      case 'corte':
        String t(Object? x) => x is Map
            ? (x['modo'] == 'auto'
                  ? 'se aplican solos apenas alguien cumple o deja de cumplir'
                  : 'se revisan antes: la lista llega ${x['avisoDias']} días antes y se aplica el día ${x['dia']}')
            : 'sin definir';
        final equipo = '${(despues is Map ? despues['equipo'] : null) ?? (antes is Map ? antes['equipo'] : null) ?? ''}'.trim();
        return equipo.isEmpty
            ? 'Los cambios de equipo ahora ${t(despues)} (antes ${t(antes)}).'
            : 'En $equipo, los cambios de equipo ahora ${t(despues)} (antes ${t(antes)}).';
      case 'toleranciaMin':
        return 'La tolerancia para llegadas tarde ahora es de ${_v(despues, 'minutos')} (antes ${_v(antes, 'minutos')}).';
      case 'rectificacionDias':
        return 'Los Pivots ahora tienen ${_v(despues, 'días')} para revisar rectificaciones (antes ${_v(antes, 'días')}).';
      case 'inactividadDias':
        return 'Una persona ahora pasa a inactiva tras ${_v(despues, 'días')} sin venir (antes ${_v(antes, 'días')}).';
      case 'eventosMinPersonas':
        return 'Un evento ahora necesita al menos ${_v(despues, 'personas')} (antes ${_v(antes, 'personas')}).';
      case 'tardeCuentaClase':
        return despues == false ? 'Llegar tarde ya no cuenta para los requisitos del equipo.' : 'Llegar tarde ahora cuenta para los requisitos del equipo.';
      case 'tiposCuentan':
        return 'Ahora cuentan como clase: ${_v(despues)} (antes: ${_v(antes)}).';
      case 'logo':
        final d = despues is Map ? despues['destino'] : '';
        return d == 'liga'
            ? 'Cambió el logo de la liga.'
            : ('$d'.startsWith('medio-') ? 'Cambió el logo de un medio de pago.' : 'Cambió el logo de un equipo.');
      case 'cuenta':
        final n = despues is Map ? despues['nombre'] : (antes is Map ? antes['nombre'] : 'una cuenta');
        if (despues == null) return 'Borró la cuenta $n de Finanzas.';
        if (antes == null) {
          final s0 = despues is Map ? despues['saldo_inicial'] : null;
          return 'Creó la cuenta $n en Finanzas${s0 is num && s0 != 0 ? ' con ${Moneda.s}${_v(s0)} de saldo inicial' : ''}.';
        }
        if (despues is Map && despues['archivada'] == true) return 'Archivó la cuenta $n de Finanzas.';
        if (antes is Map && despues is Map && '${antes['saldo_inicial']}' != '${despues['saldo_inicial']}') {
          return 'Cambió el saldo inicial de $n: ${Moneda.s}${_v(despues['saldo_inicial'])} (antes ${Moneda.s}${_v(antes['saldo_inicial'])}).';
        }
        return 'Editó la cuenta $n de Finanzas.';
      case 'transparencia':
        return despues == true ? 'Activó la transparencia: el equipo ve los totales.' : 'Desactivó la transparencia.';
    }
    return 'Cambió "$clave": ${_v(despues is Map || despues is List ? null : despues)} (antes ${_v(antes is Map || antes is List ? null : antes)}).';
  }

  /// Hay fechas o grupo elegidos, para el punto del botón de filtros
  /// (Victor, 2026-12-12).
  bool get _hayFiltrosHistorial => _periodo != '6m' || _grupo.isNotEmpty;

  /// Las fechas y el grupo, que antes eran chips debajo de la barra, se eligen
  /// en una hoja como en Reglas y Finanzas (Victor, 2026-12-12).
  Future<void> _abrirFiltrosHistorial() async {
    FocusScope.of(context).unfocus();
    final r = await abrirHoja<_FiltrosHistorial>(
      context,
      builder: (_) => _HojaFiltrosHistorial(periodo: _periodo, rango: _rango, grupo: _grupo, desdeAnio: _desdeAnio, grupos: _grupos),
    );
    if (r == null || !mounted) return;
    final recargar = r.periodo != _periodo || r.rango != _rango;
    setState(() {
      _periodo = r.periodo;
      _rango = r.rango;
      _grupo = r.grupo;
    });
    // El grupo se filtra en el teléfono; con otras fechas se pide de nuevo.
    if (recargar) _cargar();
  }

  @override
  void dispose() {
    _ctlHistorial.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final todos = _items;
    final q = _q.trim().toLowerCase();
    final l = todos == null
        ? null
        : [
            for (final h in todos)
              if ((_grupo.isEmpty || _grupoDe('${h['clave']}') == _grupo) &&
                  (q.isEmpty || '${_nombres['${h['clave']}'] ?? ''} ${_detalle(h)} ${h['por']}'.toLowerCase().contains(q)))
                h,
          ];
    return Scaffold(
      extendBodyBehindAppBar: true,
      // Un solo buscador en la barra, con los filtros adentro (Victor,
      // 2026-12-12): ya no hay una fila de chips debajo ni un título aparte.
      appBar: BarraPivot(
        title: CampoBusqueda(
          controller: _ctlHistorial,
          hint: 'Buscar en cambios',
          onChanged: (v) => setState(() => _q = v),
          onLimpiar: () => setState(() => _q = ''),
          // Botón de filtros grande, como en la home de Reglas (Victor, 2026-12-16).
          accion: IconButton(
            tooltip: _hayFiltrosHistorial ? 'Filtros (activos)' : 'Filtros',
            iconSize: 27,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 52, height: 52),
            icon: Badge(isLabelVisible: _hayFiltrosHistorial, smallSize: 8, backgroundColor: p.marca, child: const Icon(Symbols.tune_rounded)),
            onPressed: _abrirFiltrosHistorial,
          ),
        ),
      ),
      body: AnimatedSwitcher(
        duration: Movimiento.medio,
        child: l == null
            ? Esqueleto(forma: FormaEsqueleto.lista, arriba: aireArriba(context))
            : l.isEmpty
            ? Center(
                child: Padding(
                  padding: EdgeInsets.only(top: aireArriba(context)),
                  child: Text(
                    _error ?? (todos!.isEmpty ? 'No hay cambios registrados' : 'No hay resultados con esos filtros'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.textoSecundario),
                  ),
                ),
              )
            : ListView.builder(
                padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 40),
                itemCount: l.length,
                itemBuilder: (_, i) {
                  final h = l[i];
                  final f = DateTime.tryParse('${h['fecha']}')?.toLocal();
                  final grupo = _grupos[_grupoDe('${h['clave']}')]!;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: p.tarjeta,
                      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            h['automatico'] == true
                                ? CircleAvatar(
                                    radius: 20,
                                    backgroundColor: p.suave,
                                    child: Icon(Symbols.bolt_rounded, color: p.sobreSuave),
                                  )
                                : AvatarPersona(nombre: '${h['por']}', foto: '${h['foto'] ?? ''}', tamano: 40),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(grupo.$2, size: 16, color: p.marcaTexto),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          _nombres['${h['clave']}'] ?? '${h['clave']}',
                                          style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                                        ),
                                      ),
                                      // A qué equipo fue el cambio (Victor, 2026-12-05).
                                      if (_equipoDe(h) != null)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.chip)),
                                          child: Text(
                                            _equipoDe(h)!,
                                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.sobreSuave),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(_detalle(h), style: TextStyle(color: p.texto, height: 1.3)),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${h['por']}${f == null ? '' : ' · ${Fechas.corta(f)} a las ${f.hour.toString().padLeft(2, '0')}:${f.minute.toString().padLeft(2, '0')}'}',
                                    style: TextStyle(fontSize: 12.5, color: p.textoSecundario),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

/// Fechas y grupo elegidos en Historial de cambios (Victor, 2026-12-12).
class _FiltrosHistorial {
  const _FiltrosHistorial({required this.periodo, this.rango, required this.grupo});

  /// `'6m' | 'mes' | 'anio:<n>' | 'todo' | 'rango'`.
  final String periodo;
  final DateTimeRange? rango;
  final String grupo;
}

/// Texto de las fechas elegidas en Historial (Victor, 2026-12-12).
String _textoPeriodoHistorial(String periodo, DateTimeRange? rango) => switch (periodo) {
  'mes' => 'Este mes',
  '6m' => 'Últimos 6 meses',
  'todo' => 'Todo',
  'rango' => rango == null ? 'Fechas' : '${Fechas.corta(rango.start)} – ${Fechas.corta(rango.end)}',
  _ => 'Año ${periodo.substring(5)}',
};

/// Filtros de Historial de cambios en una hoja (Victor, 2026-12-12): las
/// fechas y el grupo que antes eran chips debajo de la barra. Se aplican al
/// tocar Listo, como los de Finanzas.
class _HojaFiltrosHistorial extends StatefulWidget {
  const _HojaFiltrosHistorial({required this.periodo, this.rango, required this.grupo, required this.desdeAnio, required this.grupos});

  final String periodo;
  final DateTimeRange? rango;
  final String grupo;

  /// Primer año con historial, para no ofrecer años vacíos.
  final int desdeAnio;
  final Map<String, (String, IconData)> grupos;

  @override
  State<_HojaFiltrosHistorial> createState() => _HojaFiltrosHistorialState();
}

class _HojaFiltrosHistorialState extends State<_HojaFiltrosHistorial> {
  late String _periodo = widget.periodo;
  late DateTimeRange? _rango = widget.rango;
  late String _grupo = widget.grupo;

  /// 0 = la lista de filtros; 1 = las fechas.
  int _paso = 0;

  bool get _hay => _periodo != '6m' || _grupo.isNotEmpty;

  _FiltrosHistorial get _resultado => _FiltrosHistorial(periodo: _periodo, rango: _periodo == 'rango' ? _rango : null, grupo: _grupo);

  void _limpiar() => setState(() {
    _periodo = '6m';
    _rango = null;
    _grupo = '';
    _paso = 0;
  });

  Future<void> _elegirDias() async {
    final r = await elegirRangoFechas(context: context, firstDate: DateTime(widget.desdeAnio), lastDate: Fechas.hoy(), initialDateRange: _rango);
    if (r == null || !mounted) return;
    setState(() {
      _rango = r;
      _periodo = 'rango';
      _paso = 0;
    });
  }

  Widget _opcion(String nombre, String periodo) => ListTile(
    title: Text(nombre),
    selected: _periodo == periodo,
    trailing: _periodo == periodo ? const Icon(Symbols.check_rounded) : null,
    onTap: () => setState(() {
      _periodo = periodo;
      _rango = null;
      _paso = 0;
    }),
  );

  /// Las fechas, en el mismo lugar de la hoja, con volver (Victor, 2026-12-12).
  Widget _fechas() {
    final anios = [for (var a = DateTime.now().year; a >= widget.desdeAnio; a--) a];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 20, 4),
          child: Row(
            children: [
              IconButton(tooltip: 'Volver', onPressed: () => setState(() => _paso = 0), icon: const Icon(Symbols.arrow_back_rounded)),
              const Expanded(
                child: Text('Fechas', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320),
          child: ListView(
            shrinkWrap: true,
            children: [
              _opcion('Todas las fechas', 'todo'),
              _opcion('Este mes', 'mes'),
              _opcion('Últimos 6 meses', '6m'),
              for (final a in anios) _opcion('Año $a', 'anio:$a'),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    Widget titulo(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
      child: Text(
        t,
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 0.4, color: p.textoSecundario),
      ),
    );
    final cuerpo = _paso == 1
        ? _fechas()
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Text('Filtros', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                    const Spacer(),
                    AnimatedOpacity(
                      opacity: _hay ? 1 : 0,
                      duration: Movimiento.corto,
                      child: TextButton(onPressed: _hay ? _limpiar : null, child: const Text('Limpiar')),
                    ),
                  ],
                ),
              ),
              titulo('FECHAS'),
              ListTile(
                leading: Icon(Symbols.date_range_rounded, color: p.marcaTexto),
                title: const Text('Fechas'),
                subtitle: Text(_textoPeriodoHistorial(_periodo, _rango), maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_periodo != '6m')
                      IconButton(
                        tooltip: 'Quitar las fechas',
                        onPressed: () => setState(() {
                          _periodo = '6m';
                          _rango = null;
                        }),
                        icon: const Icon(Symbols.close_rounded, size: 20),
                      ),
                    const Icon(Symbols.chevron_right_rounded),
                  ],
                ),
                onTap: () => setState(() => _paso = 1),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: TextButton.icon(
                    onPressed: _elegirDias,
                    icon: const Icon(Symbols.edit_calendar_rounded, size: 18),
                    label: Text(_periodo == 'rango' ? 'Cambiar los días exactos' : 'Elegir días exactos'),
                  ),
                ),
              ),
              titulo('GRUPO'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    FilterChip(showCheckmark: false, label: const Text('Todos'), selected: _grupo.isEmpty, onSelected: (_) => setState(() => _grupo = '')),
                    for (final e in widget.grupos.entries)
                      FilterChip(
                        showCheckmark: false,
                        avatar: Icon(e.value.$2, size: 18),
                        label: Text(e.value.$1),
                        selected: _grupo == e.key,
                        onSelected: (v) => setState(() => _grupo = v ? e.key : ''),
                      ),
                  ],
                ),
              ),
            ],
          );
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // La lista puede ser más alta que la hoja en un teléfono chico: se
          // desliza (Victor, 2026-12-12).
          Flexible(child: SingleChildScrollView(child: cuerpo)),
          if (_paso == 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () => Navigator.of(context).pop(_resultado),
                child: const Text('Listo'),
              ),
            ),
        ],
      ),
    );
  }
}

/// Resumen de un equipo: cada fila se cambia por separado en una hoja corta
/// que muestra a quién afecta (Victor, 2026-11-13).
class _EquipoScreen extends StatefulWidget {
  const _EquipoScreen({
    required this.sesion,
    required this.tiers,
    required this.indice,
    required this.gente,
    this.soloLectura = false,
    this.buscar,
    this.embebido = false,
    this.resaltar,
    this.miCaso,
    this.filtrosTipo = const {},
  });

  /// Dentro de Reglas de la liga (Victor, 2026-12-06): solo las reglas del
  /// equipo, sin barra, logo, nombre ni orden.
  final bool embebido;

  /// Filtro por tipo que llega desde Reglas (Victor, 2026-12-09): 'cobros',
  /// 'asistencia' o 'equipos'. Vacío = todas las secciones.
  final Set<String> filtrosTipo;

  /// Parte del título de la regla a marcar (desde Cambiar en Reglas).
  final String? resaltar;

  /// Lo que lleva este mes quien mira (`miCasoEquipo`), para Tu caso.
  final Map<String, dynamic>? miCaso;
  final Sesion sesion;
  final List<Map<String, dynamic>> tiers;
  final int indice;
  final List<_Persona> gente;

  /// Quien no es Pivot ve las reglas de su equipo sin poder cambiarlas
  /// (Victor, 2026-11-22: así sabe qué le afecta).
  final bool soloLectura;

  /// Búsqueda con la que abre (buscador de la liga → un ajuste del equipo).
  final String? buscar;

  @override
  State<_EquipoScreen> createState() => _EquipoScreenState();
}

class _EquipoScreenState extends State<_EquipoScreen> {
  late Map<String, dynamic> t = Map.of(widget.tiers[widget.indice]);
  final _kResaltada = GlobalKey();
  final _abiertaTarjeta = ValueNotifier<String?>(null);
  bool _ocupado = false;

  /// Reglas de la liga (puntos y qué cuenta como clase de este equipo).
  Map<String, dynamic>? _rl;

  /// Premios por asistir que aplican a este equipo (racha, % de asistencia…),
  /// para explicarlos en su desplegable (Victor, 2026-11-27).
  List<Map<String, dynamic>> _premios = const [];

  @override
  void initState() {
    super.initState();
    // Al abrir una regla de este equipo, avisa para cerrar lo de abajo.
    _abiertaTarjeta.addListener(_avisarAbierta);
    if (widget.resaltar != null) {
      Future<void>.delayed(Movimiento.largo, () {
        final c = _kResaltada.currentContext;
        if (c != null && c.mounted) Scrollable.ensureVisible(c, duration: Movimiento.medio, curve: Movimiento.curva, alignment: 0.2);
      });
    }
    if (!widget.soloLectura) _cargarReglas();
    _cargarPrestamo();
    s.api.get('getRecompensasEquipo', {'equipo': _nombre}).then((r) {
      if (mounted && r['exito'] == true) setState(() => _premios = [for (final x in (r['reglas'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)]);
    }, onError: (_) {});
  }

  Future<void> _cargarReglas() async {
    try {
      final r = await _reglasDeLiga(s);
      if (mounted) setState(() => _rl = r);
    } catch (_) {}
  }

  /// Hay una regla de préstamo que toca a este equipo (Victor, 2026-12-10):
  /// sin ninguna, la fila de Préstamo de equipamiento no se muestra en Reglas.
  bool _hayPrestamo = false;
  Future<void> _cargarPrestamo() async {
    try {
      var hay = false;
      if (s.adminToken != null) {
        final l = await InventarioRepo(s).reglas();
        hay = l.any((x) => x.activa && (x.equipo == null || x.equipo == _nombre));
      } else {
        final inv = await LoQueTienesDeLaLiga.cargar(s);
        hay = inv?.reglaPrestamoId != null;
      }
      if (mounted && hay != _hayPrestamo) setState(() => _hayPrestamo = hay);
    } catch (_) {}
  }

  /// Exentx de cuota (`exenta_cuota`, Victor 2026-12-10: antes se leían claves que no existen).
  bool get _exenta => s.datos['exenta_cuota'] == true || s.datos['exenta_cuota'] == 'true';

  /// Pagaría cuota mensual en este equipo (Victor, 2026-12-10): si es el suyo,
  /// lo que de verdad puede pagar; si no, según el cobro y su equipamiento.
  bool _pagaMensualEn(ConfigLiga c, String miEquipo) {
    if (miEquipo == _nombre) return ReservasRepo(s).opciones.contains(TipoReserva.mes);
    return switch ('${c.cobroEquipo(_nombre)['modo']}') {
      'mes' || 'elige' => true,
      'segun_equipamiento' => tieneEquipoPropio(s.datos),
      _ => false,
    };
  }

  /// Tu caso real según cada regla (Victor, 2026-12-08): nunca texto genérico
  /// cuando hay datos propios de quien mira (cuota, equipamiento, puntos, curso).
  String _tuCasoSubir(_Regla r) {
    final mc = widget.miCaso;
    if (mc != null && mc['personal'] == true) return 'Eres personal de liga: no cambias de equipo.';
    if (mc != null && mc['congela'] == true) return 'Estás en ${mc['estado']}: tu equipo queda como está hasta que vuelvas.';
    final miEquipo = '${mc?['equipo'] ?? s.datos['categoria'] ?? ''}';
    if (miEquipo == _nombre) return 'Ya estás en $_nombre, así que esta regla de ascenso ya la pasaste.';
    if (miEquipo == _nombreDebajo) return _tuCasoMes(r, subir: true) ?? 'Estás en $_nombreDebajo.';
    return 'Estás en $miEquipo. El ascenso a $_nombre aplica primero a quienes están en $_nombreDebajo.';
  }

  String _tuCasoBajar(_Regla r) {
    final mc = widget.miCaso;
    if (mc != null && mc['personal'] == true) return 'Eres personal de liga: no cambias de equipo.';
    if (mc != null && mc['congela'] == true) return 'Estás en ${mc['estado']}: tu equipo queda congelado y no bajas mientras estés fuera.';
    final miEquipo = '${mc?['equipo'] ?? s.datos['categoria'] ?? ''}';
    if (miEquipo != _nombre) return 'No estás en $_nombre (estás en ${miEquipo.isEmpty ? 'otro equipo' : miEquipo}), así que no puedes bajar de aquí.';
    final riesgo = mc?['riesgoHasta'];
    if (riesgo != null) {
      final f = DateTime.tryParse('$riesgo');
      final hastaTxt = f != null ? ' hasta el ${Fechas.corta(f)}' : '';
      return 'Estás en tu margen para ponerte al día$hastaTxt: si cumples lo de $_nombre antes de esa fecha, sigues aquí; si no, pasas a $_nombreDebajo.';
    }
    final base = _tuCasoMes(r, subir: false);
    final margen = r.gracia == 0
        ? 'bajarías a $_nombreDebajo en el próximo corte'
        : 'tendrías ${textoPlazo(r.gracia, r.graciaUnidad)} para ponerte al día antes de bajar a $_nombreDebajo';
    if (base == null) return 'Si algún mes dejas de cumplir lo que pide $_nombre, $margen.';
    return '$base Si cerraras un mes sin cumplir, $margen.';
  }

  String _tuCasoCobros(ConfigLiga c, Map<String, dynamic> cobro) {
    final d = s.datos;
    if (d['personalLiga'] == true) return 'Eres personal de liga: no pagas cuota mensual ni por clase.';
    if (_exenta) return 'Estás exentx de pago en la liga: no pagas cuota ni por clase.';
    final miEquipo = '${widget.miCaso?['equipo'] ?? d['categoria'] ?? ''}';
    final mio = miEquipo == _nombre;
    final modo = '${cobro['modo'] ?? 'mes'}';
    final m = ConfigEquipo(c, _nombre).precioMensual ?? c.precioMensual ?? 0;
    final cl = num.tryParse('${cobro['precioClase']}') ?? c.precioPorClase ?? 0;
    final propio = tieneEquipoPropio(d);
    String fmt(num v) => '${Moneda.s}${numero(v)}';
    final aplica = switch (modo) {
      // 'sin_cobro' es el modo real (Victor, 2026-12-10: decía 'exento').
      'sin_cobro' => 'En $_nombre nadie paga cuota.',
      'clase' => 'Pagas por cada clase (${fmt(cl)}).',
      'elige' => 'Puedes elegir entre cuota mensual (${fmt(m)}) o pagar por clase (${fmt(cl)}).',
      'segun_equipamiento' =>
        propio ? 'Como usas tu propio equipamiento, pagas cuota mensual (${fmt(m)}).' : 'Como usas equipamiento de la liga, pagas por clase (${fmt(cl)}).',
      _ => 'Pagas cuota mensual (${fmt(m)}).',
    };
    return mio ? 'Estás en $_nombre: $aplica' : 'Estás en $miEquipo. Si estuvieras en $_nombre: $aplica';
  }

  String _tuCasoGracia(ConfigLiga c, int? g) {
    final d = s.datos;
    if (d['personalLiga'] == true) return 'Eres personal de liga: no pagas cuota.';
    if (_exenta) return 'No pagas cuota, así que no necesitas clases de gracia.';
    final miEquipo = '${widget.miCaso?['equipo'] ?? d['categoria'] ?? ''}';
    // Solo si de verdad pagarías cuota mensual aquí (Victor, 2026-12-10).
    if (!_pagaMensualEn(c, miEquipo)) {
      return miEquipo == _nombre
          ? 'No pagas cuota mensual, así que las clases de gracia no te aplican.'
          : 'Estás en $miEquipo. En $_nombre no pagarías cuota mensual.';
    }
    final mio = miEquipo == _nombre;
    final detalle = g == null
        ? '$_nombre no usa clases de gracia.'
        : g == 0
        ? 'en $_nombre debes pagar la cuota antes de marcar Asistiré.'
        : 'tienes $g ${g == 1 ? 'clase' : 'clases'} al mes en ${g == 1 ? 'la' : 'las'} que puedes entrenar sin haber pagado aún la cuota.';
    return mio ? 'Estás en $_nombre: $detalle' : 'Estás en $miEquipo. En $_nombre: $detalle';
  }

  String _tuCasoPagoTecnico() {
    if (s.esCoach) return 'Formas parte del equipo técnico: los entrenamientos de $_nombre que des cuentan para este pago.';
    return 'No estás en el equipo técnico, así que este pago no te aplica directamente.';
  }

  String _tuCasoFechaLimite(ConfigLiga c) {
    final d = s.datos;
    final miEquipo = '${widget.miCaso?['equipo'] ?? d['categoria'] ?? ''}';
    // Con las claves reales y solo si paga cuota mensual (Victor, 2026-12-10).
    if (d['personalLiga'] == true || _exenta || (miEquipo == _nombre && !_pagaMensualEn(c, miEquipo))) {
      return 'No pagas cuota mensual, así que la fecha límite no te aplica.';
    }
    if (!_pagaMensualEn(c, miEquipo)) return 'Estás en $miEquipo. En $_nombre no pagarías cuota mensual, así que la fecha límite no te aplicaría.';
    final e = ConfigEquipo(c, _nombre);
    final dia = e.diaFechaLimite;
    final rec = e.cuotaRecargo > 0 ? ' Después de los ${e.cuotaGraciaDias} días de gracia se suma un recargo.' : '';
    final txt = dia <= 0 ? 'en $_nombre la cuota no tiene fecha límite fija.' : 'tu cuota vence el día $dia de cada mes.$rec';
    return miEquipo == _nombre ? 'Estás en $_nombre: $txt' : 'Estás en $miEquipo. En $_nombre: $txt';
  }

  String _tuCasoPremioPago(ConfigLiga c, int dia, String textoPremioPago, Map<String, dynamic> recompensa) {
    final d = s.datos;
    final miEquipo = '${widget.miCaso?['equipo'] ?? d['categoria'] ?? ''}';
    // Con las claves reales y solo si paga cuota mensual (Victor, 2026-12-10).
    if (d['personalLiga'] == true || _exenta || (miEquipo == _nombre && !_pagaMensualEn(c, miEquipo))) {
      return 'No pagas cuota mensual, así que este premio no te aplica.';
    }
    if (!_pagaMensualEn(c, miEquipo)) return 'Estás en $miEquipo. En $_nombre no pagarías cuota mensual, así que este premio no te aplicaría.';
    final hay = recompensa['activa'] != false && textoPremioPago.isNotEmpty;
    final txt = !hay
        ? 'por ahora $_nombre no da premio por pagar a tiempo.'
        : (dia > 0 ? 'si pagas tu cuota hasta el día $dia, recibes $textoPremioPago al aprobarse el pago.' : 'si pagas a tiempo, recibes $textoPremioPago.');
    return miEquipo == _nombre ? 'Estás en $_nombre: $txt' : 'Estás en $miEquipo. En $_nombre: $txt';
  }

  String _tuCasoEquipamientoPropio(String propio) {
    final d = s.datos;
    if (d['personalLiga'] == true) return 'Eres personal de liga: no necesitas cumplir requisitos de equipo.';
    final reqIds = {for (final x in ((t['requisitos'] as Map?)?['propio'] as List? ?? const [])) '$x'};
    final miEquipoLiga = (d['equipoLiga'] as Map?) ?? const {};
    final tieneTodoPropio = tieneEquipoPropio(d);
    if (propio.isEmpty) {
      return tieneTodoPropio
          ? 'Usas tu propio equipamiento, y $_nombre tampoco exige equipamiento propio.'
          : 'Usas equipamiento de la liga y $_nombre te permite entrenar así.';
    }
    final usaAlgoDeLoPedido = reqIds.isNotEmpty ? reqIds.any(miEquipoLiga.containsKey) : !tieneTodoPropio;
    if (usaAlgoDeLoPedido) {
      return 'Hoy usas equipamiento de la liga, así que no cumples este requisito de $_nombre ($propio). Si pasas a usar equipamiento propio en Mi perfil, ya lo cumplirías.';
    }
    return 'Ya usas tu propio equipamiento ($propio), así que cumples este requisito para estar en $_nombre.';
  }

  String _tuCasoCurso() {
    final d = s.datos;
    if (d['personalLiga'] == true) return 'Eres personal de liga: no necesitas cursos para estar en un equipo.';
    final req = (t['requisitos'] as Map?) ?? const {};
    final cursoId = '${req['cursoId'] ?? ''}'.trim();
    final cursoNombre = '${req['cursoNombre'] ?? 'el curso requerido'}';
    if (cursoId.isEmpty) return '$_nombre no exige tener ningún curso aprobado.';
    final yoPersona = widget.gente.where((x) => x.nombre.toLowerCase() == (s.nombre ?? '').toLowerCase()).firstOrNull;
    if (yoPersona != null && yoPersona.cursosAprobados.contains(cursoId)) {
      return 'Ya aprobaste $cursoNombre, así que cumples este requisito para $_nombre.';
    }
    return 'Aún no tienes aprobado $cursoNombre. Cuando se abra una edición, puedes inscribirte desde Calendario, en Cursos.';
  }

  String _tuCasoPrestamo() {
    final d = s.datos;
    if (tieneEquipoPropio(d)) {
      return 'Usas equipamiento propio: si se te rompe algo o le das mantenimiento, puedes solicitar equipamiento de emergencia desde Mi perfil, en Equipamiento.';
    }
    return 'Usas equipamiento de la liga para entrenar: puedes revisar o cambiar tu talla en Mi perfil, en Equipamiento.';
  }

  String _tuCasoPuntos(Map? pe) {
    final mc = widget.miCaso;
    if (mc != null && mc['personal'] == true) return 'Eres personal de liga: no sumas puntos por asistencia.';
    final miEquipo = '${mc?['equipo'] ?? s.datos['categoria'] ?? ''}';
    final pts = (mc?['puntos'] as num?)?.toInt() ?? 0;
    final tar = (mc?['tareas'] as num?)?.toInt() ?? 0;
    final act = (pe?['actual'] as Map?) ?? const {};
    final detalle = textoPuntosVersion(act);
    if (miEquipo == _nombre) {
      return 'Estás en $_nombre ($detalle). Este mes llevas $pts puntos totales ($tar por tareas).';
    }
    return 'Estás en $miEquipo. En $_nombre las asistencias suman: $detalle.';
  }

  String _tuCasoQueCuenta(Map<String, dynamic> rc) {
    final mc = widget.miCaso;
    if (mc != null && mc['personal'] == true) return 'Eres personal de liga: no necesitas sumar clases.';
    final miEquipo = '${mc?['equipo'] ?? s.datos['categoria'] ?? ''}';
    final clases = (mc?['clases'] as num?)?.toInt() ?? 0;
    final hubo = (mc?['clasesHubo'] as num?)?.toInt() ?? 0;
    final resumen = textoQueCuenta(rc);
    if (miEquipo == _nombre) {
      return 'Estás en $_nombre: este mes llevas $clases ${clases == 1 ? 'clase' : 'clases'} de $hubo que hubo ($resumen).';
    }
    return 'Estás en $miEquipo. En $_nombre cuenta como clase: $resumen.';
  }

  /// Tu caso con lo que llevas este mes (Victor, 2026-12-07): clases, puntos
  /// y si así sigues (o subes) o dejarías de estar en el equipo.
  String? _tuCasoMes(_Regla r, {required bool subir}) {
    final mc = widget.miCaso;
    if (mc == null) return null;
    if (mc['personal'] == true) return 'Eres personal de liga: no cambias de equipo.';
    if (mc['congela'] == true) return 'Estás en ${mc['estado']}: tu equipo queda como está hasta que vuelvas.';
    int n(Object? v) => (v as num?)?.toInt() ?? 0;
    final clases = n(mc['clases']), hubo = n(mc['clasesHubo']);
    final pts = r.fuente == 'todos' ? n(mc['puntos']) : n(mc['tareas']);
    String cl(int x) => '$x ${x == 1 ? 'clase' : 'clases'}';
    final queP = r.fuente == 'todos' ? 'puntos' : 'puntos por tareas';
    var vas = 'Este mes vas ${cl(clases)} y $pts $queP.${hubo == 0 ? ' Aún no ha habido clases este mes.' : ''}';
    // Mínimos según lo que hubo este mes (Victor, 2026-12-07): si se cancelan
    // clases o no hay tareas, baja; si no hubo nada, esa parte no cuenta.
    final dispo = r.fuente == 'todos' ? null : (mc['puntosHubo'] as num?)?.toInt();
    final minC = r.clases <= 0 ? 0 : (hubo < r.clases ? hubo : r.clases);
    final minP = r.puntos <= 0 ? 0 : (dispo != null && dispo < r.puntos ? dispo : r.puntos);
    final okC = clases >= minC, okP = pts >= minP;
    final partes = [if (minC > 0) okC, if (minP > 0) okP];
    final cumple = partes.isEmpty || (r.logica == 'Y' ? partes.every((x) => x) : partes.any((x) => x));
    final ajuste = [
      if (r.clases > 0 && hubo < r.clases && hubo > 0) 'Como este mes solo ha habido ${cl(hubo)}, por ahora con ${cl(hubo)} cumples.',
      if (r.puntos > 0 && dispo != null && dispo < r.puntos)
        dispo == 0 ? 'No has hecho tareas este mes, así que los puntos no cuentan.' : 'Solo ha habido tareas por $dispo puntos, así que con eso cumples.',
    ].join(' ');
    final faltan = [if (minC > 0 && !okC) cl(minC - clases), if (minP > 0 && !okP) '${minP - pts} $queP'].join(r.logica == 'Y' ? ' y ' : ' o ');
    vas = ajuste.isEmpty ? vas : '$vas $ajuste';
    if (subir) {
      return cumple ? '$vas Si sigues así, este mes cuenta para subir a $_nombre.' : '$vas Te faltan $faltan para que este mes cuente para subir a $_nombre.';
    }
    if (cumple) return '$vas Vas bien: si sigues así, sigues en $_nombre.';
    final riesgo = mc['riesgoHasta'] != null ? ' Estás en tu tiempo para ponerte al día.' : '';
    return '$vas Te faltan $faltan.$riesgo Si sigues así, dejarás de estar en $_nombre.';
  }

  Sesion get s => widget.sesion;
  bool get _piso => t['es_default'] == true;
  String get _nombre => '${t['nombre']}';
  Map<String, dynamic>? get _debajo {
    final i = widget.tiers.indexWhere((x) => x['id'] == t['id']);
    return i + 1 < widget.tiers.length ? widget.tiers[i + 1] : null;
  }

  String get _nombreDebajo => '${_debajo?['nombre'] ?? 'el equipo inicial'}';

  /// Lo que pide el equipo al inscribirse con su enlace, dicho con todas
  /// las letras (Victor, 2026-11-16).
  String get _textoInvitar {
    final pide = _propioNombres(t);
    if (_piso || pide.isEmpty) return 'Quien se inscribe con este enlace entra a $_nombre.';
    return 'Quien se inscribe con este enlace entra a $_nombre si tiene propio: ${_unirY(pide)}; '
        'si no, entra a $_nombreDebajo y se le explica por qué.';
  }

  /// Cobros, clase de gracia, equipamiento y lo de toda la liga que afecta
  /// al equipo (antes en Reglas → "Puntos y equipos").
  /// Cómo se sube o baja del equipo: arriba de todo (QA 2026-11-27).
  Widget _bannerSubir() {
    if (_piso) return const SizedBox.shrink();
    final r = _Regla.de(t);
    final propio = _unirY(_propioNombres(t));
    final curso = '${(t['requisitos'] as Map?)?['cursoNombre'] ?? ''}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: BannerAyuda(
        clave: 'equipo_subir_$_nombre',
        titulo: 'Cómo se sube o baja de $_nombre',
        texto: 'Así se entra, se sigue y se sale de $_nombre según sus reglas.',
        pasos: [
          (Symbols.verified_rounded, 'Para seguir en $_nombre: ${r.texto}.'),
          (Symbols.trending_up_rounded, 'Para subir desde $_nombreDebajo: cumplirlo ${r.textoSubir.replaceAll(' cumpliéndolo', '')}.'),
          (
            Symbols.trending_down_rounded,
            r.gracia == 0
                ? 'Si se deja de cumplir, se baja a $_nombreDebajo en el siguiente cálculo.'
                : 'Si se deja de cumplir, hay ${textoPlazo(r.gracia, r.graciaUnidad)} para ponerse al día; si no, se baja a $_nombreDebajo.',
          ),
          if (propio.isNotEmpty) (Symbols.roller_skating_rounded, 'Equipamiento: hay que tener propio $propio.'),
          if (curso.isNotEmpty) (Symbols.school_rounded, 'Curso: hay que tener aprobado $curso.'),
          (Symbols.event_repeat_rounded, 'Los cambios de equipo se aplican en la fecha que fija la liga.'),
        ],
      ),
    );
  }

  /// Recompensa por pagar a tiempo sin la clase gratis si el equipo no cobra
  /// por clase: no se podría usar (Victor, 2026-12-11, igual que el servidor).
  static Map<String, dynamic> _sinClaseGratis(Map<String, dynamic> r, String modo) =>
      modo == 'clase' || r['claseGratis'] != true ? r : {...r, 'claseGratis': false};

  List<Widget> _reglasDelEquipo(BuildContext context, {bool conLiga = true}) {
    final c = ConfigLiga.de(s);
    final modo = '${c.cobroEquipo(_nombre)['modo']}';
    final porMes = const {'mes', 'elige', 'segun_equipamiento'}.contains(modo);
    // Las clases de gracia solo rigen con cobro 'mes', como en el servidor (Victor, 2026-12-10).
    final conGracia = modo == 'mes';
    final g = c.graciaClases(_nombre);
    final propio = _unirY(_propioNombres(t));
    final curso = '${(t['requisitos'] as Map?)?['cursoNombre'] ?? ''}'.trim();
    Future<void> abrir(Widget w) async {
      await SubAjustes.abrir(context, w);
      if (mounted) setState(() {});
    }

    // Desplegable de cómo se paga en este equipo, con sus valores (Victor, QA 2026-11-26).
    final dia = porMes ? ConfigEquipo(c, _nombre).diaFechaLimite : 0;
    // Desplegables que explican cada regla en su sección (Victor, 2026-11-27).
    // La clase gratis solo sirve en un equipo que cobra por clase: a quien paga
    // por mes no se le da ni se le muestra (Victor, 2026-12-11).
    final recompensa = porMes ? _sinClaseGratis(ConfigEquipo(c, _nombre).recompensaPago, modo) : const <String, dynamic>{};
    final textoPremioPago = textoRecompensa(recompensa);
    final pe = (_rl?['puntosEquipos'] as Map?)?[_nombre] as Map?;
    // En Reglas › Equipos cada fila es una pregunta con su respuesta de sí o no
    // (Victor, 2026-12-06), como «¿Qué pide para seguir…?». En la ficha del equipo
    // quedan los títulos de siempre.
    final q = widget.embebido;
    String si(bool cumple, String detalle) => '${cumple ? 'Sí' : 'No'}${detalle.isEmpty ? '' : ', $detalle'}.';
    // Filtro por tipo que viene de Reglas (Victor, 2026-12-09): cobros,
    // asistencia o equipos. Vacío = todo.
    final filtros = widget.embebido ? widget.filtrosTipo : const <String>{};
    bool ver(String tipo) => filtros.isEmpty || filtros.contains(tipo);
    return [
      if (ver('cobros')) ...[
        const SizedBox(height: 8),
        const _Seccion('PAGOS'),
        // Una sola tarjeta informativa por subsección (Victor, 2026-12-11):
        // cómo se paga y el premio por pagar a tiempo, juntos.
        BannerAyuda(
          clave: 'equipo_pagos_$_nombre',
          titulo: '¿Cómo se paga en $_nombre?',
          texto: textoCobroEquipo(c, _nombre),
          pasos: [
            if (porMes) ...[
              if (conGracia)
                (
                  Symbols.redeem_rounded,
                  g == null
                      ? 'Clase de gracia: este equipo no la usa.'
                      : g == 0
                      ? 'Clase de gracia: no hay. Hay que pagar la cuota del mes antes de marcar Asistiré.'
                      : 'Clase de gracia: cada mes tienes $g ${g == 1 ? 'entrenamiento' : 'entrenamientos'} en ${g == 1 ? 'el' : 'los'} que no se te pide pagar. Después, pagar la cuota es obligatorio para marcar Asistiré.',
                ),
              (
                Symbols.event_busy_rounded,
                dia > 0 ? 'Fecha límite: la cuota del mes se paga hasta el día $dia.' : 'Fecha límite: la cuota no tiene una fecha límite fija.',
              ),
            ],
            (Symbols.receipt_long_rounded, 'Cada pago queda registrado. Puedes verlo en Calendario, en Actividad, Pagos y suscripciones.'),
            if (porMes && recompensa['activa'] != false && textoPremioPago.isNotEmpty)
              (
                Symbols.emoji_events_rounded,
                'Premio por pagar a tiempo: si pagas la cuota del mes hasta el día $dia recibes $textoPremioPago. Se da solo cuando se aprueba el pago.',
              ),
          ],
        ),
        _Fila(
          icono: Symbols.payments_rounded,
          clave: 'Cobros',
          titulo: q ? '¿Cómo se paga en $_nombre?' : 'Cobros',
          texto: textoCobroEquipo(c, _nombre),
          tuCaso: q ? _tuCasoCobros(c, c.cobroEquipo(_nombre)) : null,
          alTocar: () => abrir(CobroEquipoScreen(config: c, equipo: _nombre)),
        ),
        if (conGracia)
          _Fila(
            icono: Symbols.redeem_rounded,
            clave: 'Clases de gracia',
            titulo: q ? '¿Se puede entrenar sin haber pagado el mes?' : 'Clases de gracia',
            texto: q
                ? (g == null
                      ? si(false, 'este equipo no usa clases de gracia')
                      : g == 0
                      ? si(false, 'hay que pagar la cuota antes de marcar Asistiré')
                      : si(true, '$g ${g == 1 ? 'clase' : 'clases'} al mes antes de pagar la cuota'))
                : g == null
                ? 'No usa clases de gracia'
                : (g == 0 ? 'Debe pagar antes de marcar Asistiré' : '$g ${g == 1 ? 'clase' : 'clases'} al mes sin haber pagado'),
            tuCaso: q ? _tuCasoGracia(c, g) : null,
            alTocar: () async {
              await editarGracia(context, s, c, soloEquipo: _nombre);
              if (mounted) setState(() {});
            },
          ),
        // Pago a coaches por equipo (Victor, 2026-11-26).
        if (!widget.soloLectura && s.tieneArea('finanzas'))
          _Fila(
            icono: Symbols.sports_rounded,
            clave: 'Pago al equipo técnico',
            titulo: q ? '¿Cuánto recibe el equipo técnico?' : 'Pago al equipo técnico',
            // Sin cobro no hay de dónde sacar un porcentaje (Victor, 2026-12-10).
            texto: modo == 'sin_cobro'
                ? '$_nombre no paga cuota: puede recibir un monto por entrenamiento'
                : 'Cuánto de lo que paga $_nombre va al equipo técnico, o un monto por entrenamiento',
            tuCaso: q ? _tuCasoPagoTecnico() : null,
            alTocar: () => abrir(PagoCoachesScreen(sesion: s, equipo: _nombre)),
          ),
        // Reglas propias del equipo (Victor, 2026-11-17): fecha límite y recompensa.
        if (porMes) ...[
          _Fila(
            icono: Symbols.event_busy_rounded,
            clave: 'Fecha límite de pago',
            titulo: q ? '¿Tiene su propia fecha límite de pago?' : 'Fecha límite de pago',
            texto: () {
              final pr = ConfigEquipo.propias(c, _nombre), e = ConfigEquipo(c, _nombre);
              if (q) {
                return pr.containsKey('cuotaVenceDia')
                    ? si(true, 'la cuota se paga hasta el día ${e.diaFechaLimite}')
                    : si(false, 'usa la de la liga: hasta el día ${e.diaFechaLimite}');
              }
              return 'Día ${e.diaFechaLimite} · ${pr.containsKey('cuotaVenceDia') ? 'solo para este equipo' : 'igual que en la liga'}';
            }(),
            tuCaso: q ? _tuCasoFechaLimite(c) : null,
            alTocar: () => _reglaPropia(context, c, 'Fecha límite de pago', const [
              'cuotaVenceDia',
              'cuotaGraciaDias',
              'cuotaRecargo',
              'cuotaRecargoTipo',
              'cuotaRecargoModo',
            ], () => VencimientoScreen(config: ConfigEquipo(c, _nombre))),
          ),
          _Fila(
            icono: Symbols.workspace_premium_rounded,
            clave: 'Recompensa por pagar a tiempo',
            titulo: q ? '¿Hay premio por pagar a tiempo?' : 'Recompensa por pagar a tiempo',
            texto: () {
              final pr = ConfigEquipo.propias(c, _nombre), r = _sinClaseGratis(ConfigEquipo(c, _nombre).recompensaPago, modo), t = textoRecompensa(r);
              if (q) {
                final hay = r['activa'] != false && t.isNotEmpty;
                final donde = pr.containsKey('recompensaPago') ? 'solo en este equipo' : 'igual que en la liga';
                return hay ? si(true, 'recibe $t ($donde)') : si(false, donde);
              }
              final que = r['activa'] == false || t.isEmpty ? 'Sin recompensa' : 'Recibe $t';
              return '$que · ${pr.containsKey('recompensaPago') ? 'solo para este equipo' : 'igual que en la liga'}';
            }(),
            tuCaso: q ? _tuCasoPremioPago(c, dia, textoPremioPago, recompensa) : null,
            alTocar: () => _reglaPropia(context, c, 'Recompensa por pagar a tiempo', const [
              'recompensaPago',
            ], () => RecompensasPagoScreen(config: ConfigEquipo(c, _nombre))),
          ),
        ],
      ],
      if (ver('equipos')) ...[
        const SizedBox(height: 8),
        const _Seccion('EQUIPAMIENTO'),
        // Una sola tarjeta informativa por subsección (Victor, 2026-12-11).
        BannerAyuda(
          clave: 'equipo_equipamiento_$_nombre',
          titulo: '¿Qué equipamiento necesita $_nombre?',
          texto: '$_nombre puede pedir equipamiento propio y un curso aprobado; lo que falte se puede pedir prestado a la liga.',
          pasos: [
            (
              Symbols.roller_skating_rounded,
              propio.isEmpty ? 'Equipamiento propio: no se pide, se puede usar el de la liga.' : 'Equipamiento propio: pide tener $propio.',
            ),
            (Symbols.school_rounded, curso.isEmpty ? 'Curso aprobado: no se pide.' : 'Curso aprobado: pide tener $curso.'),
            (Symbols.handshake_rounded, 'Préstamo: si falta algo, se puede pedir a la liga según las reglas del Inventario.'),
          ],
        ),
        if (!_piso)
          _Fila(
            icono: Symbols.roller_skating_rounded,
            clave: 'Equipamiento propio',
            titulo: q ? '¿Pide equipamiento propio?' : 'Equipamiento propio',
            texto: q
                ? (propio.isEmpty ? si(false, 'se puede usar el de la liga') : si(true, propio))
                : (propio.isEmpty ? 'No pide equipamiento propio' : 'Pide propio: $propio'),
            tuCaso: q ? _tuCasoEquipamientoPropio(propio) : null,
            alTocar: () async {
              if (await editarEquipamientoPropio(context, s, t) && mounted) {
                final r = await s.api.get('getTiers', {'adminToken': s.adminToken});
                final nuevo = (r['tiers'] as List? ?? const []).whereType<Map>().where((x) => x['id'] == t['id']);
                if (mounted && nuevo.isNotEmpty) setState(() => t = Map<String, dynamic>.from(nuevo.first));
              }
            },
          ),
        // Requisito "tener aprobado tal curso" (Victor, 2026-11-26).
        if (!_piso)
          _Fila(
            icono: Symbols.school_rounded,
            clave: 'Curso aprobado',
            titulo: q ? '¿Pide tener un curso aprobado?' : 'Curso aprobado',
            texto: '${(t['requisitos'] as Map?)?['cursoId'] ?? ''}'.isEmpty
                ? (q ? si(false, '') : 'No pide un curso')
                : q
                ? si(true, '${(t['requisitos'] as Map?)?['cursoNombre'] ?? 'un curso'}')
                : 'Pide tener aprobado ${(t['requisitos'] as Map?)?['cursoNombre'] ?? 'un curso'}',
            tuCaso: q ? _tuCasoCurso() : null,
            alTocar: () async {
              if (await editarCursoRequerido(context, s, t) && mounted) {
                final r = await s.api.get('getTiers', {'adminToken': s.adminToken});
                final nuevo = (r['tiers'] as List? ?? const []).whereType<Map>().where((x) => x['id'] == t['id']);
                if (mounted && nuevo.isNotEmpty) setState(() => t = Map<String, dynamic>.from(nuevo.first));
              }
            },
          ),
        // Solo con una regla de préstamo creada; quien edita el equipo la ve
        // siempre para poder crearla (Victor, 2026-12-10).
        if (_hayPrestamo || (!q && !widget.soloLectura))
          _Fila(
            icono: Symbols.handshake_rounded,
            clave: 'Préstamo de equipamiento',
            titulo: q ? '¿Cuándo se puede pedir equipamiento de la liga?' : 'Préstamo de equipamiento',
            texto: q ? 'Según las reglas de préstamo del Inventario.' : 'Cuándo puede pedir equipamiento de la liga',
            tuCaso: q ? _tuCasoPrestamo() : null,
            alTocar: () => abrir(ReglasPrestamoScreen(repo: InventarioRepo(s))),
          ),
        const SizedBox(height: 8),
      ],
      if (ver('asistencia')) ...[
        const SizedBox(height: 8),
        const _Seccion('PUNTOS Y CLASES'),
        // Una sola tarjeta informativa por subsección (Victor, 2026-12-11):
        // puntos, tareas y premios por asistir, juntos.
        BannerAyuda(
          clave: 'equipo_puntos_$_nombre',
          titulo: '¿Cómo se ganan puntos y premios en $_nombre?',
          texto: _premios.isEmpty
              ? 'En $_nombre se suman puntos por venir a entrenar y por hacer tareas.'
              : 'En $_nombre se suman puntos por venir a entrenar y por hacer tareas, y hay premios por asistir.',
          pasos: [
            (
              Symbols.event_available_rounded,
              pe == null
                  ? 'Asistencia: todavía no se eligieron los puntos; se cambian abajo, en Puntos por asistencia.'
                  : 'Asistencia: ${textoPuntosVersion((pe['actual'] as Map?) ?? const {})}.',
            ),
            // Las tareas suman en cualquier equipo (QA 2026-11-27).
            (Symbols.task_alt_rounded, 'Tareas: cada tarea terminada y aprobada suma los puntos que indica.'),
            if (_premios.isEmpty) (Symbols.emoji_events_rounded, 'Premios: por ahora no hay premios por asistencia en este equipo.'),
            for (final x in _premios)
              (
                Symbols.local_fire_department_rounded,
                '${x['nombre']}: por ${x['condicionTexto']}, ${x['premioTexto']}${x['deLaLiga'] == true ? ' (de toda la liga)' : ''}.',
              ),
          ],
        ),
        _Fila(
          icono: Symbols.star_outline_rounded,
          clave: 'Puntos por asistencia',
          titulo: q ? '¿Venir a entrenar suma puntos?' : 'Puntos por asistencia',
          texto: () {
            final pe = (_rl?['puntosEquipos'] as Map?)?[_nombre] as Map?;
            if (pe == null) return q ? 'Toca Cambiar para elegir cuántos puntos da venir a horario o tarde.' : 'Cuántos puntos da venir a horario o tarde';
            final prox = pe['proxima'] as Map?;
            final act = (pe['actual'] as Map?) ?? const {};
            final suma =
                (act['aTiempo'] is num && (act['aTiempo'] as num) > 0) || (act['tardeCuenta'] != false && act['tarde'] is num && (act['tarde'] as num) > 0);
            return [
              q ? si(suma, textoPuntosVersion(act)) : textoPuntosVersion(act),
              if (prox != null) 'Desde el ${Fechas.corta(DateTime.parse('${prox['desde']}'))}: ${textoPuntosVersion(prox)}',
            ].join('\n');
          }(),
          tuCaso: q ? _tuCasoPuntos(pe) : null,
          alTocar: () async {
            if (await editarPuntosEquipo(context, s, _nombre)) _cargarReglas();
          },
        ),
        _Fila(
          icono: Symbols.event_available_rounded,
          clave: 'Qué cuenta como clase',
          titulo: q ? '¿Qué cuenta como clase?' : 'Qué cuenta como clase',
          texto: _rl == null
              ? 'Qué eventos suman para los requisitos'
              : textoQueCuenta(reglaClaseEquipo((_rl!['reglas'] as Map<String, dynamic>?) ?? const {}, _nombre)),
          tuCaso: q ? _tuCasoQueCuenta(_rl == null ? const {} : reglaClaseEquipo((_rl!['reglas'] as Map<String, dynamic>?) ?? const {}, _nombre)) : null,
          alTocar: () async {
            if (await editarQueCuentaEquipo(context, s, _nombre)) _cargarReglas();
          },
        ),
      ],
      if (conLiga) ...[
        const SizedBox(height: 8),
        const _Seccion('DE TODA LA LIGA'),
        // Una sola tarjeta informativa por subsección (Victor, 2026-12-11):
        // lo de la liga y los fondos de viaje, juntos.
        BannerAyuda(
          clave: 'equipo_liga_$_nombre',
          titulo: '¿Qué reglas son de toda la liga?',
          texto: 'Estas reglas valen para todos los equipos; cada equipo puede cambiar solo sus pagos.',
          pasos: [
            (Symbols.rule_folder_rounded, 'Cobros, asistencia, puntos, equipamiento y privacidad se cambian en Reglas de la liga.'),
            if (t['califica_fondos_viaje'] == true)
              (
                Symbols.flight_takeoff_rounded,
                'Fondos de viaje: quienes están en $_nombre participan de los fondos de viaje. Cuando la liga viaja a un torneo, aporta parte del costo según sus reglas.',
              ),
            (Symbols.event_repeat_rounded, 'Cuándo se aplican los cambios de equipo y el historial son para toda la liga.'),
          ],
        ),
        _Fila(
          icono: Symbols.rule_folder_rounded,
          titulo: 'Reglas de la liga',
          texto: 'Cobros, asistencia, puntos, equipamiento y privacidad · cada equipo puede cambiar sus pagos',
          alTocar: () => abrir(ReglasLigaScreen(sesion: s)),
        ),
        if (s.tieneArea('finanzas'))
          _Fila(
            icono: Symbols.flight_takeoff_rounded,
            titulo: 'Fondos de viaje',
            texto: 'Cuánto se da para viajar y cómo se reparte',
            alTocar: () => abrir(FondosViajeScreen(repo: TesoreriaRepo(s))),
          ),

        for (final (id, icono, titulo, texto) in const [
          ('corte', Symbols.event_repeat_rounded, 'Cuándo se aplican los cambios', 'Cuándo se sube o baja de equipo'),
          ('historial', Symbols.history_rounded, 'Historial de cambios', 'Últimos 6 meses'),
        ])
          _Fila(
            icono: icono,
            titulo: titulo,
            texto: '$texto · cambia para todos los equipos',
            alTocar: () => id == 'historial'
                ? Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => HistorialAjustesScreen(sesion: s, grupo: 'equipos'),
                    ),
                  )
                : editarCorteEquipos(context, s, widget.tiers),
          ),
      ],
    ];
  }

  /// "Igual que en la liga" o "Solo para este equipo" (Victor, 2026-11-17).
  Future<void> _reglaPropia(BuildContext context, ConfigLiga c, String titulo, List<String> claves, Widget Function() pantalla) async {
    final propia = ConfigEquipo.propias(c, _nombre).keys.any(claves.contains);
    final v = await abrirHoja<bool>(
      context,
      builder: (h) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Text(titulo, style: Theme.of(h).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Cada equipo puede usar la de la liga o tener la suya. Rige desde que se guarda; los pagos y puntos anteriores no cambian.',
                style: TextStyle(fontSize: 13.5, color: h.pivot.textoSecundario),
              ),
            ),
            for (final (op, t, sub) in [
              (false, 'Igual que en la liga', 'Si la liga la cambia, cambia aquí también'),
              (true, 'Solo para $_nombre', 'Se elige aparte para este equipo'),
            ])
              ListTile(
                title: Text(t),
                subtitle: Text(sub),
                trailing: op == propia ? Icon(Symbols.check_rounded, color: h.pivot.marcaTexto) : null,
                onTap: () => Navigator.of(h).pop(op),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (v == null || !context.mounted) return;
    if (v) {
      await SubAjustes.abrir(context, pantalla());
    } else if (propia) {
      final m = ScaffoldMessenger.of(context);
      try {
        await ConfigEquipo(c, _nombre).igualQueLaLiga(claves);
        m.showSnackBar(const SnackBar(content: Text('Listo: usa lo de la liga desde ahora.')));
      } catch (e) {
        m.showSnackBar(SnackBar(content: Text(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.')));
      }
    }
    if (mounted) setState(() {});
  }

  String get _inicial => '${widget.tiers.firstWhere((x) => x['es_default'] == true, orElse: () => widget.tiers.last)['nombre']}';
  List<_Persona> get _miembros => widget.gente.where((x) => x.categoria == _nombre && x.evaluable && !x.usaEquipo).toList();
  List<_Persona> get _candidatos => _debajo == null ? const [] : widget.gente.where((x) => x.categoria == _nombreDebajo && x.evaluable).toList();

  void _aviso(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

  /// Frases del repaso para los requisitos del equipo (sin flechas, con lo de antes).
  List<String> _repasoEquipo(Map<String, Object?> cambios) {
    int n(Object? v) => (v as num?)?.toInt() ?? int.tryParse('$v') ?? 0;
    final l = <String>[];
    void campo(String k, String Function(int) frase) {
      if (!cambios.containsKey(k) || n(cambios[k]) == n(t[k])) return;
      l.add('Desde hoy, ${frase(n(cambios[k]))}. Antes, ${frase(n(t[k]))}.');
    }

    campo(
      'min_clases',
      (v) => v == 0 ? 'no se piden clases para estar en $_nombre' : 'para estar en $_nombre hay que venir a $v ${v == 1 ? 'clase' : 'clases'} por período',
    );
    campo('min_puntos', (v) => v == 0 ? 'no se piden puntos para estar en $_nombre' : 'para estar en $_nombre hay que sumar $v puntos por período');
    campo(
      'meses_gracia_demotion',
      (v) => v == 0
          ? 'quien no cumple baja de equipo en el próximo corte'
          : 'quien no cumple tiene $v ${v == 1 ? 'período' : 'períodos'} más para ponerse al día antes de bajar de equipo',
    );
    campo('meses_consecutivos_ascenso', (v) => 'para subir a $_nombre hay que cumplir $v ${v == 1 ? 'período' : 'períodos'} seguidos');
    return l;
  }

  Future<void> _guardar(Map<String, Object?> cambios, {_Regla? regla, String ok = 'Guardado'}) async {
    // Repaso antes de guardar (Victor, 2026-12-04).
    final repaso = _repasoEquipo(cambios);
    if (repaso.isNotEmpty) {
      final seguir = await repasarCambio(
        context,
        cambia: repaso,
        efecto: 'Rige desde el próximo corte de equipos. Nadie baja de equipo antes de terminar su período de gracia, y lo ya cumplido no se pierde.',
      );
      if (!seguir || !mounted) return;
    }
    setState(() => _ocupado = true);
    try {
      final base = (regla ?? _Regla.de(t)).params({...t, ...cambios});
      final nuevo = await _guardarTier(s, {...base, ...cambios.map((k, v) => MapEntry(k, v is Map ? jsonEncode(v) : v))});
      if (!mounted) return;
      setState(() {
        if (nuevo.isNotEmpty) t = Map.of(nuevo);
        _ocupado = false;
      });
      _aviso(ok);
    } catch (e) {
      if (!mounted) return;
      setState(() => _ocupado = false);
      _aviso(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.');
    }
  }

  // Subsección en vez de hoja inferior (Victor, 2026-11-15).
  Future<bool?> _hoja(String titulo, List<Widget> Function(StateSetter set) contenido, {String boton = 'Guardar'}) =>
      abrirSubseccion(context, titulo: titulo, contenido: contenido, boton: boton);

  /// Mantenerse en el equipo, por pasos (Victor, 2026-11-16: la hoja con
  /// todo junto daba miedo tocarla).
  Future<void> _mantener() async {
    final antes = _Regla.de(t);
    final r = await Navigator.of(context).push<_Regla>(
      MaterialPageRoute(
        builder: (_) => _MantenerAsistente(antes: antes, miembros: _miembros, candidatos: _candidatos, nombre: _nombre, debajo: _nombreDebajo),
      ),
    );
    if (r != null) await _guardar(const {}, regla: r);
  }

  Future<void> _subir() async {
    final antes = _Regla.de(t);
    final r = antes.copia();
    final ok = await _hoja('Ascenso al equipo', (set) {
      return [
        SelectorNumero(valor: r.subir, min: 1, max: 12, etiqueta: r.subir == 1 ? 'mes' : 'meses seguidos', alCambiar: (v) => set(() => r.subir = v.toInt())),
        const SizedBox(height: 12),
        _Nota(texto: 'Desde $_nombreDebajo, sube quien cumple lo de $_nombre ${r.textoSubir.replaceFirst(' cumpliéndolo', '')}.'),
      ];
    });
    if (ok == true) await _guardar(const {}, regla: r);
  }

  Future<void> _bajar() async {
    final antes = _Regla.de(t);
    final r = antes.copia();
    final ok = await _hoja('Descenso del equipo', (set) {
      return [
        SelectorPlazo(valor: r.gracia, unidad: r.graciaUnidad, min: 0, max: 52, alCambiar: (v, u) => set(() => (r.gracia = v, r.graciaUnidad = u))),
        const SizedBox(height: 12),
        _Nota(
          texto: r.gracia == 0
              ? 'Si deja de cumplir, baja a $_nombreDebajo en el siguiente cálculo.'
              : 'Si deja de cumplir, tiene ${textoPlazo(r.gracia, r.graciaUnidad)} para ponerse al día antes de bajar a $_nombreDebajo.',
        ),
      ];
    });
    if (ok == true) await _guardar(const {}, regla: r);
  }

  Future<void> _renombrar() async {
    final c = TextEditingController(text: _nombre);
    final n = await mostrarDialogo<String>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        title: const Text('Nombre del equipo'),
        content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.words),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(d).pop(c.text.trim()), child: const Text('Guardar')),
        ],
      ),
    );
    if (n == null || n.isEmpty || n == _nombre) return;
    final nuevo = normalizarNombreEquipo(n);
    if (widget.tiers.any((x) => x['id'] != t['id'] && normalizarNombreEquipo('${x['nombre']}') == nuevo)) {
      _aviso('Ya hay un equipo con ese nombre en la liga.');
      return;
    }
    await _guardar({'nombre': n}, ok: 'Ahora se llama $n. Quienes estaban en $_nombre siguen en el equipo.');
  }

  Future<void> _logo() async {
    try {
      final u = await elegirYSubirLogo(context, s, '${t['id']}');
      if (u != null && mounted) {
        setState(() => t['logo'] = u);
        _aviso('Logo actualizado');
      }
    } catch (e) {
      _aviso(e is ApiException ? e.message : 'No se pudo subir el logo.');
    }
  }

  String get _enlace => '${ApiConfig.webAppUrl}/inscripcion/?equipo=${t['codigo_invitacion'] ?? ''}';

  Future<void> _mover(int d) async {
    final otros = widget.tiers.where((x) => x['es_default'] != true).toList();
    final i = otros.indexWhere((x) => x['id'] == t['id']);
    final j = i + d;
    if (i < 0 || j < 0 || j >= otros.length) return;
    final otro = otros[j];
    final miOrden = t['orden'], suOrden = otro['orden'];
    setState(() => _ocupado = true);
    try {
      await _guardarTier(s, {..._Regla.de(otro).params(otro), 'orden': miOrden});
      final nuevo = await _guardarTier(s, {..._Regla.de(t).params(t), 'orden': suOrden});
      if (mounted) Navigator.of(context).pop();
      _aviso(d < 0 ? '${nuevo['nombre']} quedó más arriba' : '${nuevo['nombre']} quedó más abajo');
    } catch (e) {
      if (mounted) setState(() => _ocupado = false);
      _aviso(e is ApiException ? e.message : 'No se pudo cambiar el orden.');
    }
  }

  Future<void> _borrar() async {
    final n = widget.gente.where((x) => x.categoria == _nombre).length;
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('¿Borrar $_nombre?'),
        content: Text(
          n == 0
              ? 'No hay nadie en este equipo.'
              : '${n == 1 ? 'La persona' : 'Las $n personas'} de $_nombre ${n == 1 ? 'pasa' : 'pasan'} a $_inicial. Sus puntos no cambian.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Borrar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final r = await s.api.post('deleteTier', {'adminToken': s.adminToken, 'id': t['id']});
    if (r['error'] != null) {
      _aviso('${r['error']}');
      return;
    }
    if (mounted) Navigator.of(context).pop();
    _aviso('$_nombre borrado');
  }

  /// Texto del buscador; null = cerrado.
  late String? _q = widget.buscar;
  late final _ctlQ = TextEditingController(text: widget.buscar ?? '');

  @override
  void dispose() {
    _abiertaTarjeta.removeListener(_avisarAbierta);
    _abiertaTarjeta.dispose();
    _ctlQ.dispose();
    super.dispose();
  }

  /// Abrir una regla de este equipo cierra «Cuándo se aplican los cambios»
  /// (Victor, 2026-12-09).
  void _avisarAbierta() {
    if ((_abiertaTarjeta.value ?? '').isEmpty) return;
    ReglasDeEquipo.abrioRegla.value++;
  }

  static String _plano(String x) => x
      .toLowerCase()
      .replaceAll(RegExp('[áà]'), 'a')
      .replaceAll(RegExp('[éè]'), 'e')
      .replaceAll(RegExp('[íì]'), 'i')
      .replaceAll(RegExp('[óò]'), 'o')
      .replaceAll(RegExp('[úùü]'), 'u');

  /// Con algo escrito, solo las filas que lo contienen (título o valor).
  List<Widget> _filtrar(BuildContext context, List<Widget> hijos) {
    final q = _plano(_q?.trim() ?? '');
    if (q.isEmpty) return hijos;
    final palabras = q.split(RegExp(r'\s+'));
    // Bug del QA (2026-11-26): solo miraba las filas sueltas, así que en la
    // vista de solo lectura (todo dentro de _SoloLectura/Column) nunca
    // encontraba nada. Ahora busca también dentro de esos contenedores.
    // También los desplegables que explican las reglas (2026-11-27).
    final filas = <(Widget, String)>[];
    void juntar(Widget w) {
      if (w is _Fila) {
        filas.add((w, '${w.titulo} ${w.texto}'));
      } else if (w is BannerAyuda) {
        filas.add((w, '${w.titulo} ${w.texto} ${w.pasos.map((x) => x.$2).join(' ')}'));
      } else if (w is _SoloLectura) {
        juntar(w.child);
      } else if (w is Column) {
        w.children.forEach(juntar);
      } else if (w is Padding && w.child != null) {
        juntar(w.child!);
      } else if (w is Resaltable) {
        juntar(w.child);
      }
    }

    hijos.forEach(juntar);
    final l = <Widget>[
      for (final (h, texto) in filas)
        if (palabras.every(_plano(texto).contains)) h,
    ];
    if (l.isNotEmpty) {
      return widget.soloLectura
          ? [
              _SoloLectura(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: l),
              ),
            ]
          : l;
    }
    return [
      Padding(
        padding: const EdgeInsets.only(top: 40),
        child: Text(
          'No hay resultados con esos filtros',
          textAlign: TextAlign.center,
          style: TextStyle(color: context.pivot.textoSecundario),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final r = _Regla.de(t);
    final otros = widget.tiers.where((x) => x['es_default'] != true).toList();
    final pos = otros.indexWhere((x) => x['id'] == t['id']);
    if (widget.embebido) {
      // Las tarjetas informativas de cada subsección se ven también acá
      // (Victor, 2026-12-11): explican la sección entera, no cada regla.
      final mc = widget.miCaso;
      final miEquipo = '${mc?['equipo'] ?? s.datos['categoria'] ?? ''}';
      final mio = miEquipo == _nombre;
      return _EstiloTarjetas(
        resaltar: widget.resaltar,
        claveResaltada: _kResaltada,
        abierta: _abiertaTarjeta,
        tuCaso: mio ? 'Eres de $_nombre: esta regla te aplica.' : 'No eres de $_nombre, así que esta regla no te aplica hoy.',
        child: AbsorbPointer(
          absorbing: _ocupado,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_piso) ...[
                _Fila(
                  icono: Symbols.verified_rounded,
                  clave: 'qué pide',
                  titulo: '¿Qué pide para seguir en $_nombre?',
                  texto: 'Pide ${r.texto}.',
                  alTocar: _mantener,
                  tuCaso: (mc != null && mc['personal'] == true)
                      ? 'Eres personal de liga: no cambias de equipo.'
                      : (mc != null && mc['congela'] == true)
                      ? 'Estás en ${mc['estado']}: tu equipo queda como está hasta que vuelvas.'
                      : (mio
                            ? _tuCasoMes(r, subir: false)
                            : 'No estás en $_nombre (estás en ${miEquipo.isEmpty ? 'otro equipo' : miEquipo}), así que esta regla no te aplica hoy.'),
                ),
                _Fila(
                  icono: Symbols.trending_up_rounded,
                  clave: 'cómo se sube',
                  titulo: '¿Cómo se sube desde $_nombreDebajo?',
                  texto: '${r.textoSubir}.',
                  alTocar: _subir,
                  tuCaso: _tuCasoSubir(r),
                ),
                _Fila(
                  icono: Symbols.trending_down_rounded,
                  clave: 'cuándo se baja',
                  titulo: '¿Cuándo se baja?',
                  texto: '${r.textoBajar}.',
                  alTocar: _bajar,
                  tuCaso: _tuCasoBajar(r),
                ),
              ],
              ..._reglasDelEquipo(context, conLiga: false),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        // Buscador dentro del equipo (Victor, 2026-11-16), como el de Mi Liga.
        title: AnimatedSwitcher(
          duration: Movimiento.corto,
          child: _q == null
              ? Text(
                  _nombre,
                  key: const ValueKey('t'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                )
              : CampoBusqueda(
                  key: const ValueKey('b'),
                  controller: _ctlQ,
                  hint: 'Buscar en $_nombre',
                  autofocus: widget.buscar == null,
                  onChanged: (v) => setState(() => _q = v),
                ),
        ),
        // Sin buscador (Victor, 2026-12-06): las reglas tienen su propia sección.
        // Solo queda si se llega desde el buscador de la liga.
        ocupado: _ocupado,
      ),
      body: AbsorbPointer(
        absorbing: _ocupado,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 40 + MediaQuery.paddingOf(context).bottom),
          children: _filtrar(context, [
            if (widget.soloLectura) ...[
              Center(
                child: LogoEquipo(nombre: _nombre, url: t['logo'] as String?, tamano: 88),
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  'Así funciona $_nombre. Solo los Pivots pueden cambiarlo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.textoSecundario),
                ),
              ),
              const SizedBox(height: 16),
              _bannerSubir(),
              // Invitar al equipo, justo debajo de «Cómo se sube o baja» (Victor, 2026-12-04; antes 2026-11-15): a la vista y fácil de
              // compartir. Quien no cumple lo que pide el equipo entra al inicial
              // y la inscripción le explica por qué.
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 8),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(gradient: PivotPaleta.degradadoMarca, borderRadius: BorderRadius.circular(PivotRadios.grande)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Symbols.person_add_rounded, color: PivotPaleta.sobreSeccion),
                          SizedBox(width: 8),
                          Text(
                            'Invita al equipo',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: PivotPaleta.sobreSeccion),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(_textoInvitar, style: TextStyle(color: PivotPaleta.sobreSeccion.withValues(alpha: 0.92))),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(backgroundColor: PivotPaleta.sobreSeccion, foregroundColor: p.marcaTexto),
                              onPressed: () => SharePlus.instance.share(ShareParams(text: 'Únete a $_nombre en Pivot: $_enlace')),
                              icon: const Icon(Symbols.share_rounded),
                              label: const Text('Compartir'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: PivotPaleta.sobreSeccion,
                                side: BorderSide(color: PivotPaleta.sobreSeccion.withValues(alpha: 0.7)),
                              ),
                              onPressed: () async {
                                await Clipboard.setData(ClipboardData(text: _enlace));
                                _aviso('Enlace copiado');
                              },
                              icon: const Icon(Symbols.content_copy_rounded),
                              label: const Text('Copiar'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              _SoloLectura(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!_piso) ...[
                      _Fila(icono: Symbols.verified_rounded, titulo: 'Mantenerse en el equipo', texto: 'Pide ${r.texto}.', alTocar: null),
                      _Fila(icono: Symbols.trending_up_rounded, titulo: 'Ascenso al equipo', texto: 'Desde $_nombreDebajo: ${r.textoSubir}.', alTocar: null),
                      _Fila(icono: Symbols.trending_down_rounded, titulo: 'Descenso del equipo', texto: '${r.textoBajar}.', alTocar: null),
                    ],
                    ..._reglasDelEquipo(context),
                  ],
                ),
              ),
            ] else ...[
              Center(
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _logo,
                  child: Stack(
                    children: [
                      LogoEquipo(nombre: _nombre, url: t['logo'] as String?, tamano: 88),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: CircleAvatar(
                          radius: 15,
                          backgroundColor: p.marca,
                          child: Icon(Symbols.edit_rounded, size: 16, color: p.sobreMarca),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              // Sin «Hoy lo cumplen…» en la vista del equipo (QA 2026-11-27).
              if (_piso)
                Center(
                  child: Text('Equipo inicial: quien se une entra aquí.', style: TextStyle(color: p.textoSecundario)),
                ),
              const SizedBox(height: 16),
              _bannerSubir(),
              _Fila(icono: Symbols.badge_rounded, titulo: 'Nombre del equipo', texto: _nombre, alTocar: _renombrar),
              if (!_piso) ...[
                if (otros.length > 1)
                  _Fila(
                    icono: Symbols.swap_vert_rounded,
                    titulo: 'Orden',
                    texto: 'Puesto ${pos + 1} de ${otros.length} (el de arriba es el más exigente)',
                    alTocar: null,
                    final_: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(tooltip: 'Más arriba', onPressed: pos > 0 ? () => _mover(-1) : null, icon: const Icon(Symbols.arrow_upward_rounded)),
                        IconButton(
                          tooltip: 'Más abajo',
                          onPressed: pos < otros.length - 1 ? () => _mover(1) : null,
                          icon: const Icon(Symbols.arrow_downward_rounded),
                        ),
                      ],
                    ),
                  ),
              ],
              // Las reglas del equipo viven en Reglas de la liga (Victor, 2026-12-06).
              _Fila(
                icono: Symbols.rule_rounded,
                titulo: 'Reglas de $_nombre',
                texto: 'Cobros, gracia, puntos, equipamiento y cómo se sube o baja',
                alTocar: () async {
                  await SubAjustes.abrir<void>(context, ReglasLigaScreen(sesion: s, equipo: _nombre));
                  if (mounted) setState(() {});
                },
              ),
              if (!_piso) ...[
                const SizedBox(height: 16),
                Center(
                  child: TextButton.icon(onPressed: _borrar, icon: const Icon(Symbols.delete_outline_rounded), label: Text('Borrar $_nombre')),
                ),
              ],
            ],
          ]),
        ),
      ),
    );
  }
}

enum _Paso { nombre, cobro, que, periodo, clases, puntos, subirBajar, resumen }

/// Asistente para crear un equipo nuevo (queda justo encima del inicial).
class _NuevoEquipoAsistente extends StatefulWidget {
  const _NuevoEquipoAsistente({required this.sesion, required this.inicial, required this.gente, required this.nombres});
  final Sesion sesion;
  final Map<String, dynamic> inicial;
  final List<_Persona> gente;

  /// Nombres de los equipos que ya tiene la liga.
  final List<String> nombres;

  @override
  State<_NuevoEquipoAsistente> createState() => _NuevoEquipoAsistenteState();
}

class _NuevoEquipoAsistenteState extends State<_NuevoEquipoAsistente> {
  final _antes = _Regla(clases: 0, puntos: 0, logica: 'O', ventana: 1, unidad: 'mes', fuente: 'tareas', subir: 3, gracia: 1, graciaUnidad: 'mes');
  late final _Regla _r = _antes.copia()
    ..clases = 2
    ..logica = 'Y';
  final _nombreCtl = TextEditingController();
  final _focoNombre = FocusNode();
  _Paso _paso = _Paso.nombre;
  bool _adelante = true, _ocupado = false;

  /// Cómo paga el equipo nuevo (Victor, 2026-11-15); se cambia en Reglas.
  String _cobro = 'mes';

  String get _nombre => _nombreCtl.text.trim().isEmpty ? 'el equipo nuevo' : _nombreCtl.text.trim();
  String get _nombreDebajo => '${widget.inicial['nombre']}';
  List<_Persona> get _candidatos => widget.gente.where((x) => x.categoria == _nombreDebajo && x.evaluable).toList();

  /// Ya hay un equipo con este nombre en la liga (sin distinguir mayúsculas,
  /// tildes ni espacios sobrantes).
  bool get _nombreRepetido {
    final n = normalizarNombreEquipo(_nombreCtl.text);
    return n.isNotEmpty && widget.nombres.any((x) => normalizarNombreEquipo(x) == n);
  }

  List<_Paso> get _pasos => [
    _Paso.nombre,
    _Paso.cobro,
    _Paso.que,
    _Paso.periodo,
    if (_r.modo != 'puntos') _Paso.clases,
    if (_r.modo != 'clases') _Paso.puntos,
    _Paso.subirBajar,
    _Paso.resumen,
  ];

  @override
  void initState() {
    super.initState();
    // En Android, pedir el foco justo al abrir el asistente hace que el
    // teclado intente abrirse mientras la animación de entrada todavía está
    // corriendo, lo que provoca un crash/bucle de cierre. Se espera al
    // primer frame estable para pedirlo (fix 2026-11-23).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focoNombre.requestFocus();
    });
  }

  @override
  void dispose() {
    _nombreCtl.dispose();
    _focoNombre.dispose();
    super.dispose();
  }

  void _ir(int d) {
    final l = _pasos;
    final i = l.indexOf(_paso) + d;
    if (i < 0) {
      Navigator.of(context).pop();
      return;
    }
    if (i >= l.length) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _adelante = d > 0;
      _paso = l[i];
    });
  }

  void _modo(String m) => setState(() {
    switch (m) {
      case 'clases':
        if (_r.clases == 0) _r.clases = 2;
        _r.puntos = 0;
        _r.logica = 'Y';
      case 'puntos':
        if (_r.puntos == 0) _r.puntos = 5;
        _r.clases = 0;
        _r.logica = 'Y';
      default:
        if (_r.clases == 0) _r.clases = 2;
        if (_r.puntos == 0) _r.puntos = 5;
        _r.logica = m == 'y' ? 'Y' : 'O';
    }
  });

  Future<void> _guardar() async {
    setState(() => _ocupado = true);
    final ini = widget.inicial;
    final orden = (ini['orden'] as num?)?.toInt() ?? 1;
    try {
      // Queda justo encima del inicial: el inicial baja un lugar.
      await _guardarTier(widget.sesion, {
        ..._r.params({'orden': orden, 'nombre': _nombreCtl.text.trim(), 'requisitos': const {}}),
      });
      await _guardarTier(widget.sesion, {..._Regla.de(ini).params(ini), 'orden': orden + 1});
      await ConfigLiga.de(widget.sesion).guardarReglas({
        'cobroEquipos': {
          _nombreCtl.text.trim(): {'modo': _cobro},
        },
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _ocupado = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.')));
    }
  }

  Widget get _impacto => _Impacto(antes: _antes, ahora: _r, miembros: const [], candidatos: _candidatos, nombre: _nombre, debajo: _nombreDebajo);

  @override
  Widget build(BuildContext context) {
    final l = _pasos;
    final p = context.pivot;
    return Asistente(
      titulo: 'Nuevo equipo',
      indice: l.indexOf(_paso),
      total: l.length,
      clavePaso: _paso,
      adelante: _adelante,
      alAtras: () => _ir(-1),
      tituloPaso: switch (_paso) {
        _Paso.nombre => 'Nombre',
        _Paso.cobro => 'Cobro',
        _Paso.que => 'Requisitos',
        _Paso.periodo => 'Período',
        _Paso.clases => 'Clases',
        _Paso.puntos => 'Puntos',
        _Paso.subirBajar => 'Subir y bajar',
        _Paso.resumen => 'Resumen',
      },
      ayuda: switch (_paso) {
        // Textos aprobados por Victor (asistentes nuevos, 2026-12-12).
        _Paso.nombre => null,
        _Paso.cobro => 'Se puede cambiar después en Reglas, con precio propio si quieres.',
        _Paso.que => 'Qué pide el equipo',
        _Paso.periodo => 'En cuánto tiempo se suman las clases o los puntos',
        _Paso.clases => 'El mínimo de clases en ese tiempo',
        _Paso.puntos => 'El mínimo de puntos en ese tiempo',
        _Paso.subirBajar => 'Cuándo se cambia de equipo',
        _ => null,
      },
      cuerpo: switch (_paso) {
        _Paso.nombre => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _nombreCtl,
              focusNode: _focoNombre,
              // autofocus en Android causa crash al abrir el asistente porque
              // el teclado intenta abrirse mientras la pantalla todavía está
              // animando. Se desactiva y el foco se pide en el primer frame
              // estable via initState/addPostFrameCallback (fix 2026-11-23).
              autofocus: false,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(hintText: 'Ej. Halcones', errorText: _nombreRepetido ? 'Ya hay un equipo con ese nombre en la liga.' : null),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
        _Paso.cobro => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final e in modosCobro.entries)
              OpcionAsistente(
                icono: switch (e.key) {
                  'mes' => Symbols.calendar_month_rounded,
                  'clase' => Symbols.confirmation_number_rounded,
                  'elige' => Symbols.alt_route_rounded,
                  'sin_cobro' => Symbols.money_off_rounded,
                  _ => Symbols.roller_skating_rounded,
                },
                titulo: e.value.$1,
                texto: e.value.$2,
                activa: _cobro == e.key,
                alTocar: () => setState(() => _cobro = e.key),
              ),
          ],
        ),
        _Paso.que => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const BannerAyuda(
              titulo: '¿Qué son los requisitos?',
              texto: 'Lo que pide el equipo para permanecer en él o para subir a él desde el equipo de abajo.',
              pasos: [
                (Symbols.event_available_rounded, 'Clases: cuántas veces viene en el tiempo que elijas después.'),
                (Symbols.star_outline_rounded, 'Puntos: los que suma por asistencias y tareas.'),
              ],
            ),
            const SizedBox(height: 12),
            for (final (m, icono, titulo, texto) in const [
              ('clases', Symbols.event_available_rounded, 'Solo clases', 'Un mínimo de clases asistidas.'),
              ('puntos', Symbols.star_outline_rounded, 'Solo puntos', 'Un mínimo de puntos.'),
              ('o', Symbols.alt_route_rounded, 'Clases o puntos', 'Basta con uno de los dos.'),
              ('y', Symbols.join_inner_rounded, 'Clases y puntos', 'Hay que cumplir los dos.'),
            ])
              OpcionAsistente(icono: icono, titulo: titulo, texto: texto, activa: _r.modo == m, alTocar: () => _modo(m)),
          ],
        ),
        _Paso.periodo => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const BannerAyuda(
              titulo: '¿Qué es el período?',
              texto: 'El tiempo en el que se cuentan las clases o los puntos. Por ejemplo, con 3 meses y 12 clases, se piden 12 clases en los últimos 3 meses. Con meses, se cuentan meses completos.',
            ),
            const SizedBox(height: 12),
            SelectorPlazo(valor: _r.ventana, unidad: _r.unidad, max: 52, alCambiar: (v, u) => setState(() => (_r.ventana = v, _r.unidad = u))),
          ],
        ),
        _Paso.clases => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SelectorNumero(
              valor: _r.clases,
              min: 1,
              max: 60,
              etiqueta: _r.clases == 1 ? 'clase' : 'clases',
              alCambiar: (v) => setState(() => _r.clases = v.toInt()),
            ),
            const SizedBox(height: 16),
            _impacto,
          ],
        ),
        _Paso.puntos => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SelectorNumero(valor: _r.puntos, min: 1, max: 500, etiqueta: 'puntos', alCambiar: (v) => setState(() => _r.puntos = v.toInt())),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                ChoiceChip(label: const Text('Solo por tareas'), selected: _r.fuente == 'tareas', onSelected: (_) => setState(() => _r.fuente = 'tareas')),
                ChoiceChip(label: const Text('Todos los puntos'), selected: _r.fuente == 'todos', onSelected: (_) => setState(() => _r.fuente = 'todos')),
              ],
            ),
            const SizedBox(height: 16),
            _impacto,
          ],
        ),
        _Paso.subirBajar => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Para subir desde $_nombreDebajo',
              style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
            ),
            SelectorNumero(
              valor: _r.subir,
              min: 1,
              max: 12,
              etiqueta: _r.subir == 1 ? 'mes' : 'meses seguidos',
              alCambiar: (v) => setState(() => _r.subir = v.toInt()),
            ),
            const SizedBox(height: 16),
            Text(
              'Margen antes de bajar',
              style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
            ),
            SelectorPlazo(
              valor: _r.gracia,
              unidad: _r.graciaUnidad,
              min: 0,
              max: 52,
              alCambiar: (v, u) => setState(() => (_r.gracia = v, _r.graciaUnidad = u)),
            ),
          ],
        ),
        _Paso.resumen => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _Nota(texto: '$_nombre pide ${_r.texto}. Para subir: ${_r.textoSubir}. Para bajar: ${_r.textoBajar.toLowerCase()}.'),
            const SizedBox(height: 12),
            _impacto,
          ],
        ),
      },
      textoBoton: _paso == _Paso.resumen ? 'Crear equipo' : 'Siguiente',
      alContinuar: _paso == _Paso.nombre && (_nombreCtl.text.trim().isEmpty || _nombreRepetido) ? null : (_paso == _Paso.resumen ? _guardar : () => _ir(1)),
      ocupado: _ocupado,
    );
  }
}

enum _PasoM { que, clases, puntos, periodo, resumen }

/// Qué pide un equipo para mantenerse, en pasos cortos con ejemplos.
class _MantenerAsistente extends StatefulWidget {
  const _MantenerAsistente({required this.antes, required this.miembros, required this.candidatos, required this.nombre, required this.debajo});
  final _Regla antes;
  final List<_Persona> miembros, candidatos;
  final String nombre, debajo;

  @override
  State<_MantenerAsistente> createState() => _MantenerAsistenteState();
}

class _MantenerAsistenteState extends State<_MantenerAsistente> {
  late final _Regla _r = widget.antes.copia();
  _PasoM _paso = _PasoM.que;
  bool _adelante = true;

  List<_PasoM> get _pasos => [_PasoM.que, if (_r.modo != 'puntos') _PasoM.clases, if (_r.modo != 'clases') _PasoM.puntos, _PasoM.periodo, _PasoM.resumen];

  void _ir(int d) {
    final l = _pasos;
    final i = l.indexOf(_paso) + d;
    if (i < 0) return Navigator.of(context).pop();
    if (i >= l.length) return;
    setState(() => (_adelante = d > 0, _paso = l[i]));
  }

  void _modo(String m) => setState(() {
    final a = widget.antes;
    switch (m) {
      case 'clases':
        if (_r.clases == 0) _r.clases = a.clases > 0 ? a.clases : 3;
        _r.puntos = 0;
        _r.logica = 'Y';
      case 'puntos':
        if (_r.puntos == 0) _r.puntos = a.puntos > 0 ? a.puntos : 5;
        _r.clases = 0;
        _r.logica = 'Y';
      default:
        if (_r.clases == 0) _r.clases = a.clases > 0 ? a.clases : 3;
        if (_r.puntos == 0) _r.puntos = a.puntos > 0 ? a.puntos : 5;
        _r.logica = m == 'y' ? 'Y' : 'O';
    }
  });

  /// Ejemplo con fechas reales de qué se mira y qué pasa si se cambia.
  String get _ejemploPeriodo {
    final hoy = Fechas.hoy();
    final n = _r.ventana;
    if (_r.unidad == 'mes' || _r.unidad == 'anio') {
      final meses = _r.unidad == 'anio' ? n * 12 : n;
      final hasta = DateTime(hoy.year, hoy.month - 1);
      final desde = DateTime(hoy.year, hoy.month - meses);
      final rango = meses == 1 ? 'todo ${Fechas.mes(hasta)}' : 'de ${Fechas.mes(desde)} a ${Fechas.mes(hasta)}';
      return 'Se cuentan meses completos y el mes en curso no entra. Por ejemplo, en una revisión de ${Fechas.mes(hoy)} se mira $rango.';
    }
    final desde = hoy.subtract(Duration(days: _r.unidad == 'semana' ? n * 7 : n));
    return 'Se cuenta hacia atrás desde el día de la revisión. Por ejemplo, hoy se miraría del ${Fechas.corta(desde)} al ${Fechas.corta(hoy)}.';
  }

  @override
  Widget build(BuildContext context) {
    final l = _pasos;
    final p = context.pivot;
    final impacto = _Impacto(
      antes: widget.antes,
      ahora: _r,
      miembros: widget.miembros,
      candidatos: widget.candidatos,
      nombre: widget.nombre,
      debajo: widget.debajo,
    );
    return Asistente(
      titulo: 'Mantenerse',
      indice: l.indexOf(_paso),
      total: l.length,
      clavePaso: _paso,
      adelante: _adelante,
      alAtras: () => _ir(-1),
      tituloPaso: switch (_paso) {
        _PasoM.que => '¿Qué se pide?',
        _PasoM.clases => '¿Cuántas clases?',
        _PasoM.puntos => '¿Cuántos puntos?',
        _PasoM.periodo => '¿En cuánto tiempo?',
        _PasoM.resumen => 'Revisa',
      },
      ayuda: switch (_paso) {
        _PasoM.que => 'Lo que hay que cumplir para seguir en ${widget.nombre}.',
        _PasoM.periodo => 'El tiempo en el que se suman las clases o los puntos.',
        _PasoM.resumen => 'Así quedaría y a quién afecta hoy. Nada cambia hasta que guardes.',
        _ => null,
      },
      cuerpo: switch (_paso) {
        _PasoM.que => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final (m, icono, titulo, texto) in const [
              ('clases', Symbols.event_available_rounded, 'Solo clases', 'Un mínimo de clases asistidas.'),
              ('puntos', Symbols.star_outline_rounded, 'Solo puntos', 'Un mínimo de puntos.'),
              ('o', Symbols.alt_route_rounded, 'Clases o puntos', 'Basta con cumplir uno de los dos.'),
              ('y', Symbols.join_inner_rounded, 'Clases y puntos', 'Hay que cumplir los dos.'),
            ])
              OpcionAsistente(icono: icono, titulo: titulo, texto: texto, activa: _r.modo == m, alTocar: () => _modo(m)),
          ],
        ),
        _PasoM.clases => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SelectorNumero(
              valor: _r.clases,
              min: 1,
              max: 60,
              etiqueta: _r.clases == 1 ? 'clase' : 'clases',
              alCambiar: (v) => setState(() => _r.clases = v.toInt()),
            ),
            const SizedBox(height: 16),
            impacto,
          ],
        ),
        _PasoM.puntos => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SelectorNumero(valor: _r.puntos, min: 1, max: 500, etiqueta: 'puntos', alCambiar: (v) => setState(() => _r.puntos = v.toInt())),
            const SizedBox(height: 8),
            OpcionAsistente(
              icono: Symbols.task_alt_rounded,
              titulo: 'Solo puntos por tareas',
              texto: 'No cuentan los de asistencia ni racha.',
              activa: _r.fuente == 'tareas',
              alTocar: () => setState(() => _r.fuente = 'tareas'),
            ),
            OpcionAsistente(
              icono: Symbols.stars_rounded,
              titulo: 'Todos los puntos',
              texto: 'Asistencia, tareas y racha.',
              activa: _r.fuente == 'todos',
              alTocar: () => setState(() => _r.fuente = 'todos'),
            ),
            const SizedBox(height: 8),
            impacto,
          ],
        ),
        _PasoM.periodo => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SelectorPlazo(valor: _r.ventana, unidad: _r.unidad, max: 52, alCambiar: (v, u) => setState(() => (_r.ventana = v, _r.unidad = u))),
            const SizedBox(height: 14),
            AnimatedSwitcher(
              duration: Movimiento.corto,
              child: _Nota(key: ValueKey(_ejemploPeriodo), texto: _ejemploPeriodo),
            ),
            const SizedBox(height: 10),
            Text(
              'Más tiempo da margen a quien tuvo un mes flojo. Menos tiempo hace que el equipo refleje lo más reciente. '
              'Quien no llega en ese tiempo pasa a ${widget.debajo}, después del margen que fijes en Descenso del equipo.',
              style: TextStyle(fontSize: 13, height: 1.4, color: p.textoSecundario),
            ),
            const SizedBox(height: 14),
            impacto,
          ],
        ),
        _PasoM.resumen => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _Nota(texto: '${widget.nombre} pedirá ${_r.texto}.'),
            const SizedBox(height: 12),
            impacto,
          ],
        ),
      },
      textoBoton: _paso == _PasoM.resumen ? 'Guardar' : 'Siguiente',
      alContinuar: _paso == _PasoM.resumen ? () => Navigator.of(context).pop(_r) : () => _ir(1),
    );
  }
}

/// Efecto del cambio sobre el equipo de hoy, con nombres y un aviso amable
/// si la regla queda muy por encima de lo que el equipo está haciendo.
class _Impacto extends StatelessWidget {
  const _Impacto({required this.antes, required this.ahora, required this.miembros, required this.candidatos, required this.nombre, required this.debajo});
  final _Regla antes, ahora;
  final List<_Persona> miembros, candidatos;
  final String nombre, debajo;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final cumplenAntes = miembros.where(antes.cumple).length;
    final cumplen = miembros.where(ahora.cumple).length;
    final dejan = miembros.where((x) => antes.cumple(x) && !ahora.cumple(x)).toList();
    final empiezan = miembros.where((x) => !antes.cumple(x) && ahora.cumple(x)).toList();
    final suben = candidatos.where((x) => !x.usaEquipo && ahora.cumple(x)).toList();
    final subenAntes = candidatos.where((x) => !x.usaEquipo && antes.cumple(x)).length;
    final pct = miembros.isEmpty ? 100 : (cumplen * 100 / miembros.length).round();
    final masExigente = cumplen < cumplenAntes;
    final aviso = masExigente && pct < 60;
    final faciles = !masExigente && miembros.isNotEmpty && pct == 100 && suben.length > candidatos.length * 0.6 && candidatos.length >= 3;

    Widget nombres(List<_Persona> l) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final x in l.take(8))
            Chip(
              visualDensity: VisualDensity.compact,
              avatar: AvatarPersona(nombre: x.nombreMostrar, foto: x.foto, tamano: 22),
              label: Text(x.nombreMostrar),
            ),
          if (l.length > 8) Chip(visualDensity: VisualDensity.compact, label: Text('+${l.length - 8}')),
        ],
      ),
    );

    return AnimatedSize(
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      alignment: Alignment.topCenter,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Con esto, hoy',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textoSecundario),
            ),
            const SizedBox(height: 6),
            if (miembros.isNotEmpty) ...[
              Text(
                'Lo cumplen $cumplen de ${miembros.length} personas de $nombre ($pct%).',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.texto),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(PivotRadios.chip),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: pct / 100),
                  duration: Movimiento.largo,
                  builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 8, backgroundColor: PivotExpresivo.secundaria(p), color: p.marca),
                ),
              ),
            ] else
              Text('Hoy no hay personas en $nombre que entren en el cálculo.', style: TextStyle(color: p.texto)),
            if (dejan.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Dejarían de cumplirlo (${dejan.length}):',
                style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
              ),
              nombres(dejan),
            ],
            if (empiezan.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Empezarían a cumplirlo (${empiezan.length}):',
                style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
              ),
              nombres(empiezan),
            ],
            if (candidatos.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                suben.isEmpty
                    ? 'Nadie de $debajo lo cumpliría para subir.'
                    : 'De $debajo, ${suben.length} lo ${suben.length == 1 ? 'cumpliría' : 'cumplirían'} para subir${suben.length != subenAntes ? ' (antes $subenAntes)' : ''}:',
                style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
              ),
              if (suben.isNotEmpty) nombres(suben),
            ],
            if (aviso || faciles) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.tarjeta - 4)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Symbols.lightbulb_outline_rounded, size: 20, color: p.sobreSuave),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        aviso
                            ? 'Hoy solo $cumplen de ${miembros.length} lo cumplirían. Con la asistencia actual, hacerlo más exigente bajaría a varias personas; quizás convenga esperar a que la asistencia suba o dar más meses de margen.'
                            : 'Casi todo el equipo lo cumple, también en $debajo. Si quieres que $nombre signifique un compromiso mayor, puedes pedir un poco más.',
                        style: TextStyle(fontSize: 13.5, height: 1.35, color: p.sobreSuave),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Ajustes de un equipo por su nombre (Mi Liga → tarjetas de equipos):
/// carga los equipos y la gente, y muestra la misma pantalla de Equipos y puntos.
class AjustesEquipoScreen extends StatefulWidget {
  const AjustesEquipoScreen({super.key, required this.sesion, required this.nombre, this.buscar});
  final Sesion sesion;
  final String nombre;

  /// Abre con el buscador del equipo ya filtrado (buscador de la liga).
  final String? buscar;

  @override
  State<AjustesEquipoScreen> createState() => _AjustesEquipoScreenState();
}

class _AjustesEquipoScreenState extends State<AjustesEquipoScreen> {
  List<Map<String, dynamic>>? _tiers;
  List<_Persona> _gente = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    final s = widget.sesion, token = {'adminToken': s.adminToken};
    Future.wait([s.api.get('getTiers', token), s.api.get('adminDatosCategorias', token)])
        .then((r) {
          if (!mounted) return;
          setState(() {
            _tiers = [
              for (final t in (r[0]['tiers'] as List? ?? const []))
                if (t is Map<String, dynamic>) t,
            ]..sort((a, b) => ((a['orden'] as num?) ?? 0).compareTo((b['orden'] as num?) ?? 0));
            _gente = [
              for (final p in (r[1]['personas'] as List? ?? const []))
                if (p is Map<String, dynamic>) _Persona(p),
            ];
          });
        })
        .catchError((Object e) {
          if (mounted) setState(() => _error = e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.');
        });
  }

  @override
  Widget build(BuildContext context) {
    final l = _tiers;
    final i = l?.indexWhere((t) => '${t['nombre']}' == widget.nombre) ?? -1;
    if (l == null || i < 0) {
      return Scaffold(
        extendBodyBehindAppBar: true,
        appBar: BarraPivot(title: Text(widget.nombre)),
        body: _error != null
            ? Center(child: Text(_error!))
            : l == null
            ? Esqueleto(forma: FormaEsqueleto.ajustes, arriba: aireArriba(context))
            : const Center(child: Text('Ese equipo ya no existe.')),
      );
    }
    return _EquipoScreen(sesion: widget.sesion, tiers: l, indice: i, gente: _gente, buscar: widget.buscar);
  }
}

/// Reglas de un equipo dentro de Reglas de la liga (Victor, 2026-12-06).
class ReglasDeEquipo extends StatefulWidget {
  const ReglasDeEquipo({super.key, required this.sesion, required this.nombre, this.resaltar, this.filtrosTipo = const {}});
  final Sesion sesion;
  final String nombre;
  final String? resaltar;

  /// Filtro por tipo de regla (Victor, 2026-12-09). Vacío = todas.
  final Set<String> filtrosTipo;

  /// Ya hay reglas para mostrar: lo de abajo (cuándo se aplican) espera a esto.
  static final cargado = ValueNotifier<bool>(false);

  /// Avisa cada vez que se abre una regla de un equipo, para que Reglas cierre
  /// «Cuándo se aplican los cambios de equipo» (Victor, 2026-12-09).
  static final abrioRegla = ValueNotifier<int>(0);

  /// Entradas de búsqueda de todos los equipos para el buscador unificado de Reglas.
  static List<({String equipo, String clave, String titulo, String texto})> entradasBusqueda(
    List<Map<String, dynamic>> tiers,
    ConfigLiga c, {
    bool conFinanzas = false,
  }) {
    final res = <({String equipo, String clave, String titulo, String texto})>[];
    for (var i = 0; i < tiers.length; i++) {
      final t = tiers[i];
      final eq = '${t['nombre']}';
      final piso = t['es_default'] == true;
      final r = _Regla.de(t);
      final debajo = i + 1 < tiers.length ? '${tiers[i + 1]['nombre']}' : 'el equipo inicial';
      final porMes = const {'mes', 'elige', 'segun_equipamiento'}.contains('${c.cobroEquipo(eq)['modo']}');
      final g = c.graciaClases(eq);
      final propio = _unirY(_propioNombres(t));
      final cursoNombre = '${(t['requisitos'] as Map?)?['cursoNombre'] ?? ''}';
      if (!piso) {
        res.add((equipo: eq, clave: 'qué pide', titulo: '¿Qué pide para seguir en $eq?', texto: 'Pide ${r.texto}. clases puntos requisitos mantener'));
        res.add((equipo: eq, clave: 'cómo se sube', titulo: '¿Cómo se sube desde $debajo?', texto: '${r.textoSubir}. ascenso subir equipo'));
        res.add((equipo: eq, clave: 'cuándo se baja', titulo: '¿Cuándo se baja?', texto: '${r.textoBajar}. descenso bajar gracia'));
      }
      res.add((equipo: eq, clave: 'Cobros', titulo: '¿Cómo se paga en $eq?', texto: '${textoCobroEquipo(c, eq)} pagos mensualidad clase precio'));
      if (porMes) {
        res.add((
          equipo: eq,
          clave: 'Clases de gracia',
          titulo: '¿Se puede entrenar sin haber pagado el mes?',
          texto: g == null ? 'No usa clases de gracia' : '$g clases de gracia antes de pagar',
        ));
      }
      if (conFinanzas) {
        res.add((equipo: eq, clave: 'Pago al equipo técnico', titulo: '¿Cuánto recibe el equipo técnico?', texto: 'Pago a coaches entrenador entrenamiento'));
      }
      if (porMes) {
        res.add((
          equipo: eq,
          clave: 'Fecha límite de pago',
          titulo: '¿Tiene su propia fecha límite de pago?',
          texto: 'Vence día ${ConfigEquipo(c, eq).diaFechaLimite} recargo',
        ));
        res.add((equipo: eq, clave: 'Recompensa por pagar a tiempo', titulo: '¿Hay premio por pagar a tiempo?', texto: 'Recompensa premio pronto pago'));
      }
      if (!piso) {
        res.add((
          equipo: eq,
          clave: 'Equipamiento propio',
          titulo: '¿Pide equipamiento propio?',
          texto: propio.isEmpty ? 'Se puede usar el de la liga' : propio,
        ));
        res.add((equipo: eq, clave: 'Curso aprobado', titulo: '¿Pide tener un curso aprobado?', texto: cursoNombre.isEmpty ? 'No pide curso' : cursoNombre));
      }
      res.add((
        equipo: eq,
        clave: 'Préstamo de equipamiento',
        titulo: '¿Cuándo se puede pedir equipamiento de la liga?',
        texto: 'Préstamo emergencia inventario',
      ));
      res.add((equipo: eq, clave: 'Puntos por asistencia', titulo: '¿Venir a entrenar suma puntos?', texto: 'Puntos a tiempo tarde asistencia'));
      res.add((equipo: eq, clave: 'Qué cuenta como clase', titulo: '¿Qué cuenta como clase?', texto: 'Eventos que suman clases tarde'));
    }
    return res;
  }

  @override
  State<ReglasDeEquipo> createState() => _ReglasDeEquipoState();
}

class _ReglasDeEquipoState extends State<ReglasDeEquipo> {
  // Lo último cargado: al cambiar de equipo no se vuelve a esperar (Victor, 2026-12-06).
  static List<Map<String, dynamic>>? _cacheTiers;
  static List<_Persona> _cacheGente = const [];
  static Map<String, dynamic>? _cacheMiCaso;
  List<Map<String, dynamic>>? _tiers = _cacheTiers;
  List<_Persona> _gente = _cacheGente;
  Map<String, dynamic>? _miCaso = _cacheMiCaso;

  @override
  void initState() {
    super.initState();
    final s = widget.sesion, token = {'adminToken': s.adminToken};
    s.api.post('miCasoEquipo', const {}).then((r) {
      if (r['exito'] != true) return;
      _cacheMiCaso = Map<String, dynamic>.from(r);
      if (mounted) setState(() => _miCaso = _cacheMiCaso);
    }, onError: (_) {});
    Future.wait([s.api.get('getTiers', token), s.api.get('adminDatosCategorias', token)]).then((r) {
      _cacheTiers = [
        for (final t in (r[0]['tiers'] as List? ?? const []))
          if (t is Map<String, dynamic>) t,
      ]..sort((a, b) => ((a['orden'] as num?) ?? 0).compareTo((b['orden'] as num?) ?? 0));
      _cacheGente = [
        for (final p in (r[1]['personas'] as List? ?? const []))
          if (p is Map<String, dynamic>) _Persona(p),
      ];
      ReglasDeEquipo.cargado.value = true;
      if (!mounted) return;
      setState(() {
        _tiers = _cacheTiers;
        _gente = _cacheGente;
      });
    }, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final l = _tiers;
    final i = l?.indexWhere((t) => '${t['nombre']}' == widget.nombre) ?? -1;
    return AnimatedSize(
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      alignment: Alignment.topCenter,
      child: l == null || i < 0
          // Con alto propio: esto va dentro del ListView de Reglas y el
          // esqueleto es un ListView por dentro; sin alto se quedaba en blanco
          // (Victor, 2026-12-10).
          ? const SizedBox(height: 420, child: Esqueleto(forma: FormaEsqueleto.tarjetas))
          : _EquipoScreen(
              sesion: widget.sesion,
              tiers: l,
              indice: i,
              gente: _gente,
              embebido: true,
              resaltar: widget.resaltar,
              miCaso: _miCaso,
              filtrosTipo: widget.filtrosTipo,
            ),
    );
  }
}

/// Ver un equipo desde Comunidad (Victor, 2026-11-22): los Pivots lo editan;
/// el resto ve sus reglas sin poder cambiarlas.
class VerEquipoScreen extends StatefulWidget {
  const VerEquipoScreen({super.key, required this.sesion, required this.nombre});
  final Sesion sesion;
  final String nombre;

  @override
  State<VerEquipoScreen> createState() => _VerEquipoScreenState();
}

class _VerEquipoScreenState extends State<VerEquipoScreen> {
  List<Map<String, dynamic>>? _tiers;
  String? _error;

  bool get _pivot => widget.sesion.esAdmin && widget.sesion.adminToken != null;

  @override
  void initState() {
    super.initState();
    if (_pivot) return;
    widget.sesion.api
        .get('getEquipoPublico')
        .then((r) {
          if (!mounted) return;
          setState(() {
            _tiers = [
              for (final t in (r['tiers'] as List? ?? const []))
                if (t is Map<String, dynamic>) t,
            ]..sort((a, b) => ((a['orden'] as num?) ?? 0).compareTo((b['orden'] as num?) ?? 0));
          });
        })
        .catchError((Object e) {
          if (mounted) setState(() => _error = e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.');
        });
  }

  @override
  Widget build(BuildContext context) {
    if (_pivot) return AjustesEquipoScreen(sesion: widget.sesion, nombre: widget.nombre);
    final l = _tiers;
    final i = l?.indexWhere((t) => '${t['nombre']}' == widget.nombre) ?? -1;
    if (l == null || i < 0) {
      return Scaffold(
        extendBodyBehindAppBar: true,
        appBar: BarraPivot(title: Text(widget.nombre)),
        body: _error != null
            ? Center(child: Text(_error!))
            : l == null
            ? Esqueleto(forma: FormaEsqueleto.ajustes, arriba: aireArriba(context))
            : const Center(child: Text('Ese equipo ya no existe.')),
      );
    }
    return _EquipoScreen(sesion: widget.sesion, tiers: l, indice: i, gente: const [], soloLectura: true);
  }
}

/// Crear un equipo desde Mi Liga: el asistente directo; al terminar o volver,
/// regresa a Mi Liga (Victor, 2026-11-15).
class NuevoEquipoScreen extends StatefulWidget {
  const NuevoEquipoScreen({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<NuevoEquipoScreen> createState() => _NuevoEquipoScreenState();
}

class _NuevoEquipoScreenState extends State<NuevoEquipoScreen> {
  Map<String, dynamic>? _inicial;
  List<String> _nombres = const [];
  List<_Persona> _gente = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    final s = widget.sesion, token = {'adminToken': s.adminToken};
    Future.wait([s.api.get('getTiers', token), s.api.get('adminDatosCategorias', token)])
        .then((r) {
          if (!mounted) return;
          final l = [
            for (final t in (r[0]['tiers'] as List? ?? const []))
              if (t is Map<String, dynamic>) t,
          ];
          setState(() {
            _inicial = l.firstWhere((t) => t['es_default'] == true, orElse: () => l.last);
            _nombres = [for (final t in l) '${t['nombre']}'];
            _gente = [
              for (final p in (r[1]['personas'] as List? ?? const []))
                if (p is Map<String, dynamic>) _Persona(p),
            ];
          });
        })
        .catchError((Object e) {
          if (mounted) setState(() => _error = e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.');
        });
  }

  @override
  Widget build(BuildContext context) {
    final i = _inicial;
    if (i == null) {
      return Scaffold(
        extendBodyBehindAppBar: true,
        appBar: BarraPivot(title: const Text('Nuevo equipo')),
        body: _error != null ? Center(child: Text(_error!)) : Esqueleto(forma: FormaEsqueleto.ajustes, arriba: aireArriba(context)),
      );
    }
    return _NuevoEquipoAsistente(sesion: widget.sesion, inicial: i, gente: _gente, nombres: _nombres);
  }
}

/// Nombres de lo que un equipo pide propio (`getTiers.propioNombres`).
List<String> _propioNombres(Map<String, dynamic> t) => [for (final x in (t['propioNombres'] as List? ?? const [])) '$x'];

String _unirY(List<String> l) {
  final x = [for (final y in l) y.toLowerCase()];
  return x.length > 1 ? '${x.sublist(0, x.length - 1).join(', ')} y ${x.last}' : x.join();
}

/// Equipamiento propio que pide un equipo (Reglas → Equipamiento, Victor
/// 2026-11-15). Desde 2026-11-17 se elige de las listas de la liga que se
/// usan para entrenar (Inventario). Quien se inscribe con su enlace y no lo
/// cumple entra al equipo inicial. Devuelve true si se guardó.
Future<bool> editarEquipamientoPropio(BuildContext context, Sesion s, Map<String, dynamic> t) async {
  final req = (t['requisitos'] as Map?) ?? const {};
  List<Map<String, dynamic>> listas = const [];
  try {
    final r = await s.api.get('getTiers', {'adminToken': s.adminToken});
    listas = [for (final l in (r['listasEntrenar'] as List? ?? const [])) Map<String, dynamic>.from(l as Map)];
  } catch (_) {}
  if (!context.mounted) return false;
  final elegidas = <String>{for (final x in (req['propio'] as List? ?? const [])) '$x'};
  final ok = await abrirSubseccion(
    context,
    titulo: 'Equipamiento propio',
    contenido: (set) => [
      Text(
        'Qué tiene que tener propio quien está en ${t['nombre']}. Quien usa eso de la liga pasa al equipo de abajo, y quien se inscribe con su enlace sin cumplirlo entra al equipo inicial y se le explica por qué.',
        style: TextStyle(color: context.pivot.textoSecundario),
      ),
      const SizedBox(height: 8),
      if (listas.isEmpty)
        Text('Primero marca en el Inventario qué listas de equipamiento se prestan para entrenar.', style: TextStyle(color: context.pivot.textoSecundario)),
      for (final l in listas)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('${l['nombre']} propio'),
          value: elegidas.contains('${l['id']}'),
          onChanged: (v) => set(() => v ? elegidas.add('${l['id']}') : elegidas.remove('${l['id']}')),
        ),
    ],
  );
  if (ok != true || !context.mounted) return false;
  final m = ScaffoldMessenger.of(context);
  try {
    final cambios = {
      'requisitos': {...req, 'propio': elegidas.toList()},
    };
    final base = _Regla.de(t).params({...t, ...cambios});
    await _guardarTier(s, {...base, ...cambios.map((k, v) => MapEntry(k, jsonEncode(v)))});
    m.showSnackBar(const SnackBar(content: Text('Guardado')));
    return true;
  } catch (e) {
    m.showSnackBar(SnackBar(content: Text(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.')));
    return false;
  }
}

/// Curso que hay que tener aprobado para estar en un equipo (Victor,
/// 2026-11-26). El cálculo de equipos ya lo revisaba; aquí se elige. Quien no
/// lo tiene aprobado baja o no sube, y quien se inscribe con el enlace del
/// equipo entra al equipo inicial con el aviso de qué curso le falta.
Future<bool> editarCursoRequerido(BuildContext context, Sesion s, Map<String, dynamic> t) async {
  final req = (t['requisitos'] as Map?) ?? const {};
  List<Map<String, dynamic>> cursos = const [];
  try {
    final r = await s.api.post('adminCursos', {'adminToken': s.adminToken, 'accion': 'listar'});
    cursos = [for (final c in (r['cursos'] as List? ?? const [])) Map<String, dynamic>.from(c as Map)];
  } catch (_) {}
  if (!context.mounted) return false;
  String elegido = '${req['cursoId'] ?? ''}';
  final ok = await abrirSubseccion(
    context,
    titulo: 'Curso aprobado',
    contenido: (set) => [
      Text(
        'Para estar en ${t['nombre']} hay que tener aprobado este curso. Quien no lo tiene no sube a este equipo.',
        style: TextStyle(color: context.pivot.textoSecundario),
      ),
      const SizedBox(height: 8),
      RadioGroup<String>(
        groupValue: elegido,
        onChanged: (v) => set(() => elegido = v ?? ''),
        child: Column(
          children: [
            const RadioListTile<String>(contentPadding: EdgeInsets.zero, value: '', title: Text('No pide un curso')),
            for (final c in cursos) RadioListTile<String>(contentPadding: EdgeInsets.zero, value: '${c['id']}', title: Text('${c['nombre'] ?? 'Curso'}')),
          ],
        ),
      ),
      if (cursos.isEmpty) Text('Todavía no hay cursos creados.', style: TextStyle(color: context.pivot.textoSecundario)),
    ],
  );
  if (ok != true || !context.mounted) return false;
  final m = ScaffoldMessenger.of(context);
  try {
    final nombre = cursos.where((c) => '${c['id']}' == elegido).map((c) => '${c['nombre'] ?? ''}').firstOrNull ?? '';
    final nuevo = {...req}
      ..remove('cursoId')
      ..remove('cursoNombre');
    if (elegido.isNotEmpty) nuevo.addAll({'cursoId': elegido, 'cursoNombre': nombre});
    final cambios = {'requisitos': nuevo};
    final base = _Regla.de(t).params({...t, ...cambios});
    await _guardarTier(s, {...base, ...cambios.map((k, v) => MapEntry(k, jsonEncode(v)))});
    m.showSnackBar(const SnackBar(content: Text('Guardado')));
    return true;
  } catch (e) {
    m.showSnackBar(SnackBar(content: Text(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.')));
    return false;
  }
}

/// Si quienes están en un equipo reciben fondos de viaje (Viajes, Victor 2026-11-15).
Future<void> cambiarFondosViaje(Sesion s, Map<String, dynamic> t, bool recibe) async {
  final cambios = {'califica_fondos_viaje': recibe ? 'true' : ''};
  final base = _Regla.de(t).params({...t, ...cambios});
  await _guardarTier(s, {...base, ...cambios});
}

// ─── Puntos por asistencia y qué cuenta como clase, por equipo ────────────
// (Victor, 2026-11-16). Todos los equipos empiezan con los mismos valores;
// un cambio empieza desde mañana o después y nunca toca puntos ya ganados.

String textoPuntosVersion(Map v) {
  String n(Object? x) => x is num && x == x.roundToDouble() ? x.toInt().toString() : '${x ?? 0}';
  return v['tardeCuenta'] == false ? '${n(v['aTiempo'])} a tiempo · tarde no suma' : '${n(v['aTiempo'])} a tiempo · ${n(v['tarde'])} tarde';
}

/// Regla de "qué cuenta como clase" de un equipo (o la general).
Map<String, dynamic> reglaClaseEquipo(Map<String, dynamic> reglas, String equipo) {
  final x = (reglas['queCuentaEquipos'] as Map?)?[equipo];
  if (x is Map) return Map<String, dynamic>.from(x);
  return {'tiposCuentan': reglas['tiposCuentan'], 'tardeCuentaClase': reglas['tardeCuentaClase']};
}

String textoQueCuenta(Map<String, dynamic> r) {
  final t = r['tiposCuentan'];
  final base = t is List && t.isNotEmpty ? t.map((x) => x == 'Externa' ? 'con otros equipos' : '$x'.toLowerCase()).join(', ') : 'todo suma';
  return '${base[0].toUpperCase()}${base.substring(1)}${r['tardeCuentaClase'] == false ? ' · llegar tarde no suma' : ''}';
}

/// Fechas reales del próximo corte para un modo/día/aviso dados.
(DateTime, DateTime) fechasCorteEquipos(int dia, int aviso) {
  final h = Fechas.hoy();
  final c = h.day < dia ? DateTime(h.year, h.month, dia) : DateTime(h.year, h.month + 1, dia);
  return (c, c.subtract(Duration(days: aviso)));
}

String textoCorteExplicacion(String modo, int dia, int aviso, [bool autoAprobar = true]) {
  final (c, llega) = fechasCorteEquipos(dia, aviso);
  // Ejemplos cortos: qué pasa y cuándo, y que lo ya cobrado o ya dado no cambia
  // (Victor, 2026-12-15).
  const noCambia = 'Lo ya cobrado o ya dado no cambia. Si cambias la cuota hoy, la de este mes ya se cobró así: el cambio empieza el mes que viene.';
  if (modo == 'auto') {
    return 'Automático: los cambios se aplican solos el día $dia de cada mes.\n\n$noCambia';
  }
  return autoAprobar
      ? 'Revisar antes: el día $dia de cada mes se aplica lo que no se revisó. La lista llega a Notificaciones el ${Fechas.corta(llega)} y tienes hasta el ${Fechas.corta(c)} para revisarla.\n\n$noCambia'
      : 'Revisar antes: el día $dia de cada mes se revisan los cambios, pero ninguno se aplica hasta que un Pivot lo apruebe. La lista llega a Notificaciones el ${Fechas.corta(llega)}.\n\n$noCambia';
}

/// Caso real aplicado al usuario para el bloque TU CASO de «Cuándo se aplican los cambios».
String tuCasoCorte(List<Map<String, dynamic>>? tiers, Map<String, dynamic>? miCaso, String modo, int dia, int aviso, [bool autoAprobar = true]) {
  if (miCaso != null && miCaso['personal'] == true) {
    return 'Eres personal de liga: no entras en los cambios automáticos ni en la lista de revisión de equipo.';
  }
  if (miCaso != null && miCaso['congela'] == true) {
    return 'Estás en ${miCaso['estado']}: tu equipo queda congelado y no cambia hasta que vuelvas.';
  }
  final (c, llega) = fechasCorteEquipos(dia, aviso);
  final l = tiers ?? const [];
  final miEq = '${miCaso?['equipo'] ?? ''}'.trim();
  final idx = l.indexWhere((t) => '${t['nombre']}' == miEq);
  String cuandoSube(String dest) => modo == 'auto'
      ? 'pasarías a $dest ese mismo día'
      : (autoAprobar
            ? 'entrarías a la lista el ${Fechas.corta(llega)} y, si nadie la revisa, pasarías a $dest el ${Fechas.corta(c)}'
            : 'entrarías a la lista el ${Fechas.corta(llega)} para que un Pivot apruebe tu paso a $dest el ${Fechas.corta(c)}');
  String cuandoBaja(String dest) => modo == 'auto'
      ? 'pasarías a $dest ese mismo día'
      : (autoAprobar
            ? 'entrarías a la lista el ${Fechas.corta(llega)} y pasarías a $dest el ${Fechas.corta(c)} si no se cambia antes'
            : 'entrarías a la lista el ${Fechas.corta(llega)} para que un Pivot revise tu cambio a $dest el ${Fechas.corta(c)}');
  if (idx > 0) {
    final arriba = l[idx - 1];
    final r = _Regla.de(arriba);
    final clases = (miCaso?['clases'] as num?)?.toInt() ?? 0;
    final pts = (r.fuente == 'todos' ? (miCaso?['puntos'] as num?) : (miCaso?['tareas'] as num?))?.toInt() ?? 0;
    return 'Estás en $miEq (este mes llevas $clases ${clases == 1 ? 'clase' : 'clases'} y $pts puntos). Si cumples ${r.texto} durante ${r.textoSubir.replaceAll(' cumpliéndolo', '')}, ${cuandoSube('${arriba['nombre']}')}.';
  }
  if (idx == 0 && l.length > 1) {
    final actual = l[0];
    final abajo = '${l[1]['nombre']}';
    final r = _Regla.de(actual);
    final clases = (miCaso?['clases'] as num?)?.toInt() ?? 0;
    final pts = (r.fuente == 'todos' ? (miCaso?['puntos'] as num?) : (miCaso?['tareas'] as num?))?.toInt() ?? 0;
    if (miCaso?['riesgoHasta'] != null) {
      return 'Estás en $miEq en período de gracia (este mes llevas $clases ${clases == 1 ? 'clase' : 'clases'} y $pts puntos). Si no alcanzas lo que pide $miEq antes del plazo, ${cuandoBaja(abajo)}.';
    }
    return 'Estás en $miEq (este mes llevas $clases ${clases == 1 ? 'clase' : 'clases'} y $pts puntos). Mientras cumplas ${r.texto}, sigues aquí; si dejaras de cumplirlo tras el margen (${r.textoBajar.toLowerCase()}), ${cuandoBaja(abajo)}.';
  }
  if (l.length >= 2) {
    final arriba = '${l[0]['nombre']}', abajo = '${l[1]['nombre']}';
    final r = _Regla.de(l[0]);
    if (r.clases > 0 || r.puntos > 0) {
      return 'Por ejemplo: si alguien de $abajo logra ${r.texto} durante ${r.subir} ${r.subir == 1 ? 'mes' : 'meses seguidos'}, ${cuandoSube(arriba)}.';
    }
  }
  return 'Próximo corte: ${Fechas.corta(c)} (lista en Notificaciones el ${Fechas.corta(llega)}).';
}

String _textoCorte(List<Map<String, dynamic>>? tiers, String modo, int dia, int aviso, [bool autoAprobar = true]) {
  final ej = _ejemploCorte(tiers, modo, fechasCorteEquipos(dia, aviso).$1);
  final base = textoCorteExplicacion(modo, dia, aviso, autoAprobar);
  return ej.isEmpty ? base : '$base\n\n$ej';
}

/// Ejemplo con los requisitos reales de los dos primeros equipos (Victor, 2026-11-14).
String _ejemploCorte(List<Map<String, dynamic>>? tiers, String modo, DateTime corte) {
  final l = tiers;
  if (l == null || l.length < 2) return '';
  final arriba = '${l[0]['nombre']}', abajo = '${l[1]['nombre']}';
  final r = _Regla.de(l[0]);
  if (r.clases == 0 && r.puntos == 0) return '';
  final cuando = modo == 'auto' ? 'pasa a $arriba ese mismo día' : 'aparece en la lista y, si no la revisas, pasa a $arriba el ${Fechas.corta(corte)}';
  return 'Ejemplo: si alguien de $abajo logra ${r.texto} durante ${r.subir} ${r.subir == 1 ? 'mes' : 'meses seguidos'}, $cuando.';
}

/// Editor de "Cuándo se aplican los cambios" (de la liga o de un equipo).
/// Se abre desde Equipos y desde los ajustes de cada equipo (Victor,
/// 2026-11-16: antes este llevaba a la pantalla vieja). Con `equipo`, lee y
/// guarda solo la configuración de ese equipo (Victor, 2026-12-09). Devuelve
/// el corte guardado, o null.
Future<Map<String, dynamic>?> editarCorteEquipos(
  BuildContext context,
  Sesion s,
  List<Map<String, dynamic>>? tiers, {
  Map<String, dynamic>? corte,
  String? equipo,
}) async {
  final eq = (equipo ?? '').trim();
  var c0 = corte;
  if (c0 == null) {
    try {
      final datos = await _reglasDeLiga(s);
      final mapa = datos['cortePorEquipo'];
      final propio = eq.isNotEmpty && mapa is Map ? mapa[eq] : null;
      final base = propio is Map ? propio : datos['corte'];
      c0 = base is Map ? Map<String, dynamic>.from(base) : const <String, dynamic>{};
    } catch (_) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo cargar. Revisa tu conexión.')));
      return null;
    }
    if (!context.mounted) return null;
  }
  final Map<String, dynamic> corteActual = c0;
  var modo = '${corteActual['modo'] ?? 'revisar'}';
  var dia = (corteActual['dia'] as num?)?.toInt() ?? 1;
  var aviso = (corteActual['avisoDias'] as num?)?.toInt() ?? 7;
  var auto = corteActual['autoAprobar'] != false;
  // «Usar la de la liga»: quita lo propio de ese equipo (Victor, 2026-12-09).
  var heredar = false;
  final ok = await abrirSubseccion(
    context,
    titulo: eq.isEmpty ? 'Cuándo se aplican los cambios de la liga' : 'Cuándo se aplican los cambios de $eq',
    contenido: (set) => [
      for (final (k, t, d, i) in const [
        ('revisar', 'Revisar antes', 'La lista llega a Notificaciones antes del corte; un Pivot la aprueba o la deja como está.', Symbols.fact_check_rounded),
        ('auto', 'Automático', 'Se aplican solos, sin revisión.', Symbols.bolt_rounded),
      ])
        OpcionAsistente(icono: i, titulo: t, texto: d, activa: modo == k, alTocar: () => set(() => modo = k)),
      if (modo == 'revisar') ...[
        const SizedBox(height: 8),
        Text(
          'Día de corte (de cada mes)',
          style: TextStyle(fontWeight: FontWeight.w700, color: context.pivot.texto),
        ),
        const SizedBox(height: 6),
        SelectorNumero(valor: dia, min: 1, max: 28, etiqueta: 'día', alCambiar: (v) => set(() => dia = v.toInt())),
        const SizedBox(height: 12),
        Text(
          'Días para revisar la lista',
          style: TextStyle(fontWeight: FontWeight.w700, color: context.pivot.texto),
        ),
        const SizedBox(height: 6),
        SelectorNumero(
          valor: aviso,
          min: 1,
          max: 20,
          etiqueta: aviso == 1 ? 'día antes del corte' : 'días antes del corte',
          alCambiar: (v) => set(() => aviso = v.toInt()),
        ),
        // Aprobar solo si nadie revisa (Victor, 2026-11-16).
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Si nadie la revisa, se aplica sola'),
          subtitle: Text(auto ? 'El día de corte se aplica lo que no se revisó.' : 'Manual: cada cambio espera a que un Pivot lo apruebe.'),
          value: auto,
          onChanged: (v) => set(() => auto = v),
        ),
      ],
      const SizedBox(height: 12),
      _Nota(texto: eq.isEmpty ? _textoCorte(tiers, modo, dia, aviso, auto) : 'Solo para $eq. ${_textoCorte(tiers, modo, dia, aviso, auto)}'),
      // Un equipo puede volver a la configuración de la liga (Victor, 2026-12-09).
      if (eq.isNotEmpty) ...[
        const SizedBox(height: 12),
        OpcionAsistente(
          icono: Symbols.link_rounded,
          titulo: 'Usar la de la liga',
          texto: 'Quita la configuración propia de $eq. Vuelve a regir la de toda la liga.',
          activa: heredar,
          alTocar: () => set(() => heredar = true),
        ),
      ],
    ],
  );
  if (ok != true || !context.mounted) return null;
  if (heredar && eq.isNotEmpty) {
    return await _guardarReglasLiga(context, s, {'corte': 'heredar', 'equipo': eq}, 'Guardado') ? const <String, dynamic>{} : null;
  }
  final nuevo = <String, dynamic>{'modo': modo, 'dia': dia, 'avisoDias': aviso, 'autoAprobar': auto};
  final cambios = <String, Object?>{'corte': jsonEncode(nuevo)};
  if (eq.isNotEmpty) cambios['equipo'] = eq;
  return await _guardarReglasLiga(context, s, cambios, 'Guardado') ? nuevo : null;
}

Future<Map<String, dynamic>> _reglasDeLiga(Sesion s) async {
  final r = await s.api.get('getReglasLiga', {'adminToken': s.adminToken});
  if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo cargar.'}');
  return r;
}

Future<bool> _guardarReglasLiga(BuildContext context, Sesion s, Map<String, Object?> cambios, String ok) async {
  final m = ScaffoldMessenger.of(context);
  try {
    final r = await s.api.post('adminReglasLiga', {'adminToken': s.adminToken, ...cambios});
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo guardar.'}');
    m.showSnackBar(SnackBar(content: Text(ok)));
    return true;
  } catch (e) {
    m.showSnackBar(SnackBar(content: Text(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.')));
    return false;
  }
}

Future<bool> editarPuntosEquipo(BuildContext context, Sesion s, String equipo) async {
  final Map<String, dynamic> datos;
  try {
    datos = await _reglasDeLiga(s);
  } catch (_) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo cargar. Revisa tu conexión.')));
    return false;
  }
  if (!context.mounted) return false;
  final pe = ((datos['puntosEquipos'] as Map?)?[equipo] as Map?) ?? (datos['puntos'] as Map?) ?? const {};
  final actual = (pe['actual'] as Map?) ?? const {'aTiempo': 1, 'tarde': 0.5, 'tardeCuenta': true};
  final proxima = pe['proxima'] as Map?;
  final base = proxima ?? actual;
  num aTiempo = (base['aTiempo'] as num?) ?? 1;
  num tarde = (base['tarde'] as num?) ?? 0.5;
  var tardeCuenta = base['tardeCuenta'] != false;
  final manana = Fechas.hoy().add(const Duration(days: 1));
  final h = Fechas.hoy();
  var desde = DateTime.tryParse('${proxima?['desde'] ?? ''}') ?? DateTime(h.year, h.month + 1, 1);
  if (desde.isBefore(manana)) desde = manana;
  final ok = await abrirSubseccion(
    context,
    titulo: 'Puntos por asistencia',
    contenido: (set) => [
      // Una sola tarjeta informativa arriba, en vez de las notas sueltas
      // (Victor, 2026-12-11).
      BannerAyuda(
        clave: 'reglas_puntos_asistencia',
        titulo: '¿Cuántos puntos da venir a entrenar?',
        texto: 'Elige cuántos puntos suma cada clase en $equipo y desde cuándo rigen. Los puntos ya ganados nunca cambian.',
        pasos: [
          (Symbols.event_available_rounded, 'Cada clase a tiempo suma los puntos que elijas. Llegar tarde solo suma si el interruptor está encendido.'),
          (Symbols.event_rounded, 'El cambio empieza el día que elijas, desde mañana o después; hasta entonces rige la regla de hoy.'),
          (Symbols.history_rounded, 'Rige solo para $equipo. Los puntos ya ganados nunca cambian.'),
        ],
      ),
      const SizedBox(height: 4),
      Text('Hoy: ${textoPuntosVersion(actual)}.', style: TextStyle(color: context.pivot.textoSecundario)),
      const SizedBox(height: 12),
      Text(
        'Por clase a tiempo',
        style: TextStyle(fontWeight: FontWeight.w700, color: context.pivot.texto),
      ),
      SelectorNumero(valor: aTiempo, min: 0, max: 10, paso: 0.5, decimales: true, etiqueta: 'puntos', alCambiar: (v) => set(() => aTiempo = v)),
      const SizedBox(height: 8),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Llegar tarde suma puntos'),
        value: tardeCuenta,
        onChanged: (v) => set(() => tardeCuenta = v),
      ),
      if (tardeCuenta) SelectorNumero(valor: tarde, min: 0, max: 10, paso: 0.5, decimales: true, etiqueta: 'puntos', alCambiar: (v) => set(() => tarde = v)),
      const SizedBox(height: 12),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Symbols.event_rounded),
        title: Text('Empieza el ${Fechas.corta(desde)}'),
        subtitle: const Text('Desde mañana o después.'),
        trailing: const Icon(Symbols.edit_calendar_rounded),
        onTap: () async {
          final f = await elegirFecha(context: context, firstDate: manana, lastDate: manana.add(const Duration(days: 730)), initialDate: desde);
          if (f != null) set(() => desde = f);
        },
      ),
    ],
  );
  if (ok != true || !context.mounted) return false;
  // Repaso antes de guardar (Victor, 2026-12-04).
  String pts(num v) => v == 1 ? '1 punto' : (v == 0.5 ? 'medio punto' : '${v.toString().replaceAll('.', ',')} puntos');
  final antes = actual;
  final cambia = [
    'Desde el ${Fechas.corta(desde)}, en $equipo llegar a tiempo suma ${pts(aTiempo)} y llegar tarde ${tardeCuenta ? 'suma ${pts(tarde)}' : 'no suma puntos'}.',
    'Antes, llegar a tiempo sumaba ${pts((antes['aTiempo'] as num?) ?? 1)} y llegar tarde ${antes['tardeCuenta'] == false ? 'no sumaba puntos' : 'sumaba ${pts((antes['tarde'] as num?) ?? 0.5)}'}.',
  ];
  if (!await repasarCambio(context, cambia: cambia, efecto: 'Los puntos ya ganados nunca cambian: el cambio cuenta solo desde esa fecha.') ||
      !context.mounted) {
    return false;
  }
  return _guardarReglasLiga(context, s, {
    'puntos': jsonEncode({'desde': Fechas.iso(desde), 'aTiempo': aTiempo, 'tarde': tarde, 'tardeCuenta': tardeCuenta, 'equipo': equipo}),
  }, 'Guardado. Empieza el ${Fechas.corta(desde)}.');
}

Future<bool> editarQueCuentaEquipo(BuildContext context, Sesion s, String equipo) async {
  final Map<String, dynamic> datos;
  try {
    datos = await _reglasDeLiga(s);
  } catch (_) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo cargar. Revisa tu conexión.')));
    return false;
  }
  if (!context.mounted) return false;
  final r = reglaClaseEquipo((datos['reglas'] as Map<String, dynamic>?) ?? const {}, equipo);
  final tiposEvento = [
    // Sin la pastilla Evento (Victor, 2026-12-07).
    'Entrenamiento', 'Partido', 'Torneo',
    'Externa',
  ];
  final t = r['tiposCuentan'];
  var todo = t is! List || t.isEmpty;
  final sel = <String>{if (t is List) ...t.map((x) => '$x')};
  var tarde = r['tardeCuentaClase'] != false;
  final ok = await abrirSubseccion(
    context,
    titulo: 'Qué cuenta como clase',
    contenido: (set) => [
      // Una sola tarjeta informativa arriba, en vez de la nota suelta
      // (Victor, 2026-12-11).
      BannerAyuda(
        clave: 'reglas_que_cuenta_clase',
        titulo: '¿Qué eventos cuentan como clase?',
        texto: 'Elige qué eventos suman para los requisitos de $equipo y si las llegadas tarde cuentan.',
        pasos: [
          (Symbols.event_available_rounded, 'Todo suma: cualquier evento con asistencia tomada cuenta para los requisitos mínimos.'),
          (Symbols.check_box_rounded, 'Sin Todo suma, eliges los tipos: Entrenamiento, Partido, Torneo y Entrenar con otros equipos.'),
          (Symbols.directions_run_rounded, 'Si las llegadas tarde cuentan, el evento suma igual; los puntos por llegar tarde no cambian.'),
          (Symbols.history_rounded, 'Rige solo para $equipo y para el próximo cálculo de equipos.'),
        ],
      ),
      const SizedBox(height: 4),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Todo suma'),
        subtitle: const Text('Cualquier evento con asistencia tomada.'),
        value: todo,
        onChanged: (v) => set(() => todo = v),
      ),
      if (!todo)
        for (final x in tiposEvento)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(x == 'Externa' ? 'Entrenar con otros equipos' : x),
            value: sel.contains(x),
            onChanged: (v) => set(() => v == true ? sel.add(x) : sel.remove(x)),
          ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Las llegadas tarde suman para el equipo'),
        subtitle: Text(
          tarde
              ? 'Si alguien llega tarde, ese evento cuenta igual para los requisitos mínimos.'
              : 'Si alguien llega tarde, ese evento no cuenta para los requisitos mínimos. Los puntos por llegar tarde no cambian.',
        ),
        value: tarde,
        onChanged: (v) => set(() => tarde = v),
      ),
    ],
  );
  if (ok != true || !context.mounted) return false;
  return _guardarReglasLiga(context, s, {
    'reglas': jsonEncode({
      'queCuentaEquipo': {'equipo': equipo, 'tiposCuentan': todo || sel.isEmpty ? null : sel.toList(), 'tardeCuentaClase': tarde},
    }),
  }, 'Guardado');
}

/// Personal de liga (Victor, 2026-11-27): quien entra con este enlace no
/// tiene equipo, no paga cuota ni suma puntos y elige su función al
/// registrarse (Bench, Coach, NSO o SO). Puede confirmar asistencia.
class PersonalLigaScreen extends StatefulWidget {
  const PersonalLigaScreen({super.key, required this.sesion, this.embebido = false, this.conMiembros = false});
  final Sesion sesion;

  /// Sin barra, para el desplegable de Liga.
  final bool embebido;

  /// Ya hay personas en Personal de liga: tarjeta compacta del enlace sin texto de vacío.
  final bool conMiembros;

  /// Último enlace cargado por sesión, para que el desplegable se abra con el
  /// contenido puesto y no con un esqueleto (Victor, 2026-12-09). Va por
  /// token: cada liga tiene el suyo y no se mezclan.
  static final _cache = <String, String>{};

  /// Deja el enlace listo antes de abrir el desplegable.
  static Future<void> precargar(Sesion s) async {
    final token = s.adminToken;
    if (token == null || _cache.containsKey(token)) return;
    try {
      final r = await s.api.post('adminPersonalLiga', {'adminToken': token, 'accion': 'enlace'});
      if (r['exito'] != false) _cache[token] = '${r['codigo']}';
    } catch (_) {}
  }

  @override
  State<PersonalLigaScreen> createState() => _PersonalLigaScreenState();
}

class _PersonalLigaScreenState extends State<PersonalLigaScreen> {
  String? _codigo, _error;

  @override
  void initState() {
    super.initState();
    // Si ya se precargó, aparece al instante (Victor, 2026-12-09).
    final token = widget.sesion.adminToken;
    final ya = token == null ? null : PersonalLigaScreen._cache[token];
    if (ya != null) {
      _codigo = ya;
    } else {
      _cargar('enlace');
    }
  }

  Future<void> _cargar(String accion) async {
    try {
      final r = await widget.sesion.api.post('adminPersonalLiga', {'adminToken': widget.sesion.adminToken, 'accion': accion});
      if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo cargar.'}');
      final token = widget.sesion.adminToken;
      if (token != null) PersonalLigaScreen._cache[token] = '${r['codigo']}';
      if (mounted) setState(() => _codigo = '${r['codigo']}');
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.');
    }
  }

  String get _enlace => '${ApiConfig.webAppUrl}/inscripcion/?personal=$_codigo';

  Future<void> _nuevo() async {
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('¿Crear un enlace nuevo?'),
        content: const Text('El enlace anterior deja de funcionar. Quienes ya se registraron no cambian.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Crear')),
        ],
      ),
    );
    if (ok == true) await _cargar('nuevoEnlace');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    if (widget.embebido) {
      // Dentro del desplegable de Liga cuando no hay nadie (Victor, 2026-12-07).
      return AnimatedSwitcher(
        duration: Movimiento.medio,
        child: _codigo == null
            ? (_error == null ? const SizedBox(height: 160, key: ValueKey('c')) : Text(_error!, key: const ValueKey('e')))
            : Column(key: const ValueKey('l'), crossAxisAlignment: CrossAxisAlignment.stretch, children: _contenido(p)),
      );
    }
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(title: const Text('Personal de liga')),
      body: AnimatedSwitcher(
        duration: Movimiento.medio,
        child: _codigo == null
            ? (_error == null
                  ? Esqueleto(forma: FormaEsqueleto.tarjetas, key: const ValueKey('c'), arriba: aireArriba(context))
                  : Center(key: const ValueKey('e'), child: Text(_error!)))
            : ListView(key: const ValueKey('l'), padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 32), children: _contenido(p)),
      ),
    );
  }

  /// Abre la subsección para sumar a alguien que ya está en la liga (Victor,
  /// 2026-12-09: antes había que abrir su perfil y luego Funciones de Pivot).
  Future<void> _invitar() async {
    await SubAjustes.abrir<void>(context, _InvitarPersonalScreen(sesion: widget.sesion));
    if (mounted) setState(() {});
  }

  /// Qué es y para qué sirve, adentro de la tarjeta de vacío (Victor,
  /// 2026-12-09).
  Widget _explicacion(PivotPaleta p) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (icono, texto) in const [
        (Symbols.money_off_rounded, 'No paga cuota mensual ni por clase.'),
        (Symbols.groups_rounded, 'No está en ningún equipo ni en los cambios de equipo.'),
        (Symbols.event_available_rounded, 'Puede confirmar su asistencia a los entrenamientos.'),
        (Symbols.sports_rounded, 'Algunas funciones necesitan que un Pivot las apruebe.'),
        (Symbols.attach_money_rounded, 'Si gana puntos o recibe fondos de viaje se define en Reglas de la liga.'),
      ])
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icono, size: 17, color: p.marcaTexto),
              const SizedBox(width: 8),
              Expanded(
                child: Text(texto, style: TextStyle(fontSize: 13, height: 1.35, color: p.textoSecundario)),
              ),
            ],
          ),
        ),
    ],
  );

  /// Separa las dos formas de invitar: por enlace o a alguien que ya está en
  /// la liga (Victor, 2026-12-10).
  Widget _o(PivotPaleta p) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        Expanded(child: Divider(height: 1, color: p.bordeSuave)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'o',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textoSecundario),
          ),
        ),
        Expanded(child: Divider(height: 1, color: p.bordeSuave)),
      ],
    ),
  );

  List<Widget> _contenido(PivotPaleta p) {
    final vacio = widget.embebido && !widget.conMiembros;
    return [
      Container(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
        decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.grande)),
        child: Column(
          children: [
            const IconoRecuadro(icono: Symbols.badge_rounded, seccion: 'organizacion'),
            const SizedBox(height: 14),
            Text(
              vacio ? 'Todavía no hay personal de liga' : 'Enlace de invitación',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.texto),
            ),
            const SizedBox(height: 4),
            Text(
              vacio
                  ? 'Personas que acompañan a la liga sin jugar ni pagar cuota: oficiales y otras funciones. Entran con su enlace, eligen su función y pueden confirmar asistencia.'
                  : 'Quien se registra con este enlace entra directo como Personal de liga y elige su función.',
              textAlign: TextAlign.center,
              style: TextStyle(height: 1.4, color: p.textoSecundario),
            ),
            if (vacio) ...[const SizedBox(height: 10), _explicacion(p)],
            const SizedBox(height: 16),
            // Por enlace: quien se registra con él entra como Personal de liga
            // (Victor, 2026-12-10: antes decía «Compartir», que no distinguía
            // entre pasar el enlace y sumar a alguien que ya está dentro).
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => SharePlus.instance.share(ShareParams(text: 'Únete a la liga en Pivot como Personal de liga: $_enlace')),
                icon: const Icon(Symbols.share_rounded),
                label: const Text('Invitar a tu liga'),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Comparte el enlace: quien se registra con él entra como Personal de liga.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, height: 1.35, color: p.textoSecundario),
            ),
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: _enlace));
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enlace copiado')));
              },
              icon: const Icon(Symbols.content_copy_rounded),
              label: const Text('Copiar enlace'),
            ),
            // La otra forma de sumar: sin enlace, a alguien que ya está en la
            // liga (Victor, 2026-12-10).
            _o(p),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(onPressed: _invitar, icon: const Icon(Symbols.person_add_rounded), label: const Text('Invitar a alguien de la liga')),
            ),
            const SizedBox(height: 6),
            Text(
              'Ya tiene cuenta en Pivot: pasa a Personal de liga sin registrarse otra vez.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, height: 1.35, color: p.textoSecundario),
            ),
            const SizedBox(height: 2),
            TextButton.icon(onPressed: _nuevo, icon: const Icon(Symbols.refresh_rounded), label: const Text('Crear un enlace nuevo')),
          ],
        ),
      ),
      if (!vacio) ...[
        const SizedBox(height: 10),
        const BannerAyuda(
          clave: 'ayuda_equipo_de_la_liga',
          titulo: '¿Quién es Personal de liga?',
          texto: 'Personas que acompañan a la liga sin ser jugadores en algún equipo de la liga.',
          pasos: [
            (Symbols.money_off_rounded, 'No paga cuota mensual ni por clase.'),
            (Symbols.groups_rounded, 'No está en ningún equipo ni en los cambios de equipo.'),
            (Symbols.event_available_rounded, 'Puede confirmar su asistencia a los entrenamientos.'),
            (Symbols.sports_rounded, 'Algunas funciones necesitan que un Pivot las apruebe.'),
            (Symbols.attach_money_rounded, 'Si gana puntos o recibe fondos de viaje se define en Reglas de la liga.'),
          ],
        ),
      ],
    ];
  }
}

/// Invitar a Personal de liga a alguien que ya está en la liga (Victor,
/// 2026-12-09): buscador con las personas de la liga y un toque para sumar o
/// quitar. Usa `EquipoRepo.cambiarPersonalLiga` (`adminPersonalLiga`).
class _InvitarPersonalScreen extends StatefulWidget {
  const _InvitarPersonalScreen({required this.sesion});
  final Sesion sesion;

  @override
  State<_InvitarPersonalScreen> createState() => _InvitarPersonalScreenState();
}

class _InvitarPersonalScreenState extends State<_InvitarPersonalScreen> {
  final _busqueda = TextEditingController();
  final _foco = FocusNode();
  String _q = '';
  String? _cambiando;

  EquipoRepo get _repo => EquipoRepo.de(widget.sesion);

  @override
  void initState() {
    super.initState();
    _repo.cargar();
  }

  @override
  void dispose() {
    _busqueda.dispose();
    _foco.dispose();
    super.dispose();
  }

  Future<void> _cambiar(Integrante x) async {
    if (_cambiando != null) return;
    setState(() => _cambiando = x.username);
    try {
      await _repo.cambiarPersonalLiga(x, !x.personalLiga);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.')));
      }
    } finally {
      if (mounted) setState(() => _cambiando = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(title: const Text('Invitar a alguien de la liga')),
      body: ListenableBuilder(
        listenable: _repo,
        builder: (context, _) {
          final personas = _repo.personas;
          if (personas == null) return Esqueleto(forma: FormaEsqueleto.lista, arriba: aireArriba(context));
          final q = BuscadorEquipo.normalizar(_q);
          final gente =
              [
                for (final x in personas)
                  if (q.isEmpty || BuscadorEquipo.normalizar(x.nombreMostrar).contains(q) || BuscadorEquipo.normalizar(x.username).contains(q)) x,
              ]..sort((a, b) {
                if (a.personalLiga != b.personalLiga) return a.personalLiga ? -1 : 1;
                return BuscadorEquipo.normalizar(a.nombreMostrar).compareTo(BuscadorEquipo.normalizar(b.nombreMostrar));
              });
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 4),
                child: Text(
                  'Suma a alguien que ya está en la liga. Pasa a Personal de liga: sin cuota ni puntos.',
                  style: TextStyle(fontSize: 13, height: 1.35, color: p.textoSecundario),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                // Buscador compartido (Victor, 2026-12-09).
                child: CampoBusqueda(
                  controller: _busqueda,
                  focusNode: _foco,
                  hint: 'Buscar en personas',
                  autofocus: true,
                  onChanged: (v) => setState(() => _q = v),
                  onLimpiar: () => setState(() => _q = ''),
                ),
              ),
              Expanded(
                child: ListView(
                  children: [
                    for (final x in gente)
                      ListTile(
                        leading: AvatarPersona(nombre: x.nombreMostrar, foto: x.foto, tamano: 40),
                        title: Text(x.nombreMostrar, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(x.personalLiga ? x.etiquetaPersonal : (x.roles.isEmpty ? '@${x.username}' : x.roles.map(nombreRol).join(' · '))),
                        trailing: _cambiando == x.username
                            ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                            : Icon(
                                x.personalLiga ? Symbols.check_circle_rounded : Symbols.add_circle_outline_rounded,
                                color: x.personalLiga ? p.marcaTexto : p.textoSecundario,
                              ),
                        onTap: () => _cambiar(x),
                      ),
                    if (gente.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          personas.isEmpty ? 'No hay personas aún registradas' : 'No hay resultados con esos filtros',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: p.textoSecundario),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
