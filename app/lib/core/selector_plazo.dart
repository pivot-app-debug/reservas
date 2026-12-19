import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'movimiento.dart';
import 'dialogo.dart';

/// Unidades de plazo que guarda el servidor (Victor, 2026-11-13: "que lo
/// defina libremente el Pivot… este y cualquier tipo de ajuste").
const unidadesPlazo = {'dia': ('día', 'días'), 'semana': ('semana', 'semanas'), 'mes': ('mes', 'meses'), 'anio': ('año', 'años')};

/// "1 mes", "3 semanas", "2 años".
String textoPlazo(int n, String unidad) {
  final u = unidadesPlazo[unidad] ?? unidadesPlazo['mes']!;
  return '$n ${n == 1 ? u.$1 : u.$2}';
}

/// Meses aproximados de un plazo (para vistas previas con datos por mes).
int mesesDePlazo(int n, String unidad) => switch (unidad) {
  'dia' => (n / 30).ceil().clamp(1, 12),
  'semana' => (n * 7 / 30).ceil().clamp(1, 12),
  'anio' => (n * 12).clamp(1, 12),
  _ => n.clamp(1, 12),
};

/// Valores de ejemplo para los chips: los más usados en reglas y plazos.
const _comunes = <num>[0, 0.5, 1, 2, 3, 4, 5, 6, 7, 8, 10, 12, 14, 15, 20, 25, 30, 45, 50, 60, 90, 100, 120, 200, 500, 1000];

/// Hasta 5 valores fijos (no saltan al tocar) dentro del rango, y el actual
/// si no está entre ellos.
List<num> opcionesChips(num valor, num min, num max, num paso, {bool decimales = false, List<num>? opciones}) {
  var l = (opciones ?? _comunes).where((x) => x >= min && x <= max && (decimales || x % 1 == 0)).where((x) {
    final k = x / paso;
    return (k - k.round()).abs() < 1e-9;
  }).toList();
  if (opciones == null && l.length > 5) {
    // Repartidos entre los primeros, que son los que más se usan.
    final primeros = l.take(9).toList();
    l = [for (var i = 0; i < 5; i++) primeros[(i * (primeros.length - 1) / 4).round()]];
  }
  if (!l.contains(valor)) l = [...l, valor];
  return l.toSet().toList()..sort();
}

/// Chips en fila en lugar del – 1 + (Victor, 18-12-2026, opción B del
/// mockup): se ve el valor y se cambia con un toque. «Otro» abre un campo
/// para escribir el número.
class ChipsValor extends StatelessWidget {
  const ChipsValor({
    super.key,
    required this.valor,
    required this.alCambiar,
    this.min = 0,
    this.max = 999,
    this.paso = 1,
    this.unidad,
    this.decimales = false,
    this.opciones,
    this.centrado = false,
  });
  final num valor, min, max, paso;

  /// Lo que sigue al número en el chip elegido: «3 días», «15 min».
  final String? unidad;
  final bool decimales, centrado;
  final List<num>? opciones;
  final void Function(num) alCambiar;

  /// «1 punto», «1 día»: la unidad en singular cuando el valor es 1.
  static String singular(String u) {
    const m = {
      'puntos': 'punto',
      'días': 'día',
      'clases': 'clase',
      'minutos': 'minuto',
      'horas': 'hora',
      'semanas': 'semana',
      'meses': 'mes',
      'años': 'año',
      'veces': 'vez',
      'personas': 'persona',
    };
    final partes = u.split(' ');
    final primera = m[partes.first];
    return primera == null ? u : [primera, ...partes.skip(1)].join(' ');
  }

  String _texto(num v) => decimales ? (v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(1).replaceAll('.', ',')) : '${v.toInt()}';

  Future<void> _otro(BuildContext context) async {
    final ctl = TextEditingController(text: _texto(valor));
    final r = await mostrarDialogo<num>(
      context: context,
      builder: (d) {
        num? leer() => num.tryParse(ctl.text.trim().replaceAll(',', '.'));
        return StatefulBuilder(
          builder: (d, set) {
            final n = leer();
            final ok = n != null && n >= min && n <= max && (decimales || n % 1 == 0);
            return AlertDialog(
              title: Text(unidad == null ? 'Otro valor' : 'Otro valor en $unidad'),
              content: TextField(
                controller: ctl,
                autofocus: true,
                keyboardType: TextInputType.numberWithOptions(decimal: decimales),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(decimales ? r'[0-9.,]' : r'[0-9]'))],
                onChanged: (_) => set(() {}),
                decoration: InputDecoration(suffixText: unidad, errorText: ctl.text.isEmpty || ok ? null : 'Entre ${_texto(min)} y ${_texto(max)}'),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Cancelar')),
                FilledButton(onPressed: ok ? () => Navigator.of(d).pop(n) : null, child: const Text('Listo')),
              ],
            );
          },
        );
      },
    );
    ctl.dispose();
    if (r != null) alCambiar(r);
  }

  @override
  Widget build(BuildContext context) {
    final l = opcionesChips(valor, min, max, paso, decimales: decimales, opciones: opciones);
    return Wrap(
      alignment: centrado ? WrapAlignment.center : WrapAlignment.start,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final v in l)
          ChoiceChip(
            key: ValueKey('valor-$v'),
            showCheckmark: false,
            label: AnimatedSize(duration: Movimiento.corto, child: Text(v == valor && unidad != null ? '${_texto(v)} $unidad' : _texto(v))),
            selected: v == valor,
            onSelected: (_) => alCambiar(v),
          ),
        ActionChip(label: const Text('Otro'), onPressed: () => _otro(context)),
      ],
    );
  }
}

/// Número + unidad, el mismo control en todos los ajustes con plazo: chips
/// con el número y, debajo, la unidad.
class SelectorPlazo extends StatelessWidget {
  const SelectorPlazo({
    super.key,
    required this.valor,
    required this.unidad,
    required this.alCambiar,
    this.min = 1,
    this.max = 99,
    this.unidades = const ['dia', 'semana', 'mes', 'anio'],
  });
  final int valor, min, max;
  final String unidad;
  final List<String> unidades;
  final void Function(int valor, String unidad) alCambiar;

  @override
  Widget build(BuildContext context) {
    final u = unidadesPlazo[unidad] ?? unidadesPlazo['mes']!;
    return Column(
      children: [
        ChipsValor(valor: valor, min: min, max: max, unidad: valor == 1 ? u.$1 : u.$2, alCambiar: (v) => alCambiar(v.toInt(), unidad)),
        if (unidades.length > 1) ...[
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [for (final k in unidades) ChoiceChip(label: Text(unidadesPlazo[k]!.$2), selected: unidad == k, onSelected: (_) => alCambiar(valor, k))],
          ),
        ],
      ],
    );
  }
}

/// Número sin unidad de plazo, con los mismos chips que [SelectorPlazo].
class SelectorNumero extends StatelessWidget {
  const SelectorNumero({
    super.key,
    required this.valor,
    required this.alCambiar,
    this.min = 0,
    this.max = 999,
    this.paso = 1,
    this.etiqueta,
    this.decimales = false,
    this.opciones,
  });
  final num valor, min, max, paso;
  final String? etiqueta;
  final bool decimales;
  final List<num>? opciones;
  final void Function(num) alCambiar;

  @override
  Widget build(BuildContext context) =>
      ChipsValor(valor: valor, min: min, max: max, paso: paso, unidad: etiqueta, decimales: decimales, opciones: opciones, alCambiar: alCambiar);
}
