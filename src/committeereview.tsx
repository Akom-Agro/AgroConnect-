// File de revue du comité technique (lot 64 / V4-19).
// Un seul endroit pour examiner puis valider : fiches culture, fiches maladies, matières actives, durées de cycle.
// Les décisions passent par les fonctions serveur committee_review / committee_set_cycle (réservées au comité, motif obligatoire
// pour une correction ou un refus, journal en ajout seulement). Tout est affiché en texte brut (aucun HTML injecté).
import React, { useCallback, useEffect, useMemo, useState } from 'react';

type DB = any;
type Kind = 'crop_sheet' | 'plant_disease' | 'disease_ingredient' | 'crop_cycle';
type Item = {
  id: string; title: string; subtitle: string; ok: boolean; stateLabel: string;
  body: [string, string][]; cycleDays?: number; category?: string;
};
type Review = { entity_id: string; decision: string; note: string | null; created_at: string };

const KINDS: [Kind, string][] = [
  ['crop_sheet', 'Fiches culture'], ['plant_disease', 'Fiches maladies'],
  ['disease_ingredient', 'Matières actives'], ['crop_cycle', 'Durées de cycle'],
];
const SHEET_FIELDS: [string, string][] = [
  ['summary', 'En bref'], ['climate_soil', 'Climat et sol'], ['planting', 'Plantation et espacement'], ['fertilization', 'Fertilisation'],
  ['care', 'Entretien'], ['pests_diseases', 'Maladies et ravageurs'], ['harvest', 'Récolte et conservation'], ['source', 'Source'],
];
const DISEASE_FIELDS: [string, string][] = [
  ['symptoms', 'Symptômes'], ['treatment', 'Lutte (sans produit imposé)'], ['precautions', 'Précautions'], ['region', 'Région'], ['source', 'Source'],
];
const DECISION_LABEL: Record<string, string> = { approuve: 'Approuvé', correction_demandee: 'Correction demandée', refuse: 'Refusé' };
const txt = (v: any) => (v === null || v === undefined ? '' : String(v));
const fmt = (s: string) => new Date(s).toLocaleDateString('fr-FR');

async function loadItems(db: DB, kind: Kind): Promise<Item[]> {
  if (kind === 'crop_sheet') {
    const [c, s] = await Promise.all([
      db.from('crops').select('id,name,category').order('name'),
      db.from('crop_sheets').select('*'),
    ]);
    const sheets = new Map<string, any>(((s.data || []) as any[]).map(x => [x.crop_id, x]));
    return ((c.data || []) as any[]).map(cr => {
      const sh = sheets.get(cr.id);
      return {
        id: cr.id, title: cr.name, subtitle: cr.category || '', category: cr.category || '',
        ok: !!sh?.validated, stateLabel: !sh ? 'Pas de fiche' : sh.validated ? 'Validée' : 'À examiner',
        body: sh ? SHEET_FIELDS.map(([k, l]) => [l, txt(sh[k])] as [string, string]).filter(x => x[1]) : [],
      };
    }).filter(i => i.body.length > 0 || i.stateLabel === 'Pas de fiche');
  }
  if (kind === 'plant_disease') {
    const { data } = await db.from('plant_diseases').select('*').order('plant_name').order('disease_name');
    return ((data || []) as any[]).map(d => ({
      id: d.id, title: d.disease_name, subtitle: `${d.plant_name} · ${d.sector === 'elevage' ? 'Élevage' : 'Agriculture'}`,
      category: d.sector === 'elevage' ? 'Élevage' : 'Agriculture',
      ok: !!d.validated, stateLabel: d.validated ? 'Validée' : 'À examiner',
      body: DISEASE_FIELDS.map(([k, l]) => [l, txt(d[k])] as [string, string]).filter(x => x[1]),
    }));
  }
  if (kind === 'disease_ingredient') {
    const { data } = await db.from('disease_active_ingredients')
      .select('id,role,rank,mode_group,resistance_note,source,status,plant_diseases:disease_id(plant_name,disease_name),active_ingredients:ingredient_id(name,legal_status)')
      .order('rank');
    return ((data || []) as any[]).map(l => ({
      id: l.id, title: `${txt(l.active_ingredients?.name)} → ${txt(l.plant_diseases?.disease_name)}`,
      subtitle: `${txt(l.plant_diseases?.plant_name)} · rôle : ${txt(l.role)} · rang ${txt(l.rank)}`,
      ok: l.status === 'valide', stateLabel: l.status === 'valide' ? 'Validée' : l.status === 'rejete' ? 'Rejetée' : 'À examiner',
      body: ([
        ['Groupe FRAC/IRAC', txt(l.mode_group)], ['Résistance', txt(l.resistance_note)], ['Statut légal (non vérifié si vide)', txt(l.active_ingredients?.legal_status)], ['Source', txt(l.source)],
      ] as [string, string][]).filter(x => x[1]),
    }));
  }
  const { data } = await db.from('crops').select('id,name,category,cycle_days,cycle_verified').order('name');
  return ((data || []) as any[]).map(c => ({
    id: c.id, title: c.name, subtitle: c.category || '', category: c.category || '', cycleDays: c.cycle_days,
    ok: !!c.cycle_verified, stateLabel: c.cycle_verified ? 'Confirmé' : 'À confirmer', body: [],
  }));
}

export function ReviewQueue({ db, isCommittee }: { db: DB; isCommittee: boolean }) {
  const [kind, setKind] = useState<Kind>('crop_sheet');
  const [items, setItems] = useState<Item[]>([]);
  const [reviews, setReviews] = useState<Map<string, Review>>(new Map());
  const [loading, setLoading] = useState(true);
  const [state, setState] = useState<'todo' | 'done' | 'all'>('todo');
  const [q, setQ] = useState('');
  const [cat, setCat] = useState('');
  const [open, setOpen] = useState<string | null>(null);
  const [sel, setSel] = useState<Set<string>>(new Set());
  const [note, setNote] = useState('');
  const [days, setDays] = useState<Record<string, string>>({});
  const [msg, setMsg] = useState('');
  const [busy, setBusy] = useState(false);

  const load = useCallback(async () => {
    setLoading(true);
    const [list, rv] = await Promise.all([
      loadItems(db, kind),
      db.from('content_reviews').select('entity_id,decision,note,created_at').eq('entity_type', kind).order('created_at', { ascending: false }).limit(1000),
    ]);
    const m = new Map<string, Review>();
    ((rv.data || []) as Review[]).forEach(r => { if (!m.has(r.entity_id)) m.set(r.entity_id, r); });
    setItems(list); setReviews(m); setSel(new Set()); setLoading(false);
  }, [db, kind]);
  useEffect(() => { setOpen(null); setNote(''); setMsg(''); setCat(''); setQ(''); load(); }, [load]);

  const cats = useMemo(() => Array.from(new Set(items.map(i => i.category || '').filter(Boolean))).sort(), [items]);
  const shown = useMemo(() => items.filter(i =>
    (state === 'all' || (state === 'todo' ? !i.ok : i.ok)) &&
    (!cat || i.category === cat) &&
    (!q.trim() || (i.title + ' ' + i.subtitle).toLowerCase().includes(q.trim().toLowerCase()))
  ), [items, state, cat, q]);
  const todo = items.filter(i => !i.ok).length;

  async function decide(ids: string[], decision: 'approuve' | 'correction_demandee' | 'refuse') {
    setMsg('');
    if (ids.length === 0) return;
    if (decision !== 'approuve' && note.trim().length < 5) { setMsg('Écrivez d’abord un motif (5 caractères minimum) dans la case « Motif ».'); return; }
    if (ids.length > 1 && !window.confirm(`${DECISION_LABEL[decision]} : ${ids.length} éléments. Confirmer ?`)) return;
    setBusy(true);
    const { data, error } = await db.rpc('committee_review', { p_type: kind, p_ids: ids, p_decision: decision, p_note: note.trim() || null });
    setBusy(false);
    if (error) { setMsg(error.message); return; }
    setMsg(`${data} élément(s) enregistré(s) : ${DECISION_LABEL[decision]}.`);
    setNote(''); await load();
  }
  async function confirmCycle(it: Item) {
    setMsg('');
    const v = Number(days[it.id] ?? it.cycleDays);
    if (!Number.isInteger(v) || v < 1 || v > 7300) { setMsg('Durée invalide : un nombre entier de jours entre 1 et 7300.'); return; }
    setBusy(true);
    const { error } = await db.rpc('committee_set_cycle', { p_crop: it.id, p_days: v, p_note: note.trim() || null });
    setBusy(false);
    if (error) { setMsg(error.message); return; }
    setMsg(`Cycle de « ${it.title} » confirmé : ${v} jours.`); setNote(''); await load();
  }
  const toggle = (id: string) => setSel(s => { const n = new Set(s); n.has(id) ? n.delete(id) : n.add(id); return n; });
  const selectable = shown.filter(i => !i.ok && !(kind === 'crop_sheet' && i.stateLabel === 'Pas de fiche'));
  const allSel = selectable.length > 0 && selectable.every(i => sel.has(i.id));

  return <>
    <div className="notice">
      Revue du comité : examinez chaque élément, puis validez, demandez une correction ou refusez. Une correction ou un refus exige un motif.
      Chaque décision est conservée dans un journal qui ne peut être ni modifié ni effacé.
      {!isCommittee && ' Vous n’êtes pas membre du comité : lecture seule.'}
    </div>
    <div className="toolstabs">{KINDS.map(([k, l]) => <button key={k} className={kind === k ? 'selected' : ''} onClick={() => setKind(k)}>{l}</button>)}</div>
    <div className="dz-filters" style={{ display: 'grid', gap: 8 }}>
      <input className="dz-search" placeholder="Rechercher…" value={q} maxLength={80} onChange={e => setQ(e.target.value)} aria-label="Rechercher" />
      <div className="toolstabs">
        {([['todo', `À examiner (${todo})`], ['done', 'Validés'], ['all', 'Tous']] as const).map(([k, l]) =>
          <button key={k} className={state === k ? 'selected' : ''} onClick={() => setState(k)}>{l}</button>)}
      </div>
      {cats.length > 1 && <select value={cat} onChange={e => setCat(e.target.value)} aria-label="Catégorie"><option value="">Toutes les catégories</option>{cats.map(c => <option key={c} value={c}>{c}</option>)}</select>}
    </div>
    {isCommittee && kind !== 'crop_cycle' && <div className="tender" style={{ marginBottom: 10 }}><div className="tendermain">
      <label style={{ display: 'block', fontWeight: 600, fontSize: 14 }}>Motif (obligatoire pour une correction ou un refus)
        <textarea style={{ display: 'block', width: '100%', boxSizing: 'border-box', marginTop: 6, fontWeight: 400 }} rows={2} maxLength={1000} value={note} onChange={e => setNote(e.target.value)} placeholder="Ex : espacement à vérifier avec l’IRAD" />
      </label>
      {selectable.length > 0 && <label className="row"><input type="checkbox" checked={allSel} onChange={() => setSel(allSel ? new Set() : new Set(selectable.slice(0, 200).map(i => i.id)))} /> Tout cocher (200 maximum)</label>}
    </div>
      {sel.size > 0 && <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
        <button className="primary" disabled={busy} onClick={() => decide(Array.from(sel), 'approuve')}>Valider les {sel.size} cochés</button>
        <button className="secondary" disabled={busy} onClick={() => decide(Array.from(sel), 'correction_demandee')}>Demander une correction</button>
      </div>}
    </div>}
    {msg && <div className="notice" role="status">{msg}</div>}
    {loading ? <p className="muted">Chargement…</p> : shown.length === 0 ? <p className="muted">Rien à afficher avec ce filtre.</p> :
      <div className="dz-list">{shown.map(it => {
        const r = reviews.get(it.id); const isOpen = open === it.id;
        return <div className="dz-card" key={it.id}>
          <div style={{ display: 'flex', alignItems: 'center', gap: 8, padding: '8px 12px' }}>
            {isCommittee && kind !== 'crop_cycle' && !it.ok && it.stateLabel !== 'Pas de fiche' &&
              <input type="checkbox" checked={sel.has(it.id)} onChange={() => toggle(it.id)} aria-label={`Cocher ${it.title}`} />}
            <button className="dz-head" style={{ flex: 1 }} onClick={() => setOpen(isOpen ? null : it.id)} aria-expanded={isOpen}>
              <span><small>{it.subtitle}</small><b>{it.title}</b></span>
              <span className={it.ok ? 'dz-badge ok' : 'dz-badge wait'}>{it.stateLabel}</span>
            </button>
          </div>
          {isOpen && <div style={{ padding: '0 16px 14px' }}>
            {r && <p className="muted"><b>Dernière décision :</b> {DECISION_LABEL[r.decision] || r.decision} le {fmt(r.created_at)}{r.note ? ` — ${r.note}` : ''}</p>}
            {kind === 'crop_cycle' ? <>
              <p className="muted">Durée indicative de la plantation à la première récolte. Corrigez-la si besoin, puis confirmez.</p>
              {isCommittee && <div style={{ display: 'flex', gap: 8, alignItems: 'center', flexWrap: 'wrap' }}>
                <input type="number" min={1} max={7300} step={1} style={{ width: 120 }} value={days[it.id] ?? String(it.cycleDays ?? '')}
                  onChange={e => setDays({ ...days, [it.id]: e.target.value })} aria-label="Durée du cycle en jours" /> jours
                <button className="primary" disabled={busy} onClick={() => confirmCycle(it)}>Confirmer</button>
              </div>}
              {isCommittee && <label style={{ display: 'block', marginTop: 8 }}>Note (facultative)<input maxLength={300} value={note} onChange={e => setNote(e.target.value)} /></label>}
            </> : <>
              {it.body.length === 0 ? <p className="muted">Aucun contenu.</p> : it.body.map(([l, v]) =>
                <p key={l} style={{ whiteSpace: 'pre-wrap', overflowWrap: 'anywhere' }}><b>{l} :</b> {v}</p>)}
              {isCommittee && it.stateLabel !== 'Pas de fiche' && <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
                {!it.ok && <button className="primary" disabled={busy} onClick={() => decide([it.id], 'approuve')}>Valider</button>}
                <button className="secondary" disabled={busy} onClick={() => decide([it.id], 'correction_demandee')}>{it.ok ? 'Retirer la validation' : 'Demander une correction'}</button>
                {kind === 'disease_ingredient' && <button className="secondary" disabled={busy} onClick={() => decide([it.id], 'refuse')}>Refuser</button>}
              </div>}
            </>}
          </div>}
        </div>;
      })}</div>}
  </>;
}
