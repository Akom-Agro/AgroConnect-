// Reversements (lot 114) : dit à l'administrateur QUI payer, COMBIEN et sur QUEL numéro.
// Lecture seule. Les règles RLS existantes réservent ces fiches à leur propriétaire et à l'administrateur.
// Tous les textes sont affichés en texte brut.
import React, { useEffect, useState } from 'react';

type DB = any;
type Row = { key: string; name: string; detail: string; phone: string; amount: number };
const fcfa = (n: number | string | null | undefined) => `${Number(n || 0).toLocaleString('fr-FR')} FCFA`;

// Montant réellement dû : après une avance conservée, seule l'avance est partagée (pas la commande entière).
export function payoutAmounts(o: any) {
  const kept = o.deposit_status === 'conservee';
  return {
    kept,
    commission: Number((kept ? o.forfeit_commission : o.commission_amount) || 0),
    net: Number((kept ? o.forfeit_net : o.seller_net ?? o.partner_net) || 0),
  };
}

// Lien d'appel : uniquement des chiffres (avec un « + » au début), sinon pas de lien.
export function telHref(raw: string): string {
  const t = String(raw || '').replace(/[\s().-]/g, '');
  return /^\+?\d{6,15}$/.test(t) ? 'tel:' + t : '';
}

async function loadRows(db: DB, kind: 'shop' | 'market' | 'coop', o: any): Promise<Row[]> {
  const check = (r: any) => { if (r.error) throw r.error; return r.data; };
  if (kind === 'shop') {
    const p = check(await db.from('shop_partners').select('company_name,phone,payout_method,payout_account').eq('user_id', o.partner_id).maybeSingle());
    if (!p) return [];
    const way = p.payout_method === 'mobile_money' ? 'Mobile Money' : 'Virement';
    return [{ key: o.partner_id, name: p.company_name, detail: `${way} : ${p.payout_account || 'compte non renseigné'}`, phone: p.phone || '', amount: payoutAmounts(o).net }];
  }
  if (kind === 'market') {
    const p = check(await db.from('profiles').select('id,full_name,phone').eq('id', o.seller_id).maybeSingle());
    if (!p) return [];
    return [{ key: p.id, name: p.full_name || 'Nom non renseigné', detail: 'Vendeur', phone: p.phone || '', amount: payoutAmounts(o).net }];
  }
  const shares: any[] = check(await db.from('coop_order_shares').select('id,farm_id,owner_id,share_kg,net_share').eq('order_id', o.id)) || [];
  if (!shares.length) return [];
  const people: any[] = check(await db.from('profiles').select('id,full_name,phone').in('id', shares.map(s => s.owner_id))) || [];
  const farms: any[] = check(await db.from('farms').select('id,name').in('id', shares.map(s => s.farm_id))) || [];
  return shares.map(s => {
    const p = people.find(x => x.id === s.owner_id);
    const f = farms.find(x => x.id === s.farm_id);
    const role = s.owner_id === o.seller_id ? ' · organisateur' : '';
    return { key: s.id, name: p?.full_name || 'Nom non renseigné', detail: `${f?.name || 'Exploitation inconnue'} · ${Number(s.share_kg)} kg${role}`, phone: p?.phone || '', amount: Number(s.net_share || 0) };
  });
}

export function PayoutInfo({ db, kind, o }: { db: DB; kind: 'shop' | 'market' | 'coop'; o: any }) {
  const [rows, setRows] = useState<Row[] | null>(null);
  const [failed, setFailed] = useState(false);
  useEffect(() => {
    let live = true;
    setRows(null); setFailed(false);
    loadRows(db, kind, o).then(r => { if (live) setRows(r); }).catch(() => { if (live) setFailed(true); });
    return () => { live = false; };
  }, [db, kind, o.id, o.payout_status, o.deposit_status]);
  const due = o.payout_status === 'a_verser';
  const net = payoutAmounts(o).net;
  if (failed) return <div className="notice">Coordonnées non chargées. Ne payez pas avant d'avoir rouvert cet écran.</div>;
  if (!rows) return <p className="muted">Chargement des coordonnées…</p>;
  if (!rows.length) return due ? <div className="notice">Aucun bénéficiaire trouvé pour {fcfa(net)}. Ne payez pas : vérifiez la commande.</div> : null;
  const sum = rows.reduce((t, r) => t + r.amount, 0);
  return <div className="notice" style={{ fontSize: 13, overflowWrap: 'anywhere' }}>
    <b>{due ? `À payer : ${fcfa(net)}` : 'Répartition entre producteurs'}</b>
    {rows.map(r => <div key={r.key} style={{ marginTop: 6, paddingTop: 6, borderTop: '1px solid #dfe8e2' }}>
      <div><b>{r.name}</b> : {fcfa(r.amount)}</div>
      <div className="muted">{r.detail}</div>
      <div>{telHref(r.phone) ? <a href={telHref(r.phone)}>📞 {r.phone}</a> : <span>{r.phone || 'Numéro non renseigné : contactez la personne avant de payer.'}</span>}</div>
    </div>)}
    {sum !== net && <div style={{ marginTop: 6 }}><b>Attention : les parts font {fcfa(sum)} au lieu de {fcfa(net)}. Ne payez pas.</b></div>}
    {due && <div className="muted" style={{ marginTop: 6 }}>Ces coordonnées sont modifiables par la personne : appelez-la pour les confirmer avant d'envoyer l'argent.</div>}
  </div>;
}
