import 'dart:convert';

import '../core/api.dart';
import '../sesion/sesion.dart';
import '../core/moneda.dart';

/// Tesorería (HOJA_DE_RUTA etapa 5, Victor 2026-11-13). Todo pasa por
/// `adminTesoreria`; nada se guarda en el teléfono.
class TesoreriaRepo {
  TesoreriaRepo(this.sesion);
  final Sesion sesion;

  Future<Map<String, dynamic>> accion(String accion, [Map<String, Object?> datos = const {}]) async {
    final r = await sesion.api.post('adminTesoreria', {'adminToken': sesion.adminToken, 'accion': accion, 'datos': jsonEncode(datos)});
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo completar.'}');
    return r;
  }
}

const categoriasTesoreria = {
  'cuota': 'Cuotas',
  'clase': 'Clases',
  'merch': 'Merch',
  'evento': 'Eventos',
  'equipamiento': 'Equipamiento',
  'alquiler': 'Alquiler del lugar',
  'viaje': 'Viajes',
  'prestamo': 'Préstamos',
  'abono': 'Abonos',
  'donacion': 'Donaciones',
  'coaches': 'Pago al equipo técnico',
  'comision': 'Comisiones del banco',
  'otro': 'Otro',
};

/// Categorías que tienen sentido para un ingreso (Victor, 2026-12-05): sin
/// cobros como comisiones, pago al equipo técnico, alquiler o viajes.
const categoriasIngreso = ['cuota', 'clase', 'merch', 'evento', 'equipamiento', 'prestamo', 'abono', 'donacion', 'otro'];

/// Y para un gasto: sin cuotas ni clases.
const categoriasGasto = ['equipamiento', 'alquiler', 'viaje', 'prestamo', 'coaches', 'comision', 'merch', 'evento', 'otro'];

// 'deuna' es la clave guardada de las billeteras virtuales (sin marcas en pantalla).
const tiposCuenta = {'efectivo': 'Efectivo', 'deuna': 'Billetera virtual', 'banco': 'Cuenta bancaria', 'otro': 'Otra'};

String plata(num v) {
  final neg = v < 0;
  final t = v.abs().toStringAsFixed(2).replaceAll('.', ',');
  return '${neg ? '−' : ''}${Moneda.s}$t';
}

String isoFecha(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
