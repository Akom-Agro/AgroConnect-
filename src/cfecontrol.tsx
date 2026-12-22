import React, { useEffect, useState } from 'react';

// Lot 111 : contrôle des faits financiers (lecture seule, super administrateur). Textes affichés en texte brut.
type DB = any;
type Probleme = { type: string; origine: string; ref: string; montant: number | null; detail: string; quand: string };
type Rapport = { genere_le: string; envoi_actif: boolean; avances_actif: boolean; total: number; traites: number; nb_problemes: number; problemes: Probleme[] };

const TYPES: Record<string, string> = { manquant: 'Manquant', echec: 'En échec', bloque: 'Bloqué', non_traite: 'Non traité' };
const FAITS: Record<string, string> = {
  pro_payment_confirmed: 'Abonnement PRO payé', pro_payment_refunded: 'Abonnement PRO remboursé',
  shop_order_paid: 'Vente payée', shop_order_refunded: 'Vente remboursée', shop_payout_made: 'Reversement',
  order_deposit_paid: 'Avance reçue', order_deposit_refunded: 'Avance rendue',
  sale_commission_due: 'Commission due', sale_commission_paid: 'Commission payée', sale_commission_cancelled: 'Commission annulée',
};

export function CfeControl({ db }: { db: DB }) {
  const [r, setR] = useState<Rapport | null>(null);
  const [err, setErr] = useState('');
  const [busy, setBusy] = useState(false);

  async function load() {
    setBusy(true); setErr('');
    const { data, error } = await db.rpc('cfe_controle');
    setBusy(false);
    if (error || !data) { setR(null); setErr('Contrôle impossible' + (error?.message ? ' : ' + error.message : '.')); return; }
    setR(data as Rapport);
  }
  useEffect(() => { load(); }, []);

  const problemes = r?.problemes || [];
  return (
    <div style={{ marginTop: 14 }}>
      <h3>Contrôle : tout est-il arrivé au CFE ?</h3>
      {err && <div className="notice">{err}</div>}
      {r && (r.nb_problemes === 0
        ? <div className="notice">✓ Aucune anomalie. {r.traites} fait(s) traité(s) par le CFE sur {r.total}.</div>
        : <div className="notice" style={{ background: '#fef3c7', borderColor: '#f59e0b', color: '#92400e' }}>⚠ {r.nb_problemes} anomalie(s) à vérifier. {r.traites} fait(s) traité(s) sur {r.total}.</div>)}
      {r && !r.envoi_actif && <p className="muted"><b>L’envoi est éteint</b> : les nouveaux faits restent en attente.</p>}
      {r && !r.avances_actif && <p className="muted">Les avances ne sont pas envoyées (réglage éteint).</p>}
      {problemes.length > 0 && <div className="adminlist">{problemes.map((p, i) => (
        <div key={i}><b style={{ overflowWrap: 'anywhere' }}>{TYPES[p.type] || p.type} • {FAITS[p.origine] || p.origine}<br />
          <small className="muted">{p.detail}<br />Réf. {p.ref}{p.montant != null ? ' • ' + Number(p.montant).toLocaleString('fr-FR') + ' FCFA' : ''} • {new Date(p.quand).toLocaleString('fr-FR')}</small></b></div>
      ))}</div>}
      {r && r.nb_problemes > problemes.length && <p className="muted">Seules les {problemes.length} plus récentes sont affichées.</p>}
      <p className="muted">Vérifie les mouvements depuis le 18/12/2026 d’après la réponse du CFE à l’envoi. Il ne lit pas les comptes du CFE.{r ? ' Vérifié le ' + new Date(r.genere_le).toLocaleString('fr-FR') + '.' : ''}</p>
      <button type="button" className="secondary" disabled={busy} onClick={load}>{busy ? 'Vérification…' : 'Vérifier à nouveau'}</button>
    </div>
  );
}
