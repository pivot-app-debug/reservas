import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../ajustes/componentes.dart';
import '../core/api.dart';
import '../core/banner_ayuda.dart';
import '../core/encabezado_seccion.dart' show TarjetaCrear;
import '../core/esqueleto.dart';
import '../core/espacio_barra.dart';
import '../core/fechas.dart';
import '../core/flotante.dart';
import '../core/movimiento.dart';
import '../core/tema.dart';
import '../core/vidrio.dart';
import '../sesion/sesion.dart';
import 'cierre_anual_screen.dart';
import 'tesoreria_repo.dart';

/// Un año está cerrado si el servidor lo marca así o trae la fecha del cierre
/// (Victor, 2026-12-16). El campo `cerrado` puede venir como booleano o como
/// el objeto del cierre; se aceptan las dos formas.
bool anioCerrado(Map<String, dynamic> a) {
  final c = a['cerrado'];
  if (c is bool) return c;
  if (c is Map) return true;
  if (c != null && '$c'.isNotEmpty) return true;
  return a['cerrado_en'] != null && '${a['cerrado_en']}'.isNotEmpty;
}

int? _anioDe(Map<String, dynamic> a) {
  final v = a['anio'];
  if (v is num) return v.toInt();
  return int.tryParse('${v ?? ''}');
}

/// Cierres anteriores (Victor, 2026-12-16): lista de años con cierre y años
/// pasados con movimientos sin cerrar. Al tocar un año se abre su cierre para
/// verlo y descargarlo, o para cerrarlo si quedó pendiente.
class CierresAnterioresScreen extends StatefulWidget {
  const CierresAnterioresScreen({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<CierresAnterioresScreen> createState() => _CierresAnterioresScreenState();
}

class _CierresAnterioresScreenState extends State<CierresAnterioresScreen> {
  List<Map<String, dynamic>>? _anios;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final r = await TesoreriaRepo(widget.sesion).accion('cierres');
      if (!mounted) return;
      final anios = [
        for (final a in (r['anios'] as List? ?? const []))
          if (a is Map) Map<String, dynamic>.from(a),
      ]..sort((a, b) => (_anioDe(b) ?? 0).compareTo(_anioDe(a) ?? 0));
      setState(() {
        _anios = anios;
        _error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.');
      }
    }
  }

  Future<void> _abrir(Map<String, dynamic> a) async {
    final anio = _anioDe(a);
    if (anio == null) return;
    await SubAjustes.abrir<void>(context, CierreAnualScreen(repo: TesoreriaRepo(widget.sesion), anio: anio));
    await _cargar();
  }

  /// Fecha en que se cerró el año, si el servidor la trae (Victor, 2026-12-16).
  String _fechaDe(Map<String, dynamic> a) {
    final c = a['cerrado'];
    final valor = a['cerrado_en'] ?? (c is Map ? c['en'] : null);
    final d = DateTime.tryParse('${valor ?? ''}');
    return d == null ? '' : Fechas.corta(d);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final anios = _anios;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: const Text('Cierres anteriores', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: AnimatedSwitcher(
        duration: Movimiento.corto,
        child: _error != null
            ? Center(key: const ValueKey('e'), child: Text(_error!))
            : anios == null
            ? const Esqueleto(key: ValueKey('c'), forma: FormaEsqueleto.lista)
            : ListView(
                key: const ValueKey('l'),
                padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
                children: [
                  // Párrafo introductorio en tarjeta informativa (Victor, 2026-12-17).
                  const BannerAyuda(
                    clave: 'cierres.ayuda',
                    titulo: '¿Cómo funcionan los cierres?',
                    texto: 'Cada año guarda su resumen. Los cerrados se pueden ver y descargar; los que quedaron sin cerrar se pueden cerrar aquí.',
                  ),
                  if (anios.isEmpty)
                    // Mismo recuadro que el resto de vacíos (Victor, 2026-12-17).
                    const TarjetaCrear(
                      icono: Symbols.history_rounded,
                      seccion: 'recaudacion',
                      titulo: 'Sin cierres todavía',
                      texto: 'Todavía no hay cierres de años.',
                    ),
                  for (final a in anios) Padding(padding: const EdgeInsets.only(bottom: 8), child: _filaAnio(context, p, a)),
                ],
              ),
      ),
    );
  }

  Widget _filaAnio(BuildContext context, PivotPaleta p, Map<String, dynamic> a) {
    final cerrado = anioCerrado(a);
    final fecha = cerrado ? _fechaDe(a) : '';
    return Material(
      color: p.tarjeta,
      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: Icon(cerrado ? Symbols.lock_rounded : Symbols.lock_open_rounded, color: cerrado ? p.marcaTexto : p.textoSecundario),
        title: Text(
          '${_anioDe(a) ?? a['anio'] ?? ''}',
          style: TextStyle(fontWeight: FontWeight.w800, color: p.texto),
        ),
        subtitle: Text(
          cerrado ? (fecha.isEmpty ? 'Cerrado' : 'Cerrado el $fecha') : 'Sin cerrar',
          style: TextStyle(color: cerrado ? p.textoSecundario : p.marcaTexto, fontWeight: cerrado ? FontWeight.w500 : FontWeight.w800),
        ),
        trailing: const Icon(Symbols.chevron_right_rounded),
        onTap: () => _abrir(a),
      ),
    );
  }
}
