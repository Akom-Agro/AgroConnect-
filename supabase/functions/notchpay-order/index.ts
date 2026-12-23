// Edge Function DulyAgrivia — notchpay-order (lot 101, complété au lot 142)
// Paiement des commandes du marché et des ventes groupées : avance, complément (accord d'appel d'offres), puis solde.
// Montants lus en base, jamais envoyés par le navigateur.
import { createClient } from 'npm:@supabase/supabase-js@2';

const CORS = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type', 'Access-Control-Allow-Methods': 'POST, OPTIONS' };
const json = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { ...CORS, 'Content-Type': 'application/json' } });
const SITE = 'https://agrivia.corsonservices.com';
const NOTCH = 'https://api.notchpay.co';
const KINDS = {
  market: { orders: 'market_orders', payments: 'market_payments', rpc: 'market_mark_paid_system', prefix: 'market', back: 'marche', label: 'marché' },
  coop: { orders: 'coop_orders', payments: 'coop_payments', rpc: 'coop_mark_paid_system', prefix: 'coop', back: 'groupee', label: 'vente groupée' },
} as const;
const DONE = ['complete', 'completed', 'success', 'successful'];
const DEAD = ['failed', 'canceled', 'cancelled', 'expired'];
// Argent reçu mais non appliqué à la commande (le super administrateur est prévenu par la base).
const NOT_APPLIED = ['doublon_a_rembourser', 'etat_incompatible', 'montant_different', 'stock_indisponible'];
function notchKey(): string {
  const pub = (Deno.env.get('NOTCHPAY_PUBLIC_KEY') || '').trim();
  if (pub) return pub;
  for (const n of ['NOTCHPAY_KEY', 'NOTCHPAY_SECRET_KEY']) { const v = (Deno.env.get(n) || '').trim(); if (v.startsWith('pk_')) return v; }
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
    const m = /^(market|coop)_(pay|verify)$/.exec(String(body.action || ''));
    if (!m) return json({ error: 'Action inconnue' }, 400);
    const K = KINDS[m[1] as 'market' | 'coop'];
    const oid = String(body.order_id || '');
    if (!/^[0-9a-f-]{36}$/.test(oid)) return json({ error: 'Commande invalide' }, 400);
    const { data: o } = await admin.from(K.orders).select('id,buyer_id,status,payment_status,gross_amount,deposit_amount,created_at' + (m[1] === 'market' ? ',origin,first_due_at,second_amount,second_paid_at,ready_at' : '')).eq('id', oid).maybeSingle() as { data: any };
    if (!o || o.buyer_id !== u.user.id) return json({ error: 'Commande introuvable' }, 404);

    // Interroge Notch Pay pour un paiement (même remplacé par un plus récent) et l'applique s'il est terminé.
    const check = async (sp: any): Promise<string> => {
      const r = await fetch(`${NOTCH}/payments/${encodeURIComponent(sp.provider_reference)}`, { headers: { Authorization: secret, Accept: 'application/json' } });
      const v: any = await r.json().catch(() => ({}));
      const t = v?.transaction || v; const st = String(t?.status || '').toLowerCase();
      if (!r.ok) return 'pending';
      const set = (status: string) => admin.from(K.payments).update({ status, updated_at: new Date().toISOString() }).eq('id', sp.id);
      if (DONE.includes(st)) {
        const paid = Number(t?.amount ?? 0);
        if (paid && Math.abs(paid - Number(sp.amount)) > 0.5) {
          await admin.from('audit_logs').insert({ user_id: u.user.id, action: 'notchpay_amount_mismatch', table_name: K.payments, record_id: sp.id, details: { expected: sp.amount, got: paid } });
          await admin.rpc('_alert_unapplied_payment', { p_table: K.orders, p_order: oid, p_ref: sp.provider_reference, p_amount: Math.round(paid), p_reason: 'montant_different' });
          return 'pending';
        }
        const { data: res } = await admin.rpc(K.rpc, { p_order: oid, p_ref: sp.provider_reference, p_amount: sp.amount });
        if (res === 'ok' || res === 'deja_paye') { await set('successful'); return 'successful'; }
        if (NOT_APPLIED.includes(String(res))) { await set('successful'); return 'refund_due'; }
        await admin.from('audit_logs').insert({ user_id: u.user.id, action: K.prefix + '_payment_not_applied', table_name: K.payments, record_id: sp.id, details: { result: res } });
        return 'pending';
      }
      if (DEAD.includes(st) && sp.status === 'pending') { const s = st === 'failed' ? 'failed' : 'cancelled'; await set(s); return s; }
      return 'pending';
    };
    // Tous les paiements non soldés, y compris les anciens : leur page Notch peut encore avoir été réglée.
    const unsettled = async () => (await admin.from(K.payments).select('*').eq('order_id', oid).in('status', ['pending', 'cancelled', 'failed']).not('provider_reference', 'is', null).order('created_at', { ascending: false }).limit(6)).data || [];
    const checkAll = async () => {
      let received = false, extra = false, current: string | null = null;
      for (const sp of await unsettled()) {
        const r = await check(sp);
        if (r === 'successful') received = true;
        else if (r === 'refund_due') extra = true;
        else if (sp.status === 'pending' && !current) current = r;
      }
      return { received, extra, current };
    };

    if (m[2] === 'verify') {
      const paidAlready = o.payment_status === 'paye';
      if (!secret) return paidAlready ? json({ ok: true, state: 'successful' }) : json({ error: 'Passerelle non configurée.' }, 503);
      const c = await checkAll();
      const state = c.extra ? 'refund_due' : c.received || paidAlready ? 'successful' : c.current ?? (o.payment_status === 'avance' ? 'successful' : 'none');
      return json({ ok: true, state });
    }

    const { data: prof } = await admin.from('profiles').select('role, full_name, phone').eq('id', u.user.id).maybeSingle();
    const { data: gw } = await admin.from('payment_gateway_config').select('live_enabled').eq('id', 1).maybeSingle();
    if (!gw?.live_enabled && prof?.role !== 'super_admin') return json({ error: 'Le paiement en ligne n’est pas encore ouvert.' }, 403);
    if (!secret) return json({ error: 'Passerelle non configurée : la clé PUBLIQUE Notch Pay (pk_…) est absente.' }, 503);
    const first = o.status === 'cree' && o.payment_status === 'a_payer';
    const balance = o.status === 'avance_payee' && o.payment_status === 'avance';
    if (!first && !balance) return json({ error: 'Cette commande ne peut plus être payée.' }, 400);
    const tender = o.origin === 'appel_offres';
    if (first && tender && Date.now() > new Date(o.first_due_at).getTime()) return json({ error: 'Le délai pour payer l’avance est dépassé : l’accord est annulé.' }, 400);
    if (first && !tender && Date.now() - new Date(o.created_at).getTime() > 24 * 3600 * 1000) return json({ error: 'Cette commande a plus de 24 h : le stock n’est plus réservé. Passez une nouvelle commande.' }, 400);
    const dep = o.deposit_amount === null ? null : Number(o.deposit_amount);
    // Accord d'appel d'offres : tant que la récolte n'est pas prête, on demande d'abord le complément d'avance.
    const topup = balance && tender && o.second_amount !== null && !o.second_paid_at && !o.ready_at;
    const amt = topup ? Number(o.second_amount) : balance ? Number(o.gross_amount) - Number(dep) : (dep ?? Number(o.gross_amount));
    if (!(amt > 0)) return json({ error: 'Montant invalide' }, 500);
    const part = topup ? 'Complément d’avance' : balance ? 'Solde' : dep !== null ? 'Avance' : 'Paiement';
    // Avant d'ouvrir un nouveau paiement : un ancien a peut-être déjà été réglé.
    const before = await checkAll();
    if (before.received || before.extra) return json({ error: 'Un paiement a déjà été reçu pour cette commande. Actualisez la page.' }, 409);
    await admin.from(K.payments).update({ status: 'cancelled', updated_at: new Date().toISOString() }).eq('order_id', oid).eq('status', 'pending');
    const { data: au } = await admin.auth.admin.getUserById(u.user.id);
    const em = au?.user?.email || '';
    const mail = em && !/@(ouvrier|producteur)\.(agrivia|dulyagrivia)\.app$/.test(em) ? em : `client.${u.user.id.slice(0, 8)}@corsonservices.com`;
    const { data: pay, error: pe } = await admin.from(K.payments).insert({ order_id: oid, user_id: u.user.id, amount: amt, currency: 'XAF' }).select('id').single();
    if (pe || !pay) { console.error('order_payment_insert_failed', pe?.message); return json({ error: 'Enregistrement impossible' }, 400); }
    const rs = await fetch(`${NOTCH}/payments`, { method: 'POST', headers: { Authorization: secret, 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify({ amount: amt, currency: 'XAF', reference: `${K.prefix}-${pay.id}`, description: `${part} commande ${K.label} Duly Agrivia`, callback: `${SITE}/?paiement=${K.back}&commande=${oid}`,
        customer: { name: prof?.full_name || 'Client', email: mail, phone: prof?.phone || undefined } }) });
    const ro: any = await rs.json().catch(() => ({}));
    if (!rs.ok) { await admin.from(K.payments).update({ status: 'failed' }).eq('id', pay.id); console.error('notchpay_order_refused', rs.status, JSON.stringify(ro).slice(0, 500)); return json({ error: 'Notch Pay a refusé la création du paiement.', detail: `HTTP ${rs.status} — ${String(ro?.message || ro?.error || '').slice(0, 200)}` }, 502); }
    await admin.from(K.payments).update({ provider_reference: ro?.transaction?.reference || ro?.reference || null }).eq('id', pay.id);
    const lk = ro?.authorization_url || ro?.transaction?.authorization_url || null;
    if (!lk) return json({ error: 'Lien de paiement non reçu', detail: 'authorization_url absent' }, 502);
    return json({ ok: true, authorization_url: lk });
  } catch (e) {
    console.error('notchpay_order_exception', String((e as Error)?.message || e).slice(0, 300));
    return json({ error: 'Erreur serveur' }, 500);
  }
});
