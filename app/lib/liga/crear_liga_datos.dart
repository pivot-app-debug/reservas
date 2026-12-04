import 'package:flutter/widgets.dart';

import '../core/monedas_mundo.dart';
import '../core/paises.dart';
import '../core/zonas_horarias.dart';

/// Moneda y zona horaria de cada país para el asistente de crear liga
/// (Victor, 2026-12-03: todos los países del mundo). La liga puede
/// cambiarlas después en Liga → Ajustes.

/// País (ISO alfa-2) → moneda (ISO 4217).
const monedaDePais = <String, String>{
  'AD': 'EUR',
  'AE': 'AED',
  'AF': 'AFN',
  'AG': 'XCD',
  'AI': 'XCD',
  'AL': 'ALL',
  'AM': 'AMD',
  'AO': 'AOA',
  'AR': 'ARS',
  'AS': 'USD',
  'AT': 'EUR',
  'AU': 'AUD',
  'AW': 'AWG',
  'AX': 'EUR',
  'AZ': 'AZN',
  'BA': 'BAM',
  'BB': 'BBD',
  'BD': 'BDT',
  'BE': 'EUR',
  'BF': 'XOF',
  'BG': 'BGN',
  'BH': 'BHD',
  'BI': 'BIF',
  'BJ': 'XOF',
  'BL': 'EUR',
  'BM': 'BMD',
  'BN': 'BND',
  'BO': 'BOB',
  'BQ': 'USD',
  'BR': 'BRL',
  'BS': 'BSD',
  'BT': 'BTN',
  'BW': 'BWP',
  'BY': 'BYN',
  'BZ': 'BZD',
  'CA': 'CAD',
  'CC': 'AUD',
  'CD': 'CDF',
  'CF': 'XAF',
  'CG': 'XAF',
  'CH': 'CHF',
  'CI': 'XOF',
  'CK': 'NZD',
  'CL': 'CLP',
  'CM': 'XAF',
  'CN': 'CNY',
  'CO': 'COP',
  'CR': 'CRC',
  'CU': 'CUP',
  'CV': 'CVE',
  'CW': 'ANG',
  'CX': 'AUD',
  'CY': 'EUR',
  'CZ': 'CZK',
  'DE': 'EUR',
  'DJ': 'DJF',
  'DK': 'DKK',
  'DM': 'XCD',
  'DO': 'DOP',
  'DZ': 'DZD',
  'EC': 'USD',
  'EE': 'EUR',
  'EG': 'EGP',
  'EH': 'MAD',
  'ER': 'ERN',
  'ES': 'EUR',
  'ET': 'ETB',
  'FI': 'EUR',
  'FJ': 'FJD',
  'FK': 'FKP',
  'FM': 'USD',
  'FO': 'DKK',
  'FR': 'EUR',
  'GA': 'XAF',
  'GB': 'GBP',
  'GD': 'XCD',
  'GE': 'GEL',
  'GF': 'EUR',
  'GG': 'GBP',
  'GH': 'GHS',
  'GI': 'GIP',
  'GL': 'DKK',
  'GM': 'GMD',
  'GN': 'GNF',
  'GP': 'EUR',
  'GQ': 'XAF',
  'GR': 'EUR',
  'GT': 'GTQ',
  'GU': 'USD',
  'GW': 'XOF',
  'GY': 'GYD',
  'HK': 'HKD',
  'HN': 'HNL',
  'HR': 'EUR',
  'HT': 'HTG',
  'HU': 'HUF',
  'ID': 'IDR',
  'IE': 'EUR',
  'IL': 'ILS',
  'IM': 'GBP',
  'IN': 'INR',
  'IO': 'USD',
  'IQ': 'IQD',
  'IR': 'IRR',
  'IS': 'ISK',
  'IT': 'EUR',
  'JE': 'GBP',
  'JM': 'JMD',
  'JO': 'JOD',
  'JP': 'JPY',
  'KE': 'KES',
  'KG': 'KGS',
  'KH': 'KHR',
  'KI': 'AUD',
  'KM': 'KMF',
  'KN': 'XCD',
  'KP': 'KPW',
  'KR': 'KRW',
  'KW': 'KWD',
  'KY': 'KYD',
  'KZ': 'KZT',
  'LA': 'LAK',
  'LB': 'LBP',
  'LC': 'XCD',
  'LI': 'CHF',
  'LK': 'LKR',
  'LR': 'LRD',
  'LS': 'LSL',
  'LT': 'EUR',
  'LU': 'EUR',
  'LV': 'EUR',
  'LY': 'LYD',
  'MA': 'MAD',
  'MC': 'EUR',
  'MD': 'MDL',
  'ME': 'EUR',
  'MF': 'EUR',
  'MG': 'MGA',
  'MH': 'USD',
  'MK': 'MKD',
  'ML': 'XOF',
  'MM': 'MMK',
  'MN': 'MNT',
  'MO': 'MOP',
  'MP': 'USD',
  'MQ': 'EUR',
  'MR': 'MRU',
  'MS': 'XCD',
  'MT': 'EUR',
  'MU': 'MUR',
  'MV': 'MVR',
  'MW': 'MWK',
  'MX': 'MXN',
  'MY': 'MYR',
  'MZ': 'MZN',
  'NA': 'NAD',
  'NC': 'XPF',
  'NE': 'XOF',
  'NF': 'AUD',
  'NG': 'NGN',
  'NI': 'NIO',
  'NL': 'EUR',
  'NO': 'NOK',
  'NP': 'NPR',
  'NR': 'AUD',
  'NU': 'NZD',
  'NZ': 'NZD',
  'OM': 'OMR',
  'PA': 'USD',
  'PE': 'PEN',
  'PF': 'XPF',
  'PG': 'PGK',
  'PH': 'PHP',
  'PK': 'PKR',
  'PL': 'PLN',
  'PM': 'EUR',
  'PR': 'USD',
  'PS': 'ILS',
  'PT': 'EUR',
  'PW': 'USD',
  'PY': 'PYG',
  'QA': 'QAR',
  'RE': 'EUR',
  'RO': 'RON',
  'RS': 'RSD',
  'RU': 'RUB',
  'RW': 'RWF',
  'SA': 'SAR',
  'SB': 'SBD',
  'SC': 'SCR',
  'SD': 'SDG',
  'SE': 'SEK',
  'SG': 'SGD',
  'SH': 'SHP',
  'SI': 'EUR',
  'SJ': 'NOK',
  'SK': 'EUR',
  'SL': 'SLE',
  'SM': 'EUR',
  'SN': 'XOF',
  'SO': 'SOS',
  'SR': 'SRD',
  'SS': 'SSP',
  'ST': 'STN',
  'SV': 'USD',
  'SX': 'ANG',
  'SY': 'SYP',
  'SZ': 'SZL',
  'TC': 'USD',
  'TD': 'XAF',
  'TG': 'XOF',
  'TH': 'THB',
  'TJ': 'TJS',
  'TK': 'NZD',
  'TL': 'USD',
  'TM': 'TMT',
  'TN': 'TND',
  'TO': 'TOP',
  'TR': 'TRY',
  'TT': 'TTD',
  'TV': 'AUD',
  'TW': 'TWD',
  'TZ': 'TZS',
  'UA': 'UAH',
  'UG': 'UGX',
  'US': 'USD',
  'UY': 'UYU',
  'UZ': 'UZS',
  'VA': 'EUR',
  'VC': 'XCD',
  'VE': 'VES',
  'VG': 'USD',
  'VI': 'USD',
  'VN': 'VND',
  'VU': 'VUV',
  'WF': 'XPF',
  'WS': 'WST',
  'YE': 'YER',
  'YT': 'EUR',
  'ZA': 'ZAR',
  'ZM': 'ZMW',
  'ZW': 'ZWG',
};

/// Zona principal de los países con varias (o cuyo nombre no coincide).
const _zonaPrincipal = <String, String>{
  'AR': 'America/Argentina/Buenos_Aires',
  'AU': 'Australia/Sydney',
  'BR': 'America/Sao_Paulo',
  'CA': 'America/Toronto',
  'CD': 'Africa/Kinshasa',
  'CL': 'America/Santiago',
  'CN': 'Asia/Shanghai',
  'CY': 'Asia/Nicosia',
  'DE': 'Europe/Berlin',
  'EC': 'America/Guayaquil',
  'ES': 'Europe/Madrid',
  'FM': 'Pacific/Pohnpei',
  'GL': 'America/Nuuk',
  'HK': 'Asia/Hong_Kong',
  'ID': 'Asia/Jakarta',
  'KI': 'Pacific/Tarawa',
  'KZ': 'Asia/Almaty',
  'MH': 'Pacific/Majuro',
  'MM': 'Asia/Yangon',
  'MN': 'Asia/Ulaanbaatar',
  'MO': 'Asia/Macau',
  'MX': 'America/Mexico_City',
  'MY': 'Asia/Kuala_Lumpur',
  'NZ': 'Pacific/Auckland',
  'PF': 'Pacific/Tahiti',
  'PG': 'Pacific/Port_Moresby',
  'PS': 'Asia/Gaza',
  'PT': 'Europe/Lisbon',
  'RU': 'Europe/Moscow',
  'UA': 'Europe/Kyiv',
  'US': 'America/New_York',
  'UZ': 'Asia/Tashkent',
};

/// País por la diferencia horaria, si el teléfono no dice su país.
const _paisPorDiferencia = <int, String>{-480: 'US', -420: 'MX', -360: 'MX', -300: 'EC', -240: 'VE', -180: 'AR', 0: 'GB', 60: 'ES', 120: 'ES'};

String _nombreZona(String etiqueta) => etiqueta.split(RegExp(r' · | \(')).first;

/// Minutos de diferencia con UTC según la etiqueta («… (UTC−5)», «(UTC+5:30)»).
int? _minutosEtiqueta(String etiqueta) {
  final m = RegExp(r'UTC([+−-])(\d{1,2})(?::(\d{2}))?').firstMatch(etiqueta);
  if (m == null) return etiqueta.contains('(UTC)') ? 0 : null;
  final s = m.group(1) == '+' ? 1 : -1;
  return s * (int.parse(m.group(2)!) * 60 + int.parse(m.group(3) ?? '0'));
}

/// Zonas horarias de un país.
List<String> zonasDePais(String codigo) {
  final nombre = Paises.porCodigo(codigo).nombre;
  return [
    for (final e in zonasHorarias.entries)
      if (_nombreZona(e.value) == nombre) e.key,
  ];
}

/// Zona de la liga: la del teléfono si es de ese país, si no la principal.
String zonaDePais(String codigo) {
  final zonas = zonasDePais(codigo);
  final aqui = DateTime.now().timeZoneOffset.inMinutes;
  final principal = _zonaPrincipal[codigo];
  if (principal != null && _minutosEtiqueta(zonasHorarias[principal] ?? '') == aqui) return principal;
  for (final z in zonas) {
    if (_minutosEtiqueta(zonasHorarias[z] ?? '') == aqui) return z;
  }
  if (principal != null) return principal;
  return zonas.isNotEmpty ? zonas.first : 'UTC';
}

/// Texto corto de la zona: «Guayaquil (UTC−5)».
String etiquetaZona(String zona) {
  final e = zonasHorarias[zona];
  if (e == null) return zona.split('/').last.replaceAll('_', ' ');
  final partes = e.split(' · ');
  return partes.length > 1 ? partes.last : e;
}

String monedaCodigoDe(String pais) => monedaDePais[pais] ?? 'USD';

/// (nombre, símbolo) de la moneda.
(String, String) monedaInfo(String codigo) {
  for (final m in monedasMundo) {
    if (m.$1 == codigo) return (m.$2, m.$3);
  }
  return (codigo, codigo);
}

/// País del teléfono sin pedir ubicación: idioma y región configurados y,
/// si no dicen el país, la diferencia horaria. Sin nada, Ecuador.
String paisDelTelefono() {
  final validos = {for (final p in Paises.lista) p.codigo};
  final d = WidgetsBinding.instance.platformDispatcher;
  for (final l in [d.locale, ...d.locales]) {
    final c = l.countryCode?.toUpperCase();
    if (c != null && validos.contains(c)) return c;
  }
  return _paisPorDiferencia[DateTime.now().timeZoneOffset.inMinutes] ?? 'EC';
}
