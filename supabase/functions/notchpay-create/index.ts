// Edge Function DulyAgrivia — notchpay-create (V4-1 partie 2)
// Crée un paiement Notch Pay pour l'abonnement PRO. Le MONTANT est lu côté serveur dans pricing_config
// (jamais envoyé par le navigateur). Les clés Notch Pay ne vivent que dans les secrets de la fonction.
import { createClient } from 'npm:@supabase/supabase-js@2';

const CORS = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type', 'Access-Control-Allow-Methods': 'POST, OPTIONS' };
const json = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { ...CORS, 'Content-Type': 'application/json' } });
const SITE = 'https://agrivia.corsonservices.com';
const NOTCH = 'https://api.notchpay.co';

// Notch Pay : la clé PUBLIQUE (pk_...) va dans l'en-tête Authorization ; la clé privée (sk_...) n'est utilisée que pour X-Grant.
function notchKey(): string {
  const pub = Deno.env.get('NOTCHPAY_PUBLIC_KEY') || '';
  if (pub) return pub;
  for (const n of ['NOTCHPAY_KEY', 'NOTCHPAY_SECRET_KEY']) { const v = Deno.env.get(n) || ''; if (v.startsWith('pk_')) return v; }
  return '';
}

// Argent reçu mais non appliqué à la commande (le super administrateur est prévenu par la base).
const NOT_APPLIED = ['doublon_a_rembourser', 'etat_incompatible', 'montant_different', 'stock_indisponible', 'expiree_a_rembourser'];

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
    if (body.action === 'status') return json({ ok: true, configured: !!(secret || Deno.env.get('NOTCHPAY_KEY') || Deno.env.get('NOTCHPAY_SECRET_KEY')), live_enabled: !!gw?.live_enabled, can_test: isSuper });
    // Vérification à la demande (au retour de Notch Pay, ou bouton « Vérifier mon paiement ») : filet de sécurité si le webhook tarde.
    if (body.action === 'verify') {
      if (!secret) return json({ error: 'Passerelle non configurée.' }, 503);
      // Toutes les demandes en attente sont vérifiées (une ancienne page a pu être réglée), pas seulement la dernière.
      const { data: list } = await admin.from('payment_intents').select('*').eq('user_id', u.user.id).eq('provider', 'notchpay').not('provider_reference', 'is', null).order('created_at', { ascending: false }).limit(5);
      if (!list?.length) return json({ ok: true, state: 'none' });
      let done = false, latest: string | null = null;
      for (const it of list) {
        let state = String(it.status);
        if (it.status === 'pending') {
          const r = await fetch(`${NOTCH}/payments/${encodeURIComponent(it.provider_reference)}`, { headers: { Authorization: secret, Accept: 'application/json' } });
          const v: any = await r.json().catch(() => ({}));
          const t = v?.transaction || v;
          const st = String(t?.status || '').toLowerCase();
          if (!r.ok) console.error('notchpay_verify_failed', r.status, JSON.stringify(v).slice(0, 300));
          else if (['complete', 'completed', 'success', 'successful'].includes(st)) {
            const paid = Number(t?.amount ?? 0);
            if (paid && Math.abs(paid - Number(it.amount)) > 0.5) await admin.from('audit_logs').insert({ user_id: u.user.id, action: 'notchpay_amount_mismatch', table_name: 'payment_intents', record_id: it.id, details: { expected: it.amount, got: paid } });
            else {
              const { error: ue } = await admin.from('payment_intents').update({ status: 'successful' }).eq('id', it.id).eq('status', 'pending');
              if (!ue) { state = 'successful'; done = true; }
            }
          } else if (['failed', 'canceled', 'cancelled', 'expired'].includes(st)) {
            state = st === 'failed' ? 'failed' : 'cancelled';
            await admin.from('payment_intents').update({ status: state }).eq('id', it.id).eq('status', 'pending');
          }
        }
        latest ??= state;
      }
      return json({ ok: true, state: done ? 'successful' : latest });
    }
    // ---- Boutique : paiement en ligne d'une commande (montant lu en base, jamais envoyé par le navigateur) ----
    if (body.action === 'shop_pay' || body.action === 'shop_verify') {
      const oid = String(body.order_id || '');
      if (!/^[0-9a-f-]{36}$/.test(oid)) return json({ error: 'Commande invalide' }, 400);
      const { data: o } = await admin.from('shop_orders').select('id,buyer_id,status,payment_status,gross_amount,created_at').eq('id', oid).maybeSingle();
      if (!o || o.buyer_id !== u.user.id) return json({ error: 'Commande introuvable' }, 404);
      // Vérifie tous les paiements non soldés de la commande, y compris les anciens dont la page a pu être réglée.
      const checkAll = async () => {
        let received = false, extra = false, current: string | null = null;
        const { data: list } = await admin.from('shop_payments').select('*').eq('order_id', o.id).in('status', ['pending', 'cancelled', 'failed']).not('provider_reference', 'is', null).order('created_at', { ascending: false }).limit(6);
        for (const sp of list || []) {
          const r = await fetch(`${NOTCH}/payments/${encodeURIComponent(sp.provider_reference)}`, { headers: { Authorization: secret, Accept: 'application/json' } });
          const v: any = await r.json().catch(() => ({}));
          const t = v?.transaction || v; const st = String(t?.status || '').toLowerCase();
          const set = (status: string) => admin.from('shop_payments').update({ status, updated_at: new Date().toISOString() }).eq('id', sp.id);
          let state = 'pending';
          if (r.ok && ['complete', 'completed', 'success', 'successful'].includes(st)) {
            const paid = Number(t?.amount ?? 0);
            if (paid && Math.abs(paid - Number(sp.amount)) > 0.5) {
              await admin.from('audit_logs').insert({ user_id: u.user.id, action: 'notchpay_amount_mismatch', table_name: 'shop_payments', record_id: sp.id, details: { expected: sp.amount, got: paid } });
              await admin.rpc('_alert_unapplied_payment', { p_table: 'shop_orders', p_order: o.id, p_ref: sp.provider_reference, p_amount: Math.round(paid), p_reason: 'montant_different' });
            } else {
              const { data: res } = await admin.rpc('shop_mark_paid_system', { p_order: o.id, p_ref: sp.provider_reference, p_amount: sp.amount });
              if (res === 'ok' || res === 'deja_paye') { await set('successful'); received = true; }
              // Argent reçu mais non applicable : noté comme reçu, le remboursement est à faire.
              else if (NOT_APPLIED.includes(String(res))) { await set('successful'); extra = true; }
            }
          } else if (r.ok && sp.status === 'pending' && ['failed', 'canceled', 'cancelled', 'expired'].includes(st)) {
            state = st === 'failed' ? 'failed' : 'cancelled';
            await set(state);
          }
          if (sp.status === 'pending' && !current) current = state;
        }
        return { received, extra, current };
      };
      if (body.action === 'shop_verify') {
        const paidAlready = o.payment_status === 'paye';
        if (!secret) return paidAlready ? json({ ok: true, state: 'successful' }) : json({ error: 'Passerelle non configurée.' }, 503);
        const c = await checkAll();
        return json({ ok: true, state: c.extra ? 'refund_due' : c.received || paidAlready ? 'successful' : c.current ?? 'none' });
      }
      if (!gw?.live_enabled && !isSuper) return json({ error: 'Le paiement en ligne n’est pas encore ouvert.' }, 403);
      if (!secret) return json({ error: 'Passerelle non configurée : la clé PUBLIQUE Notch Pay (pk_…) est absente.' }, 503);
      if (o.status !== 'cree' || o.payment_status !== 'a_payer') return json({ error: 'Cette commande ne peut plus être payée.' }, 400);
      if (Date.now() - new Date(o.created_at).getTime() > 24 * 3600 * 1000) return json({ error: 'Cette commande a plus de 24 heures. Passez une nouvelle commande.' }, 400);
      const amt = Number(o.gross_amount);
      if (!(amt > 0)) return json({ error: 'Montant invalide' }, 500);
      // Avant d'ouvrir un nouveau paiement : un ancien a peut-être déjà été réglé.
      const before = await checkAll();
      if (before.received || before.extra) return json({ error: 'Un paiement a déjà été reçu pour cette commande. Actualisez la page.' }, 409);
      // Un seul paiement en attente à la fois : les anciens sont clos.
      await admin.from('shop_payments').update({ status: 'cancelled', updated_at: new Date().toISOString() }).eq('order_id', o.id).eq('status', 'pending');
      const { data: au2 } = await admin.auth.admin.getUserById(u.user.id);
      const em = au2?.user?.email || '';
      const mail = em && !/@(ouvrier|producteur)\.(agrivia|dulyagrivia)\.app$/.test(em) ? em : `client.${u.user.id.slice(0, 8)}@corsonservices.com`;
      const { data: pay, error: pe } = await admin.from('shop_payments').insert({ order_id: o.id, user_id: u.user.id, amount: amt, currency: 'XAF' }).select('id').single();
      if (pe || !pay) { console.error('shop_payments_insert_failed', pe?.message); return json({ error: pe?.message || 'Enregistrement impossible' }, 400); }
      const rs = await fetch(`${NOTCH}/payments`, { method: 'POST', headers: { Authorization: secret, 'Content-Type': 'application/json', Accept: 'application/json' },
        body: JSON.stringify({ amount: amt, currency: 'XAF', reference: `shop-${pay.id}`, description: 'Commande boutique Duly Agrivia', callback: `${SITE}/?paiement=boutique&commande=${o.id}`,
          customer: { name: prof?.full_name || 'Client', email: mail, phone: prof?.phone || undefined } }) });
      const ro: any = await rs.json().catch(() => ({}));
      if (!rs.ok) { await admin.from('shop_payments').update({ status: 'failed' }).eq('id', pay.id); console.error('notchpay_shop_refused', rs.status, JSON.stringify(ro).slice(0, 500)); return json({ error: 'Notch Pay a refusé la création du paiement.', detail: `HTTP ${rs.status} — ${String(ro?.message || ro?.error || '').slice(0, 200)}` }, 502); }
      const nref = ro?.transaction?.reference || ro?.reference || null;
      await admin.from('shop_payments').update({ provider_reference: nref }).eq('id', pay.id);
      const lk = ro?.authorization_url || ro?.transaction?.authorization_url || null;
      if (!lk) return json({ error: 'Lien de paiement non reçu', detail: 'authorization_url absent' }, 502);
      return json({ ok: true, authorization_url: lk });
    }
    // Ancien paiement du marché, remplacé par notchpay-order (avance puis solde). Fermé au lot 113.
    if (body.action === 'market_pay' || body.action === 'market_verify') return json({ error: 'Cette version de l’application est ancienne. Actualisez la page.' }, 410);
    // Tant que le paiement réel n'est pas ouvert au public, seul le super admin peut tester (clés sandbox).
    if (!gw?.live_enabled && !isSuper) return json({ error: 'Le paiement en ligne n’est pas encore ouvert.' }, 403);
    if (!secret) return json({ error: 'Passerelle non configurée : la clé PUBLIQUE Notch Pay (pk_…) est absente. Ajoutez le secret NOTCHPAY_PUBLIC_KEY.' }, 503);

    const period = body.period === 'annuel' ? 'annuel' : 'mensuel';
    // Zone tarifaire décidée CÔTÉ SERVEUR d'après le pays du profil (le navigateur ne choisit pas). Seul le super admin peut forcer une zone pour tester.
    const norm = (x: string) => x.normalize('NFD').replace(/[\u0300-\u036f]/g, '').trim().toLowerCase();
    const LOCAL = ['cameroun', 'cameroon', 'gabon', 'congo', 'tchad', 'chad', 'centrafrique', 'republique centrafricaine', 'rca', 'guinee equatoriale', 'equatorial guinea'];
    const { data: cp } = await admin.from('profiles').select('country').eq('id', u.user.id).maybeSingle();
    const derived = !cp?.country || LOCAL.includes(norm(String(cp.country))) ? 'local' : 'intl';
    const zone = isSuper && (body.zone === 'intl' || body.zone === 'local') ? body.zone : derived;
    const { data: pr } = await admin.from('pricing_config').select('*').eq('id', 1).single();
    if (!pr) return json({ error: 'Tarifs introuvables' }, 500);
    const amount = Number(zone === 'local' ? (period === 'mensuel' ? pr.monthly_amount : pr.annual_amount) : (period === 'mensuel' ? pr.monthly_amount_intl : pr.annual_amount_intl));
    const rawCur = String(zone === 'local' ? pr.currency : pr.currency_intl).toUpperCase();
    const currency = rawCur === 'FCFA' ? 'XAF' : rawCur;
    if (!(amount > 0)) return json({ error: 'Tarif invalide' }, 500);

    const { data: au } = await admin.auth.admin.getUserById(u.user.id);
    const email = au?.user?.email || '';
    const realEmail = email && !/@(ouvrier|producteur)\.(agrivia|dulyagrivia)\.app$/.test(email) ? email : `client.${u.user.id.slice(0, 8)}@corsonservices.com`;

    const { data: intent, error: ie } = await admin.from('payment_intents').insert({
      user_id: u.user.id, provider: 'notchpay', purpose: 'abonnement_pro', amount, currency: rawCur === 'FCFA' ? 'FCFA' : rawCur,
      status: 'pending', period, idempotency_key: crypto.randomUUID(),
    }).select('id').single();
    if (ie || !intent) return json({ error: ie?.message || 'Enregistrement impossible' }, 400);

    const resp = await fetch(`${NOTCH}/payments`, {
      method: 'POST',
      headers: { Authorization: secret, 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify({
        amount, currency, reference: intent.id, description: `Abonnement PRO Duly Agrivia (${period})`,
        callback: `${SITE}/?paiement=retour`,
        customer: { name: prof?.full_name || 'Client', email: realEmail, phone: prof?.phone || undefined },
      }),
    });
    const out: any = await resp.json().catch(() => ({}));
    if (!resp.ok) {
      await admin.from('payment_intents').update({ status: 'failed' }).eq('id', intent.id);
      // Diagnostic (sans secret) : statut HTTP + message renvoyé par Notch Pay.
      console.error('notchpay_create_refused', resp.status, JSON.stringify(out).slice(0, 500));
      return json({ error: 'Notch Pay a refusé la création du paiement.', detail: `HTTP ${resp.status} — ${String(out?.message || out?.error || '').slice(0, 200)}` }, 502);
    }
    const ref = out?.transaction?.reference || out?.reference || null;
    await admin.from('payment_intents').update({ provider_reference: ref }).eq('id', intent.id);
    const link = out?.authorization_url || out?.transaction?.authorization_url || null;
    if (!link) return json({ error: 'Lien de paiement non reçu', detail: 'authorization_url absent' }, 502);
    return json({ ok: true, authorization_url: link, intent_id: intent.id });
  } catch (e) {
    console.error('notchpay_create_exception', String((e as Error)?.message || e).slice(0, 300));
    return json({ error: 'Erreur serveur' }, 500);
  }
});
