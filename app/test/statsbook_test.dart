import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:coach/marcador/motor.dart';
import 'package:coach/marcador/statsbook.dart';
import 'package:coach/marcador/xlsx.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List plantilla() {
  final a = Archive();
  void add(String n, String t) {
    final b = utf8.encode(t);
    a.addFile(ArchiveFile(n, b.length, b));
  }

  const hojas = ['IGRF', 'Score', 'Penalties', 'Lineups', 'Game Clock'];
  add('[Content_Types].xml', '<Types><Override PartName="/xl/calcChain.xml" ContentType="x"/></Types>');
  add(
    'xl/workbook.xml',
    '<workbook><sheets>${[for (var i = 0; i < hojas.length; i++) '<sheet name="${hojas[i]}" sheetId="${i + 1}" r:id="rId${i + 1}"/>'].join()}</sheets><calcPr calcId="1"/></workbook>',
  );
  add(
    'xl/_rels/workbook.xml.rels',
    '<Relationships>${[for (var i = 0; i < hojas.length; i++) '<Relationship Id="rId${i + 1}" Target="worksheets/sheet${i + 1}.xml"/>'].join()}<Relationship Id="rId9" Target="calcChain.xml"/></Relationships>',
  );
  add('xl/calcChain.xml', '<calcChain/>');
  for (var i = 0; i < hojas.length; i++) {
    final filas = hojas[i] == 'Score'
        ? '<row r="4" spans="1:3"><c r="A4" s="7"/></row><row r="42"><c r="A42"><f>SUM(1)</f></c></row><row r="84"><c r="A84"><f>SUM(1)</f></c></row>'
        : '';
    add('xl/worksheets/sheet${i + 1}.xml', '<worksheet><sheetData>$filas</sheetData></worksheet>');
  }
  return Uint8List.fromList(ZipEncoder().encode(a));
}

void main() {
  test('columnas', () {
    expect(LibroXlsx.columna(0), 'A');
    expect(LibroXlsx.columna(25), 'Z');
    expect(LibroXlsx.columna(26), 'AA');
    expect(LibroXlsx.columna(53), 'BB');
  });

  test('llena IGRF, faltas, score y line-ups', () {
    final b = plantilla();
    expect(Statsbook.revisar(b), isNull);
    final t0 = DateTime.utc(2026, 11, 28, 20);
    var n = 0;
    EventoMarcador ev(int s, String tipo, [Map<String, dynamic> d = const {}]) => EventoMarcador(
      uid: 'u${n++}',
      tipo: tipo,
      datos: d,
      t: t0.add(Duration(seconds: s)),
    );
    final e = reconstruir([
      ev(0, 'lineup', {
        'equipo': 0,
        'jammer': '12',
        'pivot': '7',
        'blockers': ['3', '45', '9'],
      }),
      ev(10, 'jam_inicio'),
      ev(20, 'lead', {'equipo': 0}),
      ev(30, 'pasada', {'equipo': 0, 'puntos': 4}),
      ev(35, 'falta', {'equipo': 1, 'numero': '88', 'codigo': 'B'}),
      ev(60, 'llamo', {'equipo': 0}),
      ev(60, 'jam_fin'),
    ], const ConfigMarcador());
    final equipos = [
      {
        'nombre': 'Quindes',
        'color': 'Negro',
        'roster': [
          {'numero': '12', 'nombre': 'Ana'},
          {'numero': '7', 'nombre': 'Beto'},
        ],
      },
      {
        'nombre': 'Visita',
        'color': 'Blanco',
        'roster': [
          {'numero': '88', 'nombre': 'Caro'},
        ],
      },
    ];
    final out = Statsbook.llenar(b, e, equipos, torneo: 'Copa');
    final z = ZipDecoder().decodeBytes(out);
    expect(z.findFile('xl/calcChain.xml'), isNull);
    String hoja(int i) => utf8.decode(z.findFile('xl/worksheets/sheet$i.xml')!.content as List<int>);
    expect(hoja(1), contains('<c r="B11" t="inlineStr"><is><t xml:space="preserve">Quindes</t>'));
    expect(hoja(1), contains('<c r="B14" t="inlineStr"><is><t xml:space="preserve">12</t>'));
    expect(hoja(1), contains('<c r="I14" t="inlineStr"><is><t xml:space="preserve">88</t>'));
    expect(hoja(3), contains('<c r="Q4" t="inlineStr"><is><t xml:space="preserve">B</t>')); // col 1+15
    final score = hoja(2);
    expect(score, contains('<c r="A4" s="7"><v>1</v></c>')); // conserva el estilo
    expect(score, contains('<c r="D4" t="inlineStr"><is><t xml:space="preserve">X</t>')); // lead
    expect(score, contains('<c r="H4"><v>4</v></c>')); // pasada 2
    expect(score, isNot(contains('spans=')));
    expect(hoja(4), contains('<c r="G4" t="inlineStr"><is><t xml:space="preserve">7</t>')); // pivot
    expect(hoja(5), contains('<c r="B11"><v>50</v></c>')); // 50 s de jam
    expect(utf8.decode(z.findFile('xl/workbook.xml')!.content as List<int>), contains('fullCalcOnLoad="1"'));
  });
}
