// Pages juridiques (lot 81) : mentions légales, CGU, confidentialité, CGV boutique, conditions partenaires, politique de commission, avertissements.
// Source unique : src/legal/legaldocs.json (la même source produit le Word et le PDF pour le juriste : scripts/build_legal_docs.py).
// Tout est affiché en texte brut (aucun HTML injecté). Les textes sont des PROJETS tant que le juriste ne les a pas validés : le bandeau le dit.
import React, { useState } from 'react';
import legal from './legal/legaldocs.json';

export const TERMS_VERSION: string = legal.version;
type Sec = { h: string; p: string[] };
type LDoc = { id: string; title: string; sections: Sec[] };
const DOCS = legal.docs as LDoc[];

function Body({ lines }: { lines: string[] }) {
  const items = lines.filter(l => l.startsWith('- '));
  return <>
    {lines.map((l, i) => l.startsWith('- ')
      ? null
      : <p key={i} style={{ lineHeight: 1.55 }}>{l}</p>)}
    {items.length > 0 && <ul style={{ lineHeight: 1.55, paddingLeft: 20 }}>{items.map((l, i) => <li key={i}>{l.slice(2)}</li>)}</ul>}
  </>;
}

export function LegalDocView({ id }: { id: string }) {
  const d = DOCS.find(x => x.id === id);
  if (!d) return null;
  return <div>
    {d.sections.map((s, i) => <section key={i} style={{ marginBottom: 14 }}>
      <h3 style={{ fontSize: 15, margin: '14px 0 6px' }}>{s.h}</h3>
      <Body lines={s.p} />
    </section>)}
  </div>;
}

// Écran « Conditions et mentions » (accessible à tous les rôles connectés).
export function LegalCenter({ initial }: { initial?: string }) {
  const [open, setOpen] = useState<string>(initial || '');
  return <>
    <div className="pageintro"><div>
      <span className="eyebrow">TRANSPARENCE</span>
      <h1>Conditions et mentions</h1>
      <p>Les règles qui s'appliquent à l'utilisation de DulyAgrivia, à la boutique, aux partenaires vendeurs et aux commissions.</p>
    </div></div>
    <div className="notice">Version : <b>{legal.version}</b>. {legal.status}</div>
    <div className="adminlist">
      {DOCS.map(d => <div key={d.id} style={{ display: 'block' }}>
        <button className="linkbtn" style={{ width: '100%', justifyContent: 'space-between', padding: '4px 0', fontSize: 15 }}
          onClick={() => setOpen(open === d.id ? '' : d.id)} aria-expanded={open === d.id}>
          <b style={{ fontSize: 14 }}>{d.title}</b><span>{open === d.id ? '−' : '+'}</span>
        </button>
        {open === d.id && <LegalDocView id={d.id} />}
      </div>)}
    </div>
  </>;
}

// Bloc « J'accepte les conditions » réutilisable (partenaires). Renvoie l'état via onChange.
export function AcceptTerms({ docId, label, checked, onChange }: { docId: string; label: string; checked: boolean; onChange: (v: boolean) => void }) {
  const [show, setShow] = useState(false);
  return <div className="notice" style={{ background: '#fff', borderColor: '#dfe8e2', color: 'inherit' }}>
    <label style={{ display: 'flex', gap: 8, alignItems: 'flex-start', fontSize: 12, fontWeight: 600 }}>
      <input type="checkbox" checked={checked} onChange={e => onChange(e.target.checked)} style={{ width: 18, marginTop: 2 }} />
      <span>{label} <button type="button" className="linkbtn" onClick={() => setShow(!show)} style={{ display: 'inline', padding: 0 }}>{show ? 'Masquer le texte' : 'Lire le texte'}</button></span>
    </label>
    {show && <div style={{ maxHeight: 260, overflow: 'auto', marginTop: 8, fontSize: 12 }}><LegalDocView id={docId} /></div>}
    <small className="muted">Version {legal.version} (projet en cours de validation juridique).</small>
  </div>;
}
