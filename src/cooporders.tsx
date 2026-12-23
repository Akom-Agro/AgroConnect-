// Paiement en ligne des VENTES GROUPÉES (lot 94 / V4-27).
// Règles appliquées CÔTÉ SERVEUR (fonctions coop_place_order, coop_order_action, notchpay-coop) : l'acheteur ne fournit jamais
// un prix, un taux ou un montant ; les kilos sont réservés 24 h ; le paiement réel reste fermé au public tant que live_enabled=false.
// Tous les textes saisis sont affichés en texte brut.
import React, { useCallback, useEffect, useState } from 'react';
import { RefundPanel, PAID_NOT_APPLIED, orderPhones } from './marketorders';
import { DepositBlock, DepositPreview, RefField } from './deposit';
import { ClaimBlock, fwhen } from './claims';
import { ChatButton } from './messages';
import { PayoutInfo, payoutAmounts } from './payout';

type DB = any;
const fcfa = (n: number | string | null | undefined) => `${Number(n || 0).toLocaleString('fr-FR')} FCFA`;
const fdate = (s: string | null) => (s ? new Date(s).toLocaleDateString('fr-FR') : '');
const errText = (e: any): string => String(e?.message || e || 'Erreur').replace(/^(?:[A-Za-z]*Error|ERROR)\s*:\s*/, '').slice(0, 240);
const STATUS: Record<string, string> = { cree: 'En attente de paiement', avance_payee: 'Avance reçue — commande confirmée', paye: 'Payée — à expédier', expediee: 'Expédiée', livree: 'Livrée — à confirmer', recue: 'Reçue', litige: 'En litige', annulee: 'Annulée', remboursee: 'Remboursée' };
const PAYOUT: Record<string, string> = { non_du: '—', a_verser: 'À reverser aux producteurs', verse: 'Reversé', retenu: 'Retenu (litige)' };
const box: React.CSSProperties = { padding: 9, border: '1px solid #dfe8e2', borderRadius: 10, width: '100%' };

async function payFn(db: DB, action: string, orderId: string) {
  const { data, error } = await db.functions.invoke('notchpay-order', { body: { action, order_id: orderId } });
  let m = '';
  if (error || !data?.ok) {
    m = data?.error || 'Paiement impossible pour le moment.';
    try { const j = await (error as any)?.context?.json?.(); if (j?.error) m = j.error + (j.detail ? ' (' + j.detail + ')' : ''); } catch { /* ignore */ }
  }
  return { data, msg: m };
}

// Formulaire de commande affiché sous une offre groupée VALIDÉE (acheteur : tout compte sauf ouvrier, hors producteurs participants).
export function CoopOrderBox({ db, offer, userId, role, mineOrCommitted, onOrdered }: { db: DB; offer: any; userId: string; role: string; mineOrCommitted: boolean; onOrdered: () => void }) {
  const [open, setOpen] = useState(false);
  const [left, setLeft] = useState<number | null>(null);
  const [qty, setQty] = useState('1'); const [addr, setAddr] = useState(''); const [phone, setPhone] = useState(''); const [note, setNote] = useState('');
  const [busy, setBusy] = useState(false); const [msg, setMsg] = useState('');
  const [accept, setAccept] = useState(false); const [needAccept, setNeedAccept] = useState(false);
  const ppk = Math.round(Number(offer.price_per_kg || 0));
  const n = Number(qty);
  const total = ppk * (n > 0 ? Math.round(n) : 0);
  const eligible = !mineOrCommitted && role !== 'ouvrier' && offer.status === 'validé' && ppk > 0;
  useEffect(() => {
    if (!open) return;
    (async () => { const { data } = await db.rpc('coop_kg_left', { p_offer: offer.id }); setLeft(data === null || data === undefined ? null : Number(data)); })();
  }, [open, db, offer.id]);
  useEffect(() => { if (!open) return; (async () => { const { data } = await db.from('deposit_config').select('enabled').eq('id', 1).maybeSingle(); setNeedAccept(!!data?.enabled); })(); }, [open, db]);
  if (!eligible) return null;
  const preorder = !!offer.harvest_date && offer.harvest_date > new Date().toISOString().slice(0, 10);
  async function submit(e: React.FormEvent) {
    e.preventDefault(); if (busy) return; setMsg('');
    if (!(n >= 1)) { setMsg('Quantité invalide (1 kg minimum).'); return; }
    if (left !== null && n > left) { setMsg(`Il ne reste que ${left} kg disponible(s).`); return; }
    if (addr.trim().length < 5) { setMsg('Indiquez l’adresse ou le lieu de livraison.'); return; }
    if (phone.trim().length < 6) { setMsg('Indiquez un téléphone de livraison.'); return; }
    if (needAccept && !accept) { setMsg('Cochez « J’accepte ces conditions d’avance ».'); return; }
    setBusy(true);
    const { error } = await db.rpc('coop_place_order', { p_offer: offer.id, p_kg: Math.round(n), p_address: addr.trim(), p_phone: phone.trim(), p_note: note.trim() || null });
    setBusy(false);
    if (error) { setMsg(errText(error)); return; }
    setOpen(false); setQty('1'); setAddr(''); setPhone(''); setNote(''); onOrdered();
  }
  if (!open) return <button className="primary" style={{ marginTop: 8 }} onClick={() => setOpen(true)}>Acheter cette vente groupée</button>;
  return <form onSubmit={submit} style={{ display: 'grid', gap: 6, marginTop: 8 }}>
    <p className="muted" style={{ margin: 0 }}>Prix : <b>{fcfa(ppk)}</b> / kg{left !== null ? ` · ${left} kg disponible(s)` : ''}</p>
    <label style={{ fontSize: 12 }}>Quantité (kg)<input type="number" min={1} max={1000000} step={1} value={qty} onChange={e => setQty(e.target.value)} style={box} /></label>
    <label style={{ fontSize: 12 }}>Adresse de livraison<input value={addr} onChange={e => setAddr(e.target.value)} placeholder="Ville, quartier, repère" maxLength={300} style={box} /></label>
    <label style={{ fontSize: 12 }}>Téléphone de livraison (vu seulement par DulyAgrivia)<input type="tel" value={phone} onChange={e => setPhone(e.target.value)} placeholder="Ex. 6XX XX XX XX" maxLength={30} inputMode="tel" autoComplete="tel" style={box} /></label>
    <label style={{ fontSize: 12 }}>Note pour l’organisateur (facultatif)<input value={note} onChange={e => setNote(e.target.value)} placeholder="Ex. livrer le matin" maxLength={500} style={box} /></label>
    <p style={{ margin: 0 }}>Total à payer : <b>{fcfa(total)}</b> <small className="muted">(frais du prestataire de paiement en plus, à votre charge)</small></p>
    <DepositPreview db={db} total={total} preorder={preorder} accepted={accept} onAccept={setAccept} />
    {msg && <div className="notice">{msg}</div>}
    <div className="row" style={{ gap: 8, justifyContent: 'flex-start' }}>
      <button className="primary" disabled={busy}>{busy ? 'Envoi…' : 'Passer la commande'}</button>
      <button type="button" className="secondary" onClick={() => setOpen(false)}>Fermer</button>
    </div>
    <small className="muted">Payez l’avance sous 24 h dans « {role === 'acheteur' ? 'Mes commandes' : 'Commandes groupées'} », sinon les kilos sont libérés. L’argent est partagé entre les producteurs engagés après votre réception.</small>
  </form>;
}

function OrderCard({ o, db, role, userId, reload, phone }: { o: any; db: DB; role: 'buyer' | 'seller' | 'admin'; userId: string; reload: () => void; phone?: string }) {
  const [msg, setMsg] = useState(''); const [busy, setBusy] = useState(false);
  const [lit, setLit] = useState(''); const [ref, setRef] = useState('');
  const [hold, setHold] = useState<number | null>(null);
  const isBuyer = o.buyer_id === userId;
  const isSeller = o.seller_id === userId;
  async function act(action: string, note?: string) {
    if (busy) return; setBusy(true); setMsg('');
    const { error } = await db.rpc('coop_order_action', { p_order: o.id, p_action: action, p_note: note ?? null });
    setBusy(false);
    if (error) setMsg(errText(error)); else { setLit(''); setRef(''); reload(); }
  }
  async function payOnline() {
    if (busy) return; setBusy(true); setMsg('');
    const r = await payFn(db, 'coop_pay', o.id);
    if (r.msg) { setBusy(false); setMsg(r.msg); return; }
    window.location.href = r.data.authorization_url;
  }
  async function checkPay() {
    if (busy) return; setBusy(true); setMsg('');
    const r = await payFn(db, 'coop_verify', o.id);
    setBusy(false);
    if (r.data?.state === 'successful') reload(); else setMsg(r.data?.state === 'refund_due' ? PAID_NOT_APPLIED : r.data?.state === 'pending' ? 'Paiement pas encore confirmé. Réessayez dans un instant.' : (r.msg || 'Aucun paiement en cours pour cette commande.'));
  }
  const adm = role === 'admin';
  const [shares, setShares] = useState<any[]>([]);
  const pay = payoutAmounts(o);
  useEffect(() => { if (isBuyer || adm) return; (async () => { const { data } = await db.from('coop_order_shares').select('*').eq('order_id', o.id); setShares(data || []); })(); }, [db, o.id, isBuyer, adm]);
  return <div className="tender" data-order={String(o.id).slice(0, 8)} style={{ display: 'block' }}>
    <div className="row"><span className="badge green">{STATUS[o.status] || o.status}</span><small className="muted">{fdate(o.created_at)} · n° {String(o.id).slice(0, 8)}</small></div>
    <h3 style={{ margin: '8px 0 4px' }}>{fcfa(o.gross_amount)}</h3>
    <div style={{ fontSize: 13 }}>• {o.product_name} · {Number(o.qty_kg)} kg à {fcfa(o.price_per_kg)} / kg</div>
    {(isSeller || adm) && <p className="muted">Commission DulyAgrivia {fcfa(pay.commission)} ({o.commission_rate} %) · net à partager entre les producteurs {fcfa(pay.net)}{pay.kept ? ' (sur l’avance conservée)' : ''} · reversement : {PAYOUT[o.payout_status] || o.payout_status}</p>}
    {isBuyer && !adm && <p className="muted">Reversement aux producteurs : {PAYOUT[o.payout_status] || o.payout_status}</p>}
    {(isSeller || adm) && <p className="muted">Livraison : {o.delivery_address}{o.buyer_note ? ` · note : ${o.buyer_note}` : ''}{!adm && ' · téléphone : passez par DulyAgrivia'}</p>}
    {(o.buyer_id === userId || adm) && phone && <p className="muted">Téléphone de livraison (vu par DulyAgrivia seulement) : {phone}</p>}
    {shares.length > 0 && <div className="muted" style={{ fontSize: 13 }}>Répartition entre producteurs :{shares.map(sh => <div key={sh.id}>• {sh.owner_id === userId ? 'Votre part' : 'Un producteur'} : {Number(sh.share_kg)} kg · net {fcfa(sh.net_share)}</div>)}</div>}
    {o.payment_reference && adm && <p className="muted">Référence de paiement : {o.payment_reference}</p>}
    {o.status === 'remboursee' && adm && <RefundPanel db={db} kind="coop" orderId={o.id} />}
    {o.status === 'remboursee' && isBuyer && !adm && <p className="muted">Commande remboursée. Le remboursement peut demander plusieurs jours ouvrés pour arriver sur votre compte Mobile Money.</p>}
    <DepositBlock db={db} o={o} kind="coop" userId={userId} isAdmin={adm} isSuper={adm} reload={reload} />
    <ClaimBlock db={db} o={o} kind="coop" userId={userId} isAdmin={adm} reload={reload} onHold={setHold} />
    {o.payout_reference && <p className="muted">Référence du reversement : {o.payout_reference}</p>}
    {o.dispute_note && !String(o.dispute_note).startsWith('Produit abîmé : ') && <p className="muted">Litige : {o.dispute_note}</p>}
    {msg && <div className="notice">{msg}</div>}
    <div className="row" style={{ gap: 8, justifyContent: 'flex-start', flexWrap: 'wrap', marginTop: 8 }}>
      {isBuyer && o.status === 'cree' && <button className="primary" disabled={busy} onClick={payOnline}>{o.deposit_amount ? `Payer l’avance (${fcfa(o.deposit_amount)})` : 'Payer en ligne'}</button>}
      {isBuyer && o.status === 'avance_payee' && <button className="primary" disabled={busy} onClick={payOnline}>Payer le solde ({fcfa(o.gross_amount - o.deposit_amount)})</button>}
      {isBuyer && ['cree', 'avance_payee'].includes(o.status) && <button className="secondary" disabled={busy} onClick={checkPay}>Vérifier mon paiement</button>}
      {(isBuyer || adm) && o.status === 'cree' && <button className="secondary" disabled={busy} onClick={() => window.confirm('Annuler cette commande ?') && act('annuler')}>Annuler</button>}
      {(isBuyer || adm) && ['expediee', 'livree'].includes(o.status) && <button className="primary" disabled={busy} onClick={() => window.confirm('Confirmer que vous avez bien reçu la commande ? Les producteurs seront alors payés.\n\nSi un produit est abîmé, vous avez 24 h après la livraison pour envoyer une photo.') && act('recevoir')}>J'ai reçu la commande</button>}
      {(isSeller || adm) && o.status === 'paye' && <button className="primary" disabled={busy} onClick={() => act('expedier')}>Marquer expédiée</button>}
      {(isSeller || adm) && o.status === 'expediee' && <button className="primary" disabled={busy} onClick={() => act('livree')}>Marquer livrée</button>}
      {(o.paid_at || o.deposit_paid_at || o.payment_status !== 'a_payer') && (o.buyer_id === userId || o.seller_id === userId || adm) && <ChatButton kind="coop" refId={o.id} />}
    </div>
    {isBuyer && ['expediee', 'livree'].includes(o.status) && <div style={{ marginTop: 8 }}>
      <input aria-label="Décrivez le problème" value={lit} onChange={e => setLit(e.target.value)} placeholder="Un problème ? Décrivez-le (10 caractères minimum)" maxLength={500} style={box} />
      <button className="secondary" style={{ marginTop: 6 }} disabled={busy || lit.trim().length < 10} onClick={() => act('litige', lit)}>Signaler un litige</button>
    </div>}
    {adm && <div style={{ marginTop: 8, display: 'grid', gap: 6 }}>
      {o.payout_status === 'a_verser' && hold !== null && <div className="notice" style={{ fontSize: 13 }}>Vous pourrez payer les producteurs après le <b>{fwhen(hold)}</b> : l’acheteur peut encore réclamer.</div>}
      <PayoutInfo db={db} kind="coop" o={o} />
      {(o.status === 'cree' || (o.payout_status === 'a_verser' && hold === null)) && <RefField label={o.status === 'cree' ? 'Référence du paiement reçu' : 'Référence du reversement'} value={ref} onChange={setRef} />}
      <div className="row" style={{ gap: 8, justifyContent: 'flex-start', flexWrap: 'wrap' }}>
        {o.status === 'cree' && <button className="primary" disabled={busy || ref.trim().length < 4} onClick={() => window.confirm(`Avez-vous VRAIMENT reçu ${fcfa(o.gross_amount)} pour cette commande ?\n\nÀ utiliser seulement si l’argent est arrivé sans confirmation automatique.`) && act('marquer_paye', ref)}>Marquer payée (secours)</button>}
        {o.status === 'litige' && <button className="secondary" disabled={busy} onClick={() => window.confirm('Libérer le paiement aux producteurs ?') && act('liberer')}>Libérer aux producteurs</button>}
        {o.payout_status === 'a_verser' && hold === null && <button className="primary" disabled={busy || ref.trim().length < 4} onClick={() => window.confirm(`Confirmer que chaque producteur a bien reçu sa part (total ${fcfa(pay.net)}) ?`) && act('marquer_verse', ref)}>Marquer reversé</button>}
        {o.payment_status === 'paye' && o.payout_status !== 'verse' && <button className="secondary" disabled={busy} onClick={() => window.confirm('Rembourser l\'acheteur ?\n\nCe bouton remet le stock et ferme la commande. Il ne rend pas encore l\'argent : ensuite, touchez « Rembourser via Notch Pay » sur la commande.') && act('rembourser')}>Rembourser l'acheteur</button>}
      </div>
    </div>}
  </div>;
}

// Liste « Commandes groupées » : achats, ventes de l'organisateur, parts du producteur et (administrateur) toutes les commandes.
export function CoopOrders({ db, userId, isAdmin, flash }: { db: DB; userId: string; isAdmin: boolean; flash?: string }) {
  const [rows, setRows] = useState<any[]>([]); const [loading, setLoading] = useState(true);
  const [phones, setPhones] = useState<Record<string, string>>({});
  const load = useCallback(async () => {
    const { data } = await db.from('coop_orders').select('*').order('created_at', { ascending: false }).limit(100);
    setRows(data || []); setLoading(false);
    setPhones(await orderPhones(db, 'coop', (data || []).map((o: any) => o.id)));
  }, [db]);
  useEffect(() => { load(); }, [load]);
  if (loading) return <div className="loading">Chargement…</div>;
  return <>
    {flash && <div className="notice">{flash}</div>}
    {!isAdmin && <p className="muted">Vous vendez ? Une commande apparaît ici après son paiement (avance ou total). L’adresse et le numéro de l’acheteur ne sont pas montrés avant.</p>}
    {!rows.length ? <div className="empty"><p>Aucune commande groupée pour le moment. Ouvrez une vente groupée validée et touchez « Acheter cette vente groupée ».</p></div>
      : <div className="tenderlist">{rows.map(o => <OrderCard key={o.id} o={o} db={db} userId={userId} role={isAdmin ? 'admin' : (o.seller_id === userId ? 'seller' : 'buyer')} reload={load} phone={phones[o.id]} />)}</div>}
  </>;
}

// Au retour de Notch Pay (?paiement=groupee&commande=…) : ouvre l'onglet et vérifie le paiement.
export function useCoopReturn(db: DB, onReturn: (flash: string) => void) {
  useEffect(() => {
    if (typeof window === 'undefined' || !db) return;
    const q = new URLSearchParams(window.location.search);
    if (q.get('paiement') !== 'groupee') return;
    const oid = q.get('commande') || '';
    window.history.replaceState({}, '', window.location.pathname);
    onReturn('');
    if (/^[0-9a-f-]{36}$/.test(oid)) (async () => {
      const r = await payFn(db, 'coop_verify', oid);
      onReturn(r.data?.state === 'refund_due' ? PAID_NOT_APPLIED : r.data?.state === 'successful' ? 'Paiement confirmé. L’organisateur va préparer votre commande.' : 'Paiement en cours de confirmation. Touchez « Vérifier mon paiement » dans un instant.');
    })();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [db]);
}

