// DulyAgrivia : reçoit les rappels de travail quand l'application est fermée. Aucune page n'est mise en cache.
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()));

self.addEventListener('push', (e) => {
  let d = {};
  try { d = e.data ? e.data.json() : {}; } catch (_) { d = {}; }
  e.waitUntil(self.registration.showNotification(String(d.title || 'Travail à faire').slice(0, 80), {
    body: String(d.body || 'Ouvrez DulyAgrivia pour voir votre travail.').slice(0, 200),
    icon: '/icon-192.png',
    badge: '/badge-96.png',
    tag: 'duly-taches',
    renotify: true,
    requireInteraction: true,
    vibrate: [600, 200, 600, 200, 600, 200, 900],
  }));
});

// Toucher la notification ouvre « Mes tâches » (jamais une adresse venue du message).
self.addEventListener('notificationclick', (e) => {
  e.notification.close();
  e.waitUntil((async () => {
    const list = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    const open = list.find((c) => new URL(c.url).origin === self.location.origin);
    if (open) {
      await open.focus();
      open.postMessage({ type: 'duly-open', screen: 'tasks' });
      return;
    }
    await self.clients.openWindow('/?alerte=taches');
  })());
});
