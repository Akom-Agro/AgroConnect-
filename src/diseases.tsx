import React, { useEffect, useMemo, useState } from 'react';

type DB = any;
type Sector = 'agriculture' | 'elevage';
type Disease = {
  id: string; plant_name: string; disease_name: string; symptoms: string | null; treatment: string | null;
  products: string | null; precautions: string | null; region: string | null; source: string | null; validated: boolean;
  chemical_control: string | null;
};
type Link = {
  id: string; disease_id: string; role: string; rank: number; mode_group: string | null; resistance_note: string | null;
  status: string; active_ingredients: { name: string; legal_status: string } | null;
};
const ROLES: Record<string, string> = {
  preventif_contact: 'Préventives, de contact (protègent, ne guérissent pas)',
  systemique_curatif: 'Systémiques ou curatives (agissent dans la plante)',
  biologique: 'Biologiques (faible risque)',
  autre: 'Autres'
};

// Bibliothèque de fiches maladies (lecture seule pour les utilisateurs ; écriture réservée aux admins par RLS).
// Tout le texte est rendu en texte brut par React (aucun HTML injecté).
export function DiseaseLibrary({ db, sector }: { db: DB; sector: Sector }) {
  const [rows, setRows] = useState<Disease[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [plant, setPlant] = useState('Toutes');
  const [q, setQ] = useState('');
  const [openId, setOpenId] = useState<string | null>(null);
  const [links, setLinks] = useState<Link[]>([]);
  const [canValidate, setCanValidate] = useState(false);
  const [msg, setMsg] = useState('');

  async function loadLinks() {
    const { data } = await db.from('disease_active_ingredients')
      .select('id,disease_id,role,rank,mode_group,resistance_note,status,active_ingredients(name,legal_status)')
      .order('rank');
    setLinks(((data || []) as Link[]).filter(l => l.active_ingredients && l.active_ingredients.legal_status !== 'interdit'));
  }
  async function setStatus(id: string, status: 'valide' | 'rejete' | 'a_valider') {
    setMsg('');
    const { error: e } = await db.from('disease_active_ingredients').update({ status }).eq('id', id);
    if (e) setMsg('Action refusée : réservée aux membres du comité technique.');
    else await loadLinks();
  }
  useEffect(() => {
    (async () => {
      await loadLinks();
      try { const { data } = await db.rpc('is_committee'); setCanValidate(data === true); } catch { setCanValidate(false); }
    })();
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [db]);

  useEffect(() => {
    let alive = true;
    (async () => {
      setLoading(true);
      const { data, error: e } = await db.from('plant_diseases')
        .select('id,plant_name,disease_name,symptoms,treatment,products,precautions,region,source,validated,chemical_control')
        .eq('sector', sector)
        .order('plant_name').order('disease_name');
      if (!alive) return;
      if (e) setError('Impossible de charger les fiches pour le moment.');
      else setRows((data || []) as Disease[]);
      setLoading(false);
    })();
    return () => { alive = false; };
  }, [db, sector]);

  const plants = useMemo(() => ['Toutes', ...Array.from(new Set(rows.map(r => r.plant_name)))], [rows]);
  const shown = useMemo(() => {
    const needle = q.trim().toLowerCase();
    return rows.filter(r => (plant === 'Toutes' || r.plant_name === plant) &&
      (!needle || [r.disease_name, r.plant_name, r.symptoms || ''].join(' ').toLowerCase().includes(needle)));
  }, [rows, plant, q]);

  return <>
    <div className="pageintro"><div><span className="eyebrow">BIBLIOTHÈQUE</span><h1>Fiches maladies</h1><p>{sector === 'agriculture' ? 'Reconnaître une maladie de vos cultures et savoir comment la limiter.' : 'Reconnaître une maladie de vos animaux et savoir comment la limiter.'} Ces fiches sont informatives : elles ne remplacent pas l’avis d’un {sector === 'agriculture' ? 'technicien agréé' : 'vétérinaire agréé'}.</p></div></div>
    <div className="notice dz-notice">ℹ️ Les fiches marquées <b>« Non validée »</b> sont des synthèses en attente de validation par le comité technique. Aucun produit ni aucune dose n’est imposé : suivez toujours l’étiquette du fabricant et la réglementation de votre pays.{sector === 'elevage' && ' En cas de suspicion de maladie contagieuse, prévenez sans attendre un vétérinaire ou les services vétérinaires.'}</div>
    <div className="dz-filters">
      <input className="dz-search" type="search" value={q} maxLength={80} onChange={e => setQ(e.target.value)} placeholder={sector === 'agriculture' ? 'Rechercher (ex. taches, flétrissement, fruit)' : 'Rechercher (ex. fièvre, diarrhée, toux)'} aria-label="Rechercher une maladie" />
    </div>
    <div className="toolstabs">
      {plants.map(p => <button key={p} className={plant === p ? 'selected' : ''} onClick={() => setPlant(p)}>{p}</button>)}
    </div>
    {loading && <p className="dz-muted">Chargement des fiches…</p>}
    {error && <div className="notice dz-error">{error}</div>}
    {!loading && !error && shown.length === 0 && <p className="dz-muted">Aucune fiche ne correspond à votre recherche.</p>}
    <div className="dz-list">
      {shown.map(d => {
        const open = openId === d.id;
        return <article key={d.id} className="dz-card">
          <button className="dz-head" aria-expanded={open} onClick={() => setOpenId(open ? null : d.id)}>
            <span>
              <small>{d.plant_name}</small>
              <b>{d.disease_name}</b>
            </span>
            <span className={d.validated ? 'dz-badge ok' : 'dz-badge wait'}>{d.validated ? 'Validée' : 'Non validée'}</span>
          </button>
          {open && <div className="dz-body">
            <Section title="Comment la reconnaître" text={d.symptoms} />
            <Section title="Comment la limiter" text={d.treatment} />
            {sector === 'agriculture' && <Active d={d} links={links.filter(l => l.disease_id === d.id)} canValidate={canValidate} onStatus={setStatus} />}
            {msg && <div className="notice dz-error">{msg}</div>}
            <Section title="À savoir" text={d.precautions} />
            {d.source && <p className="dz-source">Source : {d.source}</p>}
          </div>}
        </article>;
      })}
    </div>
  </>;
}

function Section({ title, text }: { title: string; text: string | null }) {
  if (!text) return null;
  return <section className="dz-sec"><h3>{title}</h3><p>{text}</p></section>;
}

function Active({ d, links, canValidate, onStatus }: {
  d: Disease; links: Link[]; canValidate: boolean; onStatus: (id: string, s: 'valide' | 'rejete' | 'a_valider') => void;
}) {
  const visible = links.filter(l => canValidate || l.status !== 'rejete');
  if (d.chemical_control === 'aucune') {
    return <section className="dz-sec"><h3>Matières actives</h3>
      <p>Aucune matière active ne guérit cette maladie (virus, bactérie ou cause physiologique). Prévenir : matériel sain, variétés tolérantes, hygiène, gestion de l’eau et de la fertilisation. Demandez conseil à un technicien agréé.</p></section>;
  }
  if (visible.length === 0) return <section className="dz-sec"><h3>Matières actives</h3><p>Pas encore renseigné pour cette fiche.</p></section>;
  const groups = Object.keys(ROLES).filter(r => visible.some(l => l.role === r));
  return <section className="dz-sec">
    <h3>Matières actives possibles (indicatif)</h3>
    <p className="dz-muted">Classées de la plus à la moins pertinente. Ordre <b>indicatif, non validé</b> par le comité technique. Aucune marque ni dose : vérifiez l’homologation au Cameroun et lisez l’étiquette du produit. Alternez les groupes (code FRAC / IRAC) pour éviter la résistance.</p>
    {groups.map(r => <div key={r}>
      <h4>{ROLES[r]}</h4>
      <ul>
        {visible.filter(l => l.role === r).map(l => <li key={l.id}>
          <b>{l.active_ingredients?.name}</b>
          {l.mode_group ? <> — groupe {l.mode_group}</> : null}
          {l.resistance_note ? <> — <i>{l.resistance_note}</i></> : null}
          <span className={l.status === 'valide' ? 'dz-badge ok' : 'dz-badge wait'}>{l.status === 'valide' ? 'Validée' : l.status === 'rejete' ? 'Rejetée' : 'À valider'}</span>
          {canValidate && <span>
            {' '}<button onClick={() => onStatus(l.id, 'valide')}>Valider</button>
            {' '}<button onClick={() => onStatus(l.id, 'rejete')}>Rejeter</button>
          </span>}
        </li>)}
      </ul>
    </div>)}
  </section>;
}

// ---------- Lot 74 : fiches liées à un résultat de diagnostic IA ----------
type Sheet = { id: string; plant_name: string; disease_name: string; symptoms: string | null; treatment: string | null; validated: boolean };

const STOP = new Set(['dans', 'avec', 'pour', 'plus', 'sans', 'sur', 'des', 'les', 'une', 'aux', 'par', 'est', 'cette', 'carence', 'probable', 'possible', 'suspect', 'infection', 'maladie', 'attaque', 'feuille', 'feuilles', 'plante', 'plantes', 'animal', 'signes', 'symptomes']);

export function normalizeWords(s: string): string[] {
  return (s || '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/[^a-z0-9]+/g, ' ')
    .split(' ').filter(w => w.length >= 4 && !STOP.has(w));
}

// Score = nombre de mots du diagnostic retrouvés dans le nom de la maladie (x2) ou de la culture (x1). Pur et testable.
export function rankSheets(label: string, rows: Sheet[], max = 3): Sheet[] {
  const words = normalizeWords(label);
  if (!words.length) return [];
  return rows
    .map(r => {
      const dn = normalizeWords(r.disease_name).join(' ');
      const pn = normalizeWords(r.plant_name).join(' ');
      let score = 0;
      for (const w of words) { if (dn.includes(w)) score += 2; else if (pn.includes(w)) score += 1; }
      return { r, score, diseaseHit: words.some(w => dn.includes(w)) };
    })
    .filter(x => x.diseaseHit && x.score >= 2)
    .sort((a, b) => b.score - a.score)
    .slice(0, max)
    .map(x => x.r);
}

// Affiche, sous un résultat du diagnostic IA, les fiches de la bibliothèque qui correspondent (texte brut, lecture seule).
export function RelatedSheets({ db, sector, label }: { db: DB; sector: Sector; label: string }) {
  const [rows, setRows] = useState<Sheet[] | null>(null);
  const [openId, setOpenId] = useState<string | null>(null);
  useEffect(() => {
    let alive = true;
    (async () => {
      const { data, error } = await db.from('plant_diseases')
        .select('id,plant_name,disease_name,symptoms,treatment,validated').eq('sector', sector).limit(400);
      if (alive) setRows(error ? [] : (data || []) as Sheet[]);
    })();
    return () => { alive = false; };
  }, [db, sector]);
  const found = useMemo(() => (rows ? rankSheets(label, rows) : []), [rows, label]);
  if (!rows || !found.length) return null;
  return <section className="dz-sec" style={{ marginTop: 12 }}>
    <h3>Fiches de la bibliothèque qui correspondent</h3>
    <p className="dz-muted">Rapprochement automatique par le nom : vérifiez que la fiche correspond bien à ce que vous voyez.</p>
    {found.map(f => <div key={f.id} style={{ marginBottom: 6 }}>
      <button type="button" className="secondary" style={{ width: '100%', textAlign: 'left' }} onClick={() => setOpenId(openId === f.id ? null : f.id)}>
        {f.disease_name} — {f.plant_name} <span className={f.validated ? 'dz-badge ok' : 'dz-badge wait'}>{f.validated ? 'Validée' : 'Non validée'}</span>
      </button>
      {openId === f.id && <div className="dz-body">
        <Section title="Comment la reconnaître" text={f.symptoms} />
        <Section title="Comment la limiter" text={f.treatment} />
      </div>}
    </div>)}
  </section>;
}
