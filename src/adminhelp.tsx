// Administration → « Assistant d'aide » : l'administrateur voit les questions restées sans réponse, les transforme en réponses,
// et modifie la base de réponses de l'assistant (table help_entries). Écriture réservée aux administrateurs (règles côté base).
// Tous les textes sont affichés en texte brut.
import React, { useEffect, useState } from 'react';

type DB = any;
const CATS = ['plateforme', 'securite', 'compte', 'ferme', 'marche', 'paiement', 'boutique', 'ouvrier', 'outils', 'communaute', 'financement', 'contact', 'general'];
const AUDS: [string, string][] = [['producteur', 'Producteur'], ['acheteur', 'Acheteur'], ['ouvrier', 'Ouvrier'], ['visiteur', 'Visiteur'], ['admin', 'Admin']];
const blank = { id: '', category: 'general', question: '', answer: '', keywords: '', audience: [] as string[], sort_order: 100, active: true };

export function AdminHelp({ db }: { db: DB }) {
  const [open, setOpen] = useState(false);
  const [qs, setQs] = useState<any[]>([]);
  const [rows, setRows] = useState<any[]>([]);
  const [form, setForm] = useState<any | null>(null);
  const [from, setFrom] = useState<string>('');
  const [msg, setMsg] = useState('');
  const [busy, setBusy] = useState(false);

  async function load() {
    const [a, b] = await Promise.all([
      db.from('help_questions').select('id,role,question,status,created_at').order('created_at', { ascending: false }).limit(100),
      db.from('help_entries').select('*').order('sort_order').limit(300),
    ]);
    setQs(a.data || []); setRows(b.data || []);
  }
  useEffect(() => { if (open) load(); }, [open]);

  async function save(e: React.FormEvent) {
    e.preventDefault(); if (!form || busy) return;
    const q = form.question.trim(), a = form.answer.trim();
    if (q.length < 5 || q.length > 200) { setMsg('La question doit avoir entre 5 et 200 caractères.'); return; }
    if (a.length < 10 || a.length > 2000) { setMsg('La réponse doit avoir entre 10 et 2000 caractères.'); return; }
    setBusy(true); setMsg('');
    const payload = { category: form.category, question: q, answer: a, keywords: form.keywords.trim().slice(0, 600), audience: form.audience.length ? form.audience : null, sort_order: Number(form.sort_order) || 100, active: !!form.active, updated_at: new Date().toISOString() };
    const r = form.id ? await db.from('help_entries').update(payload).eq('id', form.id) : await db.from('help_entries').insert(payload);
    if (r.error) { setBusy(false); setMsg(String(r.error.message || 'Erreur').slice(0, 200)); return; }
    if (from) await db.from('help_questions').update({ status: 'traitee' }).eq('id', from);
    setBusy(false); setForm(null); setFrom(''); setMsg('Enregistré. L\'assistant utilise cette réponse immédiatement.'); load();
  }
  async function del(id: string) {
    if (!window.confirm('Supprimer cette réponse de l\'assistant ?')) return;
    const { error } = await db.from('help_entries').delete().eq('id', id);
    setMsg(error ? String(error.message).slice(0, 200) : 'Supprimée.'); load();
  }
  async function done(id: string) { await db.from('help_questions').update({ status: 'traitee' }).eq('id', id); load(); }
  async function purge(id: string) { await db.from('help_questions').delete().eq('id', id); load(); }

  const pending = qs.filter(x => x.status === 'nouvelle');
  return <div className="card" style={{ marginTop: 14 }}>
    <div className="sectionhead"><h2>Assistant d'aide (réponses automatiques)</h2>
      <button className="secondary" onClick={() => setOpen(o => !o)}>{open ? 'Fermer' : `Ouvrir${open ? '' : ' (' + (pending.length || '…') + ')'}`}</button></div>
    {open && <>
      {msg && <div className="notice">{msg}</div>}
      <p className="muted">Les questions posées à l'assistant et restées sans réponse apparaissent ici. Transformez-les en réponse : l'assistant les utilisera tout de suite, sans attendre votre avis la fois suivante. Séparez les mots-clés par des espaces, sans accents (ex : « vendre vente publier offre »).</p>
      <h3>Questions sans réponse ({pending.length})</h3>
      {!pending.length && <p className="muted">Aucune question en attente.</p>}
      {pending.map(x => <div key={x.id} className="notice" style={{ marginBottom: 6 }}>
        <div style={{ overflowWrap: 'anywhere' }}><b>{x.question}</b></div>
        <small className="muted">{new Date(x.created_at).toLocaleString('fr-FR')} · {x.role || 'visiteur'}</small>
        <div className="row" style={{ gap: 8, marginTop: 6, justifyContent: 'flex-start' }}>
          <button className="primary" onClick={() => { setFrom(x.id); setForm({ ...blank, question: x.question.replace(/^\[réponse non utile\]\s*/, '').slice(0, 200) }); }}>Écrire la réponse</button>
          <button className="secondary" onClick={() => done(x.id)}>Marquer traitée</button>
          <button className="secondary" onClick={() => purge(x.id)}>Supprimer</button>
        </div>
      </div>)}
      <div className="sectionhead"><h3>Réponses de l'assistant ({rows.length})</h3><button className="primary" onClick={() => { setFrom(''); setForm({ ...blank }); }}>＋ Nouvelle réponse</button></div>
      {form && <form className="modalcard" onSubmit={save} style={{ position: 'static', maxWidth: 'none', marginBottom: 10 }}>
        <label>Question (comme l'écrirait l'utilisateur)<input required maxLength={200} value={form.question} onChange={e => setForm({ ...form, question: e.target.value })} /></label>
        <label>Réponse<textarea required rows={6} maxLength={2000} value={form.answer} onChange={e => setForm({ ...form, answer: e.target.value })} /></label>
        <label>Mots-clés (sans accents, séparés par des espaces)<input maxLength={600} value={form.keywords} onChange={e => setForm({ ...form, keywords: e.target.value })} /></label>
        <label>Catégorie<select value={form.category} onChange={e => setForm({ ...form, category: e.target.value })}>{CATS.map(c => <option key={c}>{c}</option>)}</select></label>
        <div><small className="muted">Profils visés (aucun coché = tout le monde)</small><div className="row" style={{ gap: 10, flexWrap: 'wrap', justifyContent: 'flex-start' }}>
          {AUDS.map(a => <label key={a[0]} style={{ display: 'flex', gap: 4, alignItems: 'center' }}><input type="checkbox" checked={form.audience.includes(a[0])} onChange={e => setForm({ ...form, audience: e.target.checked ? [...form.audience, a[0]] : form.audience.filter((z: string) => z !== a[0]) })} />{a[1]}</label>)}
        </div></div>
        <label>Ordre d'affichage<input type="number" min={1} max={999} value={form.sort_order} onChange={e => setForm({ ...form, sort_order: e.target.value })} /></label>
        <label style={{ display: 'flex', gap: 6, alignItems: 'center' }}><input type="checkbox" checked={form.active} onChange={e => setForm({ ...form, active: e.target.checked })} />Réponse active</label>
        <div className="row" style={{ gap: 8, justifyContent: 'flex-start' }}><button className="primary" disabled={busy}>{busy ? 'Envoi…' : 'Enregistrer'}</button><button type="button" className="secondary" onClick={() => { setForm(null); setFrom(''); }}>Annuler</button></div>
      </form>}
      {rows.map(r => <div key={r.id} className="notice" style={{ marginBottom: 6, opacity: r.active ? 1 : .55 }}>
        <div style={{ overflowWrap: 'anywhere' }}><b>{r.question}</b> <small className="muted">· {r.category}{r.active ? '' : ' · désactivée'}</small></div>
        <div className="row" style={{ gap: 8, marginTop: 6, justifyContent: 'flex-start' }}>
          <button className="secondary" onClick={() => { setFrom(''); setForm({ ...blank, ...r, audience: r.audience || [] }); }}>Modifier</button>
          <button className="secondary" onClick={() => del(r.id)}>Supprimer</button>
        </div>
      </div>)}
    </>}
  </div>;
}
