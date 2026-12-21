import { DictateButton } from './speak';
import React, { useEffect, useMemo, useState } from 'react';

// Lot 48 (partie 2) : cycles, récoltes réelles et pertes, observations, coûts, stock.
// Tous les textes saisis sont affichés en texte brut (React échappe), aucune injection HTML.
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
const cycleLabel: Record<string, string> = { en_cours: 'En cours', termine: 'Terminé', abandonne: 'Abandonné' };
const costCats: [string, string][] = [['semences', 'Semences'], ['engrais', 'Engrais'], ['phytosanitaire', 'Produits phytosanitaires'], ['main_oeuvre', 'Main-d’œuvre'], ['materiel', 'Matériel'], ['transport', 'Transport'], ['eau_energie', 'Eau et énergie'], ['autre', 'Autre']];
const catName = (k: string) => (costCats.find(c => c[0] === k) || [k, k])[1];
const moveLabel: Record<string, string> = { entree: 'Entrée', sortie: 'Sortie', ajustement: 'Ajustement (nouvelle quantité)' };

function errText(e: any): string {
  const m = String(e?.message || e || 'Erreur.');
  if (/Stock insuffisant/i.test(m)) return m;
  if (/row-level security|permission denied/i.test(m)) return 'Action non autorisée pour votre compte.';
  return m;
}

// ---------- Cycle, récoltes, observations ----------
export function CycleTab({ db, field, canManage }: { db: DB; field: any; canManage: boolean }) {
  const [cycles, setCycles] = useState<any[]>([]);
  const [harvests, setHarvests] = useState<any[]>([]);
  const [obs, setObs] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [msg, setMsg] = useState('');
  const [cy, setCy] = useState({ start: today(), notes: '' });
  const [hv, setHv] = useState({ date: today(), qty: '', lost: '', reason: '', notes: '' });
  const [ob, setOb] = useState({ date: today(), note: '' });

  async function load() {
    const [c, h, o] = await Promise.all([
      db.from('crop_cycles').select('*').eq('field_id', field.id).order('start_date', { ascending: false }),
      db.from('harvest_records').select('*').eq('field_id', field.id).order('harvest_date', { ascending: false }),
      db.from('field_observations').select('*').eq('field_id', field.id).order('obs_date', { ascending: false }).order('created_at', { ascending: false }).limit(30),
    ]);
    setCycles(c.data || []); setHarvests(h.data || []); setObs(o.data || []); setLoading(false);
  }
  useEffect(() => { setLoading(true); load(); }, [field.id]);

  const active = cycles.find(c => c.status === 'en_cours');
  const totals = useMemo(() => {
    const q = harvests.reduce((s, h) => s + Number(h.quantity_kg || 0), 0);
    const l = harvests.reduce((s, h) => s + Number(h.lost_kg || 0), 0);
    return { q, l, net: q - l, pct: q > 0 ? (l / q) * 100 : 0 };
  }, [harvests]);

  async function startCycle(e: React.FormEvent) {
    e.preventDefault(); setMsg('');
    if (!cy.start) { setMsg('Indiquez la date de début.'); return; }
    if (active) { setMsg('Un cycle est déjà en cours : terminez-le d’abord.'); return; }
    setBusy(true);
    const { error } = await db.from('crop_cycles').insert({ farm_id: field.farm_id, field_id: field.id, crop_id: field.crop_id || null, start_date: cy.start, notes: cy.notes.trim() || null });
    setBusy(false);
    if (error) { setMsg(errText(error)); return; }
    setCy({ start: today(), notes: '' }); setMsg('Cycle démarré.'); load();
  }
  async function closeCycle(c: any, status: 'termine' | 'abandonne') {
    const label = status === 'termine' ? 'terminer' : 'abandonner';
    if (!window.confirm(`Voulez-vous ${label} ce cycle ?`)) return;
    setBusy(true); setMsg('');
    const end = today() < c.start_date ? c.start_date : today();
    const { error } = await db.from('crop_cycles').update({ status, end_date: end }).eq('id', c.id);
    setBusy(false); setMsg(error ? errText(error) : 'Cycle mis à jour.'); load();
  }
  async function addHarvest(e: React.FormEvent) {
    e.preventDefault(); setMsg('');
    const q = toNum(hv.qty); const l = toNum(hv.lost) ?? 0;
    if (q === null || q < 0) { setMsg('Indiquez une quantité récoltée valide (kg).'); return; }
    if (l < 0) { setMsg('Les pertes ne peuvent pas être négatives.'); return; }
    if (l > q) { setMsg('Les pertes ne peuvent pas dépasser la quantité récoltée.'); return; }
    if (!hv.date) { setMsg('Indiquez la date de récolte.'); return; }
    setBusy(true);
    const { error } = await db.from('harvest_records').insert({ farm_id: field.farm_id, field_id: field.id, cycle_id: active?.id || null, harvest_date: hv.date, quantity_kg: q, lost_kg: l, loss_reason: l > 0 ? (hv.reason.trim() || null) : null, notes: hv.notes.trim() || null });
    setBusy(false);
    if (error) { setMsg(errText(error)); return; }
    setHv({ date: today(), qty: '', lost: '', reason: '', notes: '' }); setMsg('Récolte enregistrée.'); load();
  }
  async function delHarvest(id: string) {
    if (!window.confirm('Supprimer cet enregistrement de récolte ?')) return;
    const { error } = await db.from('harvest_records').delete().eq('id', id);
    setMsg(error ? errText(error) : 'Récolte supprimée.'); load();
  }
  async function addObs(e: React.FormEvent) {
    e.preventDefault(); setMsg('');
    const note = ob.note.trim();
    if (!note) { setMsg('Écrivez votre observation.'); return; }
    if (note.length > 1000) { setMsg('Observation trop longue (1000 caractères maximum).'); return; }
    setBusy(true);
    const { error } = await db.from('field_observations').insert({ farm_id: field.farm_id, field_id: field.id, obs_date: ob.date || today(), note });
    setBusy(false);
    if (error) { setMsg(errText(error)); return; }
    setOb({ date: today(), note: '' }); setMsg('Observation enregistrée.'); load();
  }

  if (loading) return <div className="loading">Chargement…</div>;
  return <>
    {msg && <div className="notice" role="status">{msg}</div>}

    <h3>Cycle de culture</h3>
    {cycles.length ? <div className="adminlist">{cycles.map(c => <div key={c.id}>
      <b>{dateFr(c.start_date)} → {c.end_date ? dateFr(c.end_date) : 'en cours'}{c.notes ? <><br /><small className="muted">{c.notes}</small></> : null}</b>
      <span style={{ display: 'flex', gap: 6, alignItems: 'center', flexWrap: 'wrap' }}>
        <span className={'badge ' + (c.status === 'en_cours' ? 'green' : '')}>{cycleLabel[c.status] || c.status}</span>
        {canManage && c.status === 'en_cours' && <><button type="button" className="secondary" disabled={busy} onClick={() => closeCycle(c, 'termine')}>Terminer</button><button type="button" className="secondary" disabled={busy} onClick={() => closeCycle(c, 'abandonne')}>Abandonner</button></>}
      </span></div>)}</div> : <div className="empty"><p>Aucun cycle enregistré pour ce champ.</p></div>}
    {canManage && !active && <form className="tender" onSubmit={startCycle}><div className="tendermain ledger">
      <label>Début du cycle<input type="date" value={cy.start} onChange={e => setCy({ ...cy, start: e.target.value })} /></label>
      <label>Remarque (facultatif)<input maxLength={1000} value={cy.notes} onChange={e => setCy({ ...cy, notes: e.target.value })} /></label>
      <DictateButton current={cy.notes} max={1000} onText={t => setCy({ ...cy, notes: t })} />
      
    </div><button className="primary wide" style={{ minHeight: 48 }} disabled={busy}>+ Démarrer un cycle</button></form>}

    <h3 style={{ marginTop: 16 }}>Récoltes réelles et pertes</h3>
    {harvests.length > 0 && <div className="grid3">
      <div className="metricbig"><span>Récolté</span><b>{fmt(totals.q)} kg</b></div>
      <div className="metricbig"><span>Pertes</span><b>{fmt(totals.l)} kg ({fmt(totals.pct, 1)} %)</b></div>
      <div className="metricbig"><span>Net vendable</span><b>{fmt(totals.net)} kg</b></div>
    </div>}
    {harvests.length ? <div className="adminlist">{harvests.map(h => <div key={h.id}>
      <b>{dateFr(h.harvest_date)} — {fmt(Number(h.quantity_kg), 1)} kg{Number(h.lost_kg) > 0 ? ` (pertes ${fmt(Number(h.lost_kg), 1)} kg${h.loss_reason ? ' : ' + h.loss_reason : ''})` : ''}{h.notes ? <><br /><small className="muted">{h.notes}</small></> : null}</b>
      {canManage && <button type="button" className="secondary" disabled={busy} onClick={() => delHarvest(h.id)}>Supprimer</button>}
    </div>)}</div> : <div className="empty"><p>Aucune récolte enregistrée. Ces chiffres sont des récoltes réelles, différentes de la prévision.</p></div>}
    {canManage && <form className="tender" onSubmit={addHarvest}><div className="tendermain ledger">
      <label>Date<input type="date" value={hv.date} onChange={e => setHv({ ...hv, date: e.target.value })} /></label>
      <label>Quantité récoltée (kg)<input inputMode="decimal" value={hv.qty} onChange={e => setHv({ ...hv, qty: e.target.value })} /></label>
      <label>Pertes (kg)<input inputMode="decimal" value={hv.lost} onChange={e => setHv({ ...hv, lost: e.target.value })} placeholder="0" /></label>
      <label>Motif des pertes<input maxLength={300} value={hv.reason} onChange={e => setHv({ ...hv, reason: e.target.value })} placeholder="Ex : pourriture, chaleur, rongeurs" /></label>
      <label>Remarque<input maxLength={1000} value={hv.notes} onChange={e => setHv({ ...hv, notes: e.target.value })} /></label>
      <DictateButton current={hv.notes} max={1000} onText={t => setHv({ ...hv, notes: t })} />
      
    </div><button className="primary wide" style={{ minHeight: 48 }} disabled={busy}>+ Enregistrer la récolte</button></form>}

    <h3 style={{ marginTop: 16 }}>Observations du champ</h3>
    <form className="tender" onSubmit={addObs}><div className="tendermain ledger">
      <label>Date<input type="date" value={ob.date} onChange={e => setOb({ ...ob, date: e.target.value })} /></label>
      <label>Ce que vous avez constaté<input maxLength={1000} value={ob.note} onChange={e => setOb({ ...ob, note: e.target.value })} placeholder="Ex : feuilles jaunes en bas, sol très sec" /></label>
      <DictateButton current={ob.note} max={1000} onText={t => setOb({ ...ob, note: t })} />
      
    </div><button className="primary wide" style={{ minHeight: 48 }} disabled={busy}>+ Ajouter l’observation</button></form>
    {obs.length ? <div className="adminlist">{obs.map(o => <div key={o.id}><b>{dateFr(o.obs_date)}<br /><small className="muted">{o.note}</small></b></div>)}</div> : <div className="empty"><p>Aucune observation pour le moment.</p></div>}
  </>;
}

// ---------- Coûts et stock (propriétaire / administrateur seulement) ----------
export function LedgerTab({ db, field }: { db: DB; field: any }) {
  const [costs, setCosts] = useState<any[]>([]);
  const [stock, setStock] = useState<any[]>([]);
  const [moves, setMoves] = useState<any[]>([]);
  const [harvests, setHarvests] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [msg, setMsg] = useState('');
  const [cf, setCf] = useState({ cat: 'engrais', amount: '', date: today(), desc: '' });
  const [sf, setSf] = useState({ name: '', unit: 'kg', qty: '' });
  const [mf, setMf] = useState({ stock: '', type: 'sortie', qty: '', reason: '' });

  async function load() {
    const [c, s, m, h] = await Promise.all([
      db.from('farm_costs').select('*').eq('farm_id', field.farm_id).or(`field_id.eq.${field.id},field_id.is.null`).order('cost_date', { ascending: false }).limit(100),
      db.from('stock').select('*').eq('farm_id', field.farm_id).eq('sector', 'agriculture').order('name'),
      db.from('stock_movements').select('*, stock(name, unit)').eq('farm_id', field.farm_id).order('created_at', { ascending: false }).limit(20),
      db.from('harvest_records').select('quantity_kg, lost_kg').eq('field_id', field.id),
    ]);
    setCosts(c.data || []); setStock(s.data || []); setMoves(m.data || []); setHarvests(h.data || []); setLoading(false);
  }
  useEffect(() => { setLoading(true); load(); }, [field.id]);

  const total = costs.reduce((s, c) => s + Number(c.amount || 0), 0);
  const net = harvests.reduce((s, h) => s + Number(h.quantity_kg || 0) - Number(h.lost_kg || 0), 0);

  async function addCost(e: React.FormEvent) {
    e.preventDefault(); setMsg('');
    const a = toNum(cf.amount);
    if (a === null || a < 0) { setMsg('Indiquez un montant valide (en FCFA).'); return; }
    setBusy(true);
    const { error } = await db.from('farm_costs').insert({ farm_id: field.farm_id, field_id: field.id, category: cf.cat, amount: a, cost_date: cf.date || today(), description: cf.desc.trim() || null });
    setBusy(false);
    if (error) { setMsg(errText(error)); return; }
    setCf({ ...cf, amount: '', desc: '' }); setMsg('Coût enregistré.'); load();
  }
  async function delCost(id: string) {
    if (!window.confirm('Supprimer ce coût ?')) return;
    const { error } = await db.from('farm_costs').delete().eq('id', id);
    setMsg(error ? errText(error) : 'Coût supprimé.'); load();
  }
  async function addStock(e: React.FormEvent) {
    e.preventDefault(); setMsg('');
    const name = sf.name.trim(); const unit = sf.unit.trim();
    const q = toNum(sf.qty) ?? 0;
    if (!name) { setMsg('Indiquez le nom du produit.'); return; }
    if (!unit) { setMsg('Indiquez l’unité (kg, litre, sac…).'); return; }
    if (q < 0) { setMsg('La quantité ne peut pas être négative.'); return; }
    setBusy(true);
    const { data, error } = await db.from('stock').insert({ farm_id: field.farm_id, sector: 'agriculture', category: 'autre', name, quantity: 0, unit }).select('id').single();
    if (error || !data) { setBusy(false); setMsg(errText(error)); return; }
    if (q > 0) {
      const r = await db.from('stock_movements').insert({ farm_id: field.farm_id, stock_id: data.id, movement_type: 'entree', quantity: q, reason: 'Stock de départ' });
      if (r.error) { setBusy(false); setMsg(errText(r.error)); load(); return; }
    }
    setBusy(false); setSf({ name: '', unit: sf.unit, qty: '' }); setMsg('Produit ajouté au stock.'); load();
  }
  async function addMove(e: React.FormEvent) {
    e.preventDefault(); setMsg('');
    const q = toNum(mf.qty);
    if (!mf.stock) { setMsg('Choisissez un produit.'); return; }
    if (q === null || q <= 0) { setMsg('Indiquez une quantité supérieure à zéro.'); return; }
    setBusy(true);
    const { error } = await db.from('stock_movements').insert({ farm_id: field.farm_id, stock_id: mf.stock, field_id: mf.type === 'sortie' ? field.id : null, movement_type: mf.type, quantity: q, reason: mf.reason.trim() || null });
    setBusy(false);
    if (error) { setMsg(errText(error)); return; }
    setMf({ ...mf, qty: '', reason: '' }); setMsg('Mouvement enregistré.'); load();
  }

  if (loading) return <div className="loading">Chargement…</div>;
  return <>
    {msg && <div className="notice" role="status">{msg}</div>}
    <p className="muted">Cette section est visible par vous seul : vos ouvriers ne voient ni les coûts ni le stock.</p>

    <h3>Coûts du champ</h3>
    <div className="grid3">
      <div className="metricbig"><span>Total des coûts</span><b>{fmt(total)} FCFA</b></div>
      <div className="metricbig"><span>Coût par kg net récolté</span><b>{net > 0 ? fmt(total / net, 1) + ' FCFA/kg' : '—'}</b></div>
    </div>
    {net <= 0 && <small className="muted">Le coût par kg apparaît dès qu’une récolte réelle est enregistrée (onglet Cycle et récoltes).</small>}
    {costs.length ? <div className="adminlist">{costs.map(c => <div key={c.id}><b>{dateFr(c.cost_date)} — {catName(c.category)} : {fmt(Number(c.amount))} FCFA{c.description ? <><br /><small className="muted">{c.description}</small></> : null}</b><button type="button" className="secondary" disabled={busy} onClick={() => delCost(c.id)}>Supprimer</button></div>)}</div> : <div className="empty"><p>Aucun coût enregistré.</p></div>}
    <form className="tender" onSubmit={addCost}><div className="tendermain ledger">
      <label>Catégorie<select value={cf.cat} onChange={e => setCf({ ...cf, cat: e.target.value })}>{costCats.map(([k, l]) => <option key={k} value={k}>{l}</option>)}</select></label>
      <label>Montant (FCFA)<input inputMode="decimal" value={cf.amount} onChange={e => setCf({ ...cf, amount: e.target.value })} /></label>
      <label>Date<input type="date" value={cf.date} onChange={e => setCf({ ...cf, date: e.target.value })} /></label>
      <label>Détail (facultatif)<input maxLength={300} value={cf.desc} onChange={e => setCf({ ...cf, desc: e.target.value })} /></label>
      
    </div><button className="primary wide" style={{ minHeight: 48 }} disabled={busy}>+ Enregistrer le coût</button></form>

    <h3 style={{ marginTop: 16 }}>Stock de l’exploitation</h3>
    {stock.length ? <div className="adminlist">{stock.map(s => <div key={s.id}><b>{s.name}</b><span className="badge green">{fmt(Number(s.quantity), 2)} {s.unit}</span></div>)}</div> : <div className="empty"><p>Aucun produit en stock. Ajoutez-en un ci-dessous.</p></div>}
    <form className="tender" onSubmit={addStock}><div className="tendermain ledger">
      <label>Nouveau produit<input maxLength={120} value={sf.name} onChange={e => setSf({ ...sf, name: e.target.value })} placeholder="Ex : engrais NPK 20-10-10" /></label>
      <label>Unité<input maxLength={20} value={sf.unit} onChange={e => setSf({ ...sf, unit: e.target.value })} /></label>
      <label>Quantité de départ<input inputMode="decimal" value={sf.qty} onChange={e => setSf({ ...sf, qty: e.target.value })} placeholder="0" /></label>
      
    </div><button className="primary wide" style={{ minHeight: 48 }} disabled={busy}>+ Ajouter au stock</button></form>
    {stock.length > 0 && <form className="tender" onSubmit={addMove}><div className="tendermain ledger">
      <label>Produit<select value={mf.stock} onChange={e => setMf({ ...mf, stock: e.target.value })}><option value="">— choisir —</option>{stock.map(s => <option key={s.id} value={s.id}>{s.name} ({fmt(Number(s.quantity), 2)} {s.unit})</option>)}</select></label>
      <label>Mouvement<select value={mf.type} onChange={e => setMf({ ...mf, type: e.target.value })}>{Object.entries(moveLabel).map(([k, l]) => <option key={k} value={k}>{l}</option>)}</select></label>
      <label>Quantité<input inputMode="decimal" value={mf.qty} onChange={e => setMf({ ...mf, qty: e.target.value })} /></label>
      <label>Motif (facultatif)<input maxLength={300} value={mf.reason} onChange={e => setMf({ ...mf, reason: e.target.value })} placeholder="Ex : épandage, achat, inventaire" /></label>
      
      <small className="muted">Le stock ne peut jamais devenir négatif. L’historique des mouvements ne peut ni être modifié ni supprimé.</small>
    </div><button className="primary wide" style={{ minHeight: 48 }} disabled={busy}>+ Enregistrer le mouvement</button></form>}
    {moves.length > 0 && <><h4>Derniers mouvements</h4><div className="adminlist">{moves.map(m => <div key={m.id}><b>{new Date(m.created_at).toLocaleDateString('fr-FR')} — {(moveLabel[m.movement_type] || m.movement_type).replace(' (nouvelle quantité)', '')} : {fmt(Number(m.quantity), 2)} {m.stock?.unit || ''} {m.stock?.name || ''}{m.reason ? <><br /><small className="muted">{m.reason}</small></> : null}</b></div>)}</div></>}
  </>;
}
