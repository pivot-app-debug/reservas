import 'package:flutter/widgets.dart';

/// Pestañas de la barra inferior que otras pantallas pueden abrir
/// (ej. "Editar mi perfil" desde tu ficha en Equipo).
enum Pestana { calendario, entrenamiento, equipo, perfil }

class Navegacion {
  Navegacion._();

  /// La barra escucha y cambia de pestaña; vuelve a null al aplicarse.
  static final ir = ValueNotifier<Pestana?>(null);

  /// Abrir Actividad en una pestaña desde una notificación (Victor,
  /// 2026-11-22): 'novedades' | 'tareas' | 'cursos' | 'pagos'. Lo aplica el
  /// Calendario y vuelve a null.
  static final actividad = ValueNotifier<String?>(null);

  /// Abrir una pantalla con el mismo formato que las notificaciones
  /// (`suscribirse:clase:ID`…). La aplica la app y vuelve a null.
  static final pantalla = ValueNotifier<String?>(null);

  /// Tocar la pestaña en la que ya estás, estando en su inicio: vuelve al
  /// inicio de esa sección (Calendario a su píldora, Progreso a Resumen, Liga
  /// y Mi perfil arriba) (Victor, 2026-12-17). Lleva la etiqueta de la pestaña
  /// y cambia en cada toque.
  static final arriba = ValueNotifier<(String, int)>(('', 0));

  /// Etiqueta de la pestaña que se ve ('Calendario', 'Progreso'…): los tours
  /// de cada pestaña esperan a que se vea por primera vez.
  static final pestanaActual = ValueNotifier<String>('');

  /// Fecha del evento abierto (Victor, 2026-11-22): el ícono del Calendario
  /// muestra ese día mientras se ve el detalle.
  static final diaEvento = ValueNotifier<DateTime?>(null);

  /// Punto de aviso en la barra de abajo (Victor, 2026-11-22): Calendario lo
  /// prende si hay algo nuevo en Actividad; Liga, si hay alguien de viaje o
  /// lesionadx que no viste o cosas para llevar.
  static final puntoCalendario = ValueNotifier<bool>(false);
  static final puntoLiga = ValueNotifier<bool>(false);

  /// Entrenamiento (Victor, 2026-11-26): punto si hay cursos nuevos, y la
  /// vista que pidió abrir una notificación ('entrenamiento' | 'progreso' |
  /// 'cursos'); la aplica Entrenamiento y vuelve a null.
  static final puntoEntrenamiento = ValueNotifier<bool>(false);
  static final entrenamiento = ValueNotifier<String?>(null);

  /// Navegador de la pestaña que se ve. Lo pone [InicioShell] en cada
  /// pantalla y lo consultan los recordatorios para no salir encima de un
  /// asistente o una subsección abierta (Victor, 2026-12-13).
  static GlobalKey<NavigatorState>? navPestana;

  /// ¿La persona está dentro de algo en vez de en el inicio? Cuenta los
  /// formularios y las pantallas de la raíz (avanzan con `rootNavigator`) y
  /// lo que esté abierto en la pestaña que se ve (asistentes, subsecciones).
  /// (Victor, 2026-12-13)
  static bool hayPantallaEncima(BuildContext context) {
    if (Navigator.of(context, rootNavigator: true).canPop()) return true;
    return navPestana?.currentState?.canPop() ?? false;
  }

  /// Espera a que la persona vuelva al inicio de su pestaña, revisando cada
  /// 2 segundos. La usan los recordatorios que salen en hoja de abajo para no
  /// aparecer encima de un asistente o de algo que se está editando, sin
  /// perder el aviso (Victor, 2026-12-13).
  static Future<void> esperarInicio(BuildContext context) async {
    while (context.mounted && hayPantallaEncima(context)) {
      await Future<void>.delayed(const Duration(seconds: 2));
    }
  }
}
