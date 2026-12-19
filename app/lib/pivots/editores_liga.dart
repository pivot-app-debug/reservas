import 'package:flutter/material.dart';

import '../ajustes/componentes.dart' show abrirFormulario;

import 'package:flutter/services.dart';

import '../core/api.dart';
import '../core/campo_busqueda.dart';
import '../core/config_liga.dart';
import '../core/paises.dart';
import '../core/selector_plazo.dart';
import '../liga/crear_liga_datos.dart' show monedaCodigoDe, monedaInfo, zonaDePais;
import '../core/tema.dart';
import '../core/zonas_horarias.dart';
import '../sesion/sesion.dart';
import '../core/moneda.dart';
import '../core/monedas_mundo.dart';
import '../core/movimiento.dart';
import '../core/hoja_vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/espacio_barra.dart';
import '../core/dialogo.dart';
import '../core/vidrio.dart';
import '../core/toast.dart';

/// Editores de los ajustes de la liga, compartidos por Mi Liga, Reglas,
/// Cobros y los ajustes de cada equipo (Victor, 2026-11-14).
String plataLiga(num? v) => v == null ? 'Sin definir' : '${Moneda.s}${v % 1 == 0 ? v.toInt() : v.toStringAsFixed(2)}';

Future<void> guardarLiga(BuildContext context, ConfigLiga c, Map<String, Object?> cambios) async {
  final m = Avisos(context);
  try {
    await c.guardar(cambios);
    m.mostrar('Guardado');
  } catch (e) {
    m.mostrar(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.', error: true);
  }
}

/// Cambios al elegir otro país (Victor, 2026-12-15): la ciudad se vacía para
/// elegirla de nuevo y la moneda y la zona horaria salen del país, con el
/// mismo mapa que usa el asistente de crear liga.
Map<String, Object?> cambiosDePais(String pais) {
  final moneda = monedaCodigoDe(pais);
  return {'pais': pais, 'ciudad': '', 'zonaHoraria': zonaDePais(pais), 'moneda': monedaInfo(moneda).$2, 'monedaCodigo': moneda};
}

/// Cambia el país con confirmación (Victor, 2026-12-16): explica que se
/// ajustan la zona horaria y la moneda y que se restablece la ciudad. Al
/// aceptar aplica los valores al instante y los guarda; si falla, los revierte.
Future<bool> cambiarPaisLiga(BuildContext context, ConfigLiga c, String pais) async {
  if (pais == c.pais) return false;
  final destino = Paises.porCodigo(pais);
  final si = await mostrarDialogo<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('¿Cambiar el país?'),
      content: Text('Se ajustan la zona horaria y la moneda a ${destino.nombre}, y se restablece la ciudad para que la elijas de nuevo.'),
      actions: [
        TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Cambiar')),
      ],
    ),
  );
  if (si != true || !context.mounted) return false;
  final m = Avisos(context);
  final antes = <String, Object?>{'pais': c.pais, 'ciudad': c.ciudad, 'zonaHoraria': c.zonaHoraria, 'moneda': c.moneda, 'monedaCodigo': c.monedaCodigo};
  final cambios = cambiosDePais(pais);
  c.aplicarCambios(cambios);
  try {
    await c.guardar(cambios);
  } catch (e) {
    c.aplicarCambios(antes);
    if (context.mounted) {
      m.mostrar(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.', error: true);
    }
    return false;
  }
  if (context.mounted) m.mostrar('Guardado');
  return true;
}

/// Todas las zonas horarias del mundo con buscador (Victor, 2026-11-14).
Future<void> elegirZonaLiga(BuildContext context, ConfigLiga c) async {
  var q = '';
  String sinTildes(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[áà]'), 'a')
      .replaceAll(RegExp('[éè]'), 'e')
      .replaceAll(RegExp('[íì]'), 'i')
      .replaceAll(RegExp('[óò]'), 'o')
      .replaceAll(RegExp('[úü]'), 'u');
  final ctl = TextEditingController();
  final v = await abrirFormulario<String>(
    context,
    builder: (h) => StatefulBuilder(
      builder: (h, set) {
        final l = [
          for (final e in zonasHorarias.entries)
            if (q.isEmpty || sinTildes('${e.value} ${e.key}').contains(sinTildes(q))) e,
        ];
        return SizedBox(
          height: MediaQuery.sizeOf(h).height * 0.85,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                // Buscador compartido (Victor, 2026-12-10).
                child: CampoBusqueda(
                  controller: ctl,
                  hint: 'Buscar en zonas horarias',
                  autofocus: true,
                  onChanged: (x) => set(() => q = x.trim()),
                  onLimpiar: () => set(() => q = ''),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: EdgeInsets.only(bottom: 16 + MediaQuery.viewInsetsOf(h).bottom),
                  itemCount: l.length,
                  itemBuilder: (_, i) => ListTile(
                    title: Text(l[i].value),
                    trailing: l[i].key == c.zonaHoraria ? Icon(Symbols.check_rounded, color: h.pivot.marcaTexto) : null,
                    onTap: () => Navigator.of(h).pop(l[i].key),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
  if (v != null && v != c.zonaHoraria && context.mounted) await guardarLiga(context, c, {'zonaHoraria': v});
}

Future<void> elegirLiga(BuildContext context, ConfigLiga c, String titulo, Map<String, String> opciones, String actual, String clave, {String? ayuda}) async {
  final v = await abrirHoja<String>(
    context,
    builder: (h) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Text(titulo, style: Theme.of(h).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          ),
          if (ayuda != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(ayuda, style: TextStyle(fontSize: 13.5, color: h.pivot.textoSecundario)),
            ),
          for (final e in opciones.entries)
            ListTile(
              leading: clave == 'canal' ? Icon(ConfigLiga.iconoDe(e.key)) : null,
              title: Text(e.value),
              trailing: e.key == actual ? Icon(Symbols.check_rounded, color: h.pivot.marcaTexto) : null,
              onTap: () => Navigator.of(h).pop(e.key),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (v != null && v != actual && context.mounted) await guardarLiga(context, c, {clave: v});
}

Future<void> precioLiga(BuildContext context, ConfigLiga c, String titulo, num? actual, String clave) async {
  final ctl = TextEditingController(text: actual == null ? '' : '$actual');
  final v = await mostrarDialogo<String>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      title: Text(titulo),
      content: TextField(
        controller: ctl,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        decoration: InputDecoration(prefixText: '${Moneda.s} '),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.of(d).pop(ctl.text.replaceAll(',', '.')), child: const Text('Guardar')),
      ],
    ),
  );
  final n = num.tryParse(v ?? '');
  if (n != null && context.mounted) await guardarLiga(context, c, {clave: n});
}

Future<void> numeroLiga(BuildContext context, ConfigLiga c, String titulo, String clave, int actual, int min, int max, String etiqueta) async {
  var v = actual;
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
              Text(titulo, style: Theme.of(h).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              SelectorNumero(valor: v, min: min, max: max, paso: max > 100 ? 5 : 1, etiqueta: etiqueta, alCambiar: (n) => set(() => v = n.toInt())),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => Navigator.of(h).pop(true), child: const Text('Guardar')),
            ],
          ),
        ),
      ),
    ),
  );
  if (ok != true || v == actual || !context.mounted) return;
  final m = Avisos(context);
  try {
    await c.guardarReglas({clave: v});
    m.mostrar('Guardado');
  } catch (e) {
    m.mostrar(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.', error: true);
  }
}

/// Repaso antes de guardar una regla (Victor, 2026-12-04; claude/reglas-en-tarjetas.md):
/// qué cambia (en frases, sin flechas) y qué pasa de inmediato. true = guardar.
Future<bool> repasarCambio(
  BuildContext context, {
  required List<String> cambia,
  required String efecto,
  String titulo = 'Antes de guardar',
  String boton = 'Guardar',
}) async {
  final ok = await abrirHoja<bool>(
    context,
    builder: (h) {
      final p = h.pivot;
      Widget bloque(String t, List<String> l) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: PivotExpresivo.informativa(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: p.sobreSuave),
            ),
            const SizedBox(height: 4),
            for (final x in l)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(x, style: TextStyle(height: 1.4, color: p.sobreSuave)),
              ),
          ],
        ),
      );
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(titulo, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              bloque('QUÉ CAMBIA', cambia),
              bloque('QUÉ PASA DE INMEDIATO', [efecto]),
              const SizedBox(height: 6),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: () => Navigator.of(h).pop(true),
                child: Text(boton),
              ),
              TextButton(onPressed: () => Navigator.of(h).pop(false), child: const Text('Revisar de nuevo')),
            ],
          ),
        ),
      );
    },
  );
  return ok == true;
}

Future<void> guardarReglaLiga(BuildContext context, ConfigLiga c, Map<String, Object?> cambios) async {
  // Repaso de las reglas que afectan a toda la liga.
  final deuda = cambios['deudaModo'];
  if (deuda != null && deuda != c.reglas['deudaModo']) {
    String texto(Object? v) => switch (v) {
      'bloqueo' => 'a quien debe le aparece la pantalla de pago al abrir la app',
      'no' => 'no se le avisa nada a quien debe',
      _ => 'a quien debe le aparece un aviso al marcar "Asistiré"',
    };
    final seguir = await repasarCambio(
      context,
      cambia: ['Desde hoy, ${texto(deuda)}. Antes, ${texto(c.reglas['deudaModo'])}.'],
      efecto: 'Rige para todas las personas que hoy tienen una cuota pendiente.',
    );
    if (!seguir || !context.mounted) return;
  }
  final m = Avisos(context);
  try {
    await c.guardarReglas(cambios);
    m.mostrar('Guardado');
  } catch (e) {
    m.mostrar(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.', error: true);
  }
}

String textoGracia(ConfigLiga c) {
  // Solo los equipos que pagan por mes: en los demás no rige (Victor, 2026-12-10).
  final g = {
    for (final e in c.graciaPorEquipo.entries)
      if (c.cobroEquipo(e.key)['modo'] == 'mes') e.key: e.value,
  };
  if (g.isEmpty) return 'Ningún equipo tiene clases de gracia';
  return [for (final e in g.entries) '${e.key}: ${e.value == 0 ? 'paga antes' : '${e.value} ${e.value == 1 ? 'clase' : 'clases'}'}'].join(' · ');
}

/// Clases de gracia por equipo (Victor, 2026-11-14).
Future<void> editarGracia(BuildContext context, Sesion sesion, ConfigLiga c, {String? soloEquipo}) async {
  final m = Avisos(context);
  List<String> equipos;
  try {
    final r = await sesion.api.get('getTiers', {'adminToken': sesion.adminToken});
    equipos = [for (final t in (r['tiers'] as List? ?? const [])) '${(t as Map)['nombre']}'];
  } catch (_) {
    m.mostrar('No se pudieron cargar los equipos. Revisa tu conexión.', error: true);
    return;
  }
  if (!context.mounted) return;
  final v = <String, int?>{for (final e in equipos) e: c.graciaClases(e)};
  // Se guardan todos los equipos aunque se edite uno solo (si no, se borraban los demás).
  final visibles = soloEquipo == null ? equipos : equipos.where((e) => e == soloEquipo).toList();
  // Equipos que pagan por clase o no pagan: no aplica (Victor, 2026-11-16).
  // El servidor solo usa la gracia con cobro 'mes' (Victor, 2026-12-10).
  String modo(String e) => '${c.cobroEquipo(e)['modo']}';
  bool porMes(String e) => modo(e) == 'mes';
  // Por qué no aplica, según su cobro; sin cobro no dice "Paga por clase" (Victor, 2026-12-10).
  String sinGracia(String e) => switch (modo(e)) {
    'sin_cobro' => 'No paga cuota: no usa clases de gracia',
    'clase' => 'Paga por clase: no usa clases de gracia',
    _ => 'Se puede pagar por clase: no usa clases de gracia',
  };
  String ejemplo(String e) {
    final n = v[e];
    if (!porMes(e)) {
      return switch (modo(e)) {
        'sin_cobro' => '$e no paga cuota, así que no usa clases de gracia.',
        'clase' => '$e no paga mensualidad, así que no usa clases de gracia: cada clase se reserva y se paga.',
        _ => 'En $e se puede pagar por clase, así que no usa clases de gracia: quien no ha pagado el mes reserva y paga la clase.',
      };
    }
    if (n == null) return '$e no usa clases de gracia: quien no ha pagado la cuota sigue su forma de pago.';
    if (n == 0) return 'En $e, quien no ha pagado la cuota del mes debe pagar antes de marcar Asistiré.';
    return 'En $e, quien no ha pagado la cuota puede venir a $n ${n == 1 ? 'clase' : 'clases'} del mes. Desde la clase ${n + 1}, al marcar Asistiré se le pide pagar.';
  }

  // Subsección en vez de hoja (Victor, 2026-11-15).
  final ok = await abrirSubseccion(
    context,
    titulo: 'Clases de gracia',
    contenido: (set) => [
      // Sin tarjeta informativa: lo de abajo se explica solo (Victor, 18-12-2026).
      const SizedBox(height: 4),
      for (final e in visibles) ...[
        const SizedBox(height: 14),
        if (!porMes(e))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(e, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(sinGracia(e)),
          )
        else ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(e, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(v[e] == null ? 'No usa clases de gracia' : 'Usa clases de gracia'),
            value: v[e] != null,
            onChanged: (x) => set(() => v[e] = x ? 1 : null),
          ),
          AnimatedSize(
            duration: Movimiento.corto,
            curve: Movimiento.curva,
            child: v[e] == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: SelectorNumero(
                      valor: v[e]!,
                      min: 0,
                      max: 10,
                      etiqueta: v[e] == 0 ? 'clases: debe pagar antes' : (v[e] == 1 ? 'clase al mes' : 'clases al mes'),
                      alCambiar: (x) => set(() => v[e] = x.toInt()),
                    ),
                  ),
          ),
        ],
      ],
      const SizedBox(height: 16),
      for (final e in visibles)
        AnimatedSwitcher(
          duration: Movimiento.corto,
          child: Container(
            key: ValueKey(ejemplo(e)),
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: context.pivot.suave, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
            child: Text(ejemplo(e), style: TextStyle(height: 1.4, color: context.pivot.sobreSuave)),
          ),
        ),
    ],
  );
  if (ok != true || !context.mounted) return;
  await guardarReglaLiga(context, c, {
    'graciaClases': {
      for (final e in v.entries)
        if (e.value != null) e.key: e.value,
    },
  });
}

String textoVencimiento(ConfigLiga c) {
  final d = c.cuotaVenceDia >= 1 && c.cuotaVenceDia <= 28 ? c.cuotaVenceDia : 15; // igual que el servidor
  final g = c.cuotaRecargo > 0 && c.cuotaGraciaDias > 0 ? ' (+${c.cuotaGraciaDias} ${c.cuotaGraciaDias == 1 ? 'día' : 'días'} de margen)' : '';
  final monto = c.recargoPorcentaje ? '${c.cuotaRecargo % 1 == 0 ? c.cuotaRecargo.toInt() : c.cuotaRecargo} %' : plataLiga(c.cuotaRecargo);
  final r = c.cuotaRecargo > 0 ? ' · recargo $monto${c.recargoMensual ? ' por mes de atraso' : ''}$g' : ' · sin recargo';
  return 'Día $d de cada mes$r';
}

/// A quién aplica un ajuste (Victor, 2026-11-14): "Toda la liga" o "Solo Quindes".
class ChipAlcance extends StatelessWidget {
  const ChipAlcance({super.key, this.equipo});

  /// null = toda la liga.
  final String? equipo;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final propio = equipo != null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: propio ? p.marcaTexto : p.apagadoEtiqueta, borderRadius: BorderRadius.circular(PivotRadios.chip)),
      child: Text(
        propio ? 'Solo $equipo' : 'Toda la liga',
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: propio ? p.sobreMarca : p.textoSecundario),
      ),
    );
  }
}

/// Moneda de la liga (Mi Liga â†’ Datos de la liga): símbolo de todos los
/// montos. Lista completa de monedas del mundo con buscador (Victor,
/// 2026-11-16) o un símbolo escrito a mano.
Future<void> elegirMonedaLiga(BuildContext context, ConfigLiga c) async {
  var q = '';
  String sinTildes(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[áà]'), 'a')
      .replaceAll(RegExp('[éè]'), 'e')
      .replaceAll(RegExp('[íì]'), 'i')
      .replaceAll(RegExp('[óò]'), 'o')
      .replaceAll(RegExp('[úü]'), 'u');
  final ctl = TextEditingController();
  final v = await abrirFormulario<(String, String)>(
    context,
    builder: (h) => StatefulBuilder(
      builder: (h, set) {
        final l = [
          for (final m in monedasMundo)
            if (q.isEmpty || sinTildes('${m.$1} ${m.$2} ${m.$3}').contains(sinTildes(q))) m,
        ];
        final propio = q.isNotEmpty && q.length <= 5;
        return SizedBox(
          height: MediaQuery.sizeOf(h).height * 0.85,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                // Buscador compartido (Victor, 2026-12-10).
                child: CampoBusqueda(
                  controller: ctl,
                  hint: 'Buscar en monedas',
                  autofocus: true,
                  onChanged: (x) => set(() => q = x.trim()),
                  onLimpiar: () => set(() => q = ''),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: EdgeInsets.only(bottom: 16 + MediaQuery.viewInsetsOf(h).bottom),
                  itemCount: l.length + (propio ? 1 : 0),
                  itemBuilder: (_, i) {
                    if (i == l.length) {
                      return ListTile(
                        leading: const Icon(Symbols.edit_rounded),
                        title: Text('Usar "$q" como símbolo'),
                        onTap: () => Navigator.of(h).pop((q, '')),
                      );
                    }
                    final (cod, nombre, simbolo) = l[i];
                    final elegida = cod == c.monedaCodigo || (c.monedaCodigo.isEmpty && cod == 'USD' && c.moneda == r'$');
                    return ListTile(
                      leading: SizedBox(
                        width: 44,
                        child: Text(
                          simbolo,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontWeight: FontWeight.w800, color: h.pivot.marcaTexto),
                        ),
                      ),
                      title: Text(nombre),
                      subtitle: Text(cod),
                      trailing: elegida ? Icon(Symbols.check_rounded, color: h.pivot.marcaTexto) : null,
                      onTap: () => Navigator.of(h).pop((simbolo, cod)),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
  if (v == null || !context.mounted) return;
  if (v.$1 == c.moneda && v.$2 == c.monedaCodigo) return;
  await guardarLiga(context, c, {'moneda': v.$1, 'monedaCodigo': v.$2});
}

/// Nombre de la moneda para la fila de Datos de la liga.
String textoMonedaLiga(ConfigLiga c) {
  for (final m in monedasMundo) {
    if (m.$1 == c.monedaCodigo) return '${m.$2} (${m.$3})';
  }
  return c.moneda == r'$' && c.monedaCodigo.isEmpty ? r'Dólar estadounidense ($)' : c.moneda;
}

/// Subsección para editar algo con "Guardar" (Victor, 2026-11-15: nada de
/// hojas inferiores enormes). Devuelve true si se guarda.
Future<bool?> abrirSubseccion(
  BuildContext context, {
  required String titulo,
  required List<Widget> Function(StateSetter set) contenido,
  String boton = 'Guardar',
}) {
  return Navigator.of(context).push<bool>(
    RutaPivot(
      builder: (_) => StatefulBuilder(
        builder: (h, set) => Scaffold(
          extendBodyBehindAppBar: true,
          appBar: BarraPivot(
            title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
          floatingActionButton: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: () => Navigator.of(h).pop(true),
              child: Text(boton),
            ),
          ),
          body: SafeArea(
            top: false,
            bottom: false,
            child: ListView(
              // El contenido arranca debajo de la barra (Victor, 2026-12-11);
              // Guardar queda fijo abajo (Victor, 18-12-2026).
              padding: EdgeInsets.fromLTRB(16, aireArriba(h), 16, aireAbajo(h) + 80 + MediaQuery.viewInsetsOf(h).bottom),
              children: contenido(set),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Un ajuste en su tarjeta (Victor, 18-12-2026, como en el mockup): título,
/// una línea que explica y el control debajo, alineado a la izquierda.
/// [derecha] va al lado del título (un interruptor, una fecha).
class TarjetaAjuste extends StatelessWidget {
  const TarjetaAjuste({super.key, required this.titulo, this.detalle, this.child, this.derecha});
  final String titulo;
  final String? detalle;
  final Widget? child, derecha;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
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
                          titulo,
                          style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                        ),
                        if (detalle != null) ...[
                          const SizedBox(height: 2),
                          AnimatedSwitcher(
                            duration: Movimiento.medio,
                            transitionBuilder: Movimiento.fundido,
                            child: Text(
                              detalle!,
                              key: ValueKey(detalle),
                              style: TextStyle(fontSize: 13, height: 1.35, color: p.textoSecundario),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  ?derecha,
                ],
              ),
              AnimatedSize(
                duration: Movimiento.medio,
                curve: Movimiento.curva,
                alignment: Alignment.topCenter,
                child: child == null ? const SizedBox(width: double.infinity) : Padding(padding: const EdgeInsets.only(top: 12), child: child),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
