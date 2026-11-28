/// Motor del marcador (parte 5, Victor 2026-11-28; solo roller derby).
///
/// Registro de eventos: cada acción se guarda una sola vez (con su `uid`) y el
/// estado se reconstruye recorriendo el registro en orden. Deshacer es un
/// evento `anular` que apunta al `uid` de otro. Los relojes no se guardan: se
/// calculan con la hora de cada evento y la hora actual (corregida con la del
/// servidor), así todas las pantallas muestran lo mismo.
///
/// Una falta es un solo hecho: la caja se vincula a la falta sin cumplir de esa
/// persona o deja una «pendiente» que Faltas completa (bug del CRG que
/// duplicaba faltas).
library;

class EventoMarcador {
  EventoMarcador({required this.uid, required this.tipo, this.datos = const {}, required this.t, this.id, this.autor});
  factory EventoMarcador.desde(Map m) => EventoMarcador(
    id: (m['id'] as num?)?.toInt(),
    uid: '${m['uid']}',
    tipo: '${m['tipo']}',
    datos: (m['datos'] as Map?)?.cast<String, dynamic>() ?? const {},
    t: DateTime.parse('${m['t']}').toUtc(),
    autor: m['autor']?.toString(),
  );
  final int? id;
  final String uid, tipo;
  final Map<String, dynamic> datos;
  final DateTime t;
  final String? autor;
  Map<String, Object?> json() => {'uid': uid, 'tipo': tipo, 'datos': datos, 't': t.toUtc().toIso8601String()};
}

class ConfigMarcador {
  const ConfigMarcador({
    this.periodos = 2,
    this.periodo = const Duration(minutes: 30),
    this.jam = const Duration(minutes: 2),
    this.lineup = const Duration(seconds: 30),
    this.tiempoMuerto = const Duration(minutes: 1),
    this.intermedio = const Duration(minutes: 15),
    this.tiemposPorEquipo = 3,
    this.revisionesPorPeriodo = 1,
    this.penalizacion = const Duration(seconds: 30),
    this.faltasCese = 7,
  });
  factory ConfigMarcador.desde(Map? m) {
    Duration s(String k, Duration d) => m?[k] is num ? Duration(seconds: (m![k] as num).toInt()) : d;
    return ConfigMarcador(
      periodos: (m?['periodos'] as num?)?.toInt() ?? 2,
      periodo: s('periodo', const Duration(minutes: 30)),
      jam: s('jam', const Duration(minutes: 2)),
      lineup: s('lineup', const Duration(seconds: 30)),
      tiempoMuerto: s('tiempoMuerto', const Duration(minutes: 1)),
      intermedio: s('intermedio', const Duration(minutes: 15)),
      tiemposPorEquipo: (m?['tiemposPorEquipo'] as num?)?.toInt() ?? 3,
      revisionesPorPeriodo: (m?['revisionesPorPeriodo'] as num?)?.toInt() ?? 1,
    );
  }
  final int periodos, tiemposPorEquipo, revisionesPorPeriodo, faltasCese;
  final Duration periodo, jam, lineup, tiempoMuerto, intermedio, penalizacion;
}

/// Fase del partido.
enum Fase { antes, jam, lineup, tiempoMuerto, intermedio, fin }

class Falta {
  Falta(this.uid, this.equipo, this.numero, this.codigo, this.periodo, this.jam);
  final String uid;
  final int equipo, periodo, jam;
  final String numero;
  String codigo; // '?' si la caja la sentó antes de que Faltas la anotara
  bool cumplida = false;
}

class EnCaja {
  EnCaja(this.uid, this.equipo, this.numero, this.desde, this.faltas);
  final String uid;
  final int equipo;
  final String numero;
  final DateTime desde;
  final List<Falta> faltas;
  Duration cumplido = Duration.zero; // tiempo de jam ya cumplido
  DateTime? corriendoDesde;
}

class Lineup {
  Lineup({this.jammer, this.pivot, List<String>? blockers, this.sinPivot = false}) : blockers = blockers ?? [];
  factory Lineup.desde(Map d) => Lineup(
    jammer: d['jammer']?.toString(),
    pivot: d['pivot']?.toString(),
    blockers: [for (final b in (d['blockers'] as List? ?? const [])) '$b'],
    sinPivot: d['sinPivot'] == true,
  );
  String? jammer, pivot;
  List<String> blockers;
  bool sinPivot;
  List<String> get todos => [?jammer, ?pivot, ...blockers];
}

class JamDatos {
  JamDatos(this.periodo, this.numero);
  final int periodo, numero;
  final puntos = [0, 0];
  int? lead;
  final perdio = [false, false];
  int? llamo;
  String motivoFin = '';
  final lineups = <Lineup?>[null, null];

  /// Puntos de cada pasada después de la inicial (Scorekeeper).
  final pasadas = <List<int>>[[], []];
  final estrella = [false, false]; // pase de estrella
  bool get lesion => motivoFin == 'lesion';
  DateTime? inicio, fin;

  /// Lo que pasó al terminar el jam (para el statsbook): TO, OR u OFF con su equipo.
  final despues = <(String, int?)>[];

  /// Números que entraron a la caja durante este jam (o que lo empezaron sentados).
  final aCaja = <Set<String>>[{}, {}];
  final empezaronEnCaja = <Set<String>>[{}, {}];
}

class EstadoMarcador {
  EstadoMarcador(this.config);
  final ConfigMarcador config;
  Fase fase = Fase.antes;
  int periodo = 0, jam = 0;
  final puntos = [0, 0];
  final tiempos = [0, 0]; // tiempos muertos usados
  final revisiones = <int, List<int>>{}; // periodo → [eq0, eq1]
  final jams = <JamDatos>[];
  final faltas = <Falta>[];
  final caja = <EnCaja>[];

  /// Line-up cargado durante el line-up, para el jam que viene.
  final proximo = <Lineup?>[null, null];

  // Relojes: valor base y desde cuándo corre (null = detenido).
  Duration periodoBase = Duration.zero;
  DateTime? periodoDesde;
  DateTime? jamDesde, lineupDesde, tiempoDesde, intermedioDesde;
  String tiempoTipo = ''; // equipo | revision | oficial
  int? tiempoEquipo;

  JamDatos? get jamActual => jams.isEmpty ? null : jams.last;

  Duration periodoRestante(DateTime ahora) {
    final corrido = periodoDesde == null ? Duration.zero : ahora.difference(periodoDesde!);
    final r = periodoBase - corrido;
    return r.isNegative ? Duration.zero : r;
  }

  Duration jamRestante(DateTime ahora) => _resta(config.jam, jamDesde, ahora);
  Duration lineupTranscurrido(DateTime ahora) => lineupDesde == null ? Duration.zero : ahora.difference(lineupDesde!);
  Duration tiempoTranscurrido(DateTime ahora) => tiempoDesde == null ? Duration.zero : ahora.difference(tiempoDesde!);
  Duration tiempoRestante(DateTime ahora) => _resta(config.tiempoMuerto, tiempoDesde, ahora);
  Duration intermedioRestante(DateTime ahora) => _resta(config.intermedio, intermedioDesde, ahora);

  static Duration _resta(Duration total, DateTime? desde, DateTime ahora) {
    if (desde == null) return total;
    final r = total - ahora.difference(desde);
    return r.isNegative ? Duration.zero : r;
  }

  int tiemposQuedan(int eq) => config.tiemposPorEquipo - tiempos[eq];
  int revisionesQuedan(int eq) => config.revisionesPorPeriodo - (revisiones[periodo]?[eq] ?? 0);
  List<Falta> faltasDe(int eq, String numero) => [
    for (final f in faltas)
      if (f.equipo == eq && f.numero == numero) f,
  ];
  bool fuera(int eq, String numero) => faltasDe(eq, numero).where((f) => f.codigo != '?').length >= config.faltasCese;

  /// Tiempo que le falta a alguien en la caja (30 s por falta, solo con jam en curso).
  Duration cajaRestante(EnCaja c, DateTime ahora) {
    var hecho = c.cumplido;
    if (c.corriendoDesde != null) hecho += ahora.difference(c.corriendoDesde!);
    final r = config.penalizacion * (c.faltas.isEmpty ? 1 : c.faltas.length) - hecho;
    return r.isNegative ? Duration.zero : r;
  }
}

/// Reconstruye el estado desde el registro.
EstadoMarcador reconstruir(List<EventoMarcador> eventos, ConfigMarcador config) {
  final anulados = {
    for (final e in eventos)
      if (e.tipo == 'anular') '${e.datos['uid']}',
  };
  final s = EstadoMarcador(config);
  final orden = [...eventos]..sort((a, b) => a.t.compareTo(b.t) != 0 ? a.t.compareTo(b.t) : (a.id ?? 1 << 60).compareTo(b.id ?? 1 << 60));

  void pausarCaja(DateTime t) {
    for (final c in s.caja) {
      if (c.corriendoDesde != null) {
        c.cumplido += t.difference(c.corriendoDesde!);
        c.corriendoDesde = null;
      }
    }
  }

  void correrCaja(DateTime t) {
    for (final c in s.caja) {
      c.corriendoDesde ??= t;
    }
  }

  void detenerPeriodo(DateTime t) {
    if (s.periodoDesde != null) {
      s.periodoBase = s.periodoRestante(t);
      s.periodoDesde = null;
    }
  }

  void terminarJam(DateTime t, String motivo) {
    s.jamActual?.motivoFin = motivo;
    s.jamActual?.fin = t;
    s.jamDesde = null;
    pausarCaja(t);
    // Periodo en cero al terminar el jam: termina el periodo.
    if (s.periodoRestante(t) == Duration.zero) {
      detenerPeriodo(t);
      s.fase = s.periodo >= config.periodos ? Fase.fin : Fase.intermedio;
      s.intermedioDesde = s.fase == Fase.intermedio ? t : null;
    } else {
      s.fase = Fase.lineup;
      s.lineupDesde = t;
    }
  }

  for (final e in orden) {
    if (anulados.contains(e.uid) || e.tipo == 'anular') continue;
    final t = e.t;
    final d = e.datos;
    final eq = (d['equipo'] as num?)?.toInt() ?? 0;
    // El reloj de jam llega a cero sin evento: se cierra al primer evento posterior.
    if (s.fase == Fase.jam && s.jamDesde != null && t.difference(s.jamDesde!) >= config.jam && e.tipo != 'jam_fin') {
      terminarJam(s.jamDesde!.add(config.jam), 'tiempo');
    }
    switch (e.tipo) {
      case 'jam_inicio':
        if (s.fase == Fase.jam || s.fase == Fase.fin) break;
        if (s.fase == Fase.antes || s.fase == Fase.intermedio) {
          s.periodo += 1;
          s.jam = 0;
          s.periodoBase = config.periodo;
          s.intermedioDesde = null;
        }
        detenerPeriodo(t);
        s.periodoDesde = t;
        s.jam += 1;
        final nuevo = JamDatos(s.periodo, s.jam);
        for (final i in [0, 1]) {
          nuevo.lineups[i] = s.proximo[i];
          s.proximo[i] = null;
        }
        nuevo.inicio = t;
        for (final c in s.caja) {
          nuevo.empezaronEnCaja[c.equipo].add(c.numero);
        }
        s.jams.add(nuevo);
        s.jamDesde = t;
        s.lineupDesde = null;
        s.tiempoDesde = null;
        s.fase = Fase.jam;
        correrCaja(t);
      case 'jam_fin':
        if (s.fase != Fase.jam) break;
        terminarJam(t, '${d['motivo'] ?? 'llamado'}');
      case 'tiempo_muerto':
        if (s.fase == Fase.fin) break;
        if (s.fase == Fase.jam) terminarJam(t, 'oficiales');
        detenerPeriodo(t);
        s.tiempoTipo = '${d['tipo'] ?? 'oficial'}';
        s.tiempoEquipo = s.tiempoTipo == 'oficial' ? null : eq;
        if (s.tiempoTipo == 'equipo') s.tiempos[eq] += 1;
        if (s.tiempoTipo == 'revision') (s.revisiones[s.periodo] ??= [0, 0])[eq] += 1;
        s.jamActual?.despues.add((
          switch (s.tiempoTipo) {
            'equipo' => 'TO',
            'revision' => 'OR',
            _ => 'OFF',
          },
          s.tiempoEquipo,
        ));
        s.tiempoDesde = t;
        s.lineupDesde = null;
        if (s.fase != Fase.intermedio && s.fase != Fase.fin) s.fase = Fase.tiempoMuerto;
      case 'revision_retenida':
        // Revisión oficial que se gana: el equipo la conserva.
        final r = s.revisiones[s.periodo];
        if (r != null && r[eq] > 0) r[eq] -= 1;
      case 'tiempo_fin':
        if (s.fase != Fase.tiempoMuerto) break;
        s.tiempoDesde = null;
        s.fase = Fase.lineup;
        s.lineupDesde = t;
        // El reloj de periodo vuelve a correr en el line-up.
        if (s.periodo > 0 && s.periodoBase > Duration.zero) s.periodoDesde = t;
      case 'periodo_fin':
        if (s.fase == Fase.jam) terminarJam(t, 'oficiales');
        detenerPeriodo(t);
        s.periodoBase = Duration.zero;
        s.fase = s.periodo >= config.periodos ? Fase.fin : Fase.intermedio;
        s.intermedioDesde = s.fase == Fase.intermedio ? t : null;
      case 'partido_fin':
        if (s.fase == Fase.jam) terminarJam(t, 'oficiales');
        detenerPeriodo(t);
        s.fase = Fase.fin;
      case 'ajuste_periodo':
        s.periodoBase = Duration(milliseconds: (d['ms'] as num?)?.toInt() ?? 0);
        if (s.periodoDesde != null) s.periodoDesde = t;
      case 'puntos':
        final j = _jamDe(s, d);
        if (j == null) break;
        final delta = (d['delta'] as num?)?.toInt() ?? 0;
        if (j.puntos[eq] + delta < 0) break;
        j.puntos[eq] += delta;
        s.puntos[eq] += delta;
      case 'pasada':
        final j = _jamDe(s, d);
        if (j == null) break;
        final pts = ((d['puntos'] as num?)?.toInt() ?? 0).clamp(0, 9);
        j.pasadas[eq].add(pts);
        j.puntos[eq] += pts;
        s.puntos[eq] += pts;
      case 'lineup':
        final l = Lineup.desde(d);
        // Durante el jam se corrige el jam en curso; si no, es para el que viene.
        if (s.fase == Fase.jam || d['jam'] != null) {
          final j = _jamDe(s, d);
          if (j != null) j.lineups[eq] = l;
        } else {
          s.proximo[eq] = l;
        }
      case 'pase_estrella':
        _jamDe(s, d)?.estrella[eq] = d['quitar'] != true;
      case 'lead':
        final j = _jamDe(s, d);
        if (j != null && (j.lead == null || d['quitar'] == true)) j.lead = d['quitar'] == true ? null : eq;
      case 'perdio_lead':
        _jamDe(s, d)?.perdio[eq] = d['quitar'] != true;
      case 'llamo':
        _jamDe(s, d)?.llamo = eq;
      case 'falta':
        final numero = '${d['numero']}';
        // Completa la falta «?» que dejó la caja, si hay.
        final pendiente = s.faltas.where((f) => f.equipo == eq && f.numero == numero && f.codigo == '?').firstOrNull;
        if (pendiente != null) {
          pendiente.codigo = '${d['codigo']}';
        } else {
          s.faltas.add(Falta(e.uid, eq, numero, '${d['codigo']}', s.periodo, s.jam));
        }
      case 'caja_entra':
        final numero = '${d['numero']}';
        if (s.caja.any((c) => c.equipo == eq && c.numero == numero)) break;
        var sin = [
          for (final f in s.faltas)
            if (f.equipo == eq && f.numero == numero && !f.cumplida) f,
        ];
        if (sin.isEmpty) {
          final f = Falta('${e.uid}:f', eq, numero, '?', s.periodo, s.jam);
          s.faltas.add(f);
          sin = [f];
        }
        final c = EnCaja(e.uid, eq, numero, t, sin.take(2).toList());
        if (s.fase == Fase.jam) c.corriendoDesde = t;
        s.caja.add(c);
        if (s.fase == Fase.jam) s.jamActual?.aCaja[eq].add(numero);
      case 'caja_sale':
        final numero = '${d['numero']}';
        final c = s.caja.where((c) => c.equipo == eq && c.numero == numero).firstOrNull;
        if (c == null) break;
        for (final f in c.faltas) {
          f.cumplida = true;
        }
        s.caja.remove(c);
    }
  }
  return s;
}

JamDatos? _jamDe(EstadoMarcador s, Map d) {
  final p = (d['periodo'] as num?)?.toInt(), n = (d['jam'] as num?)?.toInt();
  if (p == null || n == null) return s.jamActual;
  return s.jams.where((j) => j.periodo == p && j.numero == n).firstOrNull;
}

String reloj(Duration d, {bool decimas = false}) {
  final ms = d.inMilliseconds;
  final total = (ms / 1000).ceil();
  final m = total ~/ 60, s = total % 60;
  if (decimas && ms < 10000) return (ms / 1000).toStringAsFixed(1);
  return '$m:${s.toString().padLeft(2, '0')}';
}
