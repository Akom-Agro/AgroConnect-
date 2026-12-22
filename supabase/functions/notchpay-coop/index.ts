// Edge Function DulyAgrivia — notchpay-coop (lot 94)
// Paiement en ligne d'une commande de VENTE GROUPÉE (Notch Pay). Montant lu en base, jamais envoyé par le navigateur.
// Actions : coop_pay (crée le paiement, renvoie l'adresse de la page Notch) et coop_verify (vérifie à la demande / au retour).
import { createClient } from 'npm:@supabase/supabase-js@2';

const CORS = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type', 'Access-Control-Allow-Methods': 'POST, OPTIONS' };
const json = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { ...CORS, 'Content-Type': 'application/json' } });
const SITE = 'https://agrivia.corsonservices.com';
const NOTCH = 'https://api.notchpay.co';
function notchKey(): string {
  const pub = Deno.env.get('NOTCHPAY_PUBLIC_KEY') || '';
  if (pub) return pub;
  for (const n of ['NOTCHPAY_KEY', 'NOTCHPAY_SECRET_KEY']) { const v = Deno.env.get(n) || ''; if (v.startsWith('pk_')) return v; }
  return '';
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS });
  if (req.method !== 'POST') return json({ error: 'Méthode non autorisée' }, 405);
  try {
    const url = Deno.env.get('SUPABASE_URL')!;
    const userClient = createClient(url, Deno.env.get('SUPABASE_ANON_KEY')!, { global: { headers: { Authorization: req.headers.get('Authorization') || '' } } });
    const { data: u } = await userClient.auth.getUser();
    if (!u?.user) return json({ error: 'Non connecté' }, 401);
    const admin = createClient(url, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);
    const secret = notchKey();
    const body = await req.json().catch(() => ({}));
    const { data: prof } = await admin.from('profiles').select('role, full_name, phone').eq('id', u.user.id).maybeSingle();
    const { data: gw } = await admin.from('payment_gateway_config').select('live_enabled').eq('id', 1).maybeSingle();
    const isSuper = prof?.role === 'super_admin';
    if (body.action !== 'coop_pay' && body.action !== 'coop_verify') return json({ error: 'Action inconnue' }, 400);

    const oid = String(body.order_id || '');
    if (!/^[0-9a-f-]{36}$/.test(oid)) return json({ error: 'Commande invalide' }, 400);
    const { data: o } = await admin.from('coop_orders').select('id,buyer_id,status,payment_status,gross_amount,created_at').eq('id', oid).maybeSingle();
    if (!o || o.buyer_id !== u.user.id) return json({ error: 'Commande introuvable' }, 404);

    if (body.action === 'coop_verify') {
      if (o.payment_status === 'paye') return json({ ok: true, state: 'successful' });
      if (!secret) return json({ error: 'Passerelle non configurée.' }, 503);
      const { data: sp } = await admin.from('coop_payments').select('*').eq('order_id', o.id).eq('status', 'pending').not('provider_reference', 'is', null).order('created_at', { ascending: false }).limit(1).maybeSingle();
      if (!sp) return json({ ok: true, state: 'none' });
      const r = await fetch(`${NOTCH}/payments/${encodeURIComponent(sp.provider_reference)}`, { headers: { Authorization: secret, Accept: 'application/json' } });
      const v: any = await r.json().catch(() => ({}));
      const t = v?.transaction || v; const st = String(t?.status || '').toLowerCase();
      if (!r.ok) return json({ ok: true, state: 'pending' });
      if (['complete', 'completed', 'success', 'successful'].includes(st)) {
        const paid = Number(t?.amount ?? 0);
        if (paid && Math.abs(paid - Number(sp.amount)) > 0.5) { await admin.from('audit_logs').insert({ user_id: u.user.id, action: 'notchpay_amount_mismatch', table_name: 'coop_payments', record_id: sp.id, details: { expected: sp.amount, got: paid } }); return json({ ok: true, state: 'pending' }); }
        const { data: res } = await admin.rpc('coop_mark_paid_system', { p_order: o.id, p_ref: sp.provider_reference, p_amount: sp.amount });
        if (res === 'ok' || res === 'deja_paye') { await admin.from('coop_payments').update({ status: 'successful', updated_at: new Date().toISOString() }).eq('id', sp.id); return json({ ok: true, state: 'successful' }); }
        return json({ ok: true, state: 'pending', detail: String(res) });
      }
      if (['failed', 'canceled', 'cancelled', 'expired'].includes(st)) { await admin.from('coop_payments').update({ status: st === 'failed' ? 'failed' : 'cancelled', updated_at: new Date().toISOString() }).eq('id', sp.id); return json({ ok: true, state: st === 'failed' ? 'failed' : 'cancelled' }); }
      return json({ ok: true, state: 'pending' });
    }

    if (!gw?.live_enabled && !isSuper) return json({ error: 'Le paiement en ligne n’est pas encore ouvert.' }, 403);
    if (!secret) return json({ error: 'Passerelle non configurée : la clé PUBLIQUE Notch Pay (pk_…) est absente.' }, 503);
    if (o.status !== 'cree' || o.payment_status !== 'a_payer') return json({ error: 'Cette commande ne peut plus être payée.' }, 400);
    if (Date.now() - new Date(o.created_at).getTime() > 24 * 3600 * 1000) return json({ error: 'Cette commande a plus de 24 h : les kilos ne sont plus réservés. Passez une nouvelle commande.' }, 400);
    const amt = Number(o.gross_amount);
    if (!(amt > 0)) return json({ error: 'Montant invalide' }, 500);
    await admin.from('coop_payments').update({ status: 'cancelled', updated_at: new Date().toISOString() }).eq('order_id', o.id).eq('status', 'pending');
    const { data: au2 } = await admin.auth.admin.getUserById(u.user.id);
    const em = au2?.user?.email || '';
    const mail = em && !/@(ouvrier|producteur)\.(agrivia|dulyagrivia)\.app$/.test(em) ? em : `client.${u.user.id.slice(0, 8)}@corsonservices.com`;
    const { data: pay, error: pe } = await admin.from('coop_payments').insert({ order_id: o.id, user_id: u.user.id, amount: amt, currency: 'XAF' }).select('id').single();
    if (pe || !pay) { console.error('coop_payments_insert_failed', pe?.message); return json({ error: 'Enregistrement impossible' }, 400); }
    const rs = await fetch(`${NOTCH}/payments`, { method: 'POST', headers: { Authorization: secret, 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify({ amount: amt, currency: 'XAF', reference: `coop-${pay.id}`, description: 'Vente groupée Duly Agrivia', callback: `${SITE}/?paiement=groupee&commande=${o.id}`,
        customer: { name: prof?.full_name || 'Client', email: mail, phone: prof?.phone || undefined } }) });
    const ro: any = await rs.json().catch(() => ({}));
    if (!rs.ok) { await admin.from('coop_payments').update({ status: 'failed' }).eq('id', pay.id); console.error('notchpay_coop_refused', rs.status, JSON.stringify(ro).slice(0, 500)); return json({ error: 'Notch Pay a refusé la création du paiement.', detail: `HTTP ${rs.status} — ${String(ro?.message || ro?.error || '').slice(0, 200)}` }, 502); }
    const nref = ro?.transaction?.reference || ro?.reference || null;
    await admin.from('coop_payments').update({ provider_reference: nref }).eq('id', pay.id);
    const lk = ro?.authorization_url || ro?.transaction?.authorization_url || null;
    if (!lk) return json({ error: 'Lien de paiement non reçu', detail: 'authorization_url absent' }, 502);
    return json({ ok: true, authorization_url: lk });
  } catch (e) {
    console.error('notchpay_coop_exception', String((e as Error)?.message || e).slice(0, 300));
    return json({ error: 'Erreur serveur' }, 500);
  }
});
