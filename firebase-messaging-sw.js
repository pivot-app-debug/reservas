/* Notificaciones de la app web (Flutter) con Firebase Cloud Messaging
   (Victor, 2026-11-15). El servidor manda mensajes solo de datos
   (titulo, cuerpo, url, evento_id): aquí se arma la notificación.
   Firebase lo busca en /firebase-messaging-sw.js (raíz del sitio): una copia
   vive en la raíz del repositorio mientras la app esté en /nueva/. */
importScripts('https://www.gstatic.com/firebasejs/10.14.1/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.14.1/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: 'AIzaSyB2k9hPFPmAMLVHvOnz13j5P9X6YJx0sQ4',
  authDomain: 'pivot-d65f4.firebaseapp.com',
  projectId: 'pivot-d65f4',
  storageBucket: 'pivot-d65f4.firebasestorage.app',
  messagingSenderId: '167871376984',
  appId: '1:167871376984:web:565066c2084cf2adeae42d',
});

var APP = '/';

firebase.messaging().onBackgroundMessage(function (m) {
  var d = (m && m.data) || {};
  // Avisos viejos que el navegador recibe al abrirse (QA 03/12): más de 12 h, no se muestran.
  var enviado = Number(d.enviado || 0);
  if (enviado && Date.now() - enviado > 12 * 3600 * 1000) return Promise.resolve();
  return self.registration.showNotification(d.titulo || 'Pivot', {
    body: d.cuerpo || '',
    icon: APP + 'icons/Icon-192.png',
    badge: APP + 'icons/Icon-192.png',
    // Cada aviso abre su pantalla (Victor, 2026-11-22): un evento o ?abrir=<pantalla>.
    // Con evento y pantalla: ?evento=<id>&abrir=<pantalla>[&inv=<id>] (Victor, 2026-12-16),
    // para que la push del anfitrion abra directo la ventana del invitadx.
    data: {
      url: APP + (d.evento_id ? '?evento=' + encodeURIComponent(d.evento_id) : '') +
        (d.pantalla ? (d.evento_id ? '&abrir=' : '?abrir=') + encodeURIComponent(d.pantalla) + (d.inv ? '&inv=' + encodeURIComponent(d.inv) : '') : ''),
    },
  });
});

self.addEventListener('notificationclick', function (e) {
  e.notification.close();
  var url = (e.notification.data && e.notification.data.url) || APP;
  e.waitUntil(
    clients.matchAll({ type: 'window', includeUncontrolled: true }).then(function (lista) {
      for (var i = 0; i < lista.length; i++) {
        var c = lista[i];
        if (c.url.indexOf(APP) === -1 || !('focus' in c)) continue;
        // Con la app abierta, la lleva a esa pantalla (antes solo la traía al frente).
        if (url === APP || !('navigate' in c)) return c.focus();
        return c.navigate(url).then(function (n) { return (n || c).focus(); }).catch(function () { return clients.openWindow(url); });
      }
      return clients.openWindow(url);
    })
  );
});
