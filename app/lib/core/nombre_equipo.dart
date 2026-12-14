/// Nombre de equipo comparable: en minúsculas, sin tildes y con un solo
/// espacio entre palabras. Así, "Equipo Mes", "equipo mes" y "Equipo  Mes "
/// son el mismo nombre (Victor, 2026-12-13: dos equipos de una liga no pueden
/// llamarse igual).
String normalizarNombreEquipo(String s) {
  const conTilde = 'áàäâãéèëêíìïîóòöôõúùüûñç';
  const sinTilde = 'aaaaaeeeeiiiiooooouuuunc';
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = conTilde.indexOf(ch);
    b.write(i >= 0 ? sinTilde[i] : ch);
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}
