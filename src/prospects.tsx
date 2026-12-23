// Carnet des acheteurs à démarcher (super administrateur). La plateforme n'envoie rien : elle prépare
// le message, le promoteur l'envoie lui-même (WhatsApp ou e-mail).
import React, { useEffect, useState } from 'react';
import { addDays } from './tenderfit';

type Prospect = {
  id: string; company: string; sector: string | null; products: string | null; city: string | null;
  contact_name: string | null; phone: string | null; email: string | null; website: string | null;
  status: string; last_contact_date: string | null; next_follow_up: string | null;
  notes: string | null; source: string | null; verified: boolean;
};
type Offer = { name: string; kg: number };

const STATUS: Record<string, string> = { a_contacter: 'À contacter', contacte: 'Contacté', interesse: 'Intéressé', client: 'Client', sans_suite: 'Sans suite' };
const EMPTY = { company: '', sector: '', products: '', city: '', contact_name: '', phone: '', email: '', website: '', status: 'a_contacter', next_follow_up: '', notes: '', source: '', verified: false };
const SITE = 'https://agrivia.corsonservices.com';

const today = () => { const d = new Date(); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`; };
const fr = (d: string | null) => d ? new Date(d + 'T12:00:00').toLocaleDateString('fr-FR') : '';
const plain = (t: string) => t.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').trim();
const stem = (t: string) => plain(t).replace(/[sx]$/, '');

// Produits en vente sur la plateforme qui correspondent à ce que l'entreprise utilise.
export function matchingOffers(products: string | null, offers: Offer[]): Offer[] {
  const terms = (products || '').split(/[,;/]+/).map(stem).filter(t => t.length >= 2);
  if (!terms.length) return [];
  const found = new Map<string, Offer>();
  for (const o of offers) {
    const words = plain(o.name).split(/[^a-z0-9]+/).map(w => w.replace(/[sx]$/, ''));
    const full = stem(o.name);
    if (!terms.some(t => words.includes(t) || full === t)) continue;
    const k = plain(o.name), prev = found.get(k);
    found.set(k, { name: prev?.name || o.name, kg: (prev?.kg || 0) + o.kg });
  }
  return [...found.values()];
}

export function prospectMessage(p: { contact_name: string | null; products: string | null }, offers: Offer[]) {
  const hello = p.contact_name ? `Bonjour ${p.contact_name},` : 'Bonjour,';
  const offer = offers.length
    ? `Des producteurs proposent en ce moment sur notre plateforme : ${offers.map(o => `${o.name} (${Math.round(o.kg).toLocaleString('fr-FR')} kg)`).join(', ')}.`
    : p.products ? `Nous cherchons des débouchés pour des producteurs camerounais. Achetez-vous : ${p.products} ?` : 'Nous cherchons des débouchés pour des producteurs camerounais.';
  return `${hello}\nDulyAgrivia met en relation les entreprises et les producteurs agricoles au Cameroun. ${offer}\nVous pouvez aussi publier un appel d’offres avec les quantités et les dates dont vous avez besoin : ${SITE}\nPouvons-nous en parler ?\nL’équipe DulyAgrivia`;
}

// Numéro au format international, pour WhatsApp (Cameroun par défaut).
export function whatsappNumber(phone: string | null): string {
  const raw = (phone || '').trim();
  let n = raw.replace(/\D/g, '');
  if (raw.startsWith('+')) return n.length >= 8 ? n : '';
  if (n.startsWith('00')) n = n.slice(2);
  else if (n.length === 9 && /^[26]/.test(n)) n = '237' + n;
  return n.length >= 11 ? n : '';
}

export function Prospects({ db }: { db: any }) {
  const [rows, setRows] = useState<Prospect[] | null>(null);
  const [offers, setOffers] = useState<Offer[]>([]);
  const [failed, setFailed] = useState(false);
  const [filter, setFilter] = useState('');
  const [q, setQ] = useState('');
  const [form, setForm] = useState<any>(null);
  const [preview, setPreview] = useState<string | null>(null);
  const [msg, setMsg] = useState('');
  const [busy, setBusy] = useState(false);

  async function load() {
    setFailed(false);
    const [p, l, c] = await Promise.all([
      db.from('buyer_prospects').select('*').order('company'),
      db.from('market_listings').select('product_name, volume_kg, is_demo, crops(name), livestock_types(name)').eq('active', true).eq('moderation_status', 'publiee'),
      db.from('cooperative_offers').select('target_volume_kg, is_demo, description, crops(name), livestock_types(name)').eq('status', 'validé'),
    ]);
    if (p.error) { setFailed(true); return; }
    setRows(p.data || []);
    const list: Offer[] = [];
    for (const x of (l.data || []) as any[]) {
      const name = x.product_name || x.crops?.name || x.livestock_types?.name;
      if (name && !x.is_demo && !name.startsWith('[TEST]')) list.push({ name, kg: Number(x.volume_kg) || 0 });
    }
    for (const x of (c.data || []) as any[]) {
      const name = x.crops?.name || x.livestock_types?.name;
      if (name && !x.is_demo && !(x.description || '').startsWith('[TEST]')) list.push({ name, kg: Number(x.target_volume_kg) || 0 });
    }
    setOffers(list);
  }
  useEffect(() => { load(); }, []);

  async function write(q_: PromiseLike<{ error: any }>, ok: string) {
    setBusy(true); setMsg('');
    const { error } = await q_;
    setBusy(false);
    if (error) { setMsg(error.code === '23505' ? 'Cette entreprise est déjà dans le carnet.' : 'Enregistrement impossible. Vérifiez la connexion et les cases, puis réessayez.'); return false; }
    setMsg(ok); await load(); return true;
  }

  async function save(e: React.FormEvent) {
    e.preventDefault();
    const v = (s: string) => (s || '').trim() || null;
    let website = v(form.website);
    if (website && !/^https?:\/\//i.test(website)) website = 'https://' + website;
    if ((form.company || '').trim().length < 2) return setMsg('Écrivez le nom de l’entreprise.');
    if (v(form.phone) && !/^[0-9+ ().-]{6,30}$/.test(v(form.phone)!)) return setMsg('Numéro non valide : chiffres, espaces et + seulement.');
    if (v(form.email) && !/^[^@\s?&#]+@[^@\s?&#]+\.[^@\s?&#]+$/.test(v(form.email)!)) return setMsg('Adresse e-mail non valide.');
    if (website && /\s/.test(website)) return setMsg('Adresse du site non valide.');
    const row = {
      company: form.company.trim(), sector: v(form.sector), products: v(form.products), city: v(form.city),
      contact_name: v(form.contact_name), phone: v(form.phone), email: v(form.email), website,
      status: form.status, next_follow_up: form.next_follow_up || null, notes: v(form.notes),
      source: v(form.source), verified: !!form.verified, updated_at: new Date().toISOString(),
    };
    const done = await write(form.id ? db.from('buyer_prospects').update(row).eq('id', form.id) : db.from('buyer_prospects').insert(row), '✓ Fiche enregistrée.');
    if (done) setForm(null);
  }

  const contacted = (p: Prospect) => write(db.from('buyer_prospects').update({
    status: p.status === 'a_contacter' ? 'contacte' : p.status, last_contact_date: today(),
    next_follow_up: addDays(today(), 7), updated_at: new Date().toISOString(),
  }).eq('id', p.id), `✓ Contact noté. À relancer le ${fr(addDays(today(), 7))}.`);

  async function remove(p: Prospect) {
    if (!window.confirm(`Supprimer la fiche « ${p.company} » ?`)) return;
    await write(db.from('buyer_prospects').delete().eq('id', p.id), '✓ Fiche supprimée.');
  }

  async function copy(text: string) {
    try { await navigator.clipboard.writeText(text); setMsg('✓ Message copié.'); }
    catch { setMsg('Copie impossible : sélectionnez le texte avec le doigt.'); }
  }

  const due = (p: Prospect) => !!p.next_follow_up && p.next_follow_up <= today() && p.status !== 'sans_suite';
  const dueCount = (rows || []).filter(due).length;
  const shown = (rows || []).filter(p => (filter === 'due' ? due(p) : !filter || p.status === filter)
    && (!q.trim() || plain([p.company, p.sector, p.products, p.city].join(' ')).includes(plain(q))));
  const field = (k: string, label: string, max: number, extra: any = {}) => <label>{label}
    <input value={form[k] || ''} maxLength={max} onChange={e => setForm({ ...form, [k]: e.target.value })} {...extra} /></label>;

  return <div className="chat prospects">
    <div className="pageintro"><div><span className="eyebrow">SUPER ADMINISTRATEUR</span><h1>Acheteurs à démarcher</h1>
      <p>Votre carnet d’entreprises. DulyAgrivia n’envoie rien à votre place : le message est préparé, vous l’envoyez.</p></div></div>
    {msg && <div className="notice" role="status">{msg}</div>}
    {form ? <form className="chatform" onSubmit={save}>
      <h2>{form.id ? 'Modifier la fiche' : 'Nouvelle entreprise'}</h2>
      {field('company', 'Entreprise *', 120)}
      {field('sector', 'Activité', 80)}
      {field('products', 'Produits achetés (séparés par des virgules)', 300)}
      {field('city', 'Ville', 60)}
      {field('contact_name', 'Personne à contacter', 80)}
      {field('phone', 'Téléphone', 30, { type: 'tel' })}
      {field('email', 'E-mail', 120, { type: 'email' })}
      {field('website', 'Site internet', 190)}
      <label>Statut<select value={form.status} onChange={e => setForm({ ...form, status: e.target.value })}>{Object.entries(STATUS).map(([k, l]) => <option key={k} value={k}>{l}</option>)}</select></label>
      {field('next_follow_up', 'Relancer le', 10, { type: 'date' })}
      <label>Notes<textarea value={form.notes || ''} maxLength={2000} onChange={e => setForm({ ...form, notes: e.target.value })} /></label>
      {field('source', 'Où avez-vous trouvé l’information', 300)}
      <label className="checkline"><input type="checkbox" checked={!!form.verified} onChange={e => setForm({ ...form, verified: e.target.checked })} /> Informations vérifiées par moi</label>
      <button className="primary" disabled={busy}>{busy ? 'Enregistrement…' : 'Enregistrer'}</button>
      <button type="button" className="secondary" onClick={() => { setForm(null); setMsg(''); }}>Annuler</button>
    </form> : <>
      <button className="primary" onClick={() => { setForm({ ...EMPTY }); setMsg(''); window.scrollTo(0, 0); }}>+ Ajouter une entreprise</button>
      {failed && <div className="notice">Carnet non chargé. Rien n’est effacé. <button className="secondary" onClick={load}>Réessayer</button></div>}
      {rows === null && !failed && <p className="muted">Chargement…</p>}
      {rows !== null && <>
        {dueCount > 0 && <button className="chatbanner" onClick={() => setFilter('due')}>🔔 {dueCount} entreprise{dueCount > 1 ? 's' : ''} à relancer</button>}
        <label className="chatfile">Chercher<input type="search" value={q} maxLength={60} placeholder="Nom, produit, ville" onChange={e => setQ(e.target.value)} /></label>
        <label className="chatfile">Afficher<select value={filter} onChange={e => setFilter(e.target.value)}>
          <option value="">Toutes ({rows.length})</option><option value="due">À relancer ({dueCount})</option>
          {Object.entries(STATUS).map(([k, l]) => <option key={k} value={k}>{l} ({rows.filter(r => r.status === k).length})</option>)}
        </select></label>
        {shown.length === 0 && <p className="muted">{rows.length === 0 ? 'Aucune entreprise pour l’instant.' : 'Aucune entreprise ne correspond.'}</p>}
        {shown.map(p => {
          const found = matchingOffers(p.products, offers), text = prospectMessage(p, found), wa = whatsappNumber(p.phone);
          return <article key={p.id} className="threadrow prospect">
            <div className="threadtop"><b>{p.company}</b><small>{STATUS[p.status] || p.status}{due(p) ? ' • à relancer' : ''}</small></div>
            <span className="threadlast">{[p.sector, p.city].filter(Boolean).join(' • ')}</span>
            {p.products && <span>Achète : {p.products}</span>}
            {found.length > 0 && <span className="prospectmatch">En vente chez vous : {found.map(o => `${o.name} ${Math.round(o.kg).toLocaleString('fr-FR')} kg`).join(', ')}</span>}
            {(p.contact_name || p.phone || p.email) && <span>{[p.contact_name, p.phone, p.email].filter(Boolean).join(' • ')}</span>}
            {p.website && /^https?:\/\//i.test(p.website) && <a href={p.website} target="_blank" rel="noopener noreferrer">Voir le site</a>}
            {p.notes && <span className="threadlast">{p.notes}</span>}
            {p.source && (/^https?:\/\//i.test(p.source) ? <a href={p.source} target="_blank" rel="noopener noreferrer">Voir la source</a> : <span className="threadlast">Source : {p.source}</span>)}
            <span className="threadtags">{!p.verified && <span className="badge chatwarn">à vérifier</span>}{p.last_contact_date && <span className="badge">contacté le {fr(p.last_contact_date)}</span>}{p.next_follow_up && <span className="badge">relance {fr(p.next_follow_up)}</span>}</span>
            <div className="prospectact">
              {wa && <a className="secondary" href={`https://wa.me/${wa}?text=${encodeURIComponent(text)}`} target="_blank" rel="noopener noreferrer">WhatsApp</a>}
              {p.phone && <a className="secondary" href={`tel:${p.phone.replace(/[^0-9+]/g, '')}`}>Appeler</a>}
              {p.email && <a className="secondary" href={`mailto:${encodeURIComponent(p.email).replace('%40', '@')}?subject=${encodeURIComponent('Vos achats de produits agricoles')}&body=${encodeURIComponent(text)}`}>E-mail</a>}
              <button className="secondary" onClick={() => setPreview(preview === p.id ? null : p.id)}>Message préparé</button>
              <button className="secondary" disabled={busy} onClick={() => contacted(p)}>J’ai contacté</button>
              <button className="secondary" onClick={() => { setForm({ ...EMPTY, ...p }); setMsg(''); window.scrollTo(0, 0); }}>Modifier</button>
              <button className="secondary" disabled={busy} onClick={() => remove(p)}>Supprimer</button>
            </div>
            {preview === p.id && <div className="prospectmsg"><p>{text}</p><button className="secondary" onClick={() => copy(text)}>Copier le message</button></div>}
          </article>;
        })}
      </>}
    </>}
  </div>;
}
