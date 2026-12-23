// Boutique des partenaires (lot 81 / V4-23) : catalogue, panier, commandes, espace partenaire, validation par l'administration.
// Règles appliquées CÔTÉ SERVEUR (fonctions shop_apply_partner, shop_place_order, shop_order_action ; déclencheurs de contrôle) :
// l'acheteur ne fournit jamais un prix ni un taux ; un produit n'est publié que par un administrateur ; un produit phytosanitaire ou
// vétérinaire exige un numéro d'homologation / d'AMM ; le paiement en ligne réel reste fermé : la confirmation du paiement est faite
// par le super administrateur avec une référence. Tous les textes saisis sont affichés en texte brut.
import React, { useCallback, useEffect, useMemo, useState } from 'react';
import { peekFocus } from './notiflink';
import { compressImage, photoUrl } from './photos';
import { AcceptTerms, TERMS_VERSION } from './legal';
import { RefundPanel } from './marketorders';
import { RefField } from './deposit';
import { PayoutInfo } from './payout';

type DB = any;
const fcfa = (n: number | string | null | undefined) => `${Number(n || 0).toLocaleString('fr-FR')} FCFA`;
const fdate = (s: string | null) => (s ? new Date(s).toLocaleDateString('fr-FR') : '');
// Une commande non payée réserve le stock 24 h (règle appliquée par le serveur).
const holdEnd = (s: string) => { const d = new Date(new Date(s).getTime() + 24 * 3600 * 1000); return `${d.toLocaleDateString('fr-FR')} à ${String(d.getHours()).padStart(2, '0')}h${String(d.getMinutes()).padStart(2, '0')}`; };
const REFUND_DUE = 'Un paiement a été reçu mais n’a pas pu être appliqué à votre commande (double paiement ou commande close). DulyAgrivia est prévenu et doit vous rembourser.';

export const SHOP_CATEGORIES: [string, string][] = [
  ['semences', 'Semences et plants'], ['engrais', 'Engrais'], ['phytosanitaire', 'Produits phytosanitaires'], ['veterinaire', 'Produits vétérinaires'],
  ['aliment_betail', 'Aliments du bétail'], ['materiel', 'Matériel et outils'], ['engin', 'Engins agricoles'], ['produit_agricole', 'Produits agricoles'], ['autre', 'Autre'],
];
const catLabel = (k: string) => SHOP_CATEGORIES.find(c => c[0] === k)?.[1] || k;
const PARTNER_TYPES: [string, string][] = [
  ['fournisseur_intrants', 'Fournisseur d\'intrants'], ['vendeur_engins', 'Vendeur d\'engins et matériel'], ['producteur_vendeur', 'Producteur vendeur'],
  ['cooperative', 'Coopérative'], ['autre', 'Autre'],
];
const ORDER_STATUS: Record<string, string> = {
  cree: 'En attente de paiement', paye: 'Payée — à expédier', expediee: 'Expédiée', livree: 'Livrée — à confirmer', recue: 'Reçue', litige: 'En litige', annulee: 'Annulée', remboursee: 'Remboursée',
};
const PAYOUT: Record<string, string> = { non_du: '—', a_verser: 'À reverser au partenaire', verse: 'Reversé', retenu: 'Retenu (litige)' };
const PRODUCT_STATUS: Record<string, string> = { brouillon: 'Brouillon', soumis: 'En validation', publie: 'Publié', refuse: 'Refusé', suspendu: 'Suspendu', archive: 'Archivé' };
const PARTNER_STATUS: Record<string, string> = { en_attente: 'En attente de validation', valide: 'Validé', suspendu: 'Suspendu', refuse: 'Refusé' };

function errText(e: any): string { return String(e?.message || e || 'Erreur').replace(/^(?:[A-Za-z]*Error|ERROR)\s*:\s*/, '').slice(0, 240); }

// ===================== Catalogue + panier =====================
type CartLine = { product: any; qty: number };

function ProductCard({ p, db, onAdd }: { p: any; db: DB; onAdd?: (qty: number) => void }) {
  const [qty, setQty] = useState('1');
  const ph = (p.photos || [])[0];
  const reg = p.category === 'phytosanitaire' || p.category === 'veterinaire';
  return <div className="marketcard">
    <div className="marketvisual">
      {ph ? <img className="marketphoto" src={photoUrl(db, ph)} alt={p.name} loading="lazy" /> : <span>📦</span>}
      <span className="badge green">{catLabel(p.category)}</span>
    </div>
    <div className="marketbody">
      <span className="eyebrow">{p.partner_name || 'Partenaire'}</span>
      <h2 style={{ fontSize: 19 }}>{p.name}</h2>
      {p.description && <p style={{ fontSize: 12 }}>{p.description}</p>}
      <p><b>{fcfa(p.price)}</b> / {p.unit}</p>
      <p className="muted">Stock : {p.stock_qty} {p.unit}</p>
      {reg && <p className="muted">{p.category === 'phytosanitaire' ? 'Homologation' : 'AMM'} : {p.regulatory_ref || '—'}{p.active_ingredient ? ` · matière active : ${p.active_ingredient}` : ''}. Lisez l'étiquette et respectez la dose et le délai avant récolte.</p>}
      {onAdd && p.stock_qty > 0 && <div className="row" style={{ gap: 8 }}>
        <input type="number" min={1} max={p.stock_qty} value={qty} onChange={e => setQty(e.target.value)} style={{ width: 80, padding: 9, border: '1px solid #dfe8e2', borderRadius: 10 }} aria-label="Quantité" />
        <button className="secondary" onClick={() => { const q = Math.floor(Number(qty)); if (q >= 1 && q <= p.stock_qty) onAdd(q); }}>Ajouter au panier</button>
      </div>}
      {p.stock_qty <= 0 && <span className="badge danger">ÉPUISÉ</span>}
    </div>
  </div>;
}


// ===================== Annuaire des fournisseurs (prix indicatifs, contact) =====================
// Numéro utilisable pour tel: et WhatsApp : chiffres seulement ; un numéro camerounais à 9 chiffres reçoit l'indicatif 237.
function phoneDigits(raw: string): string {
  let d = String(raw || '').replace(/[^\d]/g, '');
  if (d.length === 9 && d.startsWith('6')) d = '237' + d;
  return d;
}

function DirectoryCard({ p, db, action, actionText, phone }: { p: any; db: DB; action?: () => void; actionText?: string; phone?: string }) {
  const [more, setMore] = useState(false);
  const ph = Array.isArray(p.photo_paths) && p.photo_paths.length ? p.photo_paths[0] : null;
  const d = phone ? phoneDigits(phone) : '';
  return <div className="marketcard">
    <div className="marketvisual">
      {ph ? <img className="marketphoto" src={photoUrl(db, ph)} alt={p.name} loading="lazy" /> : <span>📦</span>}
      <span className="badge green">{p.category}</span>
    </div>
    <div className="marketbody">
      <span className="eyebrow">{p.supplier_name || 'Fournisseur'} · annuaire</span>
      <h2 style={{ fontSize: 19 }}>{p.name}</h2>
      {more && p.description && <p style={{ fontSize: 12 }}>{p.description}</p>}
      <p><b>{p.price_fcfa != null ? `${Number(p.price_fcfa).toLocaleString('fr-FR')} FCFA${p.sale_unit ? ` / ${p.sale_unit}` : ''}` : (p.price_note || 'Prix sur demande')}</b></p>
      {p.price_fcfa != null && p.price_note && <p className="muted">{p.price_note}</p>}
      <p className="muted">📍 {p.region || 'Zone non définie'} · Prix indicatif : à confirmer avec le fournisseur (pas d'achat en ligne pour cette fiche).</p>
      {more && <div className="notice" style={{ fontSize: 12 }}>
        Cette fiche présente un fournisseur local. Pour l'acheter, contactez-le directement et confirmez le prix, la disponibilité et la livraison. Pour un achat payé en ligne, choisissez un produit « Achat en ligne » du catalogue.
        {!action && !d && <><br /><b>Le contact de ce fournisseur n'est pas encore renseigné.</b> Demandez-le-nous dans « Messages » avec « Écrire à DulyAgrivia ».</>}
      </div>}
      <div className="row" style={{ gap: 8, flexWrap: 'wrap', justifyContent: 'flex-start' }}>
        <button className="secondary" onClick={() => setMore(m => !m)} aria-expanded={more}>{more ? 'Masquer' : 'Voir le détail'}</button>
        {action && <button className="primary" onClick={action}>{actionText || 'Contacter'}</button>}
        {!action && d.length >= 8 && <a className="primary" style={{ textDecoration: 'none', padding: '10px 14px', borderRadius: 10, display: 'inline-block' }} href={`tel:+${d}`}>📞 Appeler</a>}
        {!action && d.length >= 8 && <a className="secondary" style={{ textDecoration: 'none', padding: '10px 14px', borderRadius: 10, display: 'inline-block' }} href={`https://wa.me/${d}`} target="_blank" rel="noopener noreferrer">WhatsApp</a>}
      </div>
    </div>
  </div>;
}

// Ne garde que les produits d'un partenaire validé : un partenaire refusé ou suspendu ne peut plus vendre
// (le serveur refuse la commande). En cas d'erreur de lecture, la liste reste inchangée.
async function onlyValidPartners(db: DB, list: any[]): Promise<any[]> {
  try {
    const { data, error } = await db.rpc('shop_valid_partners');
    if (error || !Array.isArray(data)) return list;
    const ok = new Set(data.map((x: any) => String(typeof x === 'string' ? x : x?.shop_valid_partners)));
    return list.filter(p => ok.has(String(p.partner_id)));
  } catch { return list; }
}

// Vitrine publique (visiteurs non connectés) : mêmes produits que la boutique, achat réservé aux inscrits.
export function ShopShowcase({ db, sector, onSignup }: { db: DB; sector: string; onSignup: () => void }) {
  const [shop, setShop] = useState<any[]>([]); const [dir, setDir] = useState<any[]>([]); const [loading, setLoading] = useState(true);
  useEffect(() => { (async () => {
    try {
      const [a, b] = await Promise.all([
        db.from('shop_products').select('*').eq('status', 'publie').order('created_at', { ascending: false }).limit(24),
        db.from('input_products').select('*').eq('active', true).eq('sector', sector).order('created_at', { ascending: false }).limit(24),
      ]);
      setShop(await onlyValidPartners(db, a.data || [])); setDir(b.data || []);
    } catch { /* affichage vide */ }
    setLoading(false);
  })(); }, [db, sector]);
  if (loading) return <div className="loading">Chargement…</div>;
  if (!shop.length && !dir.length) return <div className="empty"><p>Aucun produit en vente pour le moment.</p></div>;
  return <div className="marketgrid">
    {shop.map(p => <ProductCard key={'s' + p.id} p={p} db={db} onAdd={undefined} />)}
    {dir.map(p => <DirectoryCard key={'d' + p.id} p={p} db={db} action={onSignup} actionText="Créer un compte pour contacter" />)}
    {shop.length > 0 && <div style={{ gridColumn: '1 / -1' }}><button className="primary" onClick={onSignup}>Créer un compte pour commander en ligne</button></div>}
  </div>;
}

function Catalogue({ db, userId, canBuy, sector, onOrdered }: { db: DB; userId: string; canBuy: boolean; sector: string; onOrdered: () => void }) {
  const [rows, setRows] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [cat, setCat] = useState('');
  const [dir, setDir] = useState<any[]>([]);
  const [contacts, setContacts] = useState<Record<string, string>>({});
  const [src, setSrc] = useState<'tout' | 'ligne' | 'annuaire'>('tout');
  const [q, setQ] = useState('');
  const [cart, setCart] = useState<CartLine[]>([]);
  const [open, setOpen] = useState(false);
  const [addr, setAddr] = useState(''); const [phone, setPhone] = useState(''); const [note, setNote] = useState('');
  const [busy, setBusy] = useState(false); const [msg, setMsg] = useState('');

  useEffect(() => { (async () => {
    const { data } = await db.from('shop_products').select('*').eq('status', 'publie').order('created_at', { ascending: false }).limit(300);
    setRows(await onlyValidPartners(db, data || []));
    const { data: d2 } = await db.from('input_products').select('*').eq('active', true).eq('sector', sector).order('created_at', { ascending: false }).limit(200);
    setDir(d2 || []); setLoading(false);
    try { const { data: c } = await db.from('input_product_contacts').select('product_id,phone').limit(500); const m: Record<string, string> = {}; for (const r of (c || []) as any[]) m[r.product_id] = r.phone; setContacts(m); } catch { /* contacts indisponibles */ }
  })(); }, [db, sector]);

  const shown = useMemo(() => rows.filter(p => (!cat || p.category === cat)
    && (!q || (p.name + ' ' + (p.partner_name || '') + ' ' + (p.description || '')).toLowerCase().includes(q.toLowerCase()))), [rows, cat, q]);
  const shownDir = useMemo(() => dir.filter(p => (!q || (p.name + ' ' + (p.supplier_name || '') + ' ' + (p.description || '')).toLowerCase().includes(q.toLowerCase()))), [dir, q]);
  const partner = cart[0]?.product.partner_id as string | undefined;
  const total = cart.reduce((a, l) => a + l.product.price * l.qty, 0);

  function add(p: any, qty: number) {
    setMsg('');
    if (p.partner_id === userId) { setMsg('Vous ne pouvez pas commander vos propres produits.'); return; }
    if (partner && partner !== p.partner_id) { setMsg('Une commande ne concerne qu\'un seul partenaire. Validez ou videz votre panier avant d\'ajouter un produit d\'un autre partenaire.'); return; }
    setCart(c => {
      const ex = c.find(l => l.product.id === p.id);
      if (ex) return c.map(l => l.product.id === p.id ? { ...l, qty: Math.min(p.stock_qty, l.qty + qty) } : l);
      return [...c, { product: p, qty }];
    });
  }
  async function order(e: React.FormEvent) {
    e.preventDefault(); if (busy || !partner) return;
    setBusy(true); setMsg('');
    const items = cart.map(l => ({ product_id: l.product.id, qty: l.qty }));
    const { error } = await db.rpc('shop_place_order', { p_partner: partner, p_items: items, p_address: addr, p_phone: phone, p_note: note || null });
    setBusy(false);
    if (error) { setMsg(errText(error)); return; }
    setCart([]); setOpen(false); setAddr(''); setPhone(''); setNote('');
    onOrdered();
  }

  return <>
    <div className="searchrow shopfilters">
      <div className="search">⌕<input value={q} onChange={e => setQ(e.target.value)} placeholder="Rechercher un produit…" aria-label="Rechercher un produit ou un partenaire" /></div>
      <select value={cat} onChange={e => setCat(e.target.value)} style={{ padding: 10, borderRadius: 12, border: '1px solid #dfe8e2' }} aria-label="Catégorie">
        <option value="">Toutes les catégories</option>
        {SHOP_CATEGORIES.map(c => <option key={c[0]} value={c[0]}>{c[1]}</option>)}
      </select>
      <select value={src} onChange={e => setSrc(e.target.value as any)} style={{ padding: 10, borderRadius: 12, border: '1px solid #dfe8e2' }} aria-label="Type d'offre">
        <option value="tout">Tout</option>
        <option value="ligne">Achat en ligne</option>
        <option value="annuaire">Annuaire fournisseurs</option>
      </select>
    </div>
    {msg && <div className="notice">{msg}</div>}
    {canBuy && cart.length > 0 && <div className="notice">
      <b>Panier ({cart.length} produit{cart.length > 1 ? 's' : ''}) — {fcfa(total)}</b>
      {cart.map(l => <div key={l.product.id} className="row" style={{ marginTop: 6, gap: 8 }}>
        <span style={{ flex: 1 }}>{l.product.name} × {l.qty} {l.product.unit}</span><b>{fcfa(l.product.price * l.qty)}</b>
        <button className="linkbtn" onClick={() => setCart(c => c.filter(x => x.product.id !== l.product.id))} aria-label="Retirer">✕</button>
      </div>)}
      <div className="row" style={{ marginTop: 10, gap: 8, justifyContent: 'flex-start' }}>
        <button className="primary" onClick={() => setOpen(true)}>Commander</button>
        <button className="secondary" onClick={() => setCart([])}>Vider</button>
      </div>
      <small className="muted">Le prix final et la commission sont recalculés par le serveur au moment de la commande.</small>
    </div>}
    <div className="notice" style={{ fontSize: 12 }}>
      <b>Achat en ligne</b> : produits des partenaires validés, payés sur la plateforme. <b>Annuaire fournisseurs</b> : fiches indicatives, vous contactez le fournisseur directement.
    </div>
    {loading ? <div className="loading">Chargement…</div> : (() => {
      const a = src !== 'annuaire' ? shown : []; const b = src !== 'ligne' && !cat ? shownDir : [];
      return a.length || b.length
        ? <div className="marketgrid">
            {a.map(p => <ProductCard key={'s' + p.id} p={p} db={db} onAdd={canBuy ? qty => add(p, qty) : undefined} />)}
            {b.map(p => <DirectoryCard key={'d' + p.id} p={p} db={db} phone={contacts[p.id]} />)}
          </div>
        : <div className="empty"><p>Aucun produit pour le moment. Les partenaires validés publient leurs produits après examen par l'administration.</p></div>;
    })()}
    {open && <div className="modal"><form className="modalcard" onSubmit={order}>
      <div className="sectionhead"><h2>Valider la commande</h2><button type="button" onClick={() => setOpen(false)} aria-label="Fermer">✕</button></div>
      <p><b>Total : {fcfa(total)}</b></p>
      <label>Adresse de livraison<input required minLength={5} maxLength={300} value={addr} onChange={e => setAddr(e.target.value)} /></label>
      <label>Téléphone de livraison<input required minLength={6} maxLength={30} value={phone} onChange={e => setPhone(e.target.value)} /></label>
      <label>Note pour le vendeur (facultatif)<input maxLength={500} value={note} onChange={e => setNote(e.target.value)} /></label>
      <div className="notice">Après la commande, vous payez en ligne (Mobile Money ou carte) depuis « Mes commandes » : le paiement est confirmé automatiquement. Le vendeur expédie ensuite ; vous confirmez la réception dans « Mes commandes ».</div>
      {msg && <div className="notice">{msg}</div>}
      <button className="primary wide" disabled={busy}>{busy ? 'Envoi…' : 'Confirmer la commande'}</button>
    </form></div>}
  </>;
}

// ===================== Commandes (acheteur ou partenaire) =====================
function OrderCard({ o, db, role, reload }: { o: any; db: DB; role: 'buyer' | 'partner' | 'admin'; reload: () => void }) {
  const [items, setItems] = useState<any[] | null>(null);
  const [msg, setMsg] = useState(''); const [busy, setBusy] = useState(false);
  const [lit, setLit] = useState(''); const [ref, setRef] = useState('');
  useEffect(() => { (async () => {
    const { data } = await db.from('shop_order_items').select('*').eq('order_id', o.id);
    setItems(data || []);
  })(); }, [db, o.id]);
  async function act(action: string, note?: string) {
    if (busy) return; setBusy(true); setMsg('');
    const { error } = await db.rpc('shop_order_action', { p_order: o.id, p_action: action, p_note: note ?? null });
    setBusy(false);
    if (error) setMsg(errText(error)); else { setLit(''); setRef(''); reload(); }
  }
  async function payOnline() {
    if (busy) return; setBusy(true); setMsg('');
    const { data, error } = await db.functions.invoke('notchpay-create', { body: { action: 'shop_pay', order_id: o.id } });
    if (error || !data?.ok) {
      let m = data?.error || 'Paiement impossible pour le moment.';
      try { const j = await (error as any)?.context?.json?.(); if (j?.error) m = j.error + (j.detail ? ' (' + j.detail + ')' : ''); } catch { /* ignore */ }
      setBusy(false); setMsg(m); return;
    }
    window.location.href = data.authorization_url;
  }
  async function checkPay() {
    if (busy) return; setBusy(true); setMsg('');
    const { data } = await db.functions.invoke('notchpay-create', { body: { action: 'shop_verify', order_id: o.id } });
    setBusy(false);
    if (data?.state === 'successful') reload(); else setMsg(data?.state === 'refund_due' ? REFUND_DUE : data?.state === 'pending' ? 'Paiement pas encore confirmé. Réessayez dans un instant.' : 'Aucun paiement en cours pour cette commande.');
  }
  const sell = role === 'partner' || role === 'admin';
  return <div className="tender" data-order={String(o.id).slice(0, 8)} style={{ display: 'block' }}>
    <div className="row"><span className="badge green">{o.status === 'annulee' && o.expired_at ? 'Annulée (non payée à temps)' : ORDER_STATUS[o.status] || o.status}</span><small className="muted">{fdate(o.created_at)} · n° {o.id.slice(0, 8)}</small></div>
    <h3 style={{ margin: '8px 0 4px' }}>{fcfa(o.gross_amount)}</h3>
    {(role !== 'buyer') && <p className="muted">Commission DulyAgrivia {fcfa(o.commission_amount)} · net partenaire {fcfa(o.partner_net)} · reversement : {PAYOUT[o.payout_status] || o.payout_status}</p>}
    {role === 'buyer' && <p className="muted">Reversement au partenaire : {PAYOUT[o.payout_status] || o.payout_status}</p>}
    <div style={{ fontSize: 12 }}>{(items || []).map(i => <div key={i.id}>• {i.product_name} × {i.qty} {i.unit} — {fcfa(i.line_total)}{role !== 'buyer' ? ` (taux ${i.commission_rate} %)` : ''}</div>)}</div>
    {role !== 'buyer' && <p className="muted">Livraison : {o.delivery_address} · {o.delivery_phone}{o.buyer_note ? ` · note : ${o.buyer_note}` : ''}</p>}
    {o.payment_reference && role === 'admin' && <p className="muted">Référence de paiement : {o.payment_reference}</p>}
    {o.status === 'remboursee' && role === 'admin' && <RefundPanel db={db} kind="shop" orderId={o.id} />}
    {o.status === 'remboursee' && role === 'buyer' && <p className="muted">Commande remboursée. Le remboursement peut demander plusieurs jours ouvrés pour arriver sur votre compte Mobile Money.</p>}
    {o.status === 'cree' && role !== 'partner' && <p className="muted">Stock réservé jusqu'au {holdEnd(o.created_at)}. Sans paiement, la commande est ensuite annulée.</p>}
    {o.status === 'annulee' && o.expired_at && role === 'buyer' && <p className="muted">Si vous aviez déjà payé, touchez « Vérifier mon paiement ».</p>}
    {o.payout_reference && <p className="muted">Référence du reversement : {o.payout_reference}</p>}
    {o.dispute_note && <p className="muted">Litige : {o.dispute_note}</p>}
    {msg && <div className="notice">{msg}</div>}
    <div className="row" style={{ gap: 8, justifyContent: 'flex-start', flexWrap: 'wrap', marginTop: 8 }}>
      {role === 'buyer' && o.status === 'cree' && <button className="primary" disabled={busy} onClick={payOnline}>Payer en ligne</button>}
      {role === 'buyer' && (o.status === 'cree' || (o.status === 'annulee' && o.expired_at)) && <button className="secondary" disabled={busy} onClick={checkPay}>Vérifier mon paiement</button>}
      {role !== 'partner' && o.status === 'cree' && <button className="secondary" disabled={busy} onClick={() => window.confirm('Annuler cette commande ?') && act('annuler')}>Annuler</button>}
      {role === 'buyer' && ['expediee', 'livree'].includes(o.status) && <button className="primary" disabled={busy} onClick={() => window.confirm('Confirmer que vous avez bien reçu la commande ? Le partenaire sera alors payé.') && act('recevoir')}>J'ai reçu la commande</button>}
      {sell && o.status === 'paye' && <button className="primary" disabled={busy} onClick={() => act('expedier')}>Marquer expédiée</button>}
      {sell && o.status === 'expediee' && <button className="primary" disabled={busy} onClick={() => act('livree')}>Marquer livrée</button>}
    </div>
    {role === 'buyer' && ['expediee', 'livree'].includes(o.status) && <div style={{ marginTop: 8 }}>
      <input aria-label="Décrivez le problème" value={lit} onChange={e => setLit(e.target.value)} placeholder="Un problème ? Décrivez-le (10 caractères minimum)" maxLength={500} style={{ width: '100%', padding: 9, border: '1px solid #dfe8e2', borderRadius: 10 }} />
      <button className="secondary" style={{ marginTop: 6 }} disabled={busy || lit.trim().length < 10} onClick={() => act('litige', lit)}>Signaler un litige</button>
    </div>}
    {role === 'admin' && <div style={{ marginTop: 8, display: 'grid', gap: 6 }}>
      {o.payout_status === 'a_verser' && <PayoutInfo db={db} kind="shop" o={o} />}
      {['cree', 'a_verser'].some(s => s === o.status || s === o.payout_status) && <RefField label={o.status === 'cree' ? 'Référence du paiement reçu' : 'Référence du reversement'} value={ref} onChange={setRef} />}
      <div className="row" style={{ gap: 8, justifyContent: 'flex-start', flexWrap: 'wrap' }}>
        {o.status === 'cree' && <button className="primary" disabled={busy || ref.trim().length < 4} onClick={() => window.confirm(`Avez-vous VRAIMENT reçu ${fcfa(o.gross_amount)} pour cette commande ?\n\nÀ utiliser seulement si l’argent est arrivé sans confirmation automatique.`) && act('marquer_paye', ref)}>Marquer payée (secours)</button>}
        {o.status === 'litige' && <button className="secondary" disabled={busy} onClick={() => window.confirm('Libérer le paiement au partenaire ?') && act('liberer')}>Libérer au partenaire</button>}
        {o.payout_status === 'a_verser' && <button className="primary" disabled={busy || ref.trim().length < 4} onClick={() => window.confirm(`Confirmer que le partenaire a bien reçu ${fcfa(o.partner_net)} ?`) && act('marquer_verse', ref)}>Marquer reversé</button>}
        {o.payment_status === 'paye' && o.payout_status !== 'verse' && <button className="secondary" disabled={busy} onClick={() => window.confirm('Rembourser l\'acheteur ?\n\nCe bouton remet le stock et ferme la commande. Il ne rend pas encore l\'argent : ensuite, touchez « Rembourser via Notch Pay » sur la commande.') && act('rembourser')}>Rembourser l'acheteur</button>}
      </div>
    </div>}
  </div>;
}

function OrderList({ db, role, userId }: { db: DB; role: 'buyer' | 'partner' | 'admin'; userId: string }) {
  const [rows, setRows] = useState<any[]>([]); const [loading, setLoading] = useState(true);
  const load = useCallback(async () => {
    let qy = db.from('shop_orders').select('*').order('created_at', { ascending: false }).limit(100);
    if (role === 'buyer') qy = qy.eq('buyer_id', userId); else if (role === 'partner') qy = qy.eq('partner_id', userId);
    const { data } = await qy; setRows(data || []); setLoading(false);
  }, [db, role, userId]);
  useEffect(() => { load(); }, [load]);
  if (loading) return <div className="loading">Chargement…</div>;
  if (!rows.length) return <div className="empty"><p>{role === 'buyer' ? 'Vous n\'avez pas encore passé de commande.' : role === 'partner' ? 'Aucune commande payée pour le moment. Une commande apparaît ici après son paiement.' : 'Aucune commande pour le moment.'}</p></div>;
  return <div className="tenderlist">{rows.map(o => <OrderCard key={o.id} o={o} db={db} role={role} reload={load} />)}</div>;
}

// ===================== Espace partenaire =====================
function ApplyForm({ db, onDone, existing }: { db: DB; onDone: () => void; existing?: any }) {
  const [f, setF] = useState({ company: existing?.company_name || '', type: existing?.partner_type || 'fournisseur_intrants', legal: existing?.legal_ref || '', phone: existing?.phone || '',
    address: existing?.address || '', method: existing?.payout_method || 'mobile_money', account: existing?.payout_account || '' });
  const [ok, setOk] = useState(false); const [busy, setBusy] = useState(false); const [msg, setMsg] = useState('');
  async function save(e: React.FormEvent) {
    e.preventDefault(); if (busy) return; setBusy(true); setMsg('');
    const { error } = await db.rpc('shop_apply_partner', { p_company: f.company, p_type: f.type, p_legal_ref: f.legal || null, p_phone: f.phone, p_address: f.address || null,
      p_payout_method: f.method, p_payout_account: f.account, p_terms_version: TERMS_VERSION, p_accept: ok });
    setBusy(false);
    if (error) setMsg(errText(error)); else onDone();
  }
  return <form className="section" onSubmit={save}>
    <div className="notice">Devenez partenaire vendeur : publiez vos produits (intrants, matériel, engins, produits agricoles). L'administration valide votre dossier puis chacune de vos fiches avant publication. Quand un produit est vendu, vous recevez le montant moins la commission de DulyAgrivia, après la réception confirmée par l'acheteur.</div>
    <div className="modalcard" style={{ maxWidth: 560, margin: '0 auto', boxShadow: 'none', border: '1px solid #dfe8e2' }}>
      <label>Nom de l'entreprise ou du vendeur<input required minLength={2} maxLength={120} value={f.company} onChange={e => setF({ ...f, company: e.target.value })} /></label>
      <label>Type de partenaire<select value={f.type} onChange={e => setF({ ...f, type: e.target.value })}>{PARTNER_TYPES.map(t => <option key={t[0]} value={t[0]}>{t[1]}</option>)}</select></label>
      <label>Numéro RCCM / NIU / agrément (si vous en avez)<input maxLength={80} value={f.legal} onChange={e => setF({ ...f, legal: e.target.value })} /></label>
      <label>Téléphone<input required minLength={6} maxLength={30} value={f.phone} onChange={e => setF({ ...f, phone: e.target.value })} /></label>
      <label>Adresse<input maxLength={300} value={f.address} onChange={e => setF({ ...f, address: e.target.value })} /></label>
      <label>Moyen pour recevoir vos paiements<select value={f.method} onChange={e => setF({ ...f, method: e.target.value })}><option value="mobile_money">Mobile Money</option><option value="virement">Virement bancaire</option></select></label>
      <label>Numéro Mobile Money ou compte<input required minLength={6} maxLength={60} value={f.account} onChange={e => setF({ ...f, account: e.target.value })} /></label>
      <AcceptTerms docId="partenaires" label="J'ai lu et j'accepte les conditions des partenaires vendeurs, y compris la commission." checked={ok} onChange={setOk} />
      {msg && <div className="notice">{msg}</div>}
      <button className="primary wide" disabled={busy || !ok}>{busy ? 'Envoi…' : 'Envoyer ma demande'}</button>
    </div>
  </form>;
}

const EMPTY_PRODUCT = { name: '', category: 'engrais', sector: 'agriculture', description: '', unit: 'sac', price: '', stock: '', ingredient: '', reg: '' };

function ProductForm({ db, userId, product, onClose }: { db: DB; userId: string; product?: any; onClose: (changed: boolean) => void }) {
  const [f, setF] = useState(product ? { name: product.name, category: product.category, sector: product.sector, description: product.description || '', unit: product.unit,
    price: String(product.price), stock: String(product.stock_qty), ingredient: product.active_ingredient || '', reg: product.regulatory_ref || '' } : { ...EMPTY_PRODUCT });
  const [photos, setPhotos] = useState<string[]>(product?.photos || []);
  const [busy, setBusy] = useState(false); const [msg, setMsg] = useState('');
  const regulated = f.category === 'phytosanitaire' || f.category === 'veterinaire';

  async function addPhotos(files: FileList | null) {
    if (!files || !files.length) return; setMsg('');
    if (photos.length + files.length > 6) { setMsg('6 photos au maximum.'); return; }
    const added: string[] = [];
    for (const file of Array.from(files)) {
      try {
        const blob = await compressImage(file);
        const path = `${userId}/shop/${Date.now().toString(36)}${Math.random().toString(36).slice(2, 6)}.jpg`;
        const up = await db.storage.from('market-images').upload(path, blob, { contentType: 'image/jpeg', upsert: false });
        if (up.error) { setMsg('Envoi de la photo impossible : ' + up.error.message); break; }
        added.push(path);
      } catch (e: any) { setMsg(errText(e)); break; }
    }
    if (added.length) setPhotos(p => [...p, ...added]);
  }
  async function save(submit: boolean) {
    if (busy) return;
    const price = Math.floor(Number(f.price)); const stock = Math.floor(Number(f.stock));
    if (!f.name.trim() || f.name.trim().length < 3) { setMsg('Nom trop court.'); return; }
    if (!(price > 0)) { setMsg('Prix en FCFA (nombre entier supérieur à 0).'); return; }
    if (!(stock >= 0)) { setMsg('Stock : nombre entier, 0 ou plus.'); return; }
    if (submit && regulated && f.reg.trim().length < 3) { setMsg('Numéro d\'homologation (phytosanitaire) ou d\'AMM (vétérinaire) obligatoire.'); return; }
    if (submit && photos.length < 1) { setMsg('Ajoutez au moins une photo réelle du produit.'); return; }
    setBusy(true); setMsg('');
    const row: any = { name: f.name.trim(), category: f.category, sector: f.sector, description: f.description.trim() || null, unit: f.unit.trim() || 'unité', price, stock_qty: stock,
      active_ingredient: f.ingredient.trim() || null, regulatory_ref: f.reg.trim() || null, photos };
    let error: any;
    if (product) {
      // un produit publié dont le contenu change repart en validation (décidé par le serveur) ; sinon on suit le choix du partenaire
      if (product.status !== 'publie') row.status = submit ? 'soumis' : 'brouillon';
      ({ error } = await db.from('shop_products').update(row).eq('id', product.id));
    } else {
      row.partner_id = userId; row.status = submit ? 'soumis' : 'brouillon';
      ({ error } = await db.from('shop_products').insert(row));
    }
    setBusy(false);
    if (error) setMsg(errText(error)); else onClose(true);
  }
  return <div className="modal"><div className="modalcard" style={{ maxWidth: 520 }}>
    <div className="sectionhead"><h2>{product ? 'Modifier le produit' : 'Nouveau produit'}</h2><button type="button" onClick={() => onClose(false)} aria-label="Fermer">✕</button></div>
    <label>Nom du produit<input maxLength={120} value={f.name} onChange={e => setF({ ...f, name: e.target.value })} /></label>
    <label>Catégorie<select value={f.category} onChange={e => setF({ ...f, category: e.target.value })}>{SHOP_CATEGORIES.map(c => <option key={c[0]} value={c[0]}>{c[1]}</option>)}</select></label>
    <label>Secteur<select value={f.sector} onChange={e => setF({ ...f, sector: e.target.value })}><option value="agriculture">Agriculture</option><option value="elevage">Élevage</option></select></label>
    <label>Description (nature, composition, conditionnement)<input maxLength={2000} value={f.description} onChange={e => setF({ ...f, description: e.target.value })} /></label>
    <label>Unité de vente (sac, litre, pièce, kg…)<input maxLength={30} value={f.unit} onChange={e => setF({ ...f, unit: e.target.value })} /></label>
    <label>Prix par unité (FCFA, entier)<input inputMode="numeric" value={f.price} onChange={e => setF({ ...f, price: e.target.value })} /></label>
    <label>Stock disponible<input inputMode="numeric" value={f.stock} onChange={e => setF({ ...f, stock: e.target.value })} /></label>
    {regulated && <>
      <div className="notice">Produit réglementé : seuls les produits homologués (phytosanitaires) ou autorisés (vétérinaires) peuvent être vendus. L'administration contrôle ces références ; un produit à matière active interdite est refusé.</div>
      <label>{f.category === 'phytosanitaire' ? 'Numéro d\'homologation (obligatoire)' : 'Numéro d\'AMM (obligatoire)'}<input maxLength={120} value={f.reg} onChange={e => setF({ ...f, reg: e.target.value })} /></label>
      <label>Matière active<input maxLength={200} value={f.ingredient} onChange={e => setF({ ...f, ingredient: e.target.value })} /></label>
    </>}
    <label>Photos réelles du produit (1 minimum, 6 maximum)<input type="file" accept="image/*" multiple onChange={e => { addPhotos(e.target.files); e.target.value = ''; }} /></label>
    <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>{photos.map(p => <span key={p} style={{ position: 'relative' }}>
      <img src={photoUrl(db, p)} alt="" style={{ width: 64, height: 64, objectFit: 'cover', borderRadius: 8 }} />
      <button type="button" className="linkbtn" onClick={() => setPhotos(photos.filter(x => x !== p))} style={{ position: 'absolute', right: -4, top: -4, background: '#fff', borderRadius: 99 }} aria-label="Retirer la photo">✕</button>
    </span>)}</div>
    {msg && <div className="notice">{msg}</div>}
    <div className="row" style={{ gap: 8, marginTop: 12, justifyContent: 'flex-start', flexWrap: 'wrap' }}>
      <button className="secondary" disabled={busy} onClick={() => save(false)}>Enregistrer en brouillon</button>
      <button className="primary" disabled={busy} onClick={() => save(true)}>{busy ? 'Envoi…' : 'Soumettre à validation'}</button>
    </div>
  </div></div>;
}

function PartnerSpace({ db, userId }: { db: DB; userId: string }) {
  const [partner, setPartner] = useState<any>(null); const [loading, setLoading] = useState(true);
  const [tab, setTab] = useState<'produits' | 'commandes'>(() => (peekFocus('boutique')?.tab === 'partenaire' ? 'commandes' : 'produits'));
  const [products, setProducts] = useState<any[]>([]); const [form, setForm] = useState<any>(null);
  const [rules, setRules] = useState<any[]>([]);
  const load = useCallback(async () => {
    const { data: p } = await db.from('shop_partners').select('*').eq('user_id', userId).maybeSingle();
    setPartner(p);
    if (p?.status === 'valide') {
      const [pr, ru] = await Promise.all([
        db.from('shop_products').select('*').eq('partner_id', userId).order('created_at', { ascending: false }),
        db.from('commission_rules').select('*').eq('partner_id', userId).eq('active', true),
      ]);
      setProducts(pr.data || []); setRules(ru.data || []);
    }
    setLoading(false);
  }, [db, userId]);
  useEffect(() => { load(); }, [load]);
  async function del(id: string) { if (window.confirm('Supprimer ce produit ?')) { await db.from('shop_products').delete().eq('id', id); load(); } }
  async function archive(id: string) { await db.from('shop_products').update({ status: 'archive' }).eq('id', id); load(); }

  if (loading) return <div className="loading">Chargement…</div>;
  if (!partner || partner.status === 'refuse') return <>
    {partner?.status === 'refuse' && <div className="notice">Votre demande a été refusée{partner.review_note ? ` : ${partner.review_note}` : ''}. Vous pouvez la corriger et la renvoyer.</div>}
    <ApplyForm db={db} onDone={load} existing={partner || undefined} />
  </>;
  if (partner.status === 'en_attente') return <div className="notice">Votre demande « {partner.company_name} » est en attente de validation par l'administration. Vous serez prévenu dans vos notifications dès qu'elle sera examinée.</div>;
  if (partner.status === 'suspendu') return <div className="notice">Votre compte partenaire est suspendu{partner.review_note ? ` : ${partner.review_note}` : ''}. Contactez l'administration.</div>;
  return <>
    <div className="notice"><b>{partner.company_name}</b> — partenaire validé. Les produits sont publiés après examen par l'administration. Le taux de commission est fixé par le serveur et affiché sur chaque commande.
      {rules.length > 0 && <div style={{ marginTop: 6 }}>Accord particulier : {rules.map(r => `${r.label} (${r.rate_percent} %)`).join(' · ')}</div>}</div>
    <div className="tabs"><button className={tab === 'produits' ? 'selected' : ''} onClick={() => setTab('produits')}>Mes produits</button><button className={tab === 'commandes' ? 'selected' : ''} onClick={() => setTab('commandes')}>Commandes reçues</button></div>
    {tab === 'produits' ? <>
      <button className="primary" onClick={() => setForm({})} style={{ marginBottom: 12 }}>＋ Nouveau produit</button>
      {products.length ? <div className="tenderlist">{products.map(p => <div className="tender" key={p.id}><div className="tendermain">
        <span className="badge green">{PRODUCT_STATUS[p.status] || p.status}</span>
        <h3>{p.name}</h3><p>{catLabel(p.category)} · {fcfa(p.price)} / {p.unit} · stock {p.stock_qty}</p>
        {p.review_note && <p className="muted">Message de l'administration : {p.review_note}</p>}
        <div className="row" style={{ gap: 8, justifyContent: 'flex-start', marginTop: 8, flexWrap: 'wrap' }}>
          <button className="secondary" onClick={() => setForm(p)}>Modifier</button>
          {p.status === 'publie' && <button className="secondary" onClick={() => archive(p.id)}>Retirer de la vente</button>}
          {['brouillon', 'refuse', 'archive'].includes(p.status) && <button className="secondary" onClick={() => del(p.id)}>Supprimer</button>}
        </div></div></div>)}</div> : <div className="empty"><p>Aucun produit. Ajoutez votre premier produit.</p></div>}
      {form && <ProductForm db={db} userId={userId} product={form.id ? form : undefined} onClose={ch => { setForm(null); if (ch) load(); }} />}
    </> : <OrderList db={db} role="partner" userId={userId} />}
  </>;
}

// ===================== Écran principal =====================
export function Boutique({ db, userId, role, sector }: { db: DB; userId: string; role: string; sector?: string }) {
  const canBuy = role !== 'ouvrier';
  const canPartner = role !== 'ouvrier';
  const [tab, setTab] = useState<'catalogue' | 'commandes' | 'partenaire'>(() => { const t = peekFocus('boutique')?.tab; return t === 'commandes' || t === 'partenaire' ? t : 'catalogue'; });
  const [flash, setFlash] = useState('');
  useEffect(() => {
    if (typeof window === 'undefined') return;
    const q = new URLSearchParams(window.location.search);
    if (q.get('paiement') !== 'boutique') return;
    const oid = q.get('commande') || '';
    window.history.replaceState({}, '', window.location.pathname);
    setTab('commandes');
    if (/^[0-9a-f-]{36}$/.test(oid)) (async () => {
      const { data } = await db.functions.invoke('notchpay-create', { body: { action: 'shop_verify', order_id: oid } });
      setFlash(data?.state === 'successful' ? 'Paiement confirmé. Le partenaire va préparer votre commande.' : data?.state === 'refund_due' ? REFUND_DUE : 'Paiement en cours de confirmation. Touchez « Vérifier mon paiement » dans un instant.');
    })();
  }, [db]);
  return <>
    <div className="pageintro"><div><span className="eyebrow">BOUTIQUE</span><h1>Boutique</h1>
      <p>Semences, engrais, produits phytosanitaires et vétérinaires, aliments, matériel et engins : achat en ligne chez les partenaires validés, et annuaire des fournisseurs locaux. Les produits réglementés affichent leur numéro d'homologation ou d'AMM.</p></div></div>
    <div className="tabs">
      <button className={tab === 'catalogue' ? 'selected' : ''} onClick={() => setTab('catalogue')}>Catalogue</button>
      {canBuy && <button className={tab === 'commandes' ? 'selected' : ''} onClick={() => setTab('commandes')}>Mes commandes</button>}
      {canPartner && <button className={tab === 'partenaire' ? 'selected' : ''} onClick={() => setTab('partenaire')}>Espace partenaire</button>}
    </div>
    {flash && <div className="notice">{flash}</div>}
    {tab === 'catalogue' && <Catalogue db={db} userId={userId} canBuy={canBuy} sector={sector || 'agriculture'} onOrdered={() => { setFlash('Commande enregistrée. Ouvrez « Mes commandes » et touchez « Payer en ligne » dans les 24 heures.'); setTab('commandes'); }} />}
    {tab === 'commandes' && canBuy && <OrderList db={db} role="buyer" userId={userId} />}
    {tab === 'partenaire' && canPartner && <PartnerSpace db={db} userId={userId} />}
  </>;
}

// ===================== Administration : partenaires, produits, commandes =====================
export function AdminShop({ db }: { db: DB }) {
  const [tab, setTab] = useState<'partenaires' | 'produits' | 'commandes'>(() => (peekFocus('admin')?.tab === 'commandes' ? 'commandes' : 'partenaires'));
  const [partners, setPartners] = useState<any[]>([]); const [products, setProducts] = useState<any[]>([]);
  const [note, setNote] = useState<Record<string, string>>({}); const [msg, setMsg] = useState('');
  const load = useCallback(async () => {
    const [a, b] = await Promise.all([
      db.from('shop_partners').select('*').order('created_at', { ascending: false }).limit(200),
      db.from('shop_products').select('*').in('status', ['soumis', 'publie', 'suspendu']).order('updated_at', { ascending: false }).limit(200),
    ]);
    setPartners(a.data || []); setProducts(b.data || []);
  }, [db]);
  useEffect(() => { load(); }, [load]);
  async function setPartner(id: string, status: string) {
    setMsg(''); const n = (note[id] || '').trim();
    const { error } = await db.from('shop_partners').update({ status, review_note: n || null }).eq('user_id', id);
    if (error) setMsg(errText(error)); else load();
  }
  async function setProduct(id: string, status: string) {
    setMsg(''); const n = (note[id] || '').trim();
    const { error } = await db.from('shop_products').update({ status, review_note: n || null }).eq('id', id);
    if (error) setMsg(errText(error)); else load();
  }
  const pending = partners.filter(p => p.status === 'en_attente').length; const toReview = products.filter(p => p.status === 'soumis').length;
  return <section className="section">
    <div className="sectionhead"><h2>Boutique des partenaires</h2></div>
    <div className="tabs">
      <button className={tab === 'partenaires' ? 'selected' : ''} onClick={() => setTab('partenaires')}>Partenaires <span>{pending}</span></button>
      <button className={tab === 'produits' ? 'selected' : ''} onClick={() => setTab('produits')}>Produits à valider <span>{toReview}</span></button>
      <button className={tab === 'commandes' ? 'selected' : ''} onClick={() => setTab('commandes')}>Commandes</button>
    </div>
    {msg && <div className="notice">{msg}</div>}
    {tab === 'partenaires' && <div className="tenderlist">{partners.length ? partners.map(p => <div className="tender" key={p.user_id} style={{ display: 'block' }}>
      <span className="badge green">{PARTNER_STATUS[p.status] || p.status}</span>
      <h3 style={{ margin: '6px 0' }}>{p.company_name}</h3>
      <p className="muted">{PARTNER_TYPES.find(t => t[0] === p.partner_type)?.[1]} · RCCM/NIU : {p.legal_ref || 'non renseigné'} · {p.phone} · {p.address || 'adresse non renseignée'}</p>
      <p className="muted">Paiement : {p.payout_method === 'mobile_money' ? 'Mobile Money' : 'Virement'} {p.payout_account} · conditions acceptées (version {p.terms_version}) le {fdate(p.terms_accepted_at)}</p>
      <input aria-label="Motif" value={note[p.user_id] || ''} onChange={e => setNote({ ...note, [p.user_id]: e.target.value })} placeholder="Motif (obligatoire pour refuser ou suspendre)" maxLength={500} style={{ width: '100%', padding: 9, border: '1px solid #dfe8e2', borderRadius: 10 }} />
      <div className="row" style={{ gap: 8, justifyContent: 'flex-start', marginTop: 8, flexWrap: 'wrap' }}>
        {p.status !== 'valide' && <button className="primary" onClick={() => window.confirm('Valider ce partenaire ? Vérifiez ses références avant.') && setPartner(p.user_id, 'valide')}>Valider</button>}
        {p.status !== 'refuse' && <button className="secondary" onClick={() => setPartner(p.user_id, 'refuse')}>Refuser</button>}
        {p.status === 'valide' && <button className="secondary" onClick={() => setPartner(p.user_id, 'suspendu')}>Suspendre</button>}
      </div></div>) : <div className="empty"><p>Aucun partenaire pour le moment.</p></div>}</div>}
    {tab === 'produits' && <div className="tenderlist">{products.length ? products.map(p => <div className="tender" key={p.id} style={{ display: 'block' }}>
      <span className="badge green">{PRODUCT_STATUS[p.status] || p.status}</span>
      <h3 style={{ margin: '6px 0' }}>{p.name} — {fcfa(p.price)} / {p.unit}</h3>
      <p className="muted">{p.partner_name} · {catLabel(p.category)} · stock {p.stock_qty}{p.regulatory_ref ? ` · réf. réglementaire : ${p.regulatory_ref}` : ''}{p.active_ingredient ? ` · matière active : ${p.active_ingredient}` : ''}</p>
      {p.description && <p style={{ fontSize: 12 }}>{p.description}</p>}
      <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>{(p.photos || []).map((ph: string) => <img key={ph} src={photoUrl(db, ph)} alt="" style={{ width: 64, height: 64, objectFit: 'cover', borderRadius: 8 }} />)}</div>
      <input aria-label="Motif" value={note[p.id] || ''} onChange={e => setNote({ ...note, [p.id]: e.target.value })} placeholder="Motif (obligatoire pour refuser ou suspendre)" maxLength={500} style={{ width: '100%', padding: 9, border: '1px solid #dfe8e2', borderRadius: 10, marginTop: 8 }} />
      <div className="row" style={{ gap: 8, justifyContent: 'flex-start', marginTop: 8, flexWrap: 'wrap' }}>
        {p.status !== 'publie' && <button className="primary" onClick={() => setProduct(p.id, 'publie')}>Publier</button>}
        {p.status === 'soumis' && <button className="secondary" onClick={() => setProduct(p.id, 'refuse')}>Refuser</button>}
        {p.status === 'publie' && <button className="secondary" onClick={() => setProduct(p.id, 'suspendu')}>Suspendre</button>}
      </div></div>) : <div className="empty"><p>Aucun produit en attente.</p></div>}</div>}
    {tab === 'commandes' && <OrderList db={db} role="admin" userId="" />}
  </section>;
}
