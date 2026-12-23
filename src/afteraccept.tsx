// Après l'acceptation d'une proposition (cahier des charges §8) : mise en relation et plantation réelle.
// Les numéros ne sont pas échangés entre acheteur et producteur : DulyAgrivia (modérateur) fait le lien.
// Seul l'administrateur les voit (règle de lecture des profils). Voir docs/migration_v4_59_masquage_numeros.sql.
import React, { useState } from 'react';
import type { SupabaseClient } from '@supabase/supabase-js';
import { addDays, FitBadge, Period } from './tenderfit';

export type Followed = {
  id: string; status: string; field_id: string | null;
  actual_planting_date?: string | null; planting_harvest_date?: string | null;
};
export type Party = { name: string | null; phone: string | null };

// Numéro au format international sans « + » (un numéro camerounais de 9 chiffres reçoit 237).
export function intlPhone(raw: string | null | undefined): string {
  let d = String(raw || '').replace(/\D/g, '');
  if (d.startsWith('00')) d = d.slice(2);
  if (d.length === 9 && d.startsWith('6')) d = '237' + d;
  return d.length >= 8 && d.length <= 15 ? d : '';
}

// Date du jour au Cameroun (UTC+1).
const todayDouala = () => new Date(Date.now() + 3600 * 1000).toISOString().slice(0, 10);

function PartyLine({ label, party }: { label: string; party?: Party }) {
  const phone = party?.phone?.trim() || '';
  const dial = intlPhone(phone);
  return <div className="aa-party">
    <p>{label} : <b>{party?.name || 'nom non renseigné'}</b> • {phone || 'numéro non renseigné'}</p>
    {dial && <div className="aa-actions">
      <a className="secondary" href={`tel:+${dial}`}>📞 Appeler</a>
      <a className="secondary" href={`https://wa.me/${dial}`} target="_blank" rel="noopener noreferrer">WhatsApp</a>
    </div>}
  </div>;
}

export function AfterAccept({ db, response, side, tender, moderator, partiesFailed, myPhone, fmt, onChanged, onProfile }: {
  db: SupabaseClient; response: Followed; side: 'buyer' | 'producer'; tender: Period | null;
  moderator: { buyer?: Party; producer?: Party } | null; partiesFailed: boolean; myPhone: string;
  fmt: (d: string | null) => string; onChanged: () => void; onProfile: () => void;
}) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [date, setDate] = useState('');
  if (response.status !== 'accepted') return null;

  const buyer = side === 'buyer';
  const planted = response.actual_planting_date || null;
  const today = todayDouala();

  async function save(change: Record<string, unknown>) {
    setBusy(true); setError('');
    const { data, error: e } = await db.from('tender_responses').update(change).eq('id', response.id).select('id');
    setBusy(false);
    if (e || !data?.length) { setError(e?.message || 'Modification non enregistrée. Actualisez la page puis réessayez.'); return; }
    onChanged();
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

    {moderator ? <>
      <p>Vous êtes le modérateur : contactez les deux personnes.</p>
      {partiesFailed ? <p>Les numéros n’ont pas pu être chargés. Actualisez la page.</p> : <>
        <PartyLine label="Acheteur" party={moderator.buyer} />
        <PartyLine label="Producteur" party={moderator.producer} />
      </>}
    </> : <>
      <p>DulyAgrivia fait le lien entre vous et {buyer ? 'le producteur' : 'l’acheteur'}. Les numéros ne sont pas échangés.</p>
      {!myPhone.trim() && <>
        <p>Pour que DulyAgrivia vous joigne, ajoutez votre numéro dans « Profil ».</p>
        <div className="aa-actions"><button type="button" className="secondary" onClick={onProfile}>Ajouter mon numéro</button></div>
      </>}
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

// Nom et numéro du compte : nécessaires pour que DulyAgrivia puisse joindre la personne.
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
      <p>Votre numéro sert à DulyAgrivia pour vous joindre. Les autres utilisateurs ne voient pas ce numéro de profil.</p>
      <label>Nom complet<input maxLength={80} autoComplete="name" value={name} onChange={e => { setName(e.target.value); setMsg(''); }} /></label>
      <label>Numéro de téléphone (WhatsApp de préférence)<input type="tel" maxLength={20} autoComplete="tel" placeholder="690 00 00 00" value={tel} onChange={e => { setTel(e.target.value); setMsg(''); }} /></label>
      {msg && <p className="notice" role="status">{msg}</p>}
      <button className="primary" disabled={busy}>{busy ? 'Enregistrement…' : 'Enregistrer mes coordonnées'}</button>
    </div>
  </form>;
}
