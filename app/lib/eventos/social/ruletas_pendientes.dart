import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../eventos_repo.dart';
import '../modelos.dart';
import '../tipos_evento.dart';
import 'social_repo.dart';
import 'social_vista.dart' show guardarEstadoSocial, PendientesFiesta;

/// Fiestas con la ruleta del amigo secreto lista para girar (Victor,
/// 2026-12-05). Prende el punto de Novedades y el de la fiesta, y no se
/// apagan hasta que la persona gira su ruleta.
abstract final class RuletasPendientes {
  /// Ids de los eventos con la ruleta por girar.
  static final ids = ValueNotifier<Set<String>>(<String>{});

  /// Fiestas con preguntas de tu amigo secreto sin responder (Victor, 2026-12-06).
  static final preguntas = ValueNotifier<Set<String>>(<String>{});

  /// Fiestas con respuestas de tu amigo secreto que todavía no viste (Victor, 2026-12-06).
  static final respuestas = ValueNotifier<Set<String>>(<String>{});

  /// Fiestas con algo que te falta completar (lista de deseos, qué llevas,
  /// participar o sortear) (Victor, 2026-12-06).
  static final faltas = ValueNotifier<Set<String>>(<String>{});

  static void marcarFaltas(String id, EstadoSocial e) {
    final s = {...faltas.value};
    PendientesFiesta.pendientes(e).isNotEmpty ? s.add(id) : s.remove(id);
    if (!setEquals(s, faltas.value)) faltas.value = s;
  }

  /// Esa fiesta tiene algo para hacer (punto en su tarjeta).
  static bool tieneAlgo(String id) => ids.value.contains(id) || preguntas.value.contains(id) || respuestas.value.contains(id) || faltas.value.contains(id);

  /// Hay algo para hacer: el punto de Novedades.
  static bool get hayAlgo => ids.value.isNotEmpty || preguntas.value.isNotEmpty || respuestas.value.isNotEmpty || faltas.value.isNotEmpty;

  static const _vistas = 'respuestas_amigo_vistas';

  static List<String> _respondidas(EstadoSocial e) => [
    for (final x in e.preguntasHechas)
      if ('${x['respuesta'] ?? ''}'.isNotEmpty) '${x['id']}',
  ];

  /// Prende el punto si hay respuestas que no viste.
  static Future<void> marcarRespuestas(String id, EstadoSocial e) async {
    try {
      final pr = await SharedPreferences.getInstance();
      final vistas = (pr.getStringList(_vistas) ?? const <String>[]).toSet();
      final hay = _respondidas(e).any((x) => !vistas.contains(x));
      final s = {...respuestas.value};
      hay ? s.add(id) : s.remove(id);
      if (!setEquals(s, respuestas.value)) respuestas.value = s;
    } catch (_) {}
  }

  /// Ya las vio (abrió la ficha de su amigo): se apaga el punto.
  static Future<void> verRespuestas(String id, EstadoSocial? e) async {
    if (e == null) return;
    try {
      final pr = await SharedPreferences.getInstance();
      final vistas = {...(pr.getStringList(_vistas) ?? const <String>[]), ..._respondidas(e)};
      await pr.setStringList(_vistas, vistas.toList());
      final s = {...respuestas.value}..remove(id);
      respuestas.value = s;
    } catch (_) {}
  }

  static void marcarPreguntas(String id, bool hay) {
    final s = {...preguntas.value};
    hay ? s.add(id) : s.remove(id);
    if (!setEquals(s, preguntas.value)) preguntas.value = s;
  }

  /// Prende el punto si hay preguntas sin responder: las mías o las de mis
  /// invitadxs (Victor, 2026-12-16).
  static void marcarPreguntasDe(String id, EstadoSocial e) => marcarPreguntas(id, PendientesFiesta.hayPreguntas(e));

  static final _revisados = <String>{};

  static String _clave(String id) => 'ruleta_pendiente_$id';

  static void marcar(String id, bool pendiente) {
    final s = {...ids.value};
    pendiente ? s.add(id) : s.remove(id);
    if (!setEquals(s, ids.value)) ids.value = s;
    SharedPreferences.getInstance().then((pr) => pr.setBool(_clave(id), pendiente), onError: (_) {});
  }

  static bool esSocialSorteado(Evento e) => e.tipo == kTipoSocial && e.socialSorteado && !e.cancelado && !e.finalizado;

  /// Toda fiesta que todavía no pasó (para lo que falta completar).
  static bool esSocialActivo(Evento e) => e.tipo == kTipoSocial && !e.cancelado && !e.finalizado;

  /// Primero lo que recuerda el teléfono (al instante) y después el servidor.
  static Future<void> revisar(EventosRepo repo) async {
    final eventos = repo.eventos.where(esSocialActivo).where((e) => !_revisados.contains(e.id)).toList();
    if (eventos.isEmpty) return;
    _revisados.addAll(eventos.map((e) => e.id));
    try {
      final pr = await SharedPreferences.getInstance();
      final s = {...ids.value};
      for (final e in eventos.where(esSocialSorteado)) {
        if (pr.getBool(_clave(e.id)) ?? true) s.add(e.id);
      }
      ids.value = s;
    } catch (_) {}
    for (final e in eventos) {
      try {
        final est = await SocialRepo.miembro(repo.sesion.api, idEvento: e.id, adminToken: repo.sesion.adminToken).cargar();
        guardarEstadoSocial(e.id, est);
        marcar(e.id, est.modulo('amigoSecreto') && est.estadoAmigo == 'por_revelar');
        marcarPreguntasDe(e.id, est);
        await marcarRespuestas(e.id, est);
        marcarFaltas(e.id, est);
      } catch (_) {}
    }
  }
}
