// Edge Function DulyAgrivia — notchpay-refund (lot 94, corrigée au lot 95)
// Remboursement réel d'un paiement Notch Pay (boutique, marché ou vente groupée). Réservée au SUPER ADMIN.
// Notch Pay : POST /refunds avec Authorization = clé publique (pk_) ET X-Grant = clé privée (sk_). Les clés ne vivent que dans les secrets.
// Idempotente : un seul remboursement actif (en cours ou terminé) par commande (index unique en base).
import { createClient } from 'npm:@supabase/supabase-js@2';

const CORS = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type', 'Access-Control-Allow-Methods': 'POST, OPTIONS' };
const json = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { ...CORS, 'Content-Type': 'application/json' } });
const NOTCH = 'https://api.notchpay.co';

function pubKey(): string {
  const pub = (Deno.env.get('NOTCHPAY_PUBLIC_KEY') || '').trim();
  if (pub) return pub;
  for (const n of ['NOTCHPAY_KEY', 'NOTCHPAY_SECRET_KEY']) { const v = (Deno.env.get(n) || '').trim(); if (v.startsWith('pk_')) return v; }
  return '';
}
function privKey(): string {
  const p = (Deno.env.get('NOTCHPAY_PRIVATE_KEY') || '').trim();
  if (p) return p;
  for (const n of ['NOTCHPAY_SECRET_KEY', 'NOTCHPAY_KEY']) { const v = (Deno.env.get(n) || '').trim(); if (v.startsWith('sk_')) return v; }
  return '';
}
// La documentation Notch place le remboursement dans data.refund ; on accepte aussi les formes plus courtes.
const refundOf = (o: any) => o?.data?.refund || o?.refund || o?.data || o || {};
const mapStatus = (s: string) => { const x = s.toLowerCase(); return x === 'complete' || x === 'completed' ? 'complete' : x === 'failed' ? 'failed' : x === 'processing' ? 'processing' : 'pending'; };

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS });
  if (req.method !== 'POST') return json({ error: 'Méthode non autorisée' }, 405);
  try {
    const url = Deno.env.get('SUPABASE_URL')!;
    const userClient = createClient(url, Deno.env.get('SUPABASE_ANON_KEY')!, { global: { headers: { Authorization: req.headers.get('Authorization') || '' } } });
    const { data: u } = await userClient.auth.getUser();
    if (!u?.user) return json({ error: 'Non connecté' }, 401);
    const admin = createClient(url, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);
    const { data: prof } = await admin.from('profiles').select('role').eq('id', u.user.id).maybeSingle();
    if (prof?.role !== 'super_admin') return json({ error: 'Réservé au super administrateur.' }, 403);

    const body = await req.json().catch(() => ({}));
    const kind = body.kind === 'shop' ? 'shop' : body.kind === 'market' ? 'market' : body.kind === 'coop' ? 'coop' : '';
    const oid = String(body.order_id || '');
    if (!kind || !/^[0-9a-f-]{36}$/.test(oid)) return json({ error: 'Commande invalide' }, 400);
    const OT = kind === 'shop' ? 'shop_orders' : kind === 'coop' ? 'coop_orders' : 'market_orders';

    // ---- Suivi : interroge Notch Pay pour le remboursement existant ----
    // Parties à rembourser : avance, complément (accord d'appel d'offres) et solde sont des paiements distincts.
    const base = 'id,status,payment_status,gross_amount,payment_reference,payout_status';
    const cols = kind === 'shop' ? base : base + ',deposit_amount,deposit_reference' + (kind === 'market' ? ',second_amount,second_reference' : '');
    const { data: o } = await admin.from(OT).select(cols).eq('id', oid).maybeSingle() as { data: any };
    if (!o) return json({ error: 'Commande introuvable' }, 404);
    const dep = Number(o.deposit_amount || 0);
    const parts = [
      { ref: String(o.deposit_reference || ''), amount: dep - (o.second_reference ? Number(o.second_amount || 0) : 0) },
      { ref: String(o.second_reference || ''), amount: Number(o.second_amount || 0) },
      { ref: String(o.payment_reference || ''), amount: Number(o.gross_amount) - (o.deposit_reference ? dep : 0) },
    ].filter((p) => p.ref && p.amount > 0);
    const remaining = async () => {
      const { data: done } = await admin.from('payment_refunds').select('payment_reference').eq('kind', kind).eq('order_id', oid).in('status', ['pending', 'processing', 'complete']);
      const seen = new Set((done || []).map((d: any) => d.payment_reference));
      return parts.filter((p) => !seen.has(p.ref));
    };

    if (body.action === 'refund_status') {
      const left = o.status === 'remboursee' ? (await remaining()).length : 0;
      const { data: rf } = await admin.from('payment_refunds').select('*').eq('kind', kind).eq('order_id', oid).order('created_at', { ascending: false }).limit(1).maybeSingle();
      if (!rf) return json({ ok: true, state: 'none', remaining: left });
      if (rf.provider_refund_id && ['pending', 'processing'].includes(rf.status) && pubKey()) {
        const r = await fetch(`${NOTCH}/refunds/${encodeURIComponent(rf.provider_refund_id)}`, { headers: { Authorization: pubKey(), Accept: 'application/json' } });
        const v: any = await r.json().catch(() => ({}));
        const raw = String(refundOf(v)?.status || '');
        const st = mapStatus(raw);
        if (r.ok && raw && st !== rf.status) { await admin.from('payment_refunds').update({ status: st, updated_at: new Date().toISOString() }).eq('id', rf.id); return json({ ok: true, state: st, remaining: left }); }
      }
      return json({ ok: true, state: rf.status, error: rf.error || null, remaining: left });
    }

    if (body.action !== 'refund') return json({ error: 'Action inconnue' }, 400);
    // La commande doit d'abord avoir été marquée « remboursée » côté application (stock remis, fait CFE créé).
    if (o.status !== 'remboursee' || o.payment_status !== 'rembourse') return json({ error: 'Marquez d’abord la commande « remboursée » dans l’application.' }, 400);
    if (o.payout_status === 'verse') return json({ error: 'Le vendeur a déjà été payé : remboursement impossible.' }, 400);
    const todo = await remaining();
    if (parts.length && !todo.length) return json({ ok: true, state: 'complete', already: true, remaining: 0 });
    const ref = todo[0]?.ref || '';
    if (!/^trx\./.test(ref)) return json({ error: 'Cette commande n’a pas de référence de paiement Notch (paiement confirmé à la main) : remboursez dans Notch Pay.' }, 400);

    const pk = pubKey(), sk = privKey();
    if (!pk || !sk) return json({ error: 'Remboursement automatique non configuré : il manque la clé PRIVÉE Notch Pay (secret NOTCHPAY_PRIVATE_KEY). Remboursez dans Notch Pay (Business suite > Payments > Refunds).', code: 'not_configured' }, 503);

    const { data: row, error: ie } = await admin.from('payment_refunds').insert({ kind, order_id: oid, payment_reference: ref, amount: todo[0].amount, created_by: u.user.id }).select('id').single();
    if (ie || !row) return json({ error: 'Un remboursement est déjà en cours pour cette commande.' }, 409);

    const rs = await fetch(`${NOTCH}/refunds`, { method: 'POST', headers: { Authorization: pk, 'X-Grant': sk, 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify({ payment: ref, reason: 'Remboursement de commande Duly Agrivia', metadata: { order_id: oid, kind } }) });
    const ro: any = await rs.json().catch(() => ({}));
    if (!rs.ok) {
      // Indice de diagnostic : on ne dit que le TYPE de clé lue, jamais sa valeur.
      const hint = rs.status === 401 || rs.status === 403
        ? (sk.startsWith('sk') ? 'La clé lue est bien de type privé : demandez à Notch Pay si les remboursements par API sont activés sur le compte (hello@notchpay.co).' : 'La clé lue ne commence pas par « sk » : ce n’est probablement pas la clé privée. Corrigez le secret NOTCHPAY_PRIVATE_KEY.')
        : '';
      const msg = `HTTP ${rs.status} ${String(ro?.message || ro?.error || ro?.status || '').slice(0, 200)}${hint ? '. ' + hint : ''}`;
      await admin.from('payment_refunds').update({ status: 'failed', error: msg, updated_at: new Date().toISOString() }).eq('id', row.id);
      console.error('notchpay_refund_refused', rs.status, JSON.stringify(ro).slice(0, 400), 'private_key_prefix_ok=' + sk.startsWith('sk'));
      return json({ error: 'Notch Pay a refusé le remboursement.', detail: msg }, 502);
    }
    const rf = refundOf(ro);
    const st = mapStatus(String(rf?.status || 'pending'));
    await admin.from('payment_refunds').update({ status: st, provider_refund_id: rf?.id || rf?.reference || null, updated_at: new Date().toISOString() }).eq('id', row.id);
    await admin.from('audit_logs').insert({ user_id: u.user.id, action: 'notchpay_refund_requested', table_name: OT, record_id: oid, details: { reference: ref, status: st } });
    return json({ ok: true, state: st, remaining: todo.length - 1 });
  } catch (e) {
    console.error('notchpay_refund_exception', String((e as Error)?.message || e).slice(0, 300));
    return json({ error: 'Erreur serveur' }, 500);
  }
});
