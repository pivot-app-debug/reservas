import 'flotante.dart';

/// Medidas de la barra de arriba de Pivot (Victor, 2026-12-16).
///
/// `BarraPivot` es la barra común: sus pills miden `PillFlotante.altoBase` y
/// van centradas en `BarraPivot.alto`. Las pantallas que arman la barra a mano
/// (Calendario y Progreso) usan estos mismos márgenes para que al cambiar de
/// sección la barra no suba, baje ni cambie de tamaño. Ver DISENO.md 10.
const margenVerticalBarra = (BarraPivot.alto - PillFlotante.altoBase) / 2;

/// Margen a los lados de la barra de arriba, el mismo de `BarraPivot`.
const margenLateralBarra = 16.0;
