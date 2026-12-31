// Administration → « Règles de commission » (super administrateur) : taux variables par type de vente, catégorie, tranche de prix,
// saison (mois), période, ou partenaire négocié, et SIMULATEUR qui interroge la même fonction que le serveur (compute_commission_rate).
// Les droits sont contrôlés par la base (écriture : super administrateur seulement). Textes affichés en texte brut.
import React, { useEffect, useState } from 'react';
import { SHOP_CATEGORIES } from './boutique';

type DB = any;
const SCOPES: [string, string][] = [['tous', 'Toutes les ventes'], ['vente_producteur', 'Ventes entre producteurs'], ['boutique', 'Boutique (partenaires)'], ['groupee', 'Ventes groupées']];
const MONTHS = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
const scopeLabel = (k: string) => SCOPES.find(s => s[0] === k)?.[1] || k;
const blank = { label: '', scope: 'boutique', category: '', partner_id: '', price_min: '', price_max: '', month_from: '', month_to: '', valid_from: '', valid_to: '', rate_percent: '', priority: '0', note: '' };
const num = (v: string) => (v.trim() === '' ? null : Number(v));

function describe(r: any, partners: Record<string, string>): string {
  const p: string[] = [scopeLabel(r.scope)];
  if (r.category) p.push('catégorie ' + r.category);
  if (r.partner_id) p.push('partenaire négocié : ' + (partners[r.partner_id] || 'inconnu'));
  if (r.price_min != null || r.price_max != null) p.push(`montant ${r.price_min ?? 0} à ${r.price_max ?? '∞'} FCFA`);
  if (r.month_from != null) p.push(`mois ${MONTHS[r.month_from - 1]} → ${MONTHS[r.month_to - 1]}`);
  if (r.valid_from || r.valid_to) p.push(`du ${r.valid_from || '…'} au ${r.valid_to || '…'}`);
  return p.join(' · ');
}

export function AdminCommission({ db }: { db: DB }) {
  const [open, setOpen] = useState(false);
  const [rules, setRules] = useState<any[]>([]);
  const [base, setBase] = useState<number | null>(null);
  const [partners, setPartners] = useState<Record<string, string>>({});
  const [form, setForm] = useState<any | null>(null);
  const [msg, setMsg] = useState('');
  const [busy, setBusy] = useState(false);
  const [sim, setSim] = useState({ scope: 'boutique', category: '', partner: '', amount: '30000', date: new Date().toISOString().slice(0, 10) });
  const [simOut, setSimOut] = useState('');

  async function load() {
    const [a, b, c] = await Promise.all([
      db.from('commission_rules').select('*').order('created_at', { ascending: false }).limit(200),
      db.from('commission_config').select('rate_percent').eq('id', 1).maybeSingle(),
      db.from('shop_partners').select('user_id,company_name').limit(300),
    ]);
    setRules(a.data || []); setBase(b.data ? Number(b.data.rate_percent) : null);
    const m: Record<string, string> = {}; for (const p of (c.data || []) as any[]) m[p.user_id] = p.company_name; setPartners(m);
  }
  useEffect(() => { if (open) load(); }, [open]);

  async function save(e: React.FormEvent) {
    e.preventDefault(); if (!form || busy) return;
    const rate = Number(form.rate_percent);
    if (form.label.trim().length < 3) { setMsg('Donnez un nom à la règle (3 caractères au moins).'); return; }
    if (!(rate >= 0 && rate <= 50) || form.rate_percent.trim() === '') { setMsg('Le taux doit être compris entre 0 et 50 %.'); return; }
    const pmin = num(form.price_min), pmax = num(form.price_max);
    if ((pmin != null && !(pmin >= 0)) || (pmax != null && !(pmax >= 0)) || (pmin != null && pmax != null && pmin > pmax)) { setMsg('Tranche de prix incohérente.'); return; }
    if ((form.month_from === '') !== (form.month_to === '')) { setMsg('Indiquez le mois de début ET le mois de fin, ou aucun des deux.'); return; }
    if (form.valid_from && form.valid_to && form.valid_from > form.valid_to) { setMsg('La date de début doit précéder la date de fin.'); return; }
    setBusy(true); setMsg('');
    const row = {
      label: form.label.trim().slice(0, 120), scope: form.scope, category: form.category || null, partner_id: form.partner_id || null,
      price_min: pmin, price_max: pmax, month_from: form.month_from === '' ? null : Number(form.month_from), month_to: form.month_to === '' ? null : Number(form.month_to),
      valid_from: form.valid_from || null, valid_to: form.valid_to || null, rate_percent: rate, priority: Math.trunc(Number(form.priority) || 0), note: form.note.trim().slice(0, 500) || null, active: true,
    };
    const { error } = await db.from('commission_rules').insert(row);
    setBusy(false);
    if (error) { setMsg(String(error.message || 'Erreur').slice(0, 200)); return; }
    setForm(null); setMsg('Règle enregistrée. Elle s\'applique aux prochaines commandes.'); load();
  }
  async function toggle(r: any) { const { error } = await db.from('commission_rules').update({ active: !r.active }).eq('id', r.id); setMsg(error ? String(error.message).slice(0, 200) : ''); load(); }
  async function del(r: any) {
    if (!window.confirm('Supprimer cette règle ? Les ventes déjà faites gardent leur taux.')) return;
    const { error } = await db.from('commission_rules').delete().eq('id', r.id); setMsg(error ? String(error.message).slice(0, 200) : 'Règle supprimée.'); load();
  }
  async function simulate() {
    setSimOut('');
    const amount = Number(sim.amount);
    if (!(amount >= 0)) { setSimOut('Montant invalide.'); return; }
    const { data, error } = await db.rpc('admin_compute_commission_rate', { p_scope: sim.scope, p_category: sim.category || null, p_partner: sim.partner || null, p_amount: amount, p_date: sim.date || new Date().toISOString().slice(0, 10) });
    if (error) { setSimOut(String(error.message).slice(0, 200)); return; }
    const row = Array.isArray(data) ? data[0] : data;
    if (!row) { setSimOut('Aucun résultat.'); return; }
    const rule = rules.find(r => r.id === row.rule_id);
    const pct = Number(row.rate);
    setSimOut(`Taux appliqué : ${pct} % → commission de ${Math.round(amount * pct / 100).toLocaleString('fr-FR')} FCFA sur ${amount.toLocaleString('fr-FR')} FCFA. ` + (rule ? `Règle retenue : « ${rule.label} ».` : 'Aucune règle ne correspond : taux de base.'));
  }

  return <div className="card" style={{ marginTop: 14 }}>
    <div className="sectionhead"><h2>Règles de commission</h2><button className="secondary" onClick={() => setOpen(o => !o)}>{open ? 'Fermer' : 'Ouvrir'}</button></div>
    {open && <>
      {msg && <div className="notice">{msg}</div>}
      <p className="muted">Taux de base : <b>{base == null ? '…' : base + ' %'}</b> (appliqué quand aucune règle ne correspond). Priorité : partenaire négocié, puis priorité la plus haute, puis la règle la plus précise, puis la plus récente. Taux limité à 50 %. Une règle ne change jamais les ventes déjà conclues.</p>
      <div className="sectionhead"><h3>Règles ({rules.length})</h3><button className="primary" onClick={() => setForm({ ...blank })}>＋ Nouvelle règle</button></div>
      {form && <form className="modalcard" onSubmit={save} style={{ position: 'static', maxWidth: 'none', marginBottom: 10 }}>
        <label>Nom de la règle<input required minLength={3} maxLength={120} value={form.label} onChange={e => setForm({ ...form, label: e.target.value })} placeholder="Ex : Saison des pluies, engrais" /></label>
        <label>Type de vente<select value={form.scope} onChange={e => setForm({ ...form, scope: e.target.value })}>{SCOPES.map(s => <option key={s[0]} value={s[0]}>{s[1]}</option>)}</select></label>
        <label>Catégorie (facultatif)<select value={form.category} onChange={e => setForm({ ...form, category: e.target.value })}><option value="">Toutes</option>{SHOP_CATEGORIES.map(c => <option key={c[0]} value={c[0]}>{c[1]}</option>)}</select></label>
        <label>Partenaire négocié (facultatif)<select value={form.partner_id} onChange={e => setForm({ ...form, partner_id: e.target.value })}><option value="">Aucun</option>{Object.entries(partners).map(([id, n]) => <option key={id} value={id}>{n}</option>)}</select></label>
        <div className="gpsrow"><label>Montant minimum (FCFA)<input type="number" min={0} value={form.price_min} onChange={e => setForm({ ...form, price_min: e.target.value })} /></label><label>Montant maximum (FCFA)<input type="number" min={0} value={form.price_max} onChange={e => setForm({ ...form, price_max: e.target.value })} /></label></div>
        <div className="gpsrow"><label>Saison : du mois<select value={form.month_from} onChange={e => setForm({ ...form, month_from: e.target.value })}><option value="">—</option>{MONTHS.map((m, i) => <option key={m} value={i + 1}>{m}</option>)}</select></label><label>au mois<select value={form.month_to} onChange={e => setForm({ ...form, month_to: e.target.value })}><option value="">—</option>{MONTHS.map((m, i) => <option key={m} value={i + 1}>{m}</option>)}</select></label></div>
        <div className="gpsrow"><label>Valable du<input type="date" value={form.valid_from} onChange={e => setForm({ ...form, valid_from: e.target.value })} /></label><label>au<input type="date" value={form.valid_to} onChange={e => setForm({ ...form, valid_to: e.target.value })} /></label></div>
        <div className="gpsrow"><label>Taux (%) — de 0 à 50<input required type="number" min={0} max={50} step="0.1" value={form.rate_percent} onChange={e => setForm({ ...form, rate_percent: e.target.value })} /></label><label>Priorité (0 par défaut)<input type="number" step={1} value={form.priority} onChange={e => setForm({ ...form, priority: e.target.value })} /></label></div>
        <label>Note (facultatif)<input maxLength={500} value={form.note} onChange={e => setForm({ ...form, note: e.target.value })} /></label>
        <div className="row" style={{ gap: 8, justifyContent: 'flex-start' }}><button className="primary" disabled={busy}>{busy ? 'Envoi…' : 'Enregistrer'}</button><button type="button" className="secondary" onClick={() => setForm(null)}>Annuler</button></div>
      </form>}
      {!rules.length && <p className="muted">Aucune règle : le taux de base s'applique partout.</p>}
      {rules.map(r => <div key={r.id} className="notice" style={{ marginBottom: 6, opacity: r.active ? 1 : .55 }}>
        <div style={{ overflowWrap: 'anywhere' }}><b>{r.label}</b> — <b>{Number(r.rate_percent)} %</b>{r.priority ? ` · priorité ${r.priority}` : ''}{r.active ? '' : ' · désactivée'}</div>
        <small className="muted">{describe(r, partners)}</small>
        {r.note && <div><small>{r.note}</small></div>}
        <div className="row" style={{ gap: 8, marginTop: 6, justifyContent: 'flex-start' }}>
          <button className="secondary" onClick={() => toggle(r)}>{r.active ? 'Désactiver' : 'Réactiver'}</button>
          <button className="secondary" onClick={() => del(r)}>Supprimer</button>
        </div>
      </div>)}
      <h3>Simulateur</h3>
      <p className="muted">Teste le taux que le serveur appliquerait. Rien n'est enregistré.</p>
      <div className="modalcard" style={{ position: 'static', maxWidth: 'none' }}>
        <label>Type de vente<select value={sim.scope} onChange={e => setSim({ ...sim, scope: e.target.value })}>{SCOPES.filter(s => s[0] !== 'tous').map(s => <option key={s[0]} value={s[0]}>{s[1]}</option>)}</select></label>
        <label>Catégorie<select value={sim.category} onChange={e => setSim({ ...sim, category: e.target.value })}><option value="">Aucune</option>{SHOP_CATEGORIES.map(c => <option key={c[0]} value={c[0]}>{c[1]}</option>)}</select></label>
        <label>Partenaire<select value={sim.partner} onChange={e => setSim({ ...sim, partner: e.target.value })}><option value="">Aucun</option>{Object.entries(partners).map(([id, n]) => <option key={id} value={id}>{n}</option>)}</select></label>
        <div className="gpsrow"><label>Montant (FCFA)<input type="number" min={0} value={sim.amount} onChange={e => setSim({ ...sim, amount: e.target.value })} /></label><label>Date<input type="date" value={sim.date} onChange={e => setSim({ ...sim, date: e.target.value })} /></label></div>
        <button className="primary" onClick={simulate}>Calculer</button>
        {simOut && <div className="notice" style={{ marginTop: 8 }}>{simOut}</div>}
      </div>
    </>}
  </div>;
}
