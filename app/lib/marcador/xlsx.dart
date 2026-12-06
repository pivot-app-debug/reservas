import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// Editor mínimo de .xlsx (etapa 4 del marcador): cambia celdas de un libro
/// que ya existe conservando estilos y fórmulas del resto. Filas y columnas
/// empiezan en 0, como en Apache POI (así se copian las posiciones del
/// exportador de CRG tal cual).
class LibroXlsx {
  LibroXlsx._(this._zip, this._rutas);

  factory LibroXlsx.abrir(Uint8List bytes) {
    final zip = ZipDecoder().decodeBytes(bytes);
    String texto(String n) {
      final f = zip.findFile(n);
      if (f == null) throw const FormatException('El archivo no es un Excel (.xlsx).');
      return utf8.decode(f.content as List<int>);
    }

    final libro = texto('xl/workbook.xml');
    final rels = texto('xl/_rels/workbook.xml.rels');
    final destino = <String, String>{};
    for (final m in RegExp(r'<Relationship\b[^>]*>').allMatches(rels)) {
      final id = _attr(m[0]!, 'Id');
      if (id != null) destino[id] = _attr(m[0]!, 'Target') ?? '';
    }
    final rutas = <String, String>{};
    for (final m in RegExp(r'<sheet\b[^>]*>').allMatches(libro)) {
      final nombre = _desescapar(_attr(m[0]!, 'name') ?? '');
      final rid = _attr(m[0]!, 'r:id');
      final t = destino[rid];
      if (t == null) continue;
      rutas[nombre] = t.startsWith('/') ? t.substring(1) : 'xl/$t';
    }
    return LibroXlsx._(zip, rutas);
  }

  final Archive _zip;
  final Map<String, String> _rutas;
  final _hojas = <String, String>{};
  final _cambios = <String, Map<int, Map<int, Object?>>>{};

  bool tieneHoja(String nombre) => _rutas.containsKey(nombre);

  String _xml(String hoja) => _hojas[hoja] ??= () {
    final ruta = _rutas[hoja];
    final f = ruta == null ? null : _zip.findFile(ruta);
    if (f == null) throw FormatException('Falta la hoja "$hoja".');
    return utf8.decode(f.content as List<int>);
  }();

  /// Valor: String, num, [FormulaXlsx] o null (deja la celda vacía).
  void poner(String hoja, int fila, int col, Object? valor) {
    ((_cambios[hoja] ??= {})[fila] ??= {})[col] = valor;
  }

  /// ¿La celda tiene fórmula? (para contar las filas de jams del Score).
  bool esFormula(String hoja, int fila, int col) {
    final c = _celda(_xml(hoja), fila, col);
    return c != null && c.contains('<f');
  }

  static String? _celda(String xml, int fila, int col) {
    final ref = '${columna(col)}${fila + 1}';
    final m = RegExp('<c r="$ref"(?:[^>]*/>|[^>]*>.*?</c>)', dotAll: true).firstMatch(xml);
    return m?[0];
  }

  static String columna(int c) {
    var n = c + 1, s = '';
    while (n > 0) {
      final r = (n - 1) % 26;
      s = String.fromCharCode(65 + r) + s;
      n = (n - 1) ~/ 26;
    }
    return s;
  }

  static int _numCol(String letras) {
    var n = 0;
    for (final u in letras.codeUnits) {
      n = n * 26 + (u - 64);
    }
    return n - 1;
  }

  static String? _attr(String etiqueta, String nombre) => RegExp('\\b${RegExp.escape(nombre)}="([^"]*)"').firstMatch(etiqueta)?[1];

  static String _escapar(String s) => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');
  static String _desescapar(String s) => s.replaceAll('&quot;', '"').replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&amp;', '&');

  static String _nuevaCelda(String ref, String? estilo, Object? v) {
    final s = estilo == null ? '' : ' s="$estilo"';
    return switch (v) {
      null => '<c r="$ref"$s/>',
      FormulaXlsx(:final formula) => '<c r="$ref"$s><f>${_escapar(formula)}</f></c>',
      num n => '<c r="$ref"$s><v>${n is int || n == n.roundToDouble() ? n.toInt() : n}</v></c>',
      _ => '<c r="$ref"$s t="inlineStr"><is><t xml:space="preserve">${_escapar('$v')}</t></is></c>',
    };
  }

  static final _reFila = RegExp(r'<row\b[^>]*?(?:/>|>.*?</row>)', dotAll: true);
  static final _reCelda = RegExp(r'<c r="([A-Z]+)(\d+)"[^>]*?(?:/>|>.*?</c>)', dotAll: true);

  String _aplicar(String xml, Map<int, Map<int, Object?>> cambios) {
    final datosIni = xml.indexOf('<sheetData');
    if (datosIni < 0) throw const FormatException('Hoja sin datos.');
    final abre = xml.indexOf('>', datosIni);
    final cerradaSola = xml[abre - 1] == '/';
    final fin = cerradaSola ? abre + 1 : xml.indexOf('</sheetData>', abre);
    final interior = cerradaSola ? '' : xml.substring(abre + 1, fin);
    // Filas existentes por número.
    final filas = <int, String>{};
    for (final m in _reFila.allMatches(interior)) {
      final r = int.tryParse(_attr(m[0]!.substring(0, m[0]!.indexOf('>') + 1), 'r') ?? '');
      if (r != null) filas[r] = m[0]!;
    }
    for (final MapEntry(key: f, value: cols) in cambios.entries) {
      final r = f + 1;
      final fila = filas[r] ?? '<row r="$r"></row>';
      final ini = fila.indexOf('>') + 1;
      var etiqueta = fila.substring(0, ini);
      if (etiqueta.endsWith('/>')) etiqueta = '${etiqueta.substring(0, etiqueta.length - 2)}>';
      final cuerpo = fila.endsWith('/>') ? '' : fila.substring(ini, fila.length - '</row>'.length);
      final celdas = <int, String>{for (final m in _reCelda.allMatches(cuerpo)) _numCol(m[1]!): m[0]!};
      for (final MapEntry(key: c, value: v) in cols.entries) {
        final ref = '${columna(c)}$r';
        final previa = celdas[c];
        final estilo = previa == null ? null : _attr(previa.substring(0, previa.indexOf('>') + 1), 's');
        celdas[c] = _nuevaCelda(ref, estilo, v);
      }
      final orden = celdas.keys.toList()..sort();
      // Sin «spans»: Excel los recalcula y así no quedan cortos.
      etiqueta = etiqueta.replaceAll(RegExp(r'\sspans="[^"]*"'), '');
      filas[r] = '$etiqueta${orden.map((k) => celdas[k]).join()}</row>';
    }
    final orden = filas.keys.toList()..sort();
    final nuevo = orden.map((k) => filas[k]).join();
    final apertura = cerradaSola ? '${xml.substring(datosIni, abre - 1)}>' : xml.substring(datosIni, abre + 1);
    return '${xml.substring(0, datosIni)}$apertura$nuevo</sheetData>${xml.substring(cerradaSola ? abre + 1 : fin + '</sheetData>'.length)}';
  }

  /// Arma el .xlsx. Excel recalcula todo al abrirlo.
  Uint8List guardar() {
    final salida = Archive();
    final cambiadas = <String, String>{for (final MapEntry(key: hoja, value: cambios) in _cambios.entries) _rutas[hoja]!: _aplicar(_xml(hoja), cambios)};
    for (final f in _zip.files) {
      if (!f.isFile || f.name == 'xl/calcChain.xml') continue;
      List<int> datos = f.content as List<int>;
      if (cambiadas.containsKey(f.name)) {
        datos = utf8.encode(cambiadas[f.name]!);
      } else if (f.name == 'xl/workbook.xml') {
        var t = utf8.decode(datos);
        if (t.contains('<calcPr')) {
          t = t.replaceFirstMapped(RegExp(r'<calcPr\b([^>]*?)(/?)>'), (m) {
            final a = m[1]!.replaceAll(RegExp(r'\sfullCalcOnLoad="[^"]*"'), '');
            return '<calcPr$a fullCalcOnLoad="1"${m[2]}>';
          });
        } else {
          t = t.replaceFirst('</workbook>', '<calcPr fullCalcOnLoad="1"/></workbook>');
        }
        datos = utf8.encode(t);
      } else if (f.name == '[Content_Types].xml' || f.name == 'xl/_rels/workbook.xml.rels') {
        // Sin calcChain (las fórmulas que pisamos lo dejarían inválido).
        datos = utf8.encode(utf8.decode(datos).replaceAll(RegExp(r'<(?:Override|Relationship)\b[^>]*calcChain[^>]*/>'), ''));
      }
      salida.addFile(ArchiveFile(f.name, datos.length, datos));
    }
    return Uint8List.fromList(ZipEncoder().encode(salida));
  }
}

class FormulaXlsx {
  const FormulaXlsx(this.formula);
  final String formula;
}
