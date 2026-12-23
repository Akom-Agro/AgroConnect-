// Après l'acceptation d'une proposition (cahier des charges §8) : mise en relation et plantation réelle.
// Chacun choisit de montrer son nom et son numéro ; la base refait tous les contrôles
// (docs/migration_v4_58_mise_en_relation_plantation.sql).
import React, { useState } from 'react';
import type { SupabaseClient } from '@supabase/supabase-js';
import { addDays, FitBadge, Period } from './tenderfit';

export type Followed = {
  id: string; status: string; field_id: string | null;
  producer_shares_phone?: boolean; buyer_shares_phone?: boolean;
  actual_planting_date?: string | null; planting_harvest_date?: string | null;
};
export type Contact = { response_id: string; name: string | null; phone: string | null };

// Numéro au format international sans « + » (un numéro camerounais de 9 chiffres reçoit 237).
export function intlPhone(raw: string | null | undefined): string {
  let d = String(raw || '').replace(/\D/g, '');
  if (d.startsWith('00')) d = d.slice(2);
  if (d.length === 9 && d.startsWith('6')) d = '237' + d;
  return d.length >= 8 && d.length <= 15 ? d : '';
}

// Date du jour au Cameroun (UTC+1).
const todayDouala = () => new Date(Date.now() + 3600 * 1000).toISOString().slice(0, 10);

export function AfterAccept({ db, response, side, tender, contact, contactsFailed, myPhone, fmt, onChanged, onProfile }: {
  db: SupabaseClient; response: Followed; side: 'buyer' | 'producer'; tender: Period | null;
  contact?: Contact; contactsFailed: boolean; myPhone: string;
  fmt: (d: string | null) => string; onChanged: () => void; onProfile: () => void;
}) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [date, setDate] = useState('');
  if (response.status !== 'accepted') return null;

  const buyer = side === 'buyer';
  const other = buyer ? 'Le producteur' : 'L’acheteur';
  const mine = buyer ? !!response.buyer_shares_phone : !!response.producer_shares_phone;
  const theirs = buyer ? !!response.producer_shares_phone : !!response.buyer_shares_phone;
  const phone = contact?.phone?.trim() || '';
  const dial = intlPhone(phone);
  const planted = response.actual_planting_date || null;
  const today = todayDouala();

  async function save(change: Record<string, unknown>) {
    setBusy(true); setError('');
    const { data, error: e } = await db.from('tender_responses').update(change).eq('id', response.id).select('id');
    setBusy(false);
    if (e || !data?.length) { setError(e?.message || 'Modification non enregistrée. Actualisez la page puis réessayez.'); return; }
    onChanged();
  }

  function share(on: boolean) {
    if (on && !window.confirm(`Montrer votre nom et votre numéro (${myPhone}) à ${buyer ? 'ce producteur' : 'cet acheteur'} ?\n\nVous pourrez arrêter de le montrer, mais un numéro déjà noté ne s’efface pas.`)) return;
    void save(buyer ? { buyer_shares_phone: on } : { producer_shares_phone: on });
  }

  function plant(e: React.FormEvent) {
    e.preventDefault();
    if (busy) return;
    if (!date || date > today || date < addDays(today, -730)) { setError('Indiquez la date réelle de plantation : aujourd’hui ou avant.'); return; }
    if (!window.confirm(`Enregistrer la plantation du ${fmt(date)} ?\n\nL’acheteur sera prévenu. Cette date ne pourra plus être modifiée.`)) return;
    void save({ actual_planting_date: date });
  }

  return <div className="afteraccept">
    <b className="aa-title">Mise en relation</b>

    {contactsFailed && theirs ? <p>Le numéro n’a pas pu être chargé. Actualisez la page.</p>
      : theirs && phone ? <>
        <p>{contact?.name || other} : <b>{phone}</b></p>
        {dial && <div className="aa-actions">
          <a className="secondary" href={`tel:+${dial}`}>📞 Appeler</a>
          <a className="secondary" href={`https://wa.me/${dial}`} target="_blank" rel="noopener noreferrer">WhatsApp</a>
        </div>}
      </> : <p>{other} n’a pas encore partagé son numéro.</p>}

    {mine ? <>
      <p>{buyer ? 'Le producteur' : 'L’acheteur'} peut voir votre nom et votre numéro.</p>
      <div className="aa-actions"><button type="button" className="secondary" disabled={busy} onClick={() => share(false)}>Ne plus montrer mon numéro</button></div>
    </> : myPhone.trim() ? <div className="aa-actions">
      <button type="button" className="primary" disabled={busy} onClick={() => share(true)}>Partager mon numéro</button>
    </div> : <>
      <p>Pour être contacté, ajoutez votre numéro de téléphone dans « Profil ».</p>
      <div className="aa-actions"><button type="button" className="secondary" onClick={onProfile}>Ajouter mon numéro</button></div>
    </>}

    {response.field_id && (planted ? <div className="aa-plant">
      <p><span className="badge green">PLANTATION ENREGISTRÉE</span></p>
      <p>Plantée le <b>{fmt(planted)}</b>{response.planting_harvest_date ? <> • récolte estimée le <b>{fmt(response.planting_harvest_date)}</b></> : null}</p>
      {tender && response.planting_harvest_date && <p><FitBadge date={response.planting_harvest_date} tender={tender} /></p>}
    </div> : buyer ? <p className="aa-plant">Plantation pas encore enregistrée par le producteur.</p>
      : <form className="aa-plant" onSubmit={plant}>
        <label>Date réelle de plantation pour cette commande
          <input type="date" required min={addDays(today, -730)} max={today} value={date} onChange={e => { setDate(e.target.value); setError(''); }} />
        </label>
        <div className="aa-actions"><button className="secondary" disabled={busy}>Enregistrer la plantation</button></div>
      </form>)}

    {error && <p className="notice" role="alert">{error}</p>}
  </div>;
}

// Nom et numéro du compte : nécessaires pour la mise en relation.
export function ContactForm({ db, userId, fullName, phone, onSaved }: {
  db: SupabaseClient; userId: string; fullName: string; phone: string; onSaved: () => void | Promise<void>;
}) {
  const [name, setName] = useState(fullName);
  const [tel, setTel] = useState(phone);
  const [busy, setBusy] = useState(false);
  const [msg, setMsg] = useState('');

  async function save(e: React.FormEvent) {
    e.preventDefault();
    if (busy) return;
    const n = name.trim().replace(/\s+/g, ' '), t = tel.trim();
    if (n.length < 2) { setMsg('Indiquez votre nom (2 lettres au moins).'); return; }
    if (t && !(/^\+?[0-9 .-]{8,20}$/.test(t) && intlPhone(t))) { setMsg('Numéro invalide. Exemple : 690 00 00 00.'); return; }
    setBusy(true); setMsg('');
    const { data, error } = await db.from('profiles').update({ full_name: n, phone: t || null }).eq('id', userId).select('id');
    setBusy(false);
    if (error || !data?.length) { setMsg(error?.message || 'Enregistrement impossible. Réessayez.'); return; }
    await onSaved();
    setMsg('✓ Coordonnées enregistrées.');
  }

  return <form className="tender contactform" onSubmit={save}>
    <div className="tendermain">
      <h3>Mes coordonnées</h3>
      <p>Votre numéro n’est montré à un acheteur ou à un producteur que si vous le partagez.</p>
      <label>Nom complet<input maxLength={80} autoComplete="name" value={name} onChange={e => { setName(e.target.value); setMsg(''); }} /></label>
      <label>Numéro de téléphone (WhatsApp de préférence)<input type="tel" maxLength={20} autoComplete="tel" placeholder="690 00 00 00" value={tel} onChange={e => { setTel(e.target.value); setMsg(''); }} /></label>
      {msg && <p className="notice" role="status">{msg}</p>}
      <button className="primary" disabled={busy}>{busy ? 'Enregistrement…' : 'Enregistrer mes coordonnées'}</button>
    </div>
  </form>;
}
