// Réponses aux appels d'offres (cahier des charges §8, maquette 15 et 16) :
// date de récolte calculée à partir du champ et comparée à la date demandée par l'acheteur.
// La base de données refait les mêmes contrôles (docs/migration_v4_57_reponses_appels_offres.sql).
import React, { useState } from 'react';

// Calcul en temps universel : avec l'heure locale du Cameroun (UTC+1), la date reculait d'un jour.
export function addDays(iso: string, days: number): string {
  const d = new Date(iso + 'T00:00:00Z');
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
}

export type Period = { delivery_from: string | null; delivery_to: string | null; tolerance_days: number | null };
export type Forecast = { field_id?: string | null; herd_id?: string | null; estimated_date: string | null; created_at?: string };

export function windowOf(t: Period): { min: string | null; max: string | null } {
  const from = t.delivery_from || t.delivery_to, to = t.delivery_to || t.delivery_from;
  if (!from || !to) return { min: null, max: null };
  const tol = Math.max(0, Number(t.tolerance_days) || 0);
  return { min: addDays(from, -tol), max: addDays(to, tol) };
}

export type Fit = 'free' | 'unknown' | 'late' | 'early' | 'ok';
export function judge(date: string | null | undefined, t: Period): Fit {
  const { min, max } = windowOf(t);
  if (!min || !max) return 'free';
  if (!date) return 'unknown';
  return date > max ? 'late' : date < min ? 'early' : 'ok';
}

const FIT_TEXT: Record<Fit, [string, string]> = {
  free: ['', ''],
  unknown: ['Date de récolte non précisée', 'danger'],
  late: ['Après la date limite', 'bad'],
  early: ['Prête avant la période demandée', 'danger'],
  ok: ['Dans les dates demandées', 'green']
};

export function FitBadge({ date, tender }: { date: string | null | undefined; tender: Period }) {
  const [text, tone] = FIT_TEXT[judge(date, tender)];
  return text ? <span className={'badge fit ' + tone}>{text}</span> : null;
}

// Même règle que la base : la dernière prévision enregistrée, sinon plantation + durée du cycle.
export function harvestOf(sector: string, target: any, forecasts: Forecast[]): string | null {
  const key = sector === 'agriculture' ? 'field_id' : 'herd_id';
  const last = forecasts.filter(f => f[key] === target.id).sort((a, b) => String(b.created_at || '').localeCompare(String(a.created_at || '')))[0];
  if (last?.estimated_date) return last.estimated_date;
  const cycle = Number(target.crops?.cycle_days);
  return sector === 'agriculture' && target.planting_date && cycle > 0 ? addDays(target.planting_date, cycle) : null;
}

export type ReplyValues = { target: string; volume: number; date: string | null; note: string | null; share: boolean };

export function ReplyForm({ tender, sector, label, fields, herds, forecasts, fmt, myPhone, onClose, onSend, onAddField }: {
  tender: Period & { crop_id: string | null; livestock_type_id: string | null; volume_kg: number };
  sector: string; label: string; fields: any[]; herds: any[]; forecasts: Forecast[];
  fmt: (d: string | null) => string; myPhone: string; onClose: () => void;
  onSend: (v: ReplyValues) => Promise<string | null>; onAddField: () => void;
}) {
  const agri = sector === 'agriculture';
  // Seuls les champs (ou troupeaux) qui portent le produit demandé peuvent répondre.
  const targets = agri ? fields.filter(f => f.crop_id === tender.crop_id) : herds.filter(h => h.livestock_type_id === tender.livestock_type_id);
  const [target, setTarget] = useState('');
  const [volume, setVolume] = useState('');
  const [date, setDate] = useState('');
  const [note, setNote] = useState('');
  const [share, setShare] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const chosen = targets.find(x => x.id === target);
  const computed = chosen ? harvestOf(sector, chosen, forecasts) : null;
  const { max } = windowOf(tender);
  const fieldTooLate = !!(max && computed && computed > max);
  const blocked = fieldTooLate || judge(date, tender) === 'late';
  const what = agri ? 'champ' : 'troupeau';

  function pick(id: string) {
    const x = targets.find(t => t.id === id);
    setTarget(id); setError('');
    setDate(x ? harvestOf(sector, x, forecasts) || '' : '');
  }
  async function submit(e: React.FormEvent) {
    e.preventDefault();
    if (busy || blocked) return;
    const v = Number(volume);
    if (!chosen) { setError(`Choisissez un ${what}.`); return; }
    if (!(v > 0) || !Number.isFinite(v)) { setError('La quantité doit être positive.'); return; }
    if (max && !date) { setError('Indiquez la date de récolte estimée.'); return; }
    const warn = judge(date, tender) === 'early' ? '\n\nAttention : la récolte sera prête avant la période demandée.' : '';
    if (!window.confirm(`Envoyer cette proposition à l’acheteur ?\n\n${v.toLocaleString('fr-FR')} kg de ${label}\n${agri ? 'Champ' : 'Troupeau'} : ${chosen.name}${date ? `\nRécolte : ${fmt(date)}` : ''}${warn}`)) return;
    setBusy(true); setError('');
    const failed = await onSend({ target, volume: v, date: date || null, note: note.trim() || null, share: share && !!myPhone.trim() });
    setBusy(false);
    if (failed) setError(failed);
  }

  return <div className="modal"><form className="modalcard" onSubmit={submit}>
    <div className="sectionhead"><h2>Répondre à cet appel</h2><button type="button" onClick={onClose}>✕</button></div>
    <p className="muted">Demandé : {Number(tender.volume_kg).toLocaleString('fr-FR')} kg de {label}
      {max ? ` • du ${fmt(tender.delivery_from || tender.delivery_to)} au ${fmt(tender.delivery_to || tender.delivery_from)}, à ${Math.max(0, Number(tender.tolerance_days) || 0)} jour(s) près` : ' • date libre'}</p>
    {targets.length ? <>
      <label>{agri ? 'Champ disponible' : 'Troupeau disponible'}<select required value={target} onChange={e => pick(e.target.value)}><option value="">Choisir…</option>{targets.map(x => <option key={x.id} value={x.id}>{x.name}</option>)}</select></label>
      {chosen && <div className="notice fitbox" role="status">
        {computed ? <p>D’après ce {what}, récolte prévue le <b>{fmt(computed)}</b>.</p> : <p>Ce {what} n’a pas encore de date de récolte prévue.</p>}
        {computed && <FitBadge date={computed} tender={tender} />}
        {fieldTooLate && <p>Vous ne pouvez pas répondre avec ce {what} : la récolte arrive après la date limite. Si la date est fausse, corrigez la prévision sur la page du {what}.</p>}
      </div>}
      <label>Quantité proposée (kg)<input type="number" min="1" step="any" required value={volume} onChange={e => setVolume(e.target.value)} /></label>
      <label>Date de récolte estimée<input type="date" required={!!max} value={date} onChange={e => { setDate(e.target.value); setError(''); }} /></label>
      {date && date !== computed && <p><FitBadge date={date} tender={tender} /></p>}
      <label>Commentaire (facultatif)<textarea maxLength={1500} value={note} onChange={e => setNote(e.target.value)} /></label>
      <label className="checkline"><input type="checkbox" checked={share && !!myPhone.trim()} disabled={!myPhone.trim()} onChange={e => setShare(e.target.checked)} /><span>Si l’acheteur accepte, lui montrer mon nom et mon numéro{myPhone.trim() ? ` (${myPhone.trim()})` : ''}</span></label>
      {!myPhone.trim() && <p className="muted">Aucun numéro sur votre compte : ajoutez-le dans « Profil ».</p>}
      {error && <p className="notice" role="alert">{error}</p>}
      <button className="primary wide" disabled={busy || blocked}>{busy ? 'Envoi…' : 'Envoyer la proposition'}</button>
    </> : <>
      <p className="notice">Vous n’avez aucun {what} de {label}. Ajoutez-le d’abord dans « {agri ? 'Ma ferme' : 'Mon cheptel'} », puis revenez répondre.</p>
      <button type="button" className="primary wide" onClick={onAddField}>{agri ? 'Aller à Ma ferme' : 'Aller à Mon cheptel'}</button>
    </>}
  </form></div>;
}
