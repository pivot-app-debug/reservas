// Vigilancia del reglamento oficial de WFTDA (Victor, 2026-11-28). Se usa
// el reglamento en inglés de rules.wftda.com (reglas, glosario y libro de
// casos) como referencia: cada día se baja, se divide por sección y se
// compara con la copia guardada. Si cambia algo, se guarda qué cambió para
// mostrarlo en la app y avisar. Sin APIs de Deno (se prueba con node).

export const WFTDA_BASE = 'https://rules.wftda.com/';
export const WFTDA_PAGINAS = [
  'singlehtml/index.html',
  'casebook/01_c_params.html',
  'casebook/02_c_gameplay.html',
  'casebook/03_c_scoring.html',
  'casebook/04_c_penalties.html',
  'casebook/05_c_officiating.html',
];

export type SeccionWftda = { t: string; x: string };
export type CopiaWftda = { edicion: string; secciones: Record<string, SeccionWftda> };
export type CambioWftda = { clave: string; tipo: 'nuevo' | 'cambio' | 'quitado'; num: string; titulo: string; antes: string; despues: string };

const ENTIDADES: Record<string, string> = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' ', ndash: '–', mdash: '—', hellip: '…', rsquo: '’', lsquo: '‘', ldquo: '“', rdquo: '”' };

function texto(html: string): string {
  return html
    .replace(/<a class="headerlink"[^>]*>.*?<\/a>/g, '')
    .replace(/<(script|style)[^>]*>[\s\S]*?<\/\1>/g, '')
    .replace(/<\/(p|li|dd|dt|h\d|div|tr|blockquote)>|<br\s*\/?>/g, '\n')
    .replace(/<[^>]+>/g, ' ')
    .replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(Number(n)))
    .replace(/&#x([0-9a-f]+);/gi, (_, n) => String.fromCodePoint(parseInt(n, 16)))
    .replace(/&([a-z]+);/g, (m, n) => ENTIDADES[n] ?? m)
    .split('\n')
    .map((l) => l.replace(/[ \t ]+/g, ' ').trim())
    .filter(Boolean)
    .join('\n');
}

/** Edición del reglamento (título de la página: «… | 20250101»). */
export function edicionWftda(html: string): string {
  return (html.match(/<title>[^<]*\|\s*([0-9]{6,8})\s*<\/title>/) ?? ['', ''])[1];
}

/** Reglas (por número de sección) y términos del glosario. */
export function extraerReglas(html: string): Record<string, SeccionWftda> {
  const out: Record<string, SeccionWftda> = {};
  const cuerpo = html.replace(/<dl class="[^"]*glossary[^"]*">[\s\S]*?<\/dl>/g, (dl) => {
    for (const m of dl.matchAll(/<dt[^>]*id="term-[^"]*"[^>]*>([\s\S]*?)<\/dt>\s*<dd>([\s\S]*?)<\/dd>/g)) {
      const t = texto(m[1]);
      if (t) out[`G:${t}`] = { t, x: texto(m[2]) };
    }
    return '';
  });
  const enc = [...cuerpo.matchAll(/<h([2-4])>([\s\S]*?)<\/h\1>/g)];
  for (let i = 0; i < enc.length; i++) {
    const m = enc[i];
    const num = (m[2].match(/<span class="section-number">\s*([\d.]+?)\.?\s*<\/span>/) ?? ['', ''])[1];
    const t = texto(m[2].replace(/<span class="section-number">[\s\S]*?<\/span>/, ''));
    if (!num || !t) continue;
    const fin = i + 1 < enc.length ? enc[i + 1].index! : cuerpo.length;
    out[`R:${num}`] = { t, x: texto(cuerpo.slice(m.index! + m[0].length, fin)) };
  }
  return out;
}

/** Escenarios del libro de casos («Scenario C4.1.1.A»). */
export function extraerCasos(html: string): Record<string, SeccionWftda> {
  const out: Record<string, SeccionWftda> = {};
  const partes = html.split(/<div class="numbered-block scenario"/).slice(1);
  for (const p of partes) {
    const id = (p.match(/Scenario\s+(C[\d.]+[A-Z]+)/) ?? ['', ''])[1];
    if (!id) continue;
    const fin = p.search(/<h[2-4]>|<\/section>/);
    const cuerpo = (fin >= 0 ? p.slice(0, fin) : p).replace(/<span class="label">[\s\S]*?<\/span>/, '');
    out[`C:${id}`] = { t: `Escenario ${id}`, x: texto('<div' + cuerpo) };
  }
  return out;
}

export function copiaWftda(paginas: string[]): CopiaWftda {
  const secciones: Record<string, SeccionWftda> = {};
  paginas.forEach((html, i) => Object.assign(secciones, i === 0 ? extraerReglas(html) : extraerCasos(html)));
  return { edicion: edicionWftda(paginas[0] ?? ''), secciones };
}

/** Qué secciones aparecieron, cambiaron o se quitaron. */
export function compararWftda(antes: CopiaWftda, ahora: CopiaWftda): CambioWftda[] {
  const out: CambioWftda[] = [];
  const num = (c: string) => c.replace(/^[RGC]:C?/, '').replace(/\.[A-Z]+$/, '');
  for (const [clave, s] of Object.entries(ahora.secciones)) {
    const v = antes.secciones[clave];
    if (!v) out.push({ clave, tipo: 'nuevo', num: clave.startsWith('G:') ? '' : num(clave), titulo: s.t, antes: '', despues: s.x });
    else if (v.x !== s.x || v.t !== s.t) out.push({ clave, tipo: 'cambio', num: clave.startsWith('G:') ? '' : num(clave), titulo: s.t, antes: v.x, despues: s.x });
  }
  for (const [clave, v] of Object.entries(antes.secciones)) {
    if (!ahora.secciones[clave]) out.push({ clave, tipo: 'quitado', num: clave.startsWith('G:') ? '' : num(clave), titulo: v.t, antes: v.x, despues: '' });
  }
  const orden = (c: CambioWftda) => (c.clave[0] === 'R' ? 0 : c.clave[0] === 'C' ? 1 : 2);
  return out.sort((a, b) => orden(a) - orden(b) || a.clave.localeCompare(b.clave, 'en', { numeric: true }));
}
