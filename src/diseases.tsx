import React, { useEffect, useMemo, useState } from 'react';

type DB = any;
type Sector = 'agriculture' | 'elevage';
type Disease = {
  id: string; plant_name: string; disease_name: string; symptoms: string | null; treatment: string | null;
  products: string | null; precautions: string | null; region: string | null; source: string | null; validated: boolean;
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

  useEffect(() => {
    let alive = true;
    (async () => {
      setLoading(true);
      const { data, error: e } = await db.from('plant_diseases')
        .select('id,plant_name,disease_name,symptoms,treatment,products,precautions,region,source,validated')
        .order('plant_name').order('disease_name');
      if (!alive) return;
      if (e) setError('Impossible de charger les fiches pour le moment.');
      else setRows((data || []) as Disease[]);
      setLoading(false);
    })();
    return () => { alive = false; };
  }, [db]);

  const plants = useMemo(() => ['Toutes', ...Array.from(new Set(rows.map(r => r.plant_name)))], [rows]);
  const shown = useMemo(() => {
    const needle = q.trim().toLowerCase();
    return rows.filter(r => (plant === 'Toutes' || r.plant_name === plant) &&
      (!needle || [r.disease_name, r.plant_name, r.symptoms || ''].join(' ').toLowerCase().includes(needle)));
  }, [rows, plant, q]);

  if (sector !== 'agriculture') {
    return <>
      <div className="pageintro"><div><span className="eyebrow">BIBLIOTHÈQUE</span><h1>Fiches maladies</h1><p>Les fiches de maladies animales seront ajoutées dans une prochaine étape. Passez en mode Agriculture pour consulter les fiches des cultures.</p></div></div>
    </>;
  }

  return <>
    <div className="pageintro"><div><span className="eyebrow">BIBLIOTHÈQUE</span><h1>Fiches maladies</h1><p>Reconnaître une maladie de vos cultures et savoir comment la limiter. Ces fiches sont informatives : elles ne remplacent pas l’avis d’un technicien agréé.</p></div></div>
    <div className="notice dz-notice">ℹ️ Les fiches marquées <b>« Non validée »</b> sont des synthèses en attente de validation par le comité technique. Aucun produit ni aucune dose n’est imposé : suivez toujours l’étiquette du fabricant et la réglementation de votre pays.</div>
    <div className="dz-filters">
      <input className="dz-search" type="search" value={q} maxLength={80} onChange={e => setQ(e.target.value)} placeholder="Rechercher (ex. taches, flétrissement, fruit)" aria-label="Rechercher une maladie" />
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
            <Section title="Produits et doses" text={d.products} />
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
