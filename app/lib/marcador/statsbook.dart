import 'dart:typed_data';

import 'motor.dart';
import 'xlsx.dart';

/// Llena el statsbook de WFTDA (etapa 4 del marcador) sobre la plantilla en
/// blanco que sube la liga, igual que CRG. Las posiciones de celdas salen del
/// exportador de CRG (StatsbookExporter.java, filas y columnas desde 0).
class Statsbook {
  static const hojas = ['IGRF', 'Score', 'Penalties', 'Lineups', 'Game Clock'];

  /// Revisa que la plantilla sea un statsbook (para avisar al subirla).
  static String? revisar(Uint8List plantilla) {
    try {
      final l = LibroXlsx.abrir(plantilla);
      final faltan = hojas.where((h) => !l.tieneHoja(h)).toList();
      if (faltan.isNotEmpty) return 'No parece un statsbook de WFTDA: le faltan las hojas ${faltan.join(', ')}.';
      _filasDeJams(l);
      return null;
    } catch (e) {
      return 'No se pudo leer el archivo: ${e is FormatException ? e.message : e}';
    }
  }

  /// Filas para jams de cada periodo en la hoja Score (hasta la fila de totales, que tiene fórmula).
  static List<int> _filasDeJams(LibroXlsx l) {
    final out = <int>[];
    var fila = 3;
    for (var p = 0; p < 2; p++) {
      final ini = fila;
      while (!l.esFormula('Score', fila, 0)) {
        fila++;
        if (fila - ini > 200) throw const FormatException('No encontramos la fila de totales en la hoja Score.');
      }
      out.add(fila - ini);
      fila += 4;
    }
    return out;
  }

  static double _serial(DateTime d) => d.difference(DateTime(1899, 12, 30)).inMilliseconds / Duration.millisecondsPerDay;

  /// [equipos]: [{nombre, color, liga, roster: [{numero, nombre}]}] ×2.
  static Uint8List llenar(Uint8List plantilla, EstadoMarcador e, List<Map<String, dynamic>> equipos, {String torneo = '', String lugar = ''}) {
    final l = LibroXlsx.abrir(plantilla);
    final jamRows = _filasDeJams(l);
    String txt(Object? v) => v == null ? '' : '$v'.trim();
    void poner(String h, int f, int c, Object? v) => l.poner(h, f, c, v is String && v.isEmpty ? null : v);

    // IGRF: datos del partido.
    final inicio = e.jams.where((j) => j.inicio != null).firstOrNull?.inicio?.toLocal();
    poner('IGRF', 2, 1, lugar);
    poner('IGRF', 4, 1, torneo);
    if (inicio != null) {
      poner('IGRF', 6, 1, _serial(DateTime(inicio.year, inicio.month, inicio.day)).floor());
      poner('IGRF', 6, 8, _serial(DateTime(inicio.year, inicio.month, inicio.day, inicio.hour, inicio.minute)));
    }

    for (var t = 0; t < 2; t++) {
      final eq = t < equipos.length ? equipos[t] : const <String, dynamic>{};
      final col = t == 0 ? 1 : 8;
      poner('IGRF', 9, col, txt(eq['liga']));
      poner('IGRF', 10, col, txt(eq['nombre']));
      poner('IGRF', 11, col, txt(eq['color']));
      final roster = [
        for (final r in (eq['roster'] as List? ?? const []))
          if (r is Map && txt(r['numero']).isNotEmpty) r,
      ]..sort((a, b) => txt(a['numero']).compareTo(txt(b['numero'])));
      for (var i = 0; i < roster.length && i < 20; i++) {
        final numero = txt(roster[i]['numero']);
        poner('IGRF', 13 + i, col, numero);
        poner('IGRF', 13 + i, col + 1, txt(roster[i]['nombre']));
        // Faltas: fila de códigos y debajo el jam de cada una.
        final fs = e.faltasDe(t, numero);
        final porPeriodo = <int, int>{};
        for (final f in fs) {
          if (f.periodo < 1 || f.periodo > 2) continue;
          final n = (porPeriodo[f.periodo] ?? 0) + 1;
          porPeriodo[f.periodo] = n;
          if (n > 9) continue;
          final c = n + (f.periodo == 2 ? 28 : 0) + (t == 1 ? 15 : 0);
          poner('Penalties', 3 + 2 * i, c, f.codigo);
          poner('Penalties', 4 + 2 * i, c, f.jam);
        }
        final validas = fs.where((f) => f.codigo != '?').toList();
        if (validas.length >= e.config.faltasCese) {
          final ultima = validas[e.config.faltasCese - 1];
          final c = 10 + (ultima.periodo == 2 ? 28 : 0) + (t == 1 ? 15 : 0);
          poner('Penalties', 3 + 2 * i, c, 'FO');
          poner('Penalties', 4 + 2 * i, c, ultima.jam);
        }
      }
    }

    // Score, Lineups y Game Clock, jam por jam.
    final inicioPeriodo = [0, jamRows[0] + 4];
    for (var pn = 0; pn < 2; pn++) {
      final jams = e.jams.where((j) => j.periodo == pn + 1).toList();
      var fila = inicioPeriodo[pn] + 3;
      final necesarias = jams.fold<int>(0, (a, j) => a + (j.estrella.contains(true) ? 2 : 1));
      if (necesarias > jamRows[pn]) {
        throw StateError('Al statsbook le faltan ${necesarias - jamRows[pn]} filas en el periodo ${pn + 1}.');
      }
      for (final j in jams) {
        final sp = j.estrella.contains(true);
        for (var t = 0; t < 2; t++) {
          _scoreEquipo(l, fila, t == 0 ? 0 : 19, j, t, sp);
          _lineupEquipo(l, fila, t == 0 ? 0 : 26, j, t, sp);
        }
        // Game Clock: duración del jam y lo que pasó al terminar.
        final reloj = pn * 51 + j.numero + 9;
        if (j.inicio != null && j.fin != null) poner('Game Clock', reloj, 1, j.fin!.difference(j.inicio!).inSeconds);
        final eventos = [for (final (tipo, _) in j.despues) tipo, if (j.lesion) 'INJ'];
        final detalle = [
          for (final (_, eq) in j.despues)
            if (eq != null) txt(equipos.elementAtOrNull(eq)?['color']).isNotEmpty ? txt(equipos[eq]['color']) : txt(equipos.elementAtOrNull(eq)?['nombre']),
        ];
        if (eventos.isNotEmpty) {
          poner('Game Clock', reloj, 3, eventos.join('; '));
          poner('Game Clock', reloj, 4, detalle.join('; '));
        }
        fila += sp ? 2 : 1;
      }
    }
    return l.guardar();
  }

  static void _scoreEquipo(LibroXlsx l, int fila, int c, JamDatos j, int t, bool sp) {
    void poner(int f, int col, Object? v) => l.poner('Score', f, col, v is String && v.isEmpty ? null : v);
    final lu = j.lineups[t];
    poner(fila, c, j.numero);
    if (sp) {
      poner(fila + 1, c, j.estrella[t] ? 'SP' : 'SP*');
      if (j.estrella[t]) poner(fila + 1, c + 1, lu?.pivot ?? '');
    }
    poner(fila, c + 1, lu?.jammer ?? '');
    poner(fila, c + 2, j.perdio[t] ? 'X' : '');
    poner(fila, c + 3, j.lead == t ? 'X' : '');
    poner(fila, c + 4, j.llamo == t ? 'X' : '');
    poner(fila, c + 5, j.lesion ? 'X' : '');
    // Pasadas: la inicial no da puntos; desde la 2 van en columnas propias y de la 10 en adelante, juntas.
    final pasadas = [...j.pasadas[t]];
    var diferencia = j.puntos[t] - pasadas.fold<int>(0, (a, b) => a + b);
    if (diferencia > 0) pasadas.add(diferencia);
    for (var i = pasadas.length - 1; i >= 0 && diferencia < 0; i--) {
      final quita = diferencia.abs().clamp(0, pasadas[i]);
      pasadas[i] -= quita;
      diferencia += quita;
    }
    poner(fila, c + 6, pasadas.isEmpty ? 'X' : '');
    for (var i = 0; i < pasadas.length && i < 8; i++) {
      poner(fila, c + 7 + i, pasadas[i]);
    }
    if (pasadas.length > 8) {
      final resto = pasadas.sublist(8);
      poner(fila, c + 15, resto.length == 1 ? resto.first : FormulaXlsx(resto.join('+')));
    }
  }

  static void _lineupEquipo(LibroXlsx l, int fila, int c, JamDatos j, int t, bool sp) {
    void poner(int col, Object? v) => l.poner('Lineups', fila, col, v is String && v.isEmpty ? null : v);
    final lu = j.lineups[t];
    if (lu == null) return;
    String simbolo(String? n) {
      if (n == null) return '';
      final empezo = j.empezaronEnCaja[t].contains(n), entro = j.aCaja[t].contains(n);
      return empezo ? 'S' : (entro ? '-' : '');
    }

    poner(c + 1, lu.sinPivot ? 'X' : '');
    poner(c + 3, simbolo(lu.jammer));
    final resto = lu.sinPivot ? [...lu.blockers] : [lu.pivot, ...lu.blockers];
    for (var i = 0; i < 4; i++) {
      final n = i < resto.length ? resto[i] : null;
      poner(c + 6 + 4 * i, n ?? '');
      poner(c + 7 + 4 * i, simbolo(n));
    }
    if (sp && j.estrella[t]) l.poner('Lineups', fila + 1, c + 1, 'X');
  }
}
