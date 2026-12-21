// Edge Function DulyAgrivia — cfe-sender (V4-9). Envoie au CFE (Corson Finance Engine) les faits du journal cfe_outbox.
// Sécurité : super admin (JWT) OU appel automatique interne (jeton généré en base, comparé en temps constant ; verify_jwt désactivé car la fonction s'authentifie elle-même) ; ne fait RIEN si l'interrupteur cfe_config.envoi_actif est éteint ;
// signature HMAC-SHA256 « t=<unix>,v1=<hex> » sur « <t>.<corps brut> » (format imposé par la fonction events du CFE).
// Secrets (jamais dans le code ni dans le chat) : CFE_EVENTS_URL, CFE_SECRET_DULYAGRIVIA.
import { createClient } from 'npm:@supabase/supabase-js@2';

const CORS = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type', 'Access-Control-Allow-Methods': 'POST, OPTIONS' };
const rep = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { ...CORS, 'Content-Type': 'application/json' } });
async function hmacHex(secret: string, msg: string) {
  const k = await crypto.subtle.importKey('raw', new TextEncoder().encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  return Array.from(new Uint8Array(await crypto.subtle.sign('HMAC', k, new TextEncoder().encode(msg)))).map((b) => b.toString(16).padStart(2, '0')).join('');
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS });
  if (req.method !== 'POST') return rep({ error: 'method' }, 405);
  const url = Deno.env.get('SUPABASE_URL')!;
  const admin = createClient(url, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: { persistSession: false } });

  // Deux entrées possibles : (1) appel automatique interne avec le jeton de la base ; (2) super admin connecté (bouton de secours).
  const auto = (req.headers.get('x-auto-token') || '').trim();
  let actor: string | null = null;
  if (auto) {
    const { data: sec } = await admin.from('cfe_auto_secret').select('token').eq('id', 1).maybeSingle();
    const exp = String(sec?.token || '');
    let d = auto.length ^ exp.length;
    for (let i = 0; i < Math.min(auto.length, exp.length); i++) d |= auto.charCodeAt(i) ^ exp.charCodeAt(i);
    if (!exp || d !== 0) return rep({ error: 'unauthorized' }, 401);
  } else {
    const token = (req.headers.get('authorization') || '').replace(/^Bearer\s+/i, '');
    const { data: u } = await admin.auth.getUser(token);
    if (!u?.user) return rep({ error: 'unauthorized' }, 401);
    const { data: prof } = await admin.from('profiles').select('role').eq('id', u.user.id).maybeSingle();
    if (prof?.role !== 'super_admin') return rep({ error: 'forbidden' }, 403);
    actor = u.user.id;
  }

  const { data: cfg } = await admin.from('cfe_config').select('envoi_actif').eq('id', 1).maybeSingle();
  if (!cfg?.envoi_actif) return rep({ envoyes: 0, raison: 'interrupteur_eteint' });

  const cfeUrl = Deno.env.get('CFE_EVENTS_URL') || '';
  const secret = Deno.env.get('CFE_SECRET_DULYAGRIVIA') || '';
  if (!/^https:\/\//.test(cfeUrl) || !secret) return rep({ error: 'not_configured' }, 503);

  const { data: faits } = await admin.from('cfe_outbox').select('*').in('status', ['a_envoyer', 'echec']).lt('attempts', 10).order('created_at').limit(20);
  let envoyes = 0, echecs = 0;
  for (const f of faits || []) {
    const body = JSON.stringify({ event_id: f.id, platform: 'DULYAGRIVIA', type: f.event_type, schema_version: f.schema_version, occurred_at: f.occurred_at, idempotency_key: f.idempotency_key, data: f.payload });
    const t = Math.floor(Date.now() / 1000);
    const sig = await hmacHex(secret, `${t}.${body}`);
    let ok = false, err = '', statut: string | null = null;
    try {
      const r = await fetch(cfeUrl, { method: 'POST', headers: { 'Content-Type': 'application/json', 'x-cfe-platform': 'DULYAGRIVIA', 'x-cfe-signature': `t=${t},v1=${sig}`, 'x-cfe-idempotency-key': f.idempotency_key }, body });
      const j = await r.json().catch(() => ({}));
      if (r.status === 200 && (j.status === 'accepted' || j.status === 'duplicate')) { ok = true; statut = String(j.statut ?? ''); } else err = `http_${r.status}_${String(j.error ?? '')}${j.reason ? '_' + String(j.reason) : ''}`.slice(0, 120);
    } catch (_) { err = 'reseau'; }
    if (ok) { envoyes++; await admin.from('cfe_outbox').update({ status: 'envoye', sent_at: new Date().toISOString(), cfe_statut: statut, last_error: null, attempts: f.attempts + 1 }).eq('id', f.id); }
    else { echecs++; await admin.from('cfe_outbox').update({ status: 'echec', last_error: err, attempts: f.attempts + 1 }).eq('id', f.id); }
  }
  if (envoyes || echecs) await admin.from('audit_logs').insert({ user_id: actor, action: auto ? 'cfe_send_auto' : 'cfe_send', table_name: 'cfe_outbox', details: { envoyes, echecs } }).then(() => {}, () => {});
  return rep({ envoyes, echecs });
});
