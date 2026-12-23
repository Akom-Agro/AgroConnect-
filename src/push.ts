// Notifications du téléphone (Web Push) pour le rappel des tâches de l'ouvrier.
// La clé privée reste sur le serveur ; ici on n'a que la clé publique et l'adresse de CE téléphone.

export type PushState = 'unsupported' | 'denied' | 'on' | 'off';

const supported = () => typeof window !== 'undefined' && 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window;

function toBytes(key: string): Uint8Array {
  const b64 = (key + '='.repeat((4 - (key.length % 4)) % 4)).replace(/-/g, '+').replace(/_/g, '/');
  return Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
}

async function currentSub(): Promise<PushSubscription | null> {
  const reg = await navigator.serviceWorker.getRegistration('/');
  return reg ? reg.pushManager.getSubscription() : null;
}

async function save(db: any, sub: PushSubscription) {
  const j = sub.toJSON();
  const { error } = await db.rpc('save_push_subscription', { p_endpoint: j.endpoint, p_p256dh: j.keys?.p256dh, p_auth: j.keys?.auth });
  if (error) throw new Error(error.message);
}

export async function pushState(): Promise<PushState> {
  if (!supported()) return 'unsupported';
  if (Notification.permission === 'denied') return 'denied';
  try { return Notification.permission === 'granted' && (await currentSub()) ? 'on' : 'off'; } catch { return 'off'; }
}

// Renvoie '' si tout va bien, sinon une phrase à afficher. Doit être appelée après un toucher.
export async function enablePush(db: any): Promise<string> {
  if (!supported()) return 'Ce navigateur ne sait pas recevoir les notifications. Ouvrez le site avec Chrome.';
  try {
    const permission = await Notification.requestPermission();
    if (permission !== 'granted') return 'Notifications refusées. Touchez le cadenas à côté de l’adresse, puis Autorisations > Notifications > Autoriser.';
    const { data, error } = await db.functions.invoke('task-push', { body: { action: 'public_key' } });
    if (error || !data?.public_key) return 'Le service des alertes ne répond pas. Vérifiez votre connexion, puis réessayez.';
    await navigator.serviceWorker.register('/sw.js');
    const reg = await navigator.serviceWorker.ready;
    const sub = (await reg.pushManager.getSubscription())
      || (await reg.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: toBytes(data.public_key) as BufferSource }));
    await save(db, sub);
    return '';
  } catch {
    return 'Activation impossible pour le moment. Vérifiez votre connexion, puis réessayez.';
  }
}

// À chaque ouverture : réenregistre ce téléphone pour le compte connecté.
export async function refreshPush(db: any): Promise<void> {
  if (!supported() || Notification.permission !== 'granted') return;
  try { const sub = await currentSub(); if (sub) await save(db, sub); } catch { /* prochain essai à la prochaine ouverture */ }
}

// À la déconnexion ou sur demande : ce téléphone ne reçoit plus les tâches de ce compte.
export async function disablePush(db: any): Promise<void> {
  if (!supported()) return;
  const work = (async () => {
    const sub = await currentSub();
    if (!sub) return;
    await db.rpc('delete_push_subscription', { p_endpoint: sub.endpoint });
    await sub.unsubscribe();
  })();
  try { await Promise.race([work, new Promise<void>((r) => setTimeout(r, 3000))]); } catch { /* sans réseau : la déconnexion continue */ }
}
