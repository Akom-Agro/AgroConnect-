import React, { useEffect, useState } from 'react';

type DB = any;
type Sheet = {
  crop_id: string; summary: string | null; climate_soil: string | null; planting: string | null; fertilization: string | null;
  care: string | null; pests_diseases: string | null; harvest: string | null; source: string | null; validated: boolean; ai_generated: boolean;
};

const FIELDS: [keyof Sheet, string][] = [
  ['summary', 'En bref'],
  ['climate_soil', 'Climat et sol'],
  ['planting', 'Semis, plantation et espacement'],
  ['fertilization', 'Fertilisation'],
  ['care', 'Entretien (eau, désherbage, taille)'],
  ['pests_diseases', 'Maladies et ravageurs'],
  ['harvest', 'Récolte et conservation'],
];

// Fiche culture affichée sur la page d'un champ. Texte brut uniquement (aucun HTML injecté).
export function CropSheetCard({ db, cropId, cropName }: { db: DB; cropId: string; cropName: string }) {
  const [sheet, setSheet] = useState<Sheet | null>(null);
  const [loading, setLoading] = useState(true);
  const [open, setOpen] = useState(false);
  const [custom, setCustom] = useState(false);

  useEffect(() => {
    let alive = true;
    (async () => {
      setLoading(true);
      const [s, c] = await Promise.all([
        db.from('crop_sheets').select('*').eq('crop_id', cropId).maybeSingle(),
        db.from('crops').select('is_custom').eq('id', cropId).maybeSingle(),
      ]);
      if (!alive) return;
      setSheet((s.data || null) as Sheet | null);
      setCustom(!!c.data?.is_custom);
      setLoading(false);
    })();
    return () => { alive = false; };
  }, [db, cropId]);

  if (loading) return null;

  if (!sheet) {
    return <div className="notice">📗 <b>Fiche culture « {cropName} »</b> : pas encore disponible.{' '}
      {custom
        ? 'Votre demande a été enregistrée : l’équipe Duly Agrivia prépare la fiche de cette culture et elle apparaîtra ici.'
        : 'Elle sera ajoutée prochainement.'}
    </div>;
  }

  return <article className="dz-card" style={{ marginBottom: 12 }}>
    <button type="button" className="dz-head" aria-expanded={open} onClick={() => setOpen(!open)}>
      <span><small>Fiche culture</small><b>{cropName}</b></span>
      <span className={sheet.validated ? 'dz-badge ok' : 'dz-badge wait'}>{sheet.validated ? 'Validée' : 'Non validée'}</span>
    </button>
    {open && <div className="dz-body">
      {!sheet.validated && <p className="dz-muted">Synthèse informative en attente de validation par le comité technique. Elle ne remplace pas l’avis d’un technicien agréé.{sheet.ai_generated ? ' Cette fiche a été générée automatiquement.' : ''}</p>}
      {FIELDS.map(([k, label]) => sheet[k] ? <section className="dz-sec" key={k}><h3>{label}</h3><p>{String(sheet[k])}</p></section> : null)}
      {sheet.source && <p className="dz-source">Source : {sheet.source}</p>}
    </div>}
  </article>;
}

type Req = { id: string; crop_id: string; status: string; created_at: string; crops?: { name: string } | null };
type CropRow = { id: string; name: string; is_custom: boolean };
const EMPTY = { summary: '', climate_soil: '', planting: '', fertilization: '', care: '', pests_diseases: '', harvest: '', source: '', validated: false };

// Administration : demandes de fiches pour les cultures ajoutées par les producteurs + saisie des fiches.
export function CropSheetsAdmin({ db }: { db: DB }) {
  const [reqs, setReqs] = useState<Req[]>([]);
  const [crops, setCrops] = useState<CropRow[]>([]);
  const [withSheet, setWithSheet] = useState<Set<string>>(new Set());
  const [cropId, setCropId] = useState('');
  const [form, setForm] = useState({ ...EMPTY });
  const [busy, setBusy] = useState(false);
  const [msg, setMsg] = useState('');

  async function load() {
    const [r, c, s] = await Promise.all([
      db.from('crop_info_requests').select('id,crop_id,status,created_at,crops(name)').eq('status', 'en_attente').order('created_at'),
      db.from('crops').select('id,name,is_custom').order('name'),
      db.from('crop_sheets').select('crop_id'),
    ]);
    setReqs((r.data || []) as Req[]);
    setCrops((c.data || []) as CropRow[]);
    setWithSheet(new Set(((s.data || []) as { crop_id: string }[]).map(x => x.crop_id)));
  }
  useEffect(() => { load(); }, []);

  async function pick(id: string) {
    setCropId(id); setMsg('');
    if (!id) { setForm({ ...EMPTY }); return; }
    const { data } = await db.from('crop_sheets').select('*').eq('crop_id', id).maybeSingle();
    setForm(data ? {
      summary: data.summary || '', climate_soil: data.climate_soil || '', planting: data.planting || '', fertilization: data.fertilization || '',
      care: data.care || '', pests_diseases: data.pests_diseases || '', harvest: data.harvest || '', source: data.source || '', validated: !!data.validated,
    } : { ...EMPTY });
  }

  async function save(e: React.FormEvent) {
    e.preventDefault();
    if (!cropId) { setMsg('Choisissez une culture.'); return; }
    if (!form.summary.trim()) { setMsg('Le résumé « En bref » est obligatoire.'); return; }
    setBusy(true); setMsg('');
    const clean = (v: string) => (v.trim() ? v.trim().slice(0, 4000) : null);
    const { error } = await db.from('crop_sheets').upsert({
      crop_id: cropId, summary: clean(form.summary), climate_soil: clean(form.climate_soil), planting: clean(form.planting),
      fertilization: clean(form.fertilization), care: clean(form.care), pests_diseases: clean(form.pests_diseases), harvest: clean(form.harvest),
      source: clean(form.source), validated: form.validated, ai_generated: false,
    }, { onConflict: 'crop_id' });
    setBusy(false);
    if (error) setMsg(error.message); else { setMsg('Fiche enregistrée.'); load(); }
  }

  async function refuse(id: string) {
    const { error } = await db.from('crop_info_requests').update({ status: 'refusee', handled_at: new Date().toISOString() }).eq('id', id);
    if (error) setMsg(error.message); else load();
  }

  const set = (k: keyof typeof EMPTY) => (e: React.ChangeEvent<HTMLTextAreaElement | HTMLInputElement>) => setForm({ ...form, [k]: e.target.value });

  return <section className="section">
    <h2>Fiches culture et demandes des producteurs</h2>
    <p className="muted">Quand un producteur ajoute une culture absente de la liste, une demande apparaît ici. Rédigez la fiche : elle s’affiche sur la page de son champ. Seul un membre du comité technique peut cocher « Validée ».</p>
    {reqs.length > 0
      ? <div className="adminlist">{reqs.map(r => <div key={r.id}>
          <b>{r.crops?.name || 'Culture'}</b>
          <span className="row">
            <button type="button" className="secondary" onClick={() => pick(r.crop_id)}>Rédiger la fiche</button>
            <button type="button" className="secondary" onClick={() => refuse(r.id)}>Refuser</button>
          </span>
        </div>)}</div>
      : <p className="muted">Aucune demande en attente.</p>}
    <form className="tender" onSubmit={save} style={{ marginTop: 12 }}>
      <div className="tendermain">
        <label>Culture
          <select value={cropId} onChange={e => pick(e.target.value)}>
            <option value="">Choisir…</option>
            {crops.map(c => <option key={c.id} value={c.id}>{c.name}{c.is_custom ? ' (ajoutée par un producteur)' : ''}{withSheet.has(c.id) ? ' ✓' : ''}</option>)}
          </select>
        </label>
        <label>En bref *<textarea maxLength={4000} rows={3} value={form.summary} onChange={set('summary')} /></label>
        <label>Climat et sol<textarea maxLength={4000} rows={3} value={form.climate_soil} onChange={set('climate_soil')} /></label>
        <label>Semis, plantation et espacement<textarea maxLength={4000} rows={3} value={form.planting} onChange={set('planting')} /></label>
        <label>Fertilisation<textarea maxLength={4000} rows={3} value={form.fertilization} onChange={set('fertilization')} /></label>
        <label>Entretien<textarea maxLength={4000} rows={3} value={form.care} onChange={set('care')} /></label>
        <label>Maladies et ravageurs<textarea maxLength={4000} rows={3} value={form.pests_diseases} onChange={set('pests_diseases')} /></label>
        <label>Récolte et conservation<textarea maxLength={4000} rows={3} value={form.harvest} onChange={set('harvest')} /></label>
        <label>Source<input maxLength={300} value={form.source} onChange={set('source')} /></label>
        <label className="row"><input type="checkbox" checked={form.validated} onChange={e => setForm({ ...form, validated: e.target.checked })} /> Validée par le comité technique</label>
      </div>
      <button className="primary" disabled={busy}>{busy ? 'Enregistrement…' : 'Enregistrer la fiche'}</button>
      {msg && <p className="muted">{msg}</p>}
    </form>
  </section>;
}
