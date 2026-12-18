// Gouvernance des règles techniques (cahier « Comité scientifique et technique » §4, §5, §15).
// Avis motivés, tests de référence, statuts complets, motif obligatoire, chaîne de versions.
// Les contrôles décisifs sont faits CÔTÉ SERVEUR (migration V4-12) : cet écran ne fait que les rendre utilisables.
import React, { useCallback, useEffect, useState } from 'react';

type DB = any;
type Rule = {
  id: string; rule_type: string; crop_id: string; territory: string; payload: any; source: string; version: number;
  status: string; is_demo: boolean; note?: string | null; created_by?: string | null; validated_at?: string | null;
  next_review_date?: string | null; stage?: string | null; region?: string | null; supersedes_id?: string | null;
  crops?: { name: string } | null;
};

export const RULE_STATUS_LABEL: Record<string, string> = {
  brouillon: 'Brouillon', en_validation: 'En validation', correction_demandee: 'Correction demandée',
  validee: 'Validée (active)', suspendue: 'Suspendue', obsolete: 'Obsolète',
};
const DECISION_LABEL: Record<string, string> = {
  approuve: 'Approuvé', refuse: 'Refusé', correction_demandee: 'Correction demandée', avis: 'Simple avis',
};
const fmtDate = (s?: string | null) => (s ? new Date(s).toLocaleDateString('fr-FR') : '—');

// Compare un résultat obtenu au résultat attendu, avec une tolérance sur les nombres.
export function matchesExpected(expected: any, actual: any, tolerance: number): boolean {
  if (expected === null || actual === null || typeof expected !== typeof actual) return false;
  if (typeof expected === 'number') return Math.abs(expected - actual) <= tolerance;
  if (Array.isArray(expected)) {
    return Array.isArray(actual) && expected.length === actual.length && expected.every((v, i) => matchesExpected(v, actual[i], tolerance));
  }
  if (typeof expected === 'object') {
    const keys = Object.keys(expected);
    return keys.every(k => k in actual && matchesExpected(expected[k], actual[k], tolerance));
  }
  return expected === actual;
}

function parseJson(label: string, text: string, required: boolean): { ok: true; value: any } | { ok: false; error: string } {
  const t = text.trim();
  if (!t) return required ? { ok: false, error: `${label} : champ obligatoire.` } : { ok: true, value: null };
  try { return { ok: true, value: JSON.parse(t) }; }
  catch { return { ok: false, error: `${label} : format invalide. Exemple : {"g_par_pied": 10}` }; }
}

export function RuleGovernance({ db, rule, title, isCommittee, reload, setMsg }:
  { db: DB; rule: Rule; title: string; isCommittee: boolean; reload: () => void; setMsg: (s: string) => void }) {
  const [open, setOpen] = useState(false);
  return <>
    <button type="button" className="secondary" onClick={() => setOpen(true)}>Revue et actions</button>
    {open && <RulePanel db={db} rule={rule} title={title} isCommittee={isCommittee} reload={reload} setMsg={setMsg} onClose={() => setOpen(false)} />}
  </>;
}

function RulePanel({ db, rule, title, isCommittee, reload, setMsg, onClose }:
  { db: DB; rule: Rule; title: string; isCommittee: boolean; reload: () => void; setMsg: (s: string) => void; onClose: () => void }) {
  const [reviews, setReviews] = useState<any[]>([]);
  const [tests, setTests] = useState<any[]>([]);
  const [history, setHistory] = useState<any[]>([]);
  const [note, setNote] = useState('');
  const [local, setLocal] = useState('');
  const [busy, setBusy] = useState(false);
  const [meta, setMeta] = useState({ next: rule.next_review_date || '', stage: rule.stage || '', region: rule.region || '' });
  const [rv, setRv] = useState({ qualification: '', decision: 'approuve', reason: '', conflict: false, conflictNote: '' });
  const [tc, setTc] = useState({ label: '', inputs: '', expected: '', tolerance: '0', actual: '' });

  const locked = rule.status === 'validee';

  const loadAll = useCallback(async () => {
    const a = await db.from('rule_reviews').select('*, profiles:reviewer_id(full_name)').eq('rule_id', rule.id).order('created_at', { ascending: false });
    setReviews(a.data || []);
    const b = await db.from('rule_test_cases').select('*').eq('rule_id', rule.id).order('created_at', { ascending: true });
    setTests(b.data || []);
    const c = await db.from('governance_history').select('*').eq('table_name', 'agro_rules').eq('record_id', rule.id).order('created_at', { ascending: false });
    setHistory(c.data || []);
  }, [db, rule.id]);
  useEffect(() => { loadAll(); }, [loadAll]);
  useEffect(() => { setMeta({ next: rule.next_review_date || '', stage: rule.stage || '', region: rule.region || '' }); }, [rule.id, rule.next_review_date, rule.stage, rule.region]);

  async function changeStatus(status: string, needsNote: boolean) {
    setLocal('');
    if (needsNote && !note.trim()) { setLocal('Le motif est obligatoire pour cette action.'); return; }
    setBusy(true);
    const patch: any = { status };
    if (note.trim()) patch.note = note.trim().slice(0, 500);
    const { error } = await db.from('agro_rules').update(patch).eq('id', rule.id);
    setBusy(false);
    if (error) { setLocal(error.message); return; }
    setNote(''); setLocal('Statut modifié : ' + RULE_STATUS_LABEL[status]); setMsg(''); reload(); loadAll();
  }

  async function newVersion() {
    setLocal(''); setBusy(true);
    const { error } = await db.from('agro_rules').insert({
      rule_type: rule.rule_type, crop_id: rule.crop_id, territory: rule.territory, payload: rule.payload, source: rule.source,
      version: Number(rule.version) + 1, supersedes_id: rule.id, stage: rule.stage || null, region: rule.region || null,
    });
    setBusy(false);
    if (error) { setLocal(/duplicate|unique/i.test(error.message) ? 'Une version suivante existe déjà pour cette règle.' : error.message); return; }
    setLocal('Nouvelle version créée en brouillon (v' + (Number(rule.version) + 1) + ').'); reload();
  }

  async function saveMeta() {
    setLocal(''); setBusy(true);
    const { error } = await db.from('agro_rules').update({
      next_review_date: meta.next || null, stage: meta.stage.trim() || null, region: meta.region.trim() || null,
    }).eq('id', rule.id);
    setBusy(false);
    setLocal(error ? error.message : 'Périmètre et date de révision enregistrés.'); if (!error) reload();
  }

  async function addReview(e: React.FormEvent) {
    e.preventDefault(); setLocal('');
    if (rv.qualification.trim().length < 3) { setLocal('Indiquez votre qualification (ex. ingénieur agronome).'); return; }
    if (rv.reason.trim().length < 3) { setLocal('Le motif de l’avis est obligatoire.'); return; }
    if (rv.conflict && !rv.conflictNote.trim()) { setLocal('Décrivez le conflit d’intérêts déclaré.'); return; }
    setBusy(true);
    const { error } = await db.from('rule_reviews').insert({
      rule_id: rule.id, qualification: rv.qualification.trim(), decision: rv.decision, reason: rv.reason.trim(),
      conflict_declared: rv.conflict, conflict_note: rv.conflict ? rv.conflictNote.trim() : null,
    });
    setBusy(false);
    if (error) { setLocal(/row-level|policy/i.test(error.message) ? 'Seul un membre du comité peut donner un avis.' : error.message); return; }
    setRv({ ...rv, reason: '', conflict: false, conflictNote: '' }); setLocal('Avis enregistré (il ne pourra plus être modifié).'); loadAll();
  }

  async function addTest(e: React.FormEvent) {
    e.preventDefault(); setLocal('');
    if (tc.label.trim().length < 2) { setLocal('Donnez un nom au test.'); return; }
    const i = parseJson('Entrées', tc.inputs, true); if (!i.ok) { setLocal(i.error); return; }
    const x = parseJson('Résultat attendu', tc.expected, true); if (!x.ok) { setLocal(x.error); return; }
    const a = parseJson('Résultat obtenu', tc.actual, false); if (!a.ok) { setLocal(a.error); return; }
    const tol = Number(tc.tolerance);
    if (!Number.isFinite(tol) || tol < 0) { setLocal('La tolérance doit être un nombre positif ou nul.'); return; }
    const passed = a.value === null ? null : matchesExpected(x.value, a.value, tol);
    setBusy(true);
    const { error } = await db.from('rule_test_cases').insert({
      rule_id: rule.id, label: tc.label.trim(), inputs: i.value, expected: x.value, tolerance: tol,
      actual: a.value, passed, tested_at: a.value === null ? null : new Date().toISOString(),
    });
    setBusy(false);
    if (error) { setLocal(error.message); return; }
    setTc({ label: '', inputs: '', expected: '', tolerance: '0', actual: '' });
    setLocal(passed === null ? 'Test enregistré, sans résultat obtenu : il ne compte pas encore comme réussi.' : passed ? 'Test enregistré : RÉUSSI.' : 'Test enregistré : ÉCHEC (résultat hors tolérance).');
    loadAll();
  }

  async function removeTest(id: string) {
    if (!window.confirm('Supprimer ce test ?')) return;
    const { error } = await db.from('rule_test_cases').delete().eq('id', id);
    setLocal(error ? error.message : 'Test supprimé.'); loadAll();
  }

  const s = rule.status;
  return <div className="modal"><div className="modalcard" style={{ maxHeight: '92vh', overflowY: 'auto', maxWidth: 720 }}>
    <div className="sectionhead"><h2>{title} v{rule.version}</h2><button type="button" onClick={onClose} aria-label="Fermer">✕</button></div>
    <p><span className={'badge ' + (s === 'validee' ? 'green' : s === 'suspendue' || s === 'obsolete' || s === 'correction_demandee' ? 'danger' : '')}>{RULE_STATUS_LABEL[s] || s}</span>{rule.is_demo && <> <span className="badge danger">DÉMO — non validé</span></>}</p>
    <p className="muted">Source : {rule.source || '—'} • Territoire : {rule.territory} • Prochaine révision : {fmtDate(rule.next_review_date)}{rule.stage ? ' • Stade : ' + rule.stage : ''}{rule.region ? ' • Région : ' + rule.region : ''}</p>
    {rule.note && (s === 'suspendue' || s === 'correction_demandee' || s === 'obsolete') && <div className="notice">Motif : {rule.note}</div>}
    {local && <div className="notice" role="status">{local}</div>}

    <h3>Actions</h3>
    <label>Motif (obligatoire pour suspendre, demander une correction ou rendre obsolète)
      <input value={note} maxLength={500} onChange={e => setNote(e.target.value)} placeholder="Ex : doute sur la dose, source à vérifier…" /></label>
    <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginTop: 8 }}>
      {(s === 'brouillon' || s === 'correction_demandee') && <button type="button" className="secondary" disabled={busy} onClick={() => changeStatus('en_validation', false)}>Soumettre à la validation</button>}
      {s === 'en_validation' && isCommittee && <button type="button" className="primary" disabled={busy} onClick={() => changeStatus('validee', false)}>Valider et activer</button>}
      {s === 'en_validation' && isCommittee && <button type="button" className="secondary" disabled={busy} onClick={() => changeStatus('correction_demandee', true)}>Demander une correction</button>}
      {s === 'validee' && <button type="button" className="secondary" disabled={busy} onClick={() => changeStatus('suspendue', true)}>Suspendre (urgence)</button>}
      {s === 'suspendue' && isCommittee && <button type="button" className="secondary" disabled={busy} onClick={() => changeStatus('obsolete', true)}>Rendre obsolète</button>}
      {(s === 'validee' || s === 'suspendue' || s === 'obsolete') && <button type="button" className="secondary" disabled={busy} onClick={newVersion}>Créer une nouvelle version</button>}
    </div>
    {s === 'validee' && <p className="muted">Une règle validée n’est plus modifiable ni supprimable : pour la changer, créez une nouvelle version. Quand la nouvelle version est validée, l’ancienne est suspendue automatiquement.</p>}
    {s === 'en_validation' && <p className="muted">Pour valider : un avis « approuvé » d’un autre membre du comité, au moins un test réussi, et la date de prochaine révision.</p>}

    <h3>Périmètre et révision</h3>
    <div className="gpsrow">
      <label>Prochaine révision<input type="date" disabled={locked} value={meta.next} onChange={e => setMeta({ ...meta, next: e.target.value })} /></label>
      <label>Stade de la culture<input disabled={locked} maxLength={120} value={meta.stage} onChange={e => setMeta({ ...meta, stage: e.target.value })} placeholder="Ex : croissance" /></label>
      <label>Région<input disabled={locked} maxLength={120} value={meta.region} onChange={e => setMeta({ ...meta, region: e.target.value })} placeholder="Ex : Ouest" /></label>
    </div>
    {!locked && <button type="button" className="secondary" disabled={busy} onClick={saveMeta}>Enregistrer</button>}

    <h3>Tests de référence ({tests.length})</h3>
    {tests.length === 0 && <p className="muted">Aucun test. Une règle ne peut pas être validée sans test réussi.</p>}
    <div className="adminlist">{tests.map(t => <div key={t.id}>
      <b>{t.label}<br /><small className="muted">Entrées {JSON.stringify(t.inputs)} • attendu {JSON.stringify(t.expected)} • tolérance {Number(t.tolerance)}{t.actual !== null ? ' • obtenu ' + JSON.stringify(t.actual) : ''}</small></b>
      <span style={{ display: 'flex', gap: 6, alignItems: 'center' }}>
        <span className={'badge ' + (t.passed === true ? 'green' : t.passed === false ? 'danger' : '')}>{t.passed === true ? 'Réussi' : t.passed === false ? 'Échec' : 'Non testé'}</span>
        {!locked && <button type="button" className="linkbtn" onClick={() => removeTest(t.id)}>Supprimer</button>}
      </span></div>)}</div>
    {!locked && <form onSubmit={addTest} style={{ marginTop: 10 }}>
      <label>Nom du test<input value={tc.label} maxLength={200} onChange={e => setTc({ ...tc, label: e.target.value })} placeholder="Ex : 1 ha, espacement 1 m × 0,5 m" /></label>
      <label>Entrées (JSON)<input value={tc.inputs} onChange={e => setTc({ ...tc, inputs: e.target.value })} placeholder='{"surface_ha": 1, "ecart_ligne_m": 1, "ecart_pied_m": 0.5}' /></label>
      <label>Résultat attendu (JSON)<input value={tc.expected} onChange={e => setTc({ ...tc, expected: e.target.value })} placeholder='{"plants": 20000}' /></label>
      <div className="gpsrow">
        <label>Tolérance<input type="number" min="0" step="any" value={tc.tolerance} onChange={e => setTc({ ...tc, tolerance: e.target.value })} /></label>
        <label>Résultat obtenu (JSON)<input value={tc.actual} onChange={e => setTc({ ...tc, actual: e.target.value })} placeholder='{"plants": 20000}' /></label>
      </div>
      <p className="muted">Le résultat obtenu est saisi à la main (calculé avec le logiciel) : il est comparé automatiquement à l’attendu, avec la tolérance. Sans résultat obtenu, le test ne compte pas comme réussi.</p>
      <button className="secondary" disabled={busy}>Ajouter le test</button>
    </form>}

    <h3>Avis des évaluateurs ({reviews.length})</h3>
    {reviews.length === 0 && <p className="muted">Aucun avis pour l’instant.</p>}
    <div className="adminlist">{reviews.map(r => <div key={r.id}>
      <b>{r.profiles?.full_name || 'Membre du comité'} — {r.qualification}<br /><small className="muted">{fmtDate(r.created_at)} • {r.reason}{r.conflict_declared ? ' • Conflit d’intérêts déclaré : ' + (r.conflict_note || '') : ''}</small></b>
      <span className={'badge ' + (r.decision === 'approuve' ? 'green' : r.decision === 'avis' ? '' : 'danger')}>{DECISION_LABEL[r.decision] || r.decision}</span></div>)}</div>
    {isCommittee && !locked && <form onSubmit={addReview} style={{ marginTop: 10 }}>
      <label>Ma qualification<input value={rv.qualification} maxLength={200} onChange={e => setRv({ ...rv, qualification: e.target.value })} placeholder="Ex : ingénieur agronome, phytopathologue…" /></label>
      <label>Mon avis<select value={rv.decision} onChange={e => setRv({ ...rv, decision: e.target.value })}>{Object.entries(DECISION_LABEL).map(([k, l]) => <option key={k} value={k}>{l}</option>)}</select></label>
      <label>Motif<input value={rv.reason} maxLength={2000} onChange={e => setRv({ ...rv, reason: e.target.value })} /></label>
      <label style={{ flexDirection: 'row', gap: 8, alignItems: 'center' }}><input type="checkbox" checked={rv.conflict} onChange={e => setRv({ ...rv, conflict: e.target.checked })} /> Je déclare un conflit d’intérêts</label>
      {rv.conflict && <label>Nature du conflit<input value={rv.conflictNote} maxLength={500} onChange={e => setRv({ ...rv, conflictNote: e.target.value })} /></label>}
      <button className="secondary" disabled={busy}>Enregistrer mon avis (définitif)</button>
    </form>}
    {!isCommittee && <p className="muted">Seuls les membres du comité technique donnent des avis.</p>}

    <h3>Historique des décisions</h3>
    {history.length === 0 && <p className="muted">Aucun changement de statut.</p>}
    <div className="adminlist">{history.map(h => <div key={h.id}>
      <b>{RULE_STATUS_LABEL[h.old_status] || h.old_status} → {RULE_STATUS_LABEL[h.new_status] || h.new_status}<br /><small className="muted">{fmtDate(h.created_at)}{h.reason ? ' • ' + h.reason : ''}</small></b></div>)}</div>
  </div></div>;
}
