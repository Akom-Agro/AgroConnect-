// Edge Function DulyAgrivia — task-push (lot 136). Notifications du téléphone pour les tâches non terminées.
// Deux entrées : (1) « public_key » : utilisateur connecté ; (2) « send » : appel interne de la base (jeton x-auto-token).
// verify_jwt = false : la fonction vérifie elle-même l'identité. Les clés VAPID sont créées ici et restent en base
// dans push_config (aucun droit côté navigateur) ; aucun secret dans le code.
import { createClient } from 'npm:@supabase/supabase-js@2';
import webpush from 'npm:web-push@3.6.7';

const CORS = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type', 'Access-Control-Allow-Methods': 'POST, OPTIONS' };
const rep = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { ...CORS, 'Content-Type': 'application/json' } });
// Services de notification reconnus : jamais d'appel vers une autre adresse.
const ALLOWED = /^https:\/\/(fcm\.googleapis\.com|updates\.push\.services\.mozilla\.com|web\.push\.apple\.com|[a-z0-9-]+\.notify\.windows\.com)\//;

function same(a: string, b: string) {
  let d = a.length ^ b.length;
  for (let i = 0; i < Math.min(a.length, b.length); i++) d |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return !!b && d === 0;
}

async function config(admin: any) {
  const read = async () => (await admin.from('push_config').select('public_key,private_key,auto_token').eq('id', 1).maybeSingle()).data;
  let c = await read();
  if (!c) return null;
  if (!c.public_key || !c.private_key) {
    const k = webpush.generateVAPIDKeys();
    // « is null » : deux appels en même temps ne peuvent pas remplacer la clé déjà créée.
    await admin.from('push_config').update({ public_key: k.publicKey, private_key: k.privateKey }).eq('id', 1).is('public_key', null);
    c = await read();
  }
  return c?.public_key && c?.private_key ? c : null;
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS });
  if (req.method !== 'POST') return rep({ error: 'method' }, 405);
  const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: { persistSession: false } });
  const body = await req.json().catch(() => ({}));

  if (body?.action === 'public_key') {
    const token = (req.headers.get('authorization') || '').replace(/^Bearer\s+/i, '');
    const { data: u } = await admin.auth.getUser(token);
    if (!u?.user) return rep({ error: 'unauthorized' }, 401);
    const c = await config(admin);
    return c ? rep({ public_key: c.public_key }) : rep({ error: 'not_configured' }, 503);
  }

  if (body?.action === 'send') {
    const auto = (req.headers.get('x-auto-token') || '').trim();
    const c = await config(admin);
    if (!c) return rep({ error: 'not_configured' }, 503);
    if (!auto || !same(auto, String(c.auto_token || ''))) return rep({ error: 'unauthorized' }, 401);
    const { data: targets, error } = await admin.rpc('push_targets');
    if (error) return rep({ error: 'targets' }, 500);
    webpush.setVapidDetails('https://agrivia.corsonservices.com', c.public_key, c.private_key);
    let sent = 0, removed = 0, failed = 0;
    for (const t of (targets || []).slice(0, 500)) {
      if (!ALLOWED.test(t.endpoint)) continue;
      const many = Number(t.nb) > 1;
      const payload = JSON.stringify({
        title: many ? `⏰ ${t.nb} travaux à faire` : '⏰ Travail à faire',
        body: `${t.first_title}. Ouvrez, puis touchez « Commencer » ou « Terminer ».`,
      });
      try {
        await webpush.sendNotification({ endpoint: t.endpoint, keys: { p256dh: t.p256dh, auth: t.auth } }, payload, { TTL: 1800, urgency: 'high', timeout: 8000 });
        sent++;
      } catch (e) {
        const code = Number((e as any)?.statusCode || 0);
        if (code === 404 || code === 410) { await admin.from('push_subscriptions').delete().eq('endpoint', t.endpoint); removed++; }
        else { failed++; console.warn('push', code, String((e as any)?.message || '').slice(0, 120)); }
      }
    }
    console.log('task-push', JSON.stringify({ sent, removed, failed }));
    return rep({ sent, removed, failed });
  }

  return rep({ error: 'action' }, 400);
});
