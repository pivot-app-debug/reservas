import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api.dart';
import '../core/cambios_sin_guardar.dart';
import '../core/config_liga.dart';
import '../core/esqueleto.dart';
import '../core/movimiento.dart';
import '../core/dialogo.dart';
import '../core/tema.dart';
import '../sesion/sesion.dart';
import '../ajustes/componentes.dart' show SubAjustes;
import 'crear_liga_widgets.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/vidrio.dart';
import '../core/toast.dart';

/// Perfil de la liga (Victor, 2026-12-04, Bloque 4 de la hoja de ruta del
/// asistente): preguntas que prenden o apagan partes de Pivot. Se responden
/// al crear la liga (paso a paso) y se pueden rehacer en Ajustes de la liga ›
/// «Perfil de la liga». Cada respuesta va a lo que ya existe: `coachActivo`,
/// `finanzasActiva`, `personalPagaCuota` y la regla `pago_coaches`.
class PerfilLiga {
  bool? equipoTecnico;

  /// 'no' | 'porcentaje' | 'fijo'.
  String? pagoTecnico;
  int porcentaje = 25;
  final monto = TextEditingController();

  /// Cuánto se paga si quien entrena llega tarde: 1 completo, 0.5 mitad, 0 nada.
  double tarde = 0.5;
  bool? finanzas;
  bool? personalPagaCuota;

  /// Pregunta abierta: null = la primera sin responder; '' = ninguna.
  String? abierta;

  /// Qué falta responder (null = listo).
  String? falta() {
    if (equipoTecnico == null) return 'Elige si tienen equipo técnico.';
    if (equipoTecnico! && pagoTecnico == null) return 'Elige si se le paga al equipo técnico.';
    if (equipoTecnico! && pagoTecnico == 'fijo' && montoNumero == null) return 'Escribe cuánto se le paga por entrenamiento.';
    if (finanzas == null) return 'Elige si llevan las cuentas en Pivot.';
    return null;
  }

  double? get montoNumero {
    final n = double.tryParse(monto.text.trim().replaceAll(',', '.'));
    return n == null || n <= 0 ? null : n;
  }

  Map<String, Object?> json() => {
    'equipoTecnico': equipoTecnico ?? true,
    'finanzas': finanzas ?? true,
    // El personal de liga nunca paga cuota (Victor, 2026-12-07).
    'personalPagaCuota': false,
    if (equipoTecnico != false && pagoTecnico != null)
      'pagoTecnico': {'modo': pagoTecnico, 'porcentaje': porcentaje, 'monto': montoNumero ?? 0, 'tarde': tarde},
  };

  /// Texto para el resumen.
  String resumen(String simbolo) {
    final tecnico = switch ((equipoTecnico, pagoTecnico)) {
      (false, _) => 'Sin equipo técnico.',
      (_, 'porcentaje') => 'Equipo técnico con el $porcentaje % de lo cobrado.',
      (_, 'fijo') => 'Equipo técnico con $simbolo ${monto.text.trim()} por entrenamiento.',
      _ => 'Equipo técnico sin pago.',
    };
    return [tecnico, finanzas == false ? 'Las cuentas se llevan fuera de Pivot.' : 'Cuentas de la liga en Pivot.'].join('\n');
  }

  void dispose() => monto.dispose();
}

/// Las preguntas, para usar dentro de una lista (asistente o pantalla).
/// Cada pregunta es un desplegable: se ve la pregunta y la respuesta elegida,
/// y al tocarla se abren las opciones (Victor, 2026-12-05). Al responder se
/// cierra y se abre la siguiente sin responder. [futuro]: textos del asistente
/// de crear liga («¿Llevarán…?»). [conPago]: false sin acceso a Finanzas.
List<Widget> preguntasPerfilLiga(
  PerfilLiga x, {
  required String simbolo,
  required VoidCallback alCambiar,
  bool futuro = false,
  bool conPago = true,
  bool hayCobros = true,
  bool conFinanzas = true,
}) {
  // Sin cobros no hay un porcentaje de lo cobrado: queda el monto fijo de la caja.
  if (!hayCobros && x.pagoTecnico == 'porcentaje') x.pagoTecnico = null;
  String? siguiente() {
    if (x.equipoTecnico == null) return 'tecnico';
    if (x.equipoTecnico! && conPago && (x.pagoTecnico == null || (x.pagoTecnico == 'fijo' && x.montoNumero == null))) return 'tecnico';
    if (conFinanzas && x.finanzas == null) return 'finanzas';
    return null;
  }

  final abierta = x.abierta ?? siguiente();
  void cerrar() => x.abierta = siguiente() ?? '';
  Widget op(IconData i, String t, String? d, bool elegida, VoidCallback f, {bool sigue = false}) => OpcionGrande(
    icono: i,
    titulo: t,
    detalle: d,
    elegida: elegida,
    alTocar: () {
      f();
      if (sigue) {
        x.abierta = 'tecnico';
      } else {
        cerrar();
      }
      alCambiar();
    },
  );
  Widget abrir(bool v, List<Widget> hijos) => AnimatedSize(
    duration: duracionAsistente,
    curve: curvaAsistente,
    alignment: Alignment.topCenter,
    child: v ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: hijos) : const SizedBox(width: double.infinity),
  );
  Widget pregunta(String clave, String texto, String? detalle, String? respuesta, List<Widget> opciones) => PreguntaPlegable(
    texto: texto,
    detalle: detalle,
    respuesta: respuesta,
    abierta: abierta == clave,
    alTocar: () {
      x.abierta = abierta == clave ? '' : clave;
      alCambiar();
    },
    opciones: opciones,
  );
  final tecnico = switch ((x.equipoTecnico, x.pagoTecnico)) {
    (null, _) => null,
    (false, _) => 'No por ahora',
    (_, 'porcentaje') when conPago => 'Sí, con el ${x.porcentaje} % de lo cobrado',
    (_, 'fijo') when conPago => x.montoNumero == null ? 'Sí, con un monto fijo' : 'Sí, con $simbolo ${x.monto.text.trim()} por entrenamiento',
    (_, 'no') when conPago => 'Sí, voluntario',
    _ => 'Sí',
  };
  return [
    pregunta(
      'tecnico',
      futuro ? '¿Tendrán equipo técnico?' : '¿Tienen equipo técnico?',
      'Entrenadores y bench que arman los entrenamientos y evalúan el progreso.',
      tecnico,
      [
        op(
          Symbols.sports_rounded,
          futuro ? 'Sí, tendremos equipo técnico' : 'Sí, tenemos equipo técnico',
          'Se activa Progreso: habilidades, pruebas y planes de entrenamiento.',
          x.equipoTecnico == true,
          () => x.equipoTecnico = true,
          sigue: conPago,
        ),
        op(Symbols.do_not_disturb_on_rounded, 'No por ahora', 'Se puede activar después.', x.equipoTecnico == false, () => x.equipoTecnico = false),
        if (conPago)
          abrir(x.equipoTecnico == true, [
            PreguntaPaso(futuro ? '¿Se le pagará al equipo técnico por dar entrenamientos?' : '¿Se le paga al equipo técnico por dar entrenamientos?'),
            op(Symbols.volunteer_activism_rounded, 'No, es voluntario', null, x.pagoTecnico == 'no', () => x.pagoTecnico = 'no'),
            if (hayCobros)
              op(
                Symbols.percent_rounded,
                'Un porcentaje de lo cobrado',
                'De las cuotas y clases de cada mes, repartido por entrenamiento dado.',
                x.pagoTecnico == 'porcentaje',
                () => x.pagoTecnico = 'porcentaje',
                sigue: true,
              ),
            abrir(x.pagoTecnico == 'porcentaje', [
              Contador(
                etiqueta: 'Porcentaje para el equipo técnico',
                valor: x.porcentaje,
                min: 5,
                max: 100,
                sufijo: ' %',
                alCambiar: (v) {
                  x.porcentaje = v;
                  alCambiar();
                },
              ),
            ]),
            op(
              Symbols.payments_rounded,
              'Un monto fijo por entrenamiento',
              hayCobros
                  ? 'Cada persona del equipo técnico cobra lo mismo por cada entrenamiento que da.'
                  : 'Sale de la caja de la liga, por cada entrenamiento dado.',
              x.pagoTecnico == 'fijo',
              () => x.pagoTecnico = 'fijo',
              sigue: true,
            ),
            abrir(x.pagoTecnico == 'fijo' || x.pagoTecnico == 'porcentaje', [
              PreguntaPaso(
                futuro ? 'Si llega tarde a dar el entrenamiento, ¿cuánto se le paga?' : 'Si llega tarde a dar el entrenamiento, ¿cuánto se le paga?',
              ),
              for (final (v, t) in [(1.0, 'Lo mismo'), (0.5, 'La mitad'), (0.0, 'Nada')])
                op(Symbols.schedule_rounded, t, null, x.tarde == v, () => x.tarde = v, sigue: true),
            ]),
            abrir(x.pagoTecnico == 'fijo', [
              TextField(
                controller: x.monto,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => alCambiar(),
                decoration: InputDecoration(labelText: 'Monto por entrenamiento', prefixText: '$simbolo '),
              ),
              const SizedBox(height: 10),
            ]),
          ]),
      ],
    ),
    if (conFinanzas)
      pregunta(
        'finanzas',
        futuro ? '¿Llevarán las cuentas de la liga en Pivot?' : '¿Llevan las cuentas de la liga en Pivot?',
        'Ingresos, gastos, saldos y cierre del año.',
        x.finanzas == null ? null : (x.finanzas! ? 'Sí, en Pivot' : 'No, aparte'),
        [
          op(
            Symbols.account_balance_wallet_rounded,
            'Sí, en Pivot',
            'Se activa Finanzas para los Pivots de esa área.',
            x.finanzas == true,
            () => x.finanzas = true,
          ),
          op(
            Symbols.do_not_disturb_on_rounded,
            futuro ? 'No, las llevaremos aparte' : 'No, las llevamos aparte',
            'Las cuotas y los pagos se registran igual.',
            x.finanzas == false,
            () => x.finanzas = false,
          ),
        ],
      ),
  ];
}

/// Una pregunta plegable: la pregunta y la respuesta elegida; al tocarla se
/// abren las opciones con la animación de la app.
class PreguntaPlegable extends StatelessWidget {
  const PreguntaPlegable({super.key, required this.texto, required this.abierta, required this.alTocar, required this.opciones, this.detalle, this.respuesta});
  final String texto;
  final String? detalle, respuesta;
  final bool abierta;
  final VoidCallback alTocar;
  final List<Widget> opciones;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: alTocar,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            texto,
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                          ),
                          const SizedBox(height: 3),
                          AnimatedSwitcher(
                            duration: Movimiento.medio,
                            transitionBuilder: Movimiento.fundido,
                            child: Text(
                              respuesta ?? 'Sin responder',
                              key: ValueKey(respuesta),
                              style: TextStyle(fontWeight: FontWeight.w600, color: respuesta == null ? p.textoSecundario : p.marcaTexto),
                            ),
                          ),
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: abierta ? 0.5 : 0,
                      duration: Movimiento.medio,
                      curve: Movimiento.curva,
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
              child: !abierta
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (detalle != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                              child: Text(detalle!, style: TextStyle(height: 1.4, color: p.textoSecundario)),
                            ),
                          ...opciones,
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

/// Ajustes de la liga › «Perfil de la liga»: las mismas preguntas, con las
/// respuestas de hoy, para rehacerlo cuando cambie algo.
class PerfilLigaScreen extends StatefulWidget {
  const PerfilLigaScreen({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<PerfilLigaScreen> createState() => _PerfilLigaScreenState();
}

class _PerfilLigaScreenState extends State<PerfilLigaScreen> {
  final _x = PerfilLiga();
  Map<String, dynamic>? _regla;
  bool _cargando = true, _guardando = false;
  String? _error;

  /// Respuestas al abrir, para saber si hay cambios sin guardar.
  String _inicial = '';
  bool get _hayCambios => !_cargando && jsonEncode(_x.json()) != _inicial;

  Sesion get s => widget.sesion;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _x.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    final c = ConfigLiga.de(s);
    _x
      ..equipoTecnico = c.reglas['coachActivo'] != false
      ..finanzas = c.reglas['finanzasActiva'] != false
      ..personalPagaCuota = false;
    try {
      final r = await s.api.post('adminPagoCoaches', {'adminToken': s.adminToken, 'accion': 'ver'});
      if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo cargar.'}');
      final regla = Map<String, dynamic>.from((r['regla'] as Map?) ?? const {});
      final liga = Map<String, dynamic>.from((regla['liga'] as Map?) ?? const {});
      _regla = regla;
      _x
        ..pagoTecnico = regla['activa'] == false ? 'no' : (liga['modo'] == 'fijo' ? 'fijo' : 'porcentaje')
        ..porcentaje = ((liga['porcentaje'] as num?) ?? 25).round().clamp(5, 100);
      final m = (liga['monto'] as num?) ?? 0;
      if (m > 0) _x.monto.text = m % 1 == 0 ? '${m.toInt()}' : '$m';
    } catch (e) {
      // Sin acceso a Finanzas: el pago no se muestra ni se cambia.
      _regla = null;
      _x.pagoTecnico ??= 'no';
    }
    _inicial = jsonEncode(_x.json());
    if (mounted) setState(() => _cargando = false);
  }

  Future<void> _guardar() async {
    // Las cuentas ya no se preguntan aquí: se deja lo que está (Victor, 18-12-2026).
    _x.finanzas ??= ConfigLiga.de(s).reglas['finanzasActiva'] != false;
    final f = _x.falta();
    if (f != null) return setState(() => _error = f);
    setState(() {
      _guardando = true;
      _error = null;
    });
    final m = Avisos(context);
    try {
      await ConfigLiga.de(s).guardarReglas({'coachActivo': _x.equipoTecnico, 'finanzasActiva': _x.finanzas, 'personalPagaCuota': false});
      final regla = _regla;
      if (regla != null) {
        final nueva = {
          ...regla,
          'activa': _x.equipoTecnico == true && _x.pagoTecnico != 'no',
          'liga': {
            ...((regla['liga'] as Map?) ?? const {}),
            'modo': _x.pagoTecnico == 'fijo' ? 'fijo' : 'porcentaje',
            'porcentaje': _x.porcentaje,
            'monto': _x.montoNumero ?? 0,
          },
        };
        final r = await s.api.post('adminPagoCoaches', {'adminToken': s.adminToken, 'accion': 'guardarRegla', 'regla': jsonEncode(nueva)});
        if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo guardar el pago al equipo técnico.'}');
      }
      m.mostrar('Perfil de la liga guardado.');
      await marcarPerfilLigaPendiente(false);
      if (!mounted) return;
      // Se reconstruye antes de salir para que no pregunte por cambios sin guardar.
      setState(() => _inicial = jsonEncode(_x.json()));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.');
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    // Solo el equipo técnico, desplegado: lo de las cuentas lo decide Finanzas
    // activada o no (Victor, 18-12-2026).
    _x.abierta ??= 'tecnico';
    final preguntas = preguntasPerfilLiga(
      _x,
      simbolo: ConfigLiga.de(s).moneda,
      conPago: _regla != null,
      conFinanzas: false,
      alCambiar: () => setState(() => _error = null),
    );
    // Guardar aparece abajo solo con cambios y se avisa al salir sin guardar (Victor, 2026-12-05).
    return ProtegerCambios(
      hayCambios: _hayCambios,
      child: Scaffold(
        // El contenido pasa por detrás de la barra (Victor, 2026-12-11).
        extendBodyBehindAppBar: true,
        appBar: BarraPivot(title: const Text('Equipo técnico')),
        bottomNavigationBar: BotonGuardarCambios(hayCambios: _hayCambios, guardando: _guardando, alGuardar: _guardar),
        body: SafeArea(
          top: false,
          child: AnimatedSwitcher(
            duration: duracionAsistente,
            child: _cargando
                ? Esqueleto(arriba: aireArriba(context) + 8)
                : ListView(
                    key: const ValueKey('l'),
                    padding: EdgeInsets.fromLTRB(20, aireArriba(context), 20, 32),
                    children: [
                      // Sin el desplegable «¿Para qué sirve?» (Victor, 2026-12-05).
                      ...preguntas,
                      AnimatedSize(
                        duration: duracionAsistente,
                        child: _error == null
                            ? const SizedBox(width: double.infinity)
                            : Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(
                                  _error!,
                                  style: TextStyle(color: p.marcaTexto, fontWeight: FontWeight.w600),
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
}

/// El perfil quedó sin responder al crear la liga (modo rápido). Se guarda en
/// el teléfono: las ligas que ya existían no lo tienen, así que no se les
/// pregunta (Victor, 2026-12-05).
const _clavePendiente = 'perfil_liga_pendiente';

Future<void> marcarPerfilLigaPendiente(bool pendiente) async {
  try {
    final pr = await SharedPreferences.getInstance();
    pendiente ? await pr.setBool(_clavePendiente, true) : await pr.remove(_clavePendiente);
  } catch (_) {}
}

/// Si el perfil quedó pendiente, a un Pivot se lo recuerda una ventana cada
/// 7 días al abrir Liga.
Future<void> recordarPerfilLiga(BuildContext context, Sesion s) async {
  if (!s.esAdmin || s.adminToken == null) return;
  const clave = 'perfil_liga_recordado';
  try {
    final pr = await SharedPreferences.getInstance();
    if (pr.getBool(_clavePendiente) != true) return;
    final ultima = DateTime.tryParse(pr.getString(clave) ?? '');
    if (ultima != null && DateTime.now().difference(ultima).inDays < 7) return;
    await pr.setString(clave, DateTime.now().toIso8601String());
  } catch (_) {
    return;
  }
  if (!context.mounted) return;
  // Entra con fundido y escala, como el resto de la app.
  final responder = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Cerrar',
    // El velo y el desenfoque los pinta DialogoVidrio, animados (Victor, 2026-12-17).
    barrierColor: Colors.transparent,
    transitionDuration: Movimiento.medio,
    transitionBuilder: (_, a, _, hijo) => FadeTransition(
      opacity: CurvedAnimation(parent: a, curve: Movimiento.curva),
      child: ScaleTransition(
        scale: Tween(begin: 0.94, end: 1.0).animate(CurvedAnimation(parent: a, curve: Movimiento.curva)),
        child: hijo,
      ),
    ),
    pageBuilder: (d, _, _) => DialogoVidrio(
      child: AlertDialog(
        icon: const Icon(Symbols.quiz_rounded),
        title: const Text('Personaliza tu liga'),
        content: const Text('Responde dos preguntas simples y Pivot muestra solo lo que tu liga usa. Toma un minuto.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Más tarde')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Responder ahora')),
        ],
      ),
    ),
  );
  if (responder == true && context.mounted) await SubAjustes.abrir(context, PerfilLigaScreen(sesion: s));
}
