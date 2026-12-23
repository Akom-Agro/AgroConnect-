// Accord garanti sur un appel d'offres (lot 142) : prix du producteur, confirmation par l'acheteur, suivi des paiements.
// Tous les montants et délais sont calculés par la base (tender_deal_preview / tender_deal_open) ; cet écran les affiche.
import React, { useCallback, useEffect, useState } from 'react';
import type { SupabaseClient } from '@supabase/supabase-js';
import { openFocus } from './notiflink';

export type Deal = {
  response_id: string; order_id: string; status: string; deposit_status: string; first_due_at: string | null;
  gross_amount: number; deposit_amount: number; second_amount: number | null; second_due_date: string | null;
  second_paid_at: string | null; cancel_reason: string | null;
};

const fcfa = (n: number | string | null | undefined) => `${Number(n || 0).toLocaleString('fr-FR')} FCFA`;
const fwhen = (s: string | null) => (s ? new Date(s).toLocaleString('fr-FR', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' }) : '');
const errText = (e: any): string => String(e?.message || e || 'Erreur').replace(/^(?:[A-Za-z]*Error|ERROR)\s*:\s*/, '').slice(0, 240);

export function priceLine(price: number | null | undefined, volume: number | string): string {
  const p = Number(price || 0);
  if (!(p > 0)) return 'Prix non indiqué';
  return `${p.toLocaleString('fr-FR')} FCFA/kg • total ${fcfa(p * Math.floor(Number(volume) || 0))}`;
}

const AFTER_ADVANCE: Record<string, string> = {
  paye: 'Tout est payé : le producteur doit livrer.', expediee: 'Commande expédiée.', livree: 'Commande livrée : à confirmer par l’acheteur.',
  recue: 'Commande reçue par l’acheteur.', litige: 'En litige : DulyAgrivia s’en occupe.', remboursee: 'Accord terminé : l’acheteur est remboursé.'
};

export function TenderDeal({ db, response, side, isBuyer, deal, dealsFailed, myPhone, fmt, onChanged, goMarket }: {
  db: SupabaseClient; response: { id: string; status: string; price_per_kg?: number | null; offered_volume_kg: number };
  side: 'buyer' | 'producer'; isBuyer: boolean; deal: Deal | undefined; dealsFailed: boolean; myPhone: string;
  fmt: (d: string | null) => string; onChanged: () => void; goMarket: () => void;
}) {
  const [price, setPrice] = useState('');
  const [terms, setTerms] = useState<any>(null);
  const [termsError, setTermsError] = useState('');
  const [addr, setAddr] = useState('');
  const [phone, setPhone] = useState(myPhone);
  const [accept, setAccept] = useState(false);
  const [busy, setBusy] = useState(false);
  const [msg, setMsg] = useState('');
  const accepted = response.status === 'accepted';
  const hasPrice = Number(response.price_per_kg || 0) > 0;
  const needTerms = accepted && hasPrice && !deal && !dealsFailed;

  const loadTerms = useCallback(async () => {
    setTermsError('');
    const { data, error } = await db.rpc('tender_deal_preview', { p_response: response.id });
    if (error || !data) { setTerms(null); setTermsError(errText(error || 'Conditions non chargées. Actualisez la page.')); return; }
    setTerms(data);
  }, [db, response.id]);
  useEffect(() => { if (needTerms) void loadTerms(); }, [needTerms, loadTerms, response.price_per_kg]);

  if (!accepted && !deal) return null;

  function openOrder(orderId: string) {
    openFocus({ screen: 'market', tab: 'cmd', ref: orderId.slice(0, 8) });
    goMarket();
  }

  async function savePrice(e: React.FormEvent) {
    e.preventDefault();
    if (busy) return;
    const p = Number(price);
    if (!Number.isInteger(p) || p < 1 || p > 10000000) { setMsg('Indiquez un prix au kilo en FCFA, sans virgule.'); return; }
    if (!window.confirm(`Votre prix : ${fcfa(p)} le kilo\nTotal : ${fcfa(p * Math.floor(Number(response.offered_volume_kg) || 0))}\n\nCe prix ne pourra plus être modifié. Confirmer ?`)) return;
    setBusy(true); setMsg('');
    const { data, error } = await db.from('tender_responses').update({ price_per_kg: p }).eq('id', response.id).select('id');
    setBusy(false);
    if (error || !data?.length) { setMsg(errText(error || 'Prix non enregistré. Actualisez la page puis réessayez.')); return; }
    onChanged();
  }

  async function open(e: React.FormEvent) {
    e.preventDefault();
    if (busy || !terms) return;
    if (addr.trim().length < 5) { setMsg('Indiquez le lieu de livraison (ville, quartier, repère).'); return; }
    if (!/^\+?[0-9 .-]{8,20}$/.test(phone.trim())) { setMsg('Indiquez un numéro de téléphone valide.'); return; }
    if (!accept) { setMsg('Cochez « J’accepte ces conditions ».'); return; }
    if (!window.confirm(`Confirmer l’accord ?\n\nTotal : ${fcfa(terms.gross)}\nAvance à payer : ${fcfa(terms.first)}`)) return;
    setBusy(true); setMsg('');
    const { data, error } = await db.rpc('tender_deal_open', { p_response: response.id, p_address: addr.trim(), p_phone: phone.trim(), p_accept: true });
    setBusy(false);
    if (error || !data) { setMsg(errText(error || 'Accord non enregistré.')); return; }
    openOrder(String(data));
  }

  let body: React.ReactNode;
  if (dealsFailed) body = <p>La situation de l’accord n’a pas pu être chargée. Actualisez la page.</p>;
  else if (deal) {
    const second = deal.second_amount && !deal.second_paid_at ? Number(deal.second_amount) : 0;
    body = <>
      {deal.status === 'cree' && <p>{side === 'buyer' ? 'Payez' : 'L’acheteur doit payer'} l’avance de <b>{fcfa(deal.deposit_amount)}</b> avant le <b>{fwhen(deal.first_due_at)}</b>, sinon l’accord est annulé.{side === 'producer' && ' N’engagez pas de frais avant « Avance reçue ».'}</p>}
      {deal.status === 'avance_payee' && <p><span className="badge green">AVANCE REÇUE</span> {fcfa(deal.deposit_amount)} gardés par DulyAgrivia jusqu’à la livraison.</p>}
      {deal.status === 'avance_payee' && second > 0 && <p>Complément d’avance : <b>{fcfa(second)}</b> avant le <b>{fmt(deal.second_due_date)}</b>.</p>}
      {deal.status === 'annulee' && <p>Accord annulé.</p>}
      {AFTER_ADVANCE[deal.status] && <p>{AFTER_ADVANCE[deal.status]}</p>}
      {(side === 'buyer' || deal.status !== 'cree') && <div className="aa-actions">
        <button type="button" className={side === 'buyer' && (deal.status === 'cree' || second > 0) ? 'primary' : 'secondary'} onClick={() => openOrder(deal.order_id)}>
          {side === 'buyer' && deal.status === 'cree' ? 'Payer l’avance' : side === 'buyer' && deal.status === 'avance_payee' && second > 0 ? 'Payer le complément' : 'Voir la commande'}
        </button>
      </div>}
    </>;
  } else if (!hasPrice) {
    body = side === 'producer' ? <form onSubmit={savePrice}>
      <p>Indiquez votre prix pour que l’acheteur puisse payer l’avance.</p>
      <label>Votre prix (FCFA par kilo)<input type="number" inputMode="numeric" min="1" max="10000000" step="1" required value={price} onChange={e => { setPrice(e.target.value); setMsg(''); }} /></label>
      <div className="aa-actions"><button className="primary" disabled={busy}>Enregistrer mon prix</button></div>
    </form> : <p>Le producteur n’a pas encore indiqué son prix. Vous serez prévenu.</p>;
  } else if (termsError) body = <p>{termsError}</p>;
  else if (!terms) body = <p>Chargement des conditions…</p>;
  else if (terms.expired) body = <p>Le délai pour confirmer l’accord est dépassé : il va être annulé.</p>;
  else {
    const schedule = <ul className="deal-steps">
      <li>Avance ({Number(terms.rate)} %) : <b>{fcfa(terms.first)}</b> avant le {fwhen(terms.first_due)}</li>
      {terms.second ? <li>Complément : <b>{fcfa(terms.second)}</b> avant le {fmt(terms.second_due)} ({terms.second_days} jours avant la récolte)</li> : null}
      <li>Solde : <b>{fcfa(terms.balance)}</b> quand la récolte est prête ({terms.balance_hours} h pour payer)</li>
      <li>L’argent est gardé par DulyAgrivia jusqu’à la livraison.</li>
    </ul>;
    body = !isBuyer || side !== 'buyer' ? <>
      <p>En attente de la confirmation de l’acheteur. {side === 'producer' && 'N’engagez pas de frais avant « Avance reçue ».'}</p>
      {schedule}
    </> : terms.demo ? <p>Appel de démonstration : aucun paiement possible.</p> : <form onSubmit={open}>
      <p>{fcfa(terms.price)} × {Number(terms.qty).toLocaleString('fr-FR')} kg = <b>{fcfa(terms.gross)}</b></p>
      {schedule}
      <p className="muted">• Avance non payée à temps : l’accord est annulé.<br />• Vous abandonnez après l’avance, ou un paiement n’est pas fait : le producteur garde ce qui est payé.<br />• Le producteur ne peut pas livrer ou la récolte est perdue : tout vous est rendu (hors frais du prestataire de paiement).</p>
      <label>Lieu de livraison<input maxLength={300} value={addr} onChange={e => { setAddr(e.target.value); setMsg(''); }} placeholder="Ville, quartier, repère" /></label>
      <label>Votre téléphone (vu seulement par DulyAgrivia)<input type="tel" inputMode="tel" maxLength={20} autoComplete="tel" value={phone} onChange={e => { setPhone(e.target.value); setMsg(''); }} placeholder="690 00 00 00" /></label>
      <label className="deal-accept"><input type="checkbox" checked={accept} onChange={e => { setAccept(e.target.checked); setMsg(''); }} /><span>J’accepte ces conditions.</span></label>
      <div className="aa-actions"><button className="primary" disabled={busy}>{busy ? 'Envoi…' : 'Confirmer l’accord'}</button></div>
    </form>;
  }

  return <div className="afteraccept tenderdeal">
    <b className="aa-title">Accord garanti</b>
    {body}
    {msg && <p className="notice" role="alert">{msg}</p>}
  </div>;
}
