import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import 'espacio_barra.dart';

import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Paleta de Pivot (equivalente a colors.css de la web): TODOS los colores de
/// la app salen de acá, con una versión clara y una oscura. Ningún widget
/// define colores sueltos: usa `context.pivot.<color>` o el `colorScheme`.
@immutable
class PivotPaleta extends ThemeExtension<PivotPaleta> {
  const PivotPaleta({
    required this.marca,
    required this.marcaTexto,
    required this.fondo,
    required this.tarjeta,
    required this.tarjetaBorde,
    required this.suave,
    required this.sobreSuave,
    required this.navegacion,
    required this.texto,
    required this.textoSecundario,
    required this.borde,
    required this.bordeSuave,
    required this.esqueleto,
    required this.esqueletoBrillo,
    required this.lineaTimeline,
    required this.apagado,
    required this.apagadoFondo,
    required this.apagadoPunto,
    required this.apagadoEtiqueta,
    required this.sobreMarca,
    required this.velo,
    required this.veloTour,
    required this.fondoVideo,
    required this.textoSobreVideo,
    required this.avatares,
  });

  final Color marca; // fondos y elementos de marca (#E8000D)
  final Color marcaTexto; // texto rojo con contraste suficiente sobre el fondo
  final Color fondo;
  final Color tarjeta;
  final Color tarjetaBorde;
  final Color suave; // contenedor rosado (seleccionado, etiquetas)
  final Color sobreSuave;
  final Color navegacion;
  final Color texto;
  final Color textoSecundario;
  final Color borde;
  final Color bordeSuave;

  /// Bloques de los esqueletos de carga y su brillo.
  final Color esqueleto;
  final Color esqueletoBrillo;
  final Color lineaTimeline;
  final Color apagado; // texto de eventos cancelados
  final Color apagadoFondo;
  final Color apagadoPunto;
  final Color apagadoEtiqueta;
  final Color sobreMarca; // texto/íconos sobre el rojo de marca
  final Color velo; // sombras/velos
  final Color veloTour; // fondo oscuro del tour guiado
  final Color fondoVideo; // reproductor de video (negro en ambos temas)
  final Color textoSobreVideo;
  final List<Color> avatares;

  static const _avatares = [Color(0xFFE8000D), Color(0xFF775652), Color(0xFF3B6470), Color(0xFF6B5778), Color(0xFF5D6230), Color(0xFF8A4F2A)];

  /// Ajustes y Mi perfil: íconos en cuadros con degradados de la escala de
  /// la marca (rojo, coral, vino y rosa; captura de Victor, 2026-11-08). En
  /// oscuro, los tonos vino pasan a rosa para que no se pierdan en el fondo.
  static const _rojo = [Color(0xFFFF3B3B), Color(0xFFC8000F)];
  static const _coral = [Color(0xFFFF8080), Color(0xFFFF1F1F)];
  static const _rojoVino = [Color(0xFFE8001C), Color(0xFF5A0F14)];
  static const _vino = [Color(0xFF7A1A20), Color(0xFF2E0A0C)];
  static const _rosa = [Color(0xFFFFE0E0), Color(0xFFFFB0B0)];
  static const _rosaFuerte = [Color(0xFFFFC2C2), Color(0xFFFF8585)];
  static const _sobreRosa = Color(0xFFC8000F);
  static const _sobreRosaFuerte = Color(0xFF3A0D10);
  static const _sobreVino = Color(0xFFFFD9D9);

  /// Degradado y color del ícono para una sección ('reservas', 'cuota',
  /// 'salud', 'identidad', 'privacidad', 'notificaciones', 'cuenta', o los de
  /// Mi perfil: 'foto', 'nombre', 'numero', 'pronombres', 'roles', 'ingreso',
  /// 'telefono', 'equipamiento').
  static (LinearGradient, Color) seccion(String clave, Brightness b) {
    final oscuro = b == Brightness.dark;
    final (List<Color> c, Color icono) = switch (clave) {
      'reservas' || 'nombre' || 'telefono' => (_rojo, sobreSeccion),
      'cuota' || 'pronombres' => (_rosa, _sobreRosa),
      'salud' || 'foto' => (_rojo, sobreSeccion),
      'identidad' || 'numero' || 'ingreso' => oscuro ? (_rosaFuerte, _sobreRosaFuerte) : (_vino, _sobreVino),
      'privacidad' || 'roles' => (_rojoVino, sobreSeccion),
      'notificaciones' || 'equipamiento' => (_coral, sobreSeccion),
      // Áreas de Tareas.
      'logistica' || 'recaudacion' => (_rojo, sobreSeccion),
      'organizacion' => oscuro ? (_rosaFuerte, _sobreRosaFuerte) : (_vino, _sobreVino),
      'redes' => (_coral, sobreSeccion),
      'entrenamientos' => (_rojoVino, sobreSeccion),
      'mantenimiento' => (_rosaFuerte, _sobreRosaFuerte),

      _ => oscuro ? (_rosa, _sobreRosa) : (_vino, _sobreVino),
    };
    return (LinearGradient(colors: c, begin: Alignment.topLeft, end: Alignment.bottomRight), icono);
  }

  /// Tarjetas grandes de color (ficha de emergencia, credencial, interruptor
  /// de notificaciones).
  static const degradadoSalud = LinearGradient(colors: [Color(0xFFFF2D2D), Color(0xFFB0000E)], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static const degradadoIdentidad = LinearGradient(colors: [Color(0xFF8A1A22), Color(0xFF2A0709)], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static const degradadoMarca = LinearGradient(colors: [Color(0xFFFF3B3B), Color(0xFF8A0F18)], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static const seccionSalud = Color(0xFFE5121B);

  /// Loader (`PivotCargando`): rojo y vino de la marca; en oscuro, rosa.
  static const cargandoRojo = Color(0xFFFF0000);
  static const cargandoVino = Color(0xFF260808);
  static const cargandoRosa = Color(0xFFFFD9D9);
  static const sobreSeccion = Color(0xFFFFFFFF);

  /// Offseason (Victor, 2026-11-22): cielo nocturno azulado con estrellas, en
  /// claro y en oscuro. Texto claro encima; borde azul cuando está en curso.
  static const degradadoNoche = LinearGradient(colors: [Color(0xFF22345C), Color(0xFF0B1328)], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static const sobreNoche = Color(0xFFEAF0FF);
  static const sobreNocheSecundario = Color(0xFFB8C5E6);
  static const nocheBorde = Color(0xFF6F8FD8);
  static const estrella = Color(0xFFFFF4CC);

  // Marcador oficial (parte 5, 2026-11-28): un color por equipo sobre el fondo noche.
  static const marcadorEquipos = [Color(0xFFFF6B6B), Color(0xFF8DB8FF)];
  static const marcadorAlerta = Color(0xFFFFB74D);

  /// Eventos especiales tan llamativos como el offseason (Victor,
  /// 2026-11-22): fondo con degradado propio de cada festividad, texto y texto
  /// secundario encima y el borde de cuando está en curso.
  static (LinearGradient, Color, Color, Color) festivo(String clave) {
    const blanco = Color(0xFFFFFFFF), blancoSec = Color(0xFFFFE3E0);
    LinearGradient g(int a, int b) => LinearGradient(colors: [Color(a), Color(b)], begin: Alignment.topLeft, end: Alignment.bottomRight);
    return switch (clave) {
      'navidad' => (g(0xFF0E5A3A, 0xFF8A0F16), blanco, const Color(0xFFDDF3E6), const Color(0xFFFFD54F)),
      'anio_nuevo' => (g(0xFF2A1458, 0xFF0C0A24), blanco, const Color(0xFFD9CFFF), const Color(0xFFFFD54F)),
      'halloween' => (g(0xFF3B1659, 0xFFB34A00), blanco, const Color(0xFFFFE0C2), const Color(0xFFFF9E40)),
      'pascua' => (g(0xFFFFB7CD, 0xFFAEDCFF), const Color(0xFF2B1B2E), const Color(0xFF4F3B52), const Color(0xFFFF6FA3)),
      _ => (g(0xFFE8000D, 0xFF7A0012), blanco, blancoSec, const Color(0xFFFFD54F)),
    };
  }

  /// La misma paleta con el texto de un fondo festivo encima.
  PivotPaleta sobreFestivo(Color t, Color sec) => PivotPaleta(
    marca: marca,
    marcaTexto: t,
    fondo: fondo,
    tarjeta: tarjeta,
    tarjetaBorde: tarjetaBorde,
    suave: t.withValues(alpha: 0.18),
    sobreSuave: t,
    navegacion: navegacion,
    texto: t,
    textoSecundario: sec,
    borde: borde,
    bordeSuave: bordeSuave,
    esqueleto: esqueleto,
    esqueletoBrillo: esqueletoBrillo,
    lineaTimeline: lineaTimeline,
    apagado: apagado,
    apagadoFondo: apagadoFondo,
    apagadoPunto: apagadoPunto,
    apagadoEtiqueta: apagadoEtiqueta,
    sobreMarca: sobreMarca,
    velo: velo,
    veloTour: veloTour,
    fondoVideo: fondoVideo,
    textoSobreVideo: textoSobreVideo,
    avatares: avatares,
  );

  /// Fondo de lo que ya pasó, "quedó en el recuerdo" (Victor, 2026-11-22).
  Color get recuerdoFondo => fondo.computeLuminance() > 0.5 ? const Color(0xFFEDEBEA) : const Color(0xFF141414);

  /// Confeti y luces sobre los fondos festivos fuertes.
  static const confetiFuerte = [Color(0xFFFFFFFF), Color(0xFFFFD54F), Color(0xFF80DEEA), Color(0xFFB9F6CA), Color(0xFFFFAB91), Color(0xFFE1BEE7)];

  /// Confeti de la tarjeta de cumpleaños (mismo en claro y oscuro).
  static const confeti = [Color(0xFFE8000D), Color(0xFFFFB300), Color(0xFF43A047), Color(0xFF1E88E5), Color(0xFF8E24AA), Color(0xFFFF7043)];

  static const claro = PivotPaleta(
    marca: Color(0xFFE8000D),
    marcaTexto: Color(0xFFB8000A),
    fondo: Color(0xFFFFFBFA),
    tarjeta: Color(0xFFFFF1EF),
    tarjetaBorde: Color(0xFFEAD5D1),
    suave: Color(0xFFFFDAD5),
    sobreSuave: Color(0xFF410002),
    navegacion: Color(0xFFFBE9E7),
    texto: Color(0xFF231918),
    textoSecundario: Color(0xFF534341),
    borde: Color(0xFF857371),
    bordeSuave: Color(0xFFD8C2BF),
    esqueleto: Color(0x1F8A2A22),
    esqueletoBrillo: Color(0x66FFFFFF),
    lineaTimeline: Color(0xFFEAD5D1),
    apagado: Color(0xFF6E5A58),
    apagadoFondo: Color(0xFFF5EDEC),
    apagadoPunto: Color(0xFFB5A5A2),
    apagadoEtiqueta: Color(0xFFE9DEDC),
    sobreMarca: Color(0xFFFFFFFF),
    velo: Color(0x2E231918),
    veloTour: Color(0xB3000000),
    fondoVideo: Color(0xFF000000),
    textoSobreVideo: Color(0xFFFFFFFF),
    avatares: _avatares,
  );

  /// Oscuro: mismo criterio que el modo oscuro de la web (fondo casi negro,
  /// tarjetas grafito, rojo de marca para lo importante).
  static const oscuro = PivotPaleta(
    marca: Color(0xFFFF2020),
    marcaTexto: Color(0xFFFF7A6E),
    // Más luminoso (Victor, 2026-12-11: en oscuro tenía que subir mucho el
    // brillo del teléfono para ver tarjetas, navs y textos secundarios).
    fondo: Color(0xFF141111),
    // Translúcida para que el brillo del fondo se note detrás (estilo expresivo).
    tarjeta: Color(0xD6352220),
    tarjetaBorde: Color(0xFF3A3130),
    // Tono único de las tarjetas informativas (jerarquía, DISENO.md 0).
    suave: Color(0xFF47221E),
    sobreSuave: Color(0xFFFFE1DC),
    navegacion: Color(0xFF261A19),
    texto: Color(0xFFF7F1F0),
    textoSecundario: Color(0xFFD3C6C4),
    borde: Color(0xFF857A78),
    bordeSuave: Color(0xFF4A4140),
    esqueleto: Color(0x33FFE1DC),
    esqueletoBrillo: Color(0x66FFE9E6),
    lineaTimeline: Color(0xFF3A3534),
    apagado: Color(0xFF8E8381),
    apagadoFondo: Color(0xFF151313),
    apagadoPunto: Color(0xFF5E5654),
    apagadoEtiqueta: Color(0xFF2A2625),
    sobreMarca: Color(0xFFFFFFFF),
    velo: Color(0x66000000),
    veloTour: Color(0xC7000000),
    fondoVideo: Color(0xFF000000),
    textoSobreVideo: Color(0xFFFFFFFF),
    avatares: _avatares,
  );

  @override
  PivotPaleta copyWith() => this;

  @override
  PivotPaleta lerp(ThemeExtension<PivotPaleta>? other, double t) => t < 0.5 || other is! PivotPaleta ? this : other;
}

extension PivotContexto on BuildContext {
  PivotPaleta get pivot => Theme.of(this).extension<PivotPaleta>() ?? PivotPaleta.claro;
}

/// Números dentro de íconos (el día en el ícono de Eventos): Nunito Black,
/// redondeada y muy gruesa para que se lea a 11-12 px.
class PivotTexto {
  static TextStyle numeroIcono(Color color, {double tam = 12}) =>
      GoogleFonts.nunito(fontSize: tam, height: 1, fontWeight: FontWeight.w900, color: color, letterSpacing: -0.4);
}

/// Barras de vidrio (Victor, 2026-11-13): translúcidas con desenfoque, un
/// brillo arriba y un tinte rojo muy suave de la marca, como en iOS.
class PivotVidrio {
  static const desenfoque = 22.0;
  static bool _osc(PivotPaleta p) => identical(p, PivotPaleta.oscuro);

  /// Acabado glossy (Victor, 2026-12-09): reflejo vertical de blanco de alfa
  /// muy baja sobre el color base, de arriba hacia abajo, y una línea de luz
  /// de 1 px en el borde superior. No cambia el desenfoque ni el color base.
  static const brillo = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x1AFFFFFF), Color(0x00FFFFFF)]);

  /// Línea de luz de 1 px del borde superior del vidrio.
  static Color luz(PivotPaleta p) => _osc(p) ? const Color(0x1FFFFFFF) : const Color(0x40FFFFFF);

  /// Alto de la franja que desvanece el contenido contra la barra de abajo
  /// (Victor, 2026-12-09): el cuerpo pasa por detrás y no hay corte sólido.
  static const altoFranja = 26.0;

  /// Degradado de la franja: transparente arriba y el color de la barra abajo.
  static LinearGradient franja(PivotPaleta p) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    // Tres paradas: sin esto el color de la barra aparece de golpe y se ve
    // como un borde oscuro encima de la nav (Victor, 2026-12-09).
    colors: [plano(p).withValues(alpha: 0), plano(p).withValues(alpha: 0.55), plano(p)],
    stops: const [0, 0.55, 1],
  );

  /// Degradado de la barra: arriba más claro (brillo), abajo con el tinte de marca.
  static LinearGradient degradado(PivotPaleta p, {bool haciaArriba = false}) => LinearGradient(
    begin: haciaArriba ? Alignment.bottomCenter : Alignment.topCenter,
    end: haciaArriba ? Alignment.topCenter : Alignment.bottomCenter,
    colors: _osc(p)
        ? [const Color(0xB81C1C1C), const Color(0xA6161010), const Color(0x99200C0C)]
        : [const Color(0xD9FFFFFF), const Color(0xC7FFF4F2), const Color(0xB8FFE6E2)],
    stops: const [0, 0.55, 1],
  );

  /// Línea fina del borde (arriba en la barra de abajo, abajo en la de arriba).
  static Color borde(PivotPaleta p) => _osc(p) ? const Color(0x33FFFFFF) : const Color(0x26E8000D);

  /// Fondo de todas las barras (arriba y abajo): el mismo color de la página,
  /// muy translúcido, así en reposo la barra no se distingue del fondo (sin
  /// franja blanca ni rojiza) y lo que pasa por detrás se ve desenfocado
  /// (Victor, 2026-11-14: "sin color, solo transparencia y blur").
  // Vidrio cálido del estilo expresivo (2026-12-10) en oscuro.
  static Color plano(PivotPaleta p) => _osc(p) ? const Color(0xCC201211) : p.fondo.withValues(alpha: 0.8);

  /// Brillo de la parte superior (reflejo).
  static Color reflejo(PivotPaleta p) => _osc(p) ? const Color(0x14FFFFFF) : const Color(0x66FFFFFF);
}

/// Estilo expresivo con vidrio (Victor, 2026-12-10; mockups en el lienzo
/// «Pivot — estilo nuevo»). Ver DISENO.md, sección 0.
class PivotExpresivo {
  static bool _osc(PivotPaleta p) => identical(p, PivotPaleta.oscuro);

  // ── Jerarquía de color (Victor, 2026-12-11: había demasiados rojos
  // sutiles distintos). Solo tres niveles en toda la app, ver DISENO.md 0:
  //  1. activo: navs, pestañas, FAB, lo elegido. Opaco: se ve igual sobre
  //     vidrio, sobre una tarjeta o sobre el fondo.
  //  2. informativa (`p.suave`): tarjetas informativas y avisos.
  //  3. tarjeta (`p.tarjeta`): todo lo demás; secundaria para botones no
  //     elegidos y filas dentro de una tarjeta.

  /// Lo que flota (barras de arriba y abajo, pills de la barra, botones
  /// flotantes): vidrio translúcido con desenfoque y un tinte cálido.
  /// Sin línea de luz en el borde (Victor: no le gustó el brillo del borde).
  /// Más claro y opaco en oscuro (2026-12-11: las navs casi no se veían).
  // Sólido, el color de la página con tinte rojizo (Victor, 2026-12-11
  // tarde: sin transparencia ni sombras en navs y botones flotantes).
  static Color vidrio(PivotPaleta p) => _osc(p) ? const Color(0xFF3B2422) : const Color(0xFFFFE6E2);
  static RadialGradient tinte(PivotPaleta p) => RadialGradient(
    center: const Alignment(-0.4, -1.2),
    radius: 1.3,
    colors: _osc(p) ? const [Color(0x2EFF8A7E), Color(0x00FF6B5E)] : const [Color(0x24FF6B5E), Color(0x00FF6B5E)],
  );

  /// Reflejo del vidrio (gloss): blanco muy suave arriba que se apaga hacia
  /// la mitad. No es una línea de borde.
  static LinearGradient gloss(PivotPaleta p) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: _osc(p) ? const [Color(0x24FFFFFF), Color(0x05FFFFFF), Color(0x00FFFFFF)] : const [Color(0x8CFFFFFF), Color(0x1FFFFFFF), Color(0x00FFFFFF)],
    stops: const [0, 0.5, 1],
  );
  static Color sombra(PivotPaleta p) => _osc(p) ? const Color(0x8C000000) : const Color(0x263A0D10);

  /// Nivel 1. Elemento activo (sección de la barra, pestaña elegida, FAB,
  /// opción elegida): rojo sutil opaco.
  static Color activo(PivotPaleta p) => _osc(p) ? const Color(0xFF7A2A25) : const Color(0xFFFFD3CC);
  static Color sobreActivo(PivotPaleta p) => _osc(p) ? const Color(0xFFFFE6E2) : p.sobreSuave;

  /// Buscadores: rojo sutil casi opaco sobre vidrio desenfocado, así lo de
  /// atrás nunca se lee a través del texto.
  static Color buscador(PivotPaleta p) => _osc(p) ? const Color(0xFF4A2724) : const Color(0xFFFFDCD6);

  /// Nivel 2. Tarjetas informativas (BannerAyuda, avisos): un solo tono.
  static Color informativa(PivotPaleta p) => p.suave;

  /// Semáforo de Qué llevar (Victor, 18-12-2026): falta en rojo, sobra en
  /// amarillo y cubierto en verde.
  static Color semaforoFalta(PivotPaleta p) => p.marcaTexto;
  static Color semaforoSobra(PivotPaleta p) => _osc(p) ? const Color(0xFFFACC15) : const Color(0xFFB7791F);

  /// Falta en una sección pero la comida alcanza en total: solo por variedad.
  static Color semaforoVariedad(PivotPaleta p) => _osc(p) ? const Color(0xFFF2A79C) : const Color(0xFFC0675B);
  static Color semaforoListo(PivotPaleta p) => _osc(p) ? const Color(0xFF4ADE80) : const Color(0xFF15803D);

  /// Superficie secundaria translúcida (botones no elegidos, filas), en vez de gris.
  static Color secundaria(PivotPaleta p) => _osc(p) ? const Color(0x8C55302C) : const Color(0xFFFBE4E0);

  /// Tarjeta destacada (como «Estás trabajando» en Progreso): de rojo sutil a grafito.
  static LinearGradient tarjetaDestacada(PivotPaleta p) => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: _osc(p) ? const [Color(0xFF4E1C19), Color(0xFF2A2120)] : const [Color(0xFFFFDAD5), Color(0xFFFFF1EF)],
    stops: const [0, 0.75],
  );

  /// Tarjeta de vidrio (el calendario desplegado): como la destacada, translúcida.
  static LinearGradient tarjetaVidrio(PivotPaleta p) => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: _osc(p) ? const [Color(0xF0402422), Color(0xF02A2020)] : const [Color(0xF5FFE9E6), Color(0xF5FFF6F4)],
  );

  /// Reflejo que se corre con el scroll sobre las tarjetas de color
  /// (`TarjetaViva`): una banda clara muy suave.
  static Color reflejoTarjeta(PivotPaleta p) => _osc(p) ? const Color(0x14FFFFFF) : const Color(0x33FFFFFF);

  /// Hoja de abajo y ventanas: vidrio cálido translúcido.
  static LinearGradient hoja(PivotPaleta p) => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: _osc(p) ? const [Color(0xE84E2522), Color(0xF0251A19)] : const [Color(0xF0FFE9E6), Color(0xF5FFF8F7)],
  );

  /// Velo detrás de una ventana o una hoja (con desenfoque).
  static Color veloDialogo(PivotPaleta p) => _osc(p) ? const Color(0x73000000) : const Color(0x403A0D10);

  /// Sombra que oscurece la pantalla de atrás mientras entra otra.
  static Color veloTransicion(PivotPaleta p) => _osc(p) ? const Color(0x99000000) : const Color(0x403A0D10);

  /// Brillo del fondo: dos manchas difusas que se mueven despacio.
  static Color brilloFondo(PivotPaleta p) => _osc(p) ? const Color(0x2EFF2020) : const Color(0x1AFF2020);
  static Color brilloFondo2(PivotPaleta p) => _osc(p) ? const Color(0x387A1A20) : const Color(0x14C8000F);
}

/// Colores de énfasis que un Pivot elige para cada medio de pago.
class PivotMedios {
  static const colores = {
    'rojo': Color(0xFFE8000D),
    'naranja': Color(0xFFF97316),
    'amarillo': Color(0xFFEAB308),
    'verde': Color(0xFF16A34A),
    'azul': Color(0xFF2563EB),
    'morado': Color(0xFF7C3AED),
    'gris': Color(0xFF6B7280),
  };
  static Color de(String clave) => colores[clave] ?? colores['gris']!;
}

class PivotRadios {
  static const iconoDia = 7.0; // ícono de Eventos con el día
  // Estilo expresivo (Victor, 2026-12-10): tarjetas más redondas y todo lo
  // que es pill (chips, etiquetas, cuadritos de ícono) totalmente redondo.
  static const tarjeta = 24.0;

  /// Esquinas de adentro de un grupo conectado (filas de Mi perfil, etc.).
  static const interior = 8.0;

  /// Forma suave y asimétrica para íconos destacados (mockup: Último logro).
  static const forma = BorderRadius.only(
    topLeft: Radius.elliptical(17, 17),
    topRight: Radius.elliptical(39, 17),
    bottomLeft: Radius.elliptical(17, 39),
    bottomRight: Radius.elliptical(39, 39),
  );
  static const chip = 999.0;
  static const boton = 20.0;
  static const grande = 28.0;
  static const contador = 12.0;
}

ThemeData construirTema(Brightness brillo) {
  final p = brillo == Brightness.dark ? PivotPaleta.oscuro : PivotPaleta.claro;
  final esquema = ColorScheme.fromSeed(seedColor: p.marca, brightness: brillo).copyWith(
    primary: p.marca,
    onPrimary: p.sobreMarca,
    primaryContainer: p.suave,
    onPrimaryContainer: p.sobreSuave,
    secondaryContainer: PivotExpresivo.secundaria(p),
    onSecondaryContainer: p.texto,
    surface: p.fondo,
    onSurface: p.texto,
    onSurfaceVariant: p.textoSecundario,
    surfaceContainerLowest: p.fondo,
    surfaceContainerLow: p.tarjeta,
    surfaceContainer: p.navegacion,
    surfaceContainerHigh: p.tarjeta,
    surfaceContainerHighest: p.tarjeta,
    outline: p.borde,
    outlineVariant: p.bordeSuave,
  );
  final base = brillo == Brightness.dark ? ThemeData.dark() : ThemeData.light();
  final textos = GoogleFonts.beVietnamProTextTheme(base.textTheme).apply(bodyColor: p.texto, displayColor: p.texto);
  TextStyle fuente(double tam, FontWeight peso, [Color? color]) => GoogleFonts.beVietnamPro(fontSize: tam, fontWeight: peso, color: color);
  return ThemeData(
    useMaterial3: true,
    brightness: brillo,
    colorScheme: esquema,
    extensions: [p],
    // Transparente: el fondo con brillo lo pone `FondoPivot` en cada pantalla
    // (TransicionConBarra) y debe verse detrás de todo.
    scaffoldBackgroundColor: Colors.transparent,
    textTheme: textos,
    // Íconos Material Symbols Rounded, en contorno y peso medio (Victor,
    // 2026-12-10). El relleno queda para lo activo (`fill: 1`).
    iconTheme: IconThemeData(color: p.texto, fill: 0, weight: 500, grade: 0, opticalSize: 24),
    // Tarjetas planas, sin sombra (Victor, 2026-11-16).
    cardTheme: CardThemeData(
      elevation: 0,
      color: p.tarjeta,
      surfaceTintColor: p.tarjeta,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: p.texto,
      elevation: 0,
      scrolledUnderElevation: 0,
      // Íconos de la barra de estado (hora, batería) oscuros en modo claro y
      // claros en modo oscuro (Victor, 2026-11-14: en claro se veían blancos).
      systemOverlayStyle: estiloBarraSistema(brillo),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.navegacion,
      indicatorColor: p.suave,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? p.sobreSuave : p.textoSecundario)),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => fuente(12, s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500, s.contains(WidgetState.selected) ? p.texto : p.textoSecundario),
      ),
    ),
    // Botones más altos y visibles en toda la app (Victor, 2026-12-05: se
    // veían «aplastados»). Ver DISENO.md.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        backgroundColor: p.marca,
        foregroundColor: p.sobreMarca,
        shape: const StadiumBorder(),
        textStyle: fuente(14.5, FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        foregroundColor: p.texto,
        // Sin contorno (Victor, 2026-12-11: sin bordes): el secundario va en
        // la superficie secundaria.
        backgroundColor: PivotExpresivo.secundaria(p),
        side: BorderSide.none,
        shape: const StadiumBorder(),
        textStyle: fuente(14.5, FontWeight.w700),
      ),
    ),
    // Botones de ícono siempre redondos (Victor, 2026-12-11: la lupa de
    // Finanzas y el historial de Reglas se veían como óvalos).
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(shape: const CircleBorder(), minimumSize: const Size.square(44)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: p.marcaTexto, minimumSize: const Size(48, 44), textStyle: fuente(14.5, FontWeight.w700)),
    ),
    // Pestañas iguales en toda la app (Victor, 2026-12-05): las de Progreso.
    // Pestañas como pills (estilo expresivo, 2026-12-10): la elegida en rojo sutil.
    tabBarTheme: TabBarThemeData(
      dividerColor: Colors.transparent,
      indicator: BoxDecoration(color: PivotExpresivo.activo(p), borderRadius: BorderRadius.circular(PivotRadios.chip)),
      indicatorSize: TabBarIndicatorSize.tab,
      labelColor: PivotExpresivo.sobreActivo(p),
      unselectedLabelColor: p.textoSecundario,
      labelStyle: fuente(14.5, FontWeight.w700),
      unselectedLabelStyle: fuente(14.5, FontWeight.w600),
      splashFactory: NoSplash.splashFactory,
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        // Grupo conectado (2026-12-10): lo elegido en rojo de marca y el
        // resto en la superficie secundaria, sin bordes.
        selectedBackgroundColor: p.marca,
        selectedForegroundColor: p.sobreMarca,
        backgroundColor: PivotExpresivo.secundaria(p),
        foregroundColor: p.texto,
        side: BorderSide(color: p.fondo.withValues(alpha: 0), width: 0),
        shape: const StadiumBorder(),
        // Mismo alto y letra que los demás botones (Victor, 2026-12-06): los
        // botones combinados (Asistiré y No asistiré, etc.) se veían más chicos.
        minimumSize: const Size(0, 48),
        visualDensity: VisualDensity.standard,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        textStyle: fuente(14.5, FontWeight.w700),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: PivotExpresivo.secundaria(p),
      // Lo elegido con el tono activo (jerarquía, DISENO.md 0).
      selectedColor: PivotExpresivo.activo(p),
      side: BorderSide.none,
      labelStyle: fuente(14, FontWeight.w600, p.texto),
      shape: const StadiumBorder(),
    ),
    // Overlays con el mismo vidrio que las barras (Victor, 2026-12-09): las
    // hojas de abajo, las ventanas y los botones flotantes dejan de verse
    // sólidos. El color queda translúcido (sin desenfoque: el tema no puede
    // meter un BackdropFilter detrás de una hoja o un diálogo).
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      // FAB sólido otra vez (Victor, 2026-12-10): sin transparencia.
      // Rojo sutil para que no distraiga (Victor, 2026-12-10); pill (Victor, 2026-12-17).
      backgroundColor: PivotExpresivo.activo(p),
      foregroundColor: PivotExpresivo.sobreActivo(p),
      // Sólido (Victor, 2026-12-11: se veía el texto de las tarjetas a través).
      // Sin sombra (Victor, 2026-12-11 tarde): color sólido, nada degradado debajo.
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      disabledElevation: 0,
      extendedTextStyle: fuente(15, FontWeight.w700),
      shape: const StadiumBorder(),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: PivotExpresivo.hoja(p).colors.last,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: PivotExpresivo.hoja(p).colors.last,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(PivotRadios.grande))),
    ),
    // Calendarios de Material (elegir fecha o rango): el inicio y el fin en
    // rojo Pivot y el rango en rojo sutil (Victor, 2026-12-11 noche). El rango
    // con forma de pill continuo es `SelectorFechas` (eventos/selector_fechas.dart).
    datePickerTheme: DatePickerThemeData(
      backgroundColor: PivotExpresivo.hoja(p).colors.first,
      surfaceTintColor: const Color(0x00000000),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PivotRadios.grande)),
      dayShape: const WidgetStatePropertyAll(CircleBorder()),
      rangeSelectionBackgroundColor: PivotExpresivo.activo(p),
      rangePickerBackgroundColor: p.fondo,
      rangePickerSurfaceTintColor: const Color(0x00000000),
      todayBorder: BorderSide.none,
      todayForegroundColor: WidgetStatePropertyAll(p.marcaTexto),
      dayBackgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.marca : null),
      dayForegroundColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.sobreMarca : (s.contains(WidgetState.disabled) ? p.apagado : p.texto),
      ),
    ),
    // Ventanas como las hojas de abajo (Victor, 2026-12-11): vidrio cálido
    // con desenfoque detrás (`mostrarDialogo` en core/dialogo.dart pone el
    // desenfoque y el reflejo) y radio grande. El barrier queda transparente
    // porque el velo lo pinta DialogoVidrio, animado junto con el desenfoque
    // (Victor, 2026-12-17).
    dialogTheme: DialogThemeData(
      backgroundColor: PivotExpresivo.hoja(p).colors.first,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shadowColor: PivotExpresivo.sombra(p),
      barrierColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PivotRadios.grande)),
    ),
    // Menús de tres puntos con el vidrio de las hojas y esquinas grandes.
    popupMenuTheme: PopupMenuThemeData(
      color: PivotExpresivo.hoja(p).colors.first,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shadowColor: PivotExpresivo.sombra(p),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      textStyle: fuente(14.5, FontWeight.w600, p.texto),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.tarjeta,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(PivotRadios.boton), borderSide: BorderSide.none),
    ),
    // Avisos de excepción (Victor, 2026-12-16): los avisos normales son el
    // toast pill de core/toast.dart; los que llevan acción siguen con SnackBar.
    // Mismo tono informativo, redondos y flotantes, con aire abajo para no
    // pegarse a los botones fijos.
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: PivotExpresivo.informativa(p),
      contentTextStyle: fuente(13, FontWeight.w600, p.sobreSuave),
      actionTextColor: p.marcaTexto,
      elevation: 0,
      shape: const StadiumBorder(),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 84),
    ),
    // Con espacio para la barra de abajo en las subsecciones (Victor, 2026-11-22).
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        // Deslizamiento limpio: la página nueva entra opaca y tapa a la
        // anterior, que se corre y se oscurece (Victor, 2026-12-11: con el
        // fundido de Android se veían dos pantallas a la vez).
        TargetPlatform.android: TransicionConBarra(TransicionPivot()),
        TargetPlatform.iOS: TransicionConBarra(CupertinoPageTransitionsBuilder()),
        TargetPlatform.macOS: TransicionConBarra(CupertinoPageTransitionsBuilder()),
        TargetPlatform.windows: TransicionConBarra(TransicionPivot()),
        TargetPlatform.linux: TransicionConBarra(TransicionPivot()),
        TargetPlatform.fuchsia: TransicionConBarra(TransicionPivot()),
      },
    ),
  );
}

/// Barra de estado del teléfono: fondo transparente e íconos que contrastan
/// con el tema (oscuros en claro, claros en oscuro).
SystemUiOverlayStyle estiloBarraSistema(Brightness brillo) => SystemUiOverlayStyle(
  statusBarColor: const Color(0x00000000),
  statusBarIconBrightness: brillo == Brightness.dark ? Brightness.light : Brightness.dark,
  statusBarBrightness: brillo,
  systemNavigationBarIconBrightness: brillo == Brightness.dark ? Brightness.light : Brightness.dark,
);

/// Bordes difuminados para listas horizontales (QA Victor, 2026-12-04): las
/// tarjetas se desvanecen en los costados en vez de cortarse de golpe, también
/// al deslizar entre pestañas.
/// Difumina los costados de un carrusel solo donde hay más contenido:
/// al inicio no se difumina la izquierda y al final no se difumina la
/// derecha (Victor, 2026-12-04: tapaba la primera tarjeta).
class BordesDifuminados extends StatefulWidget {
  const BordesDifuminados({super.key, required this.child, this.ancho = 0.06, this.sangria = 0});
  final Widget child;

  /// Cuánto se sale a cada lado del margen de la pantalla, para que el
  /// carrusel llegue al borde y el difuminado quede en el borde real
  /// (el carrusel debe llevar ese mismo relleno a los costados).
  final double sangria;

  /// Parte de cada costado que se difumina (0 a 0,5).
  final double ancho;

  @override
  State<BordesDifuminados> createState() => _BordesDifuminadosState();
}

class _BordesDifuminadosState extends State<BordesDifuminados> {
  bool _izq = false, _der = true;

  bool _alMover(ScrollMetrics m) {
    if (m.axis != Axis.horizontal) return false;
    final izq = m.pixels > m.minScrollExtent + 1, der = m.pixels < m.maxScrollExtent - 1;
    if (izq != _izq || der != _der) {
      setState(() {
        _izq = izq;
        _der = der;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final m = _mascara();
    if (widget.sangria <= 0) return m;
    return LayoutBuilder(
      builder: (_, c) => OverflowBox(maxWidth: c.maxWidth + widget.sangria * 2, minWidth: c.maxWidth + widget.sangria * 2, child: m),
    );
  }

  Widget _mascara() => NotificationListener<ScrollMetricsNotification>(
    onNotification: (n) => _alMover(n.metrics),
    child: NotificationListener<ScrollNotification>(
      onNotification: (n) => _alMover(n.metrics),
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (r) => LinearGradient(
          colors: [Color(_izq ? 0x00000000 : 0xFF000000), const Color(0xFF000000), const Color(0xFF000000), Color(_der ? 0x00000000 : 0xFF000000)],
          stops: [0, widget.ancho, 1 - widget.ancho, 1],
        ).createShader(r),
        child: widget.child,
      ),
    ),
  );
}

/// Desvanece el borde de arriba de algo que se desliza bajo un título fijo
/// (pasos de un asistente, la lista de lugares): sin corte duro ni borde
/// sólido entre el título y la lista (Victor, 2026-12-11 noche).
class FundidoArriba extends StatelessWidget {
  const FundidoArriba({super.key, required this.child, this.alto = 16});
  final Widget child;
  final double alto;

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (r) {
      final h = r.height <= 0 ? 0.0 : (alto / r.height).clamp(0.0, 1.0);
      return LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [Color(0x00000000), Color(0xFF000000), Color(0xFF000000)],
        stops: [0, h, 1],
      ).createShader(r);
    },
    child: child,
  );
}

/// Estilos de texto compartidos (Victor, 2026-12-05). Ver DISENO.md.
abstract final class PivotEstilos {
  /// Título de sección: texto chico en mayúsculas, fuera de las tarjetas.
  static TextStyle tituloSeccion(PivotPaleta p) => TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: p.textoSecundario);
}
