// Inscripción pública a un encuentro (Victor, 2026-11-28): equipos de ligas
// que no usan Pivot. Textos en español neutro.
(function () {
  var codigo = new URLSearchParams(location.search).get('torneo') || '';
  var $ = function (id) { return document.getElementById(id); };
  var formatos = { partido: 'Partido 1 vs 1', triangular: 'Triangular', torneo: 'Torneo' };

  function api(params, metodo) {
    var cuerpo = Object.keys(params).map(function (k) { return encodeURIComponent(k) + '=' + encodeURIComponent(params[k] == null ? '' : params[k]); }).join('&');
    var opciones = { headers: { apikey: SUPABASE_ANON_KEY, Authorization: 'Bearer ' + SUPABASE_ANON_KEY } };
    if (metodo === 'POST') { opciones.method = 'POST'; opciones.headers['Content-Type'] = 'application/x-www-form-urlencoded'; opciones.body = cuerpo; }
    return fetch(metodo === 'POST' ? BACKEND : BACKEND + '?' + cuerpo, opciones).then(function (r) { return r.json(); });
  }

  function fecha(iso) {
    if (!iso) return '';
    var d = new Date(iso);
    return d.toLocaleDateString('es', { weekday: 'long', day: 'numeric', month: 'long' }) + ' a las ' + d.toLocaleTimeString('es', { hour: '2-digit', minute: '2-digit' });
  }

  function mostrar(d) {
    $('tor-cargando').classList.add('tor-oculto');
    $('tor-contenido').classList.remove('tor-oculto');
    var e = d.encuentro;
    document.title = 'Inscripción: ' + e.nombre;
    $('tor-organiza').textContent = 'Organiza ' + d.organiza;
    if (d.logo) { $('tor-logo').src = d.logo; $('tor-logo').classList.remove('tor-oculto'); }
    $('tor-nombre').textContent = e.nombre;
    $('tor-datos').textContent = [formatos[e.formato] || e.formato, fecha(e.inicio), e.lugar, e.cuota ? 'Inscripción: ' + new Intl.NumberFormat('es', { style: 'currency', currency: d.moneda || 'USD' }).format(Number(e.cuota)) : '', e.hasta ? 'Hasta el ' + fecha(e.hasta) : ''].filter(Boolean).join(' · ');
    if (d.equipos && d.equipos.length) {
      $('tor-lista').innerHTML = '';
      d.equipos.forEach(function (n) { var li = document.createElement('li'); li.textContent = n; $('tor-lista').appendChild(li); });
      $('tor-equipos').classList.remove('tor-oculto');
    }
    $(e.abierta ? 'tor-form' : 'tor-cerrada').classList.remove('tor-oculto');
  }

  function fallar(t) {
    $('tor-cargando').classList.add('tor-oculto');
    $('tor-falla').textContent = t;
    $('tor-falla').classList.remove('tor-oculto');
  }

  if (!codigo) return fallar('Falta el código del enlace de inscripción.');
  api({ action: 'torneoPublico', torneo: codigo }).then(function (d) {
    if (!d.exito) return fallar(d.error || 'No se pudo cargar el encuentro.');
    mostrar(d);
  }).catch(function () { fallar('No se pudo cargar. Revisa tu conexión.'); });

  $('tor-form').addEventListener('submit', function (ev) {
    ev.preventDefault();
    var f = ev.target;
    $('tor-enviar').disabled = true;
    $('tor-error').textContent = '';
    api({ action: 'torneoPublico', accion: 'inscribir', torneo: codigo, equipo: f.equipo.value, liga: f.liga.value, contacto: f.contacto.value, personas: f.personas.value, nota: f.nota.value }, 'POST')
      .then(function (d) {
        if (!d.exito) { $('tor-error').textContent = d.error || 'No se pudo inscribir.'; $('tor-enviar').disabled = false; return; }
        f.classList.add('tor-oculto');
        $('tor-listo').classList.remove('tor-oculto');
      })
      .catch(function () { $('tor-error').textContent = 'Sin conexión: intenta de nuevo.'; $('tor-enviar').disabled = false; });
  });
})();
