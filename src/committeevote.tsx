// Candidature au comité technique et vote des membres (lot 65 / V4-20).
// Règles appliquées CÔTÉ SERVEUR (fonctions committee_apply / committee_withdraw / committee_vote / committee_close) :
// un producteur candidate ; chaque membre vote une fois ; le super administrateur clôture ; accepté si « pour » > moitié des membres.
// Tous les textes saisis sont affichés en texte brut (aucun HTML injecté).
import React, { useCallback, useEffect, useState } from 'react';

type DB = any;
type Cand = {
  id: string; user_id: string; full_name: string; city: string | null; specialty: string; qualifications: string; motivation: string;
  status: string; created_at: string; decided_at: string | null;
};
type Vote = { candidate_id: string; voter_id: string; voter_name: string | null; vote: string; note: string | null };

export const SPECIALTIES: [string, string][] = [
  ['agronomie', 'Agronomie générale'], ['protection_plantes', 'Protection des plantes (maladies, ravageurs)'],
  ['sol_fertilisation', 'Sol et fertilisation'], ['elevage_veterinaire', 'Élevage et santé animale (vétérinaire)'],
  ['aquaculture', 'Aquaculture'], ['economie_agricole', 'Économie et commercialisation agricoles'], ['autre', 'Autre compétence technique'],
];
const specLabel = (k: string) => SPECIALTIES.find(s => s[0] === k)?.[1] || k;
const STATUS_LABEL: Record<string, string> = { en_attente: 'En attente de vote', accepte: 'Acceptée', refuse: 'Refusée', retire: 'Retirée' };
const fmt = (s: string) => new Date(s).toLocaleDateString('fr-FR');

// Carte visible par le producteur (écran Profil).
export function CandidacyCard({ db, userId }: { db: DB; userId: string }) {
  const [rows, setRows] = useState<Cand[]>([]);
  const [member, setMember] = useState(false);
  const [open, setOpen] = useState(false);
  const [spec, setSpec] = useState('agronomie');
  const [qual, setQual] = useState('');
  const [mot, setMot] = useState('');
  const [msg, setMsg] = useState('');
  const [busy, setBusy] = useState(false);

  const load = useCallback(async () => {
    const [c, m] = await Promise.all([
      db.from('committee_candidates').select('*').eq('user_id', userId).order('created_at', { ascending: false }).limit(5),
      db.from('committee_members').select('user_id').eq('user_id', userId).maybeSingle(),
    ]);
    setRows((c.data || []) as Cand[]); setMember(!!m.data);
  }, [db, userId]);
  useEffect(() => { load(); }, [load]);

  const pending = rows.find(r => r.status === 'en_attente');
  const last = rows[0];
  async function submit(e: React.FormEvent) {
    e.preventDefault(); setMsg('');
    if (qual.trim().length < 20 || mot.trim().length < 20) { setMsg('Décrivez vos qualifications et votre motivation (20 caractères minimum chacune).'); return; }
    setBusy(true);
    const { error } = await db.rpc('committee_apply', { p_specialty: spec, p_qualifications: qual.trim(), p_motivation: mot.trim() });
    setBusy(false);
    if (error) { setMsg(error.message); return; }
    setQual(''); setMot(''); setOpen(false); setMsg('Candidature envoyée. Les membres du comité vont voter.'); load();
  }
  async function withdraw() {
    if (!window.confirm('Retirer votre candidature ?')) return;
    setBusy(true); const { error } = await db.rpc('committee_withdraw'); setBusy(false);
    setMsg(error ? error.message : 'Candidature retirée.'); load();
  }

  return <div className="tender" style={{ marginTop: 12 }}><div className="tendermain">
    <b>Comité technique</b>
    {member ? <p className="muted">Vous êtes membre du comité technique.</p> : <>
      <p className="muted">Le comité valide les fiches techniques de la plateforme. Ses membres sont choisis par vote selon leurs compétences techniques.</p>
      {pending ? <p>Votre candidature ({specLabel(pending.specialty)}, déposée le {fmt(pending.created_at)}) est <b>en attente de vote</b>.</p>
        : last && <p className="muted">Dernière candidature : {STATUS_LABEL[last.status] || last.status}{last.decided_at ? ` le ${fmt(last.decided_at)}` : ''}.</p>}
      {pending && <button className="secondary" disabled={busy} onClick={withdraw}>Retirer ma candidature</button>}
      {!pending && !open && <button className="primary" onClick={() => { setOpen(true); setMsg(''); }}>Poser ma candidature</button>}
      {!pending && open && <form onSubmit={submit} style={{ display: 'grid', gap: 10 }}>
        <label>Domaine de compétence
          <select value={spec} onChange={e => setSpec(e.target.value)}>{SPECIALTIES.map(([k, l]) => <option key={k} value={k}>{l}</option>)}</select></label>
        <label>Vos qualifications (diplômes, expérience)
          <textarea required rows={4} maxLength={1500} value={qual} onChange={e => setQual(e.target.value)} placeholder="Ex : ingénieur agronome, 10 ans de conseil aux producteurs de cacao…" /></label>
        <label>Pourquoi voulez-vous rejoindre le comité ?
          <textarea required rows={4} maxLength={1500} value={mot} onChange={e => setMot(e.target.value)} /></label>
        <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
          <button className="primary" disabled={busy}>Envoyer ma candidature</button>
          <button type="button" className="secondary" onClick={() => setOpen(false)}>Annuler</button>
        </div>
      </form>}
    </>}
    {msg && <div className="notice" role="status">{msg}</div>}
  </div></div>;
}

// Onglet « Candidatures » du Comité technique : vote des membres, clôture par le super administrateur.
export function CandidaciesAdmin({ db, isCommittee, isAdmin }: { db: DB; isCommittee: boolean; isAdmin: boolean }) {
  const [cands, setCands] = useState<Cand[]>([]);
  const [votes, setVotes] = useState<Vote[]>([]);
  const [members, setMembers] = useState(0);
  const [me, setMe] = useState('');
  const [notes, setNotes] = useState<Record<string, string>>({});
  const [msg, setMsg] = useState('');
  const [busy, setBusy] = useState(false);
  const [loading, setLoading] = useState(true);

  const load = useCallback(async () => {
    const [c, v, m, u] = await Promise.all([
      db.from('committee_candidates').select('*').order('created_at', { ascending: false }).limit(60),
      db.from('committee_votes').select('candidate_id,voter_id,voter_name,vote,note').limit(1000),
      db.from('committee_members').select('user_id'),
      db.auth.getUser(),
    ]);
    setCands((c.data || []) as Cand[]); setVotes((v.data || []) as Vote[]); setMembers((m.data || []).length);
    setMe(u?.data?.user?.id || ''); setLoading(false);
  }, [db]);
  useEffect(() => { load(); }, [load]);

  async function vote(id: string, v: 'pour' | 'contre' | 'abstention') {
    setBusy(true); setMsg('');
    const { error } = await db.rpc('committee_vote', { p_candidate: id, p_vote: v, p_note: (notes[id] || '').trim() || null });
    setBusy(false); setMsg(error ? error.message : 'Vote enregistré.'); load();
  }
  async function close(c: Cand) {
    if (!window.confirm(`Clôturer la candidature de ${c.full_name} ? Le résultat sera appliqué.`)) return;
    setBusy(true); setMsg('');
    const { data, error } = await db.rpc('committee_close', { p_candidate: c.id });
    setBusy(false);
    setMsg(error ? error.message : data === 'accepte' ? `${c.full_name} est maintenant membre du comité.` : `Candidature de ${c.full_name} refusée.`);
    load();
  }

  const pending = cands.filter(c => c.status === 'en_attente');
  const done = cands.filter(c => c.status !== 'en_attente');
  if (loading) return <p className="muted">Chargement…</p>;
  return <>
    <div className="notice">
      Le comité compte <b>{members}</b> membre(s) (maximum 15). Une candidature est acceptée quand le nombre de « pour » dépasse la moitié des membres ; les abstentions comptent comme non.
      Le super administrateur clôture quand la majorité est atteinte, quand le refus est certain, quand tous ont voté, ou après 14 jours.
      {members === 0 && ' Le comité est vide : le super administrateur peut accepter la première candidature directement.'}
    </div>
    {msg && <div className="notice" role="status">{msg}</div>}
    <h3>À voter ({pending.length})</h3>
    {pending.length === 0 && <p className="muted">Aucune candidature en attente.</p>}
    <div className="dz-list">{pending.map(c => {
      const vs = votes.filter(v => v.candidate_id === c.id);
      const pour = vs.filter(v => v.vote === 'pour').length, contre = vs.filter(v => v.vote === 'contre').length, abst = vs.filter(v => v.vote === 'abstention').length;
      const mine = vs.find(v => v.voter_id === me); const own = c.user_id === me;
      return <div className="dz-card" key={c.id} style={{ padding: 14 }}>
        <small className="muted">{specLabel(c.specialty)}{c.city ? ` · ${c.city}` : ''} · déposée le {fmt(c.created_at)}</small>
        <h4 style={{ margin: '2px 0 6px' }}>{c.full_name}</h4>
        <p style={{ whiteSpace: 'pre-wrap', overflowWrap: 'anywhere' }}><b>Qualifications :</b> {c.qualifications}</p>
        <p style={{ whiteSpace: 'pre-wrap', overflowWrap: 'anywhere' }}><b>Motivation :</b> {c.motivation}</p>
        <p><b>Votes :</b> {pour} pour · {contre} contre · {abst} abstention sur {members} membre(s)</p>
        {vs.length > 0 && <ul style={{ margin: '0 0 8px', paddingLeft: 18 }}>{vs.map(v => <li key={v.voter_id} style={{ overflowWrap: 'anywhere' }}>{v.voter_name || 'Membre'} : {v.vote}{v.note ? ` — ${v.note}` : ''}</li>)}</ul>}
        {isCommittee && !own && !mine && <>
          <label>Commentaire (facultatif)<input maxLength={500} value={notes[c.id] || ''} onChange={e => setNotes({ ...notes, [c.id]: e.target.value })} /></label>
          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginTop: 8 }}>
            <button className="primary" disabled={busy} onClick={() => vote(c.id, 'pour')}>Pour</button>
            <button className="secondary" disabled={busy} onClick={() => vote(c.id, 'contre')}>Contre</button>
            <button className="secondary" disabled={busy} onClick={() => vote(c.id, 'abstention')}>Abstention</button>
          </div></>}
        {isCommittee && own && <p className="muted">C’est votre candidature : vous ne pouvez pas voter.</p>}
        {isCommittee && mine && <p className="muted">Vous avez voté : {mine.vote}.</p>}
        {isAdmin && <button className="primary" style={{ marginTop: 8 }} disabled={busy} onClick={() => close(c)}>Clôturer le vote</button>}
      </div>;
    })}</div>
    {done.length > 0 && <>
      <h3 style={{ marginTop: 16 }}>Décisions passées</h3>
      <div className="adminlist">{done.map(c => <div key={c.id}><b>{c.full_name}<br /><small className="muted">{specLabel(c.specialty)}</small></b><span>{STATUS_LABEL[c.status] || c.status}{c.decided_at ? ` · ${fmt(c.decided_at)}` : ''}</span></div>)}</div>
    </>}
  </>;
}
