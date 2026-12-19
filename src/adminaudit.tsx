import React, { useEffect, useMemo, useState } from 'react';

// Lot 50 : journal d'audit unifié (lecture seule, super administrateur). Textes affichés en texte brut.
type DB = any;
const LABELS: Record<string, string> = {
  payment_intents_insert: 'Paiement créé', payment_intents_update: 'Paiement modifié',
  profiles_update: 'Profil modifié (rôle / abonnement)', farms_delete: 'Exploitation supprimée', fields_delete: 'Champ supprimé',
  herds_delete: 'Troupeau supprimé', worker_fields_insert: 'Accès champ donné à un ouvrier', worker_fields_delete: 'Accès champ retiré à un ouvrier',
  harvest_records_delete: 'Récolte supprimée', farm_costs_delete: 'Coût supprimé', account_requests_insert: 'Demande de données ou de suppression',
  account_requests_update: 'Demande traitée', herd_events_insert: 'Mouvement d’effectif (élevage)',
  create_worker: 'Compte ouvrier créé', reset_worker_password: 'Mot de passe ouvrier réinitialisé', admin_reset_password: 'Mot de passe réinitialisé (admin)',
  admin_create_producer: 'Compte producteur créé', attach_existing_worker: 'Ouvrier rattaché', committee_add: 'Membre du comité ajouté', admin_delete_account: 'Compte supprimé',
};
const label = (a: string) => LABELS[a] || a;

export function AdminAudit({ db }: { db: DB }) {
  const [rows, setRows] = useState<any[]>([]);
  const [names, setNames] = useState<Record<string, string>>({});
  const [loading, setLoading] = useState(true);
  const [f, setF] = useState('');
  const [open, setOpen] = useState(false);

  async function load() {
    setLoading(true);
    const { data } = await db.from('audit_logs').select('*').order('created_at', { ascending: false }).limit(200);
    const list = data || [];
    setRows(list);
    const ids = Array.from(new Set(list.map((x: any) => x.user_id).filter(Boolean)));
    if (ids.length) {
      const p = await db.from('profiles').select('id,full_name').in('id', ids);
      const m: Record<string, string> = {};
      (p.data || []).forEach((x: any) => { m[x.id] = x.full_name || 'Sans nom'; });
      setNames(m);
    }
    setLoading(false);
  }
  useEffect(() => { if (open) load(); }, [open]);

  const actions = useMemo(() => Array.from(new Set(rows.map(r => r.action))).sort(), [rows]);
  const shown = f ? rows.filter(r => r.action === f) : rows;

  return (
    <section className="section" style={{ marginTop: 18 }}>
      <div className="sectionhead"><h2>Journal d’audit</h2><button className="secondary" onClick={() => setOpen(!open)}>{open ? 'Masquer' : 'Afficher'}</button></div>
      {open && (loading ? <p className="muted">Chargement…</p> : <>
        <p className="muted">200 derniers événements. Lecture seule : personne ne peut les modifier ni les supprimer. Réservé au super administrateur (un administrateur simple ne voit rien).</p>
        <label>Filtrer<select value={f} onChange={e => setF(e.target.value)}><option value="">Tout</option>{actions.map(a => <option key={a} value={a}>{label(a)}</option>)}</select></label>
        {shown.length ? <div className="adminlist">{shown.map(r => <div key={r.id}><b>{label(r.action)}<br /><small className="muted">{new Date(r.created_at).toLocaleString('fr-FR')} • {r.user_id ? (names[r.user_id] || 'Utilisateur') : 'Système'}{r.details && Object.keys(r.details).length ? ' • ' + JSON.stringify(r.details).slice(0, 200) : ''}</small></b></div>)}</div> : <p className="muted">Aucun événement.</p>}
      </>)}
    </section>
  );
}
