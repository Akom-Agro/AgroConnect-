import { DictateButton } from './speak';
import React, { useEffect, useMemo, useState } from 'react';

// Lot 49 : suivi d'élevage (mouvements d'effectif et mortalité, alimentation, vaccins et soins).
// AUCUN dosage : la plateforme ne propose ni dose ni produit. Textes affichés en texte brut.
type DB = any;

const today = () => new Date().toISOString().slice(0, 10);
const fmt = (n: number, d = 0) => Number(n).toLocaleString('fr-FR', { maximumFractionDigits: d });
const toNum = (v: string): number | null => {
  const s = v.replace(',', '.').trim();
  if (s === '') return null;
  const n = Number(s);
  return Number.isFinite(n) ? n : null;
};
const dateFr = (d: string | null) => (d ? new Date(d + 'T00:00:00').toLocaleDateString('fr-FR') : '—');
const evLabel: Record<string, string> = {
  naissance: 'Naissance', achat: 'Achat', vente: 'Vente', mortalite: 'Mortalité', abattage: 'Abattage', autre_sortie: 'Autre sortie',
};
const evIn = (k: string) => k === 'naissance' || k === 'achat';
const careLabel: Record<string, string> = { vaccin: 'Vaccin', vermifuge: 'Vermifuge', soin: 'Soin' };

function errText(e: any): string {
  const m = String(e?.message || e || 'Erreur.');
  if (/Effectif insuffisant/i.test(m)) return m;
  if (/row-level security|permission denied/i.test(m)) return 'Action non autorisée pour votre compte.';
  return m;
}

export function HerdLedger({ db, herd, onChanged }: { db: DB; herd: any; onChanged?: () => void }) {
  const [events, setEvents] = useState<any[]>([]);
  const [feeds, setFeeds] = useState<any[]>([]);
  const [care, setCare] = useState<any[]>([]);
  const [headcount, setHeadcount] = useState<number>(Number(herd.headcount || 0));
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [msg, setMsg] = useState('');
  const [ev, setEv] = useState({ kind: 'mortalite', qty: '', date: today(), reason: '' });
  const [fd, setFd] = useState({ date: today(), name: '', kg: '', note: '' });
  const [cr, setCr] = useState({ kind: 'vaccin', name: '', date: today(), next: '', note: '' });

  async function load() {
    const [e, f, c, h] = await Promise.all([
      db.from('herd_events').select('*').eq('herd_id', herd.id).order('event_date', { ascending: false }).order('created_at', { ascending: false }).limit(50),
      db.from('herd_feedings').select('*').eq('herd_id', herd.id).order('feed_date', { ascending: false }).order('created_at', { ascending: false }).limit(50),
      db.from('herd_care').select('*').eq('herd_id', herd.id).order('done_date', { ascending: false }).order('created_at', { ascending: false }).limit(50),
      db.from('herds').select('headcount').eq('id', herd.id).single(),
    ]);
    setEvents(e.data || []); setFeeds(f.data || []); setCare(c.data || []);
    if (h.data) setHeadcount(Number(h.data.headcount || 0));
    setLoading(false);
  }
  useEffect(() => { setLoading(true); load(); }, [herd.id]);

  const stats = useMemo(() => {
    const dead = events.filter(x => x.kind === 'mortalite').reduce((s, x) => s + Number(x.quantity), 0);
    const born = events.filter(x => x.kind === 'naissance').reduce((s, x) => s + Number(x.quantity), 0);
    const bought = events.filter(x => x.kind === 'achat').reduce((s, x) => s + Number(x.quantity), 0);
    const base = headcount + events.filter(x => !evIn(x.kind)).reduce((s, x) => s + Number(x.quantity), 0) - born - bought;
    const start = Math.max(base + born + bought, 0);
    const feedKg = feeds.reduce((s, x) => s + Number(x.quantity_kg), 0);
    return { dead, pct: start > 0 ? (dead / start) * 100 : 0, feedKg };
  }, [events, feeds, headcount]);

  const due = care.filter(x => x.next_due).map(x => ({ ...x, late: x.next_due < today() }))
    .filter(x => !care.some(y => y.id !== x.id && y.name === x.name && y.kind === x.kind && y.done_date > x.done_date))
    .sort((a, b) => (a.next_due < b.next_due ? -1 : 1)).slice(0, 5);

  async function run(fn: () => Promise<any>, ok: string, reset: () => void) {
    setMsg(''); setBusy(true);
    try {
      const { error } = await fn();
      if (error) { setMsg(errText(error)); } else { reset(); setMsg(ok); await load(); onChanged && onChanged(); }
    } catch (e) { setMsg(errText(e)); }
    setBusy(false);
  }

  function addEvent(e: React.FormEvent) {
    e.preventDefault(); setMsg('');
    const q = toNum(ev.qty);
    if (q === null || !Number.isInteger(q) || q <= 0) { setMsg('Indiquez un nombre de têtes entier supérieur à 0.'); return; }
    if (!ev.date) { setMsg('Indiquez la date.'); return; }
    if (ev.reason.length > 300) { setMsg('Motif trop long (300 caractères au plus).'); return; }
    if (!evIn(ev.kind) && q > headcount) { setMsg(`Effectif insuffisant : ${headcount} tête(s) dans le troupeau.`); return; }
    run(() => db.from('herd_events').insert({ herd_id: herd.id, farm_id: herd.farm_id, kind: ev.kind, quantity: q, event_date: ev.date, reason: ev.reason.trim() || null }),
      'Mouvement enregistré, effectif mis à jour.', () => setEv({ kind: ev.kind, qty: '', date: today(), reason: '' }));
  }
  function addFeed(e: React.FormEvent) {
    e.preventDefault(); setMsg('');
    const q = toNum(fd.kg);
    if (!fd.name.trim() || fd.name.length > 100) { setMsg('Indiquez l’aliment (100 caractères au plus).'); return; }
    if (q === null || q < 0) { setMsg('Indiquez une quantité en kg, 0 ou plus.'); return; }
    if (!fd.date) { setMsg('Indiquez la date.'); return; }
    run(() => db.from('herd_feedings').insert({ herd_id: herd.id, farm_id: herd.farm_id, feed_date: fd.date, feed_name: fd.name.trim(), quantity_kg: q, note: fd.note.trim() || null }),
      'Alimentation enregistrée.', () => setFd({ date: today(), name: '', kg: '', note: '' }));
  }
  function addCare(e: React.FormEvent) {
    e.preventDefault(); setMsg('');
    if (!cr.name.trim() || cr.name.length > 120) { setMsg('Indiquez le nom (120 caractères au plus).'); return; }
    if (!cr.date) { setMsg('Indiquez la date.'); return; }
    if (cr.next && cr.next < cr.date) { setMsg('Le prochain rappel ne peut pas être avant la date de l’acte.'); return; }
    run(() => db.from('herd_care').insert({ herd_id: herd.id, farm_id: herd.farm_id, kind: cr.kind, name: cr.name.trim(), done_date: cr.date, next_due: cr.next || null, note: cr.note.trim() || null }),
      'Acte enregistré.', () => setCr({ kind: cr.kind, name: '', date: today(), next: '', note: '' }));
  }
  function delRow(table: string, id: string) {
    if (!window.confirm('Supprimer cette ligne ?')) return;
    run(() => db.from(table).delete().eq('id', id), 'Ligne supprimée.', () => {});
  }

  if (loading) return <p className="muted">Chargement…</p>;
  return (
    <>
      <div className="grid3">
        <div className="metricbig"><span>Effectif actuel</span><b>{fmt(headcount)}</b><small>têtes</small></div>
        <div className="metricbig"><span>Mortalité</span><b>{fmt(stats.dead)}</b><small>{fmt(stats.pct, 1)} % de l’effectif suivi</small></div>
        <div className="metricbig"><span>Aliment donné</span><b>{fmt(stats.feedKg, 1)} kg</b><small>50 dernières lignes</small></div>
      </div>
      {msg && <div className="notice">{msg}</div>}
      <p className="muted">La plateforme ne donne ni dose ni produit : notez ce que votre vétérinaire ou le fabricant vous indique.</p>

      <section className="section">
        <div className="sectionhead"><h2>Rappels à venir</h2></div>
        {due.length ? <div className="adminlist">{due.map(x => <div key={x.id}><b>{careLabel[x.kind]} : {x.name}<br /><small className="muted">À faire le {dateFr(x.next_due)}</small></b><span className={'badge ' + (x.late ? '' : 'green')}>{x.late ? 'EN RETARD' : 'À VENIR'}</span></div>)}</div> : <p className="muted">Aucun rappel programmé.</p>}
      </section>

      <section className="section">
        <div className="sectionhead"><h2>Mouvements et mortalité</h2></div>
        <form className="tender" onSubmit={addEvent}><div className="tendermain ledger">
          <label>Type<select value={ev.kind} onChange={e => setEv({ ...ev, kind: e.target.value })}>{Object.keys(evLabel).map(k => <option key={k} value={k}>{evLabel[k]}</option>)}</select></label>
          <label>Nombre de têtes<input inputMode="numeric" value={ev.qty} onChange={e => setEv({ ...ev, qty: e.target.value })} /></label>
          <label>Date<input type="date" value={ev.date} onChange={e => setEv({ ...ev, date: e.target.value })} /></label>
          <label>Motif ou cause (facultatif)<input maxLength={300} value={ev.reason} onChange={e => setEv({ ...ev, reason: e.target.value })} /></label>
          <button className="primary wide" disabled={busy}>Enregistrer</button>
        </div></form>
        {events.length ? <div className="adminlist">{events.map(x => <div key={x.id}><b>{evLabel[x.kind]} : {evIn(x.kind) ? '+' : '−'}{fmt(x.quantity)} tête(s)<br /><small className="muted">{dateFr(x.event_date)}{x.reason ? ' • ' + x.reason : ''}</small></b></div>)}</div> : <p className="muted">Aucun mouvement enregistré. L’historique ne peut pas être modifié.</p>}
      </section>

      <section className="section">
        <div className="sectionhead"><h2>Alimentation</h2></div>
        <form className="tender" onSubmit={addFeed}><div className="tendermain ledger">
          <label>Date<input type="date" value={fd.date} onChange={e => setFd({ ...fd, date: e.target.value })} /></label>
          <label>Aliment<input maxLength={100} value={fd.name} onChange={e => setFd({ ...fd, name: e.target.value })} /></label>
          <label>Quantité (kg)<input inputMode="decimal" value={fd.kg} onChange={e => setFd({ ...fd, kg: e.target.value })} /></label>
          <label>Remarque (facultatif)<input maxLength={300} value={fd.note} onChange={e => setFd({ ...fd, note: e.target.value })} /></label>
          <DictateButton current={fd.note} max={300} onText={t => setFd({ ...fd, note: t })} />
          <button className="primary wide" disabled={busy}>Enregistrer</button>
        </div></form>
        {feeds.length ? <div className="adminlist">{feeds.map(x => <div key={x.id}><b>{x.feed_name} : {fmt(x.quantity_kg, 2)} kg<br /><small className="muted">{dateFr(x.feed_date)}{x.note ? ' • ' + x.note : ''}</small></b><button className="secondary" onClick={() => delRow('herd_feedings', x.id)}>Supprimer</button></div>)}</div> : <p className="muted">Aucune alimentation enregistrée.</p>}
      </section>

      <section className="section">
        <div className="sectionhead"><h2>Vaccins, vermifuges et soins</h2></div>
        <form className="tender" onSubmit={addCare}><div className="tendermain ledger">
          <label>Type<select value={cr.kind} onChange={e => setCr({ ...cr, kind: e.target.value })}>{Object.keys(careLabel).map(k => <option key={k} value={k}>{careLabel[k]}</option>)}</select></label>
          <label>Nom (maladie ou produit indiqué par le vétérinaire)<input maxLength={120} value={cr.name} onChange={e => setCr({ ...cr, name: e.target.value })} /></label>
          <label>Date de l’acte<input type="date" value={cr.date} onChange={e => setCr({ ...cr, date: e.target.value })} /></label>
          <label>Prochain rappel (facultatif)<input type="date" value={cr.next} onChange={e => setCr({ ...cr, next: e.target.value })} /></label>
          <label>Remarque (facultatif)<input maxLength={300} value={cr.note} onChange={e => setCr({ ...cr, note: e.target.value })} /></label>
          <DictateButton current={cr.note} max={300} onText={t => setCr({ ...cr, note: t })} />
          <button className="primary wide" disabled={busy}>Enregistrer</button>
        </div></form>
        {care.length ? <div className="adminlist">{care.map(x => <div key={x.id}><b>{careLabel[x.kind]} : {x.name}<br /><small className="muted">{dateFr(x.done_date)}{x.next_due ? ' • rappel ' + dateFr(x.next_due) : ''}{x.note ? ' • ' + x.note : ''}</small></b><button className="secondary" onClick={() => delRow('herd_care', x.id)}>Supprimer</button></div>)}</div> : <p className="muted">Aucun acte enregistré.</p>}
      </section>
    </>
  );
}
