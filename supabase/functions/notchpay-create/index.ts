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
      const { data: it } = await admin.from('payment_intents').select('*').eq('user_id', u.user.id).eq('provider', 'notchpay').not('provider_reference', 'is', null).order('created_at', { ascending: false }).limit(1).maybeSingle();
      if (!it) return json({ ok: true, state: 'none' });
      if (it.status === 'successful') return json({ ok: true, state: 'successful' });
      if (it.status !== 'pending') return json({ ok: true, state: it.status });
      const r = await fetch(`${NOTCH}/payments/${encodeURIComponent(it.provider_reference)}`, { headers: { Authorization: secret, Accept: 'application/json' } });
      const v: any = await r.json().catch(() => ({}));
      const t = v?.transaction || v;
      const st = String(t?.status || '').toLowerCase();
      if (!r.ok) { console.error('notchpay_verify_failed', r.status, JSON.stringify(v).slice(0, 300)); return json({ ok: true, state: 'pending' }); }
      if (['complete', 'completed', 'success', 'successful'].includes(st)) {
        const paid = Number(t?.amount ?? 0);
        if (paid && Math.abs(paid - Number(it.amount)) > 0.5) { await admin.from('audit_logs').insert({ user_id: u.user.id, action: 'notchpay_amount_mismatch', table_name: 'payment_intents', record_id: it.id, details: { expected: it.amount, got: paid } }); return json({ ok: true, state: 'pending' }); }
        const { error: ue } = await admin.from('payment_intents').update({ status: 'successful' }).eq('id', it.id).eq('status', 'pending');
        return json({ ok: true, state: ue ? 'pending' : 'successful' });
      }
      if (['failed', 'canceled', 'cancelled', 'expired'].includes(st)) {
        await admin.from('payment_intents').update({ status: st === 'failed' ? 'failed' : 'cancelled' }).eq('id', it.id).eq('status', 'pending');
        return json({ ok: true, state: st === 'failed' ? 'failed' : 'cancelled' });
      }
      return json({ ok: true, state: 'pending', notch_status: st });
    }
    // ---- Boutique : paiement en ligne d'une commande (montant lu en base, jamais envoyé par le navigateur) ----
    if (body.action === 'shop_pay' || body.action === 'shop_verify') {
      const oid = String(body.order_id || '');
      if (!/^[0-9a-f-]{36}$/.test(oid)) return json({ error: 'Commande invalide' }, 400);
      const { data: o } = await admin.from('shop_orders').select('id,buyer_id,status,payment_status,gross_amount,created_at').eq('id', oid).maybeSingle();
      if (!o || o.buyer_id !== u.user.id) return json({ error: 'Commande introuvable' }, 404);
      if (body.action === 'shop_verify') {
        if (o.payment_status === 'paye') return json({ ok: true, state: 'successful' });
        if (!secret) return json({ error: 'Passerelle non configurée.' }, 503);
        const { data: sp } = await admin.from('shop_payments').select('*').eq('order_id', o.id).eq('status', 'pending').not('provider_reference', 'is', null).order('created_at', { ascending: false }).limit(1).maybeSingle();
        if (!sp) return json({ ok: true, state: 'none' });
        const r = await fetch(`${NOTCH}/payments/${encodeURIComponent(sp.provider_reference)}`, { headers: { Authorization: secret, Accept: 'application/json' } });
        const v: any = await r.json().catch(() => ({}));
        const t = v?.transaction || v; const st = String(t?.status || '').toLowerCase();
        if (!r.ok) return json({ ok: true, state: 'pending' });
        if (['complete', 'completed', 'success', 'successful'].includes(st)) {
          const paid = Number(t?.amount ?? 0);
          if (paid && Math.abs(paid - Number(sp.amount)) > 0.5) { await admin.from('audit_logs').insert({ user_id: u.user.id, action: 'notchpay_amount_mismatch', table_name: 'shop_payments', record_id: sp.id, details: { expected: sp.amount, got: paid } }); return json({ ok: true, state: 'pending' }); }
          const { data: res } = await admin.rpc('shop_mark_paid_system', { p_order: o.id, p_ref: sp.provider_reference, p_amount: sp.amount });
          if (res === 'ok' || res === 'deja_paye') { await admin.from('shop_payments').update({ status: 'successful', updated_at: new Date().toISOString() }).eq('id', sp.id); return json({ ok: true, state: 'successful' }); }
          // Argent reçu mais commande annulée et non reprise : on enregistre le paiement, le remboursement est à faire.
          if (res === 'expiree_a_rembourser' || res === 'etat_incompatible') { await admin.from('shop_payments').update({ status: 'successful', updated_at: new Date().toISOString() }).eq('id', sp.id); return json({ ok: true, state: 'refund_due' }); }
          return json({ ok: true, state: 'pending', detail: String(res) });
        }
        if (['failed', 'canceled', 'cancelled', 'expired'].includes(st)) { await admin.from('shop_payments').update({ status: st === 'failed' ? 'failed' : 'cancelled', updated_at: new Date().toISOString() }).eq('id', sp.id); return json({ ok: true, state: st === 'failed' ? 'failed' : 'cancelled' }); }
        return json({ ok: true, state: 'pending' });
      }
      if (!gw?.live_enabled && !isSuper) return json({ error: 'Le paiement en ligne n’est pas encore ouvert.' }, 403);
      if (!secret) return json({ error: 'Passerelle non configurée : la clé PUBLIQUE Notch Pay (pk_…) est absente.' }, 503);
      if (o.status !== 'cree' || o.payment_status !== 'a_payer') return json({ error: 'Cette commande ne peut plus être payée.' }, 400);
      if (Date.now() - new Date(o.created_at).getTime() > 24 * 3600 * 1000) return json({ error: 'Cette commande a plus de 24 heures. Passez une nouvelle commande.' }, 400);
      const amt = Number(o.gross_amount);
      if (!(amt > 0)) return json({ error: 'Montant invalide' }, 500);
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
    // ---- Marché entre producteurs : paiement en ligne d'une commande (montant lu en base, jamais envoyé par le navigateur) ----
    if (body.action === 'market_pay' || body.action === 'market_verify') {
      const oid = String(body.order_id || '');
      if (!/^[0-9a-f-]{36}$/.test(oid)) return json({ error: 'Commande invalide' }, 400);
      const { data: o } = await admin.from('market_orders').select('id,buyer_id,status,payment_status,gross_amount,created_at').eq('id', oid).maybeSingle();
      if (!o || o.buyer_id !== u.user.id) return json({ error: 'Commande introuvable' }, 404);
      if (body.action === 'market_verify') {
        if (o.payment_status === 'paye') return json({ ok: true, state: 'successful' });
        if (!secret) return json({ error: 'Passerelle non configurée.' }, 503);
        const { data: sp } = await admin.from('market_payments').select('*').eq('order_id', o.id).eq('status', 'pending').not('provider_reference', 'is', null).order('created_at', { ascending: false }).limit(1).maybeSingle();
        if (!sp) return json({ ok: true, state: 'none' });
        const r = await fetch(`${NOTCH}/payments/${encodeURIComponent(sp.provider_reference)}`, { headers: { Authorization: secret, Accept: 'application/json' } });
        const v: any = await r.json().catch(() => ({}));
        const t = v?.transaction || v; const st = String(t?.status || '').toLowerCase();
        if (!r.ok) return json({ ok: true, state: 'pending' });
        if (['complete', 'completed', 'success', 'successful'].includes(st)) {
          const paid = Number(t?.amount ?? 0);
          if (paid && Math.abs(paid - Number(sp.amount)) > 0.5) { await admin.from('audit_logs').insert({ user_id: u.user.id, action: 'notchpay_amount_mismatch', table_name: 'market_payments', record_id: sp.id, details: { expected: sp.amount, got: paid } }); return json({ ok: true, state: 'pending' }); }
          const { data: res } = await admin.rpc('market_mark_paid_system', { p_order: o.id, p_ref: sp.provider_reference, p_amount: sp.amount });
          if (res === 'ok' || res === 'deja_paye') { await admin.from('market_payments').update({ status: 'successful', updated_at: new Date().toISOString() }).eq('id', sp.id); return json({ ok: true, state: 'successful' }); }
          return json({ ok: true, state: 'pending', detail: String(res) });
        }
        if (['failed', 'canceled', 'cancelled', 'expired'].includes(st)) { await admin.from('market_payments').update({ status: st === 'failed' ? 'failed' : 'cancelled', updated_at: new Date().toISOString() }).eq('id', sp.id); return json({ ok: true, state: st === 'failed' ? 'failed' : 'cancelled' }); }
        return json({ ok: true, state: 'pending' });
      }
      if (!gw?.live_enabled && !isSuper) return json({ error: 'Le paiement en ligne n’est pas encore ouvert.' }, 403);
      if (!secret) return json({ error: 'Passerelle non configurée : la clé PUBLIQUE Notch Pay (pk_…) est absente.' }, 503);
      if (o.status !== 'cree' || o.payment_status !== 'a_payer') return json({ error: 'Cette commande ne peut plus être payée.' }, 400);
      if (Date.now() - new Date(o.created_at).getTime() > 24 * 3600 * 1000) return json({ error: 'Cette commande a plus de 24 h : le stock n’est plus réservé. Passez une nouvelle commande.' }, 400);
      const amt = Number(o.gross_amount);
      if (!(amt > 0)) return json({ error: 'Montant invalide' }, 500);
      // Un seul paiement en attente à la fois : les anciens sont clos.
      await admin.from('market_payments').update({ status: 'cancelled', updated_at: new Date().toISOString() }).eq('order_id', o.id).eq('status', 'pending');
      const { data: au2 } = await admin.auth.admin.getUserById(u.user.id);
      const em = au2?.user?.email || '';
      const mail = em && !/@(ouvrier|producteur)\.(agrivia|dulyagrivia)\.app$/.test(em) ? em : `client.${u.user.id.slice(0, 8)}@corsonservices.com`;
      const { data: pay, error: pe } = await admin.from('market_payments').insert({ order_id: o.id, user_id: u.user.id, amount: amt, currency: 'XAF' }).select('id').single();
      if (pe || !pay) { console.error('market_payments_insert_failed', pe?.message); return json({ error: pe?.message || 'Enregistrement impossible' }, 400); }
      const rs = await fetch(`${NOTCH}/payments`, { method: 'POST', headers: { Authorization: secret, 'Content-Type': 'application/json', Accept: 'application/json' },
        body: JSON.stringify({ amount: amt, currency: 'XAF', reference: `market-${pay.id}`, description: 'Commande marché Duly Agrivia', callback: `${SITE}/?paiement=marche&commande=${o.id}`,
          customer: { name: prof?.full_name || 'Client', email: mail, phone: prof?.phone || undefined } }) });
      const ro: any = await rs.json().catch(() => ({}));
      if (!rs.ok) { await admin.from('market_payments').update({ status: 'failed' }).eq('id', pay.id); console.error('notchpay_shop_refused', rs.status, JSON.stringify(ro).slice(0, 500)); return json({ error: 'Notch Pay a refusé la création du paiement.', detail: `HTTP ${rs.status} — ${String(ro?.message || ro?.error || '').slice(0, 200)}` }, 502); }
      const nref = ro?.transaction?.reference || ro?.reference || null;
      await admin.from('market_payments').update({ provider_reference: nref }).eq('id', pay.id);
      const lk = ro?.authorization_url || ro?.transaction?.authorization_url || null;
      if (!lk) return json({ error: 'Lien de paiement non reçu', detail: 'authorization_url absent' }, 502);
      return json({ ok: true, authorization_url: lk });
    }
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
