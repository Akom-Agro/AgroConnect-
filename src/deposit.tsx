// Avance (garantie) sur les commandes du marché et des ventes groupées (lot 101).
// Les montants et les règles sont décidés CÔTÉ SERVEUR ; cet écran les affiche et transmet des actions contrôlées par la base.
import React, { useEffect, useState } from 'react';

type DB = any;
const fcfa = (n: number | string | null | undefined) => `${Number(n || 0).toLocaleString('fr-FR')} FCFA`;
const fwhen = (s: string | null) => (s ? new Date(s).toLocaleString('fr-FR', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' }) : '');
const errText = (e: any): string => String(e?.message || e || 'Erreur').replace(/^(?:[A-Za-z]*Error|ERROR)\s*:\s*/, '').slice(0, 240);
const box: React.CSSProperties = { padding: 9, border: '1px solid #dfe8e2', borderRadius: 10, width: '100%' };
const REASON: Record<string, string> = { acheteur: 'annulée par l’acheteur avant préparation', acheteur_apres_preparation: 'abandonnée par l’acheteur après le début de la préparation', solde_non_paye: 'solde non payé dans le délai', vendeur_indisponible: 'le vendeur n’a pas pu livrer', recolte_perdue: 'récolte perdue' };

// Case de référence avec un titre visible : tant qu'elle a moins de 4 caractères, le bouton voisin reste inactif.
export function RefField({ label, value, onChange }: { label: string; value: string; onChange: (v: string) => void }) {
  return <label style={{ display: 'grid', gap: 4, fontWeight: 600 }}>
    <span>{label}</span>
    <input value={value} onChange={e => onChange(e.target.value)} placeholder="Ex. n° de transaction" maxLength={120} style={box} />
    {value.trim().length < 4 && <small className="muted" style={{ fontWeight: 400 }}>Saisissez au moins 4 caractères pour activer le bouton.</small>}
  </label>;
}

// Aperçu sous le formulaire de commande : montant de l'avance et conditions à accepter.
export function DepositPreview({ db, total, preorder, accepted, onAccept }: { db: DB; total: number; preorder: boolean; accepted: boolean; onAccept: (v: boolean) => void }) {
  const [cfg, setCfg] = useState<any>(null);
  useEffect(() => { (async () => { const { data } = await db.from('deposit_config').select('*').eq('id', 1).maybeSingle(); setCfg(data || { enabled: false }); })(); }, [db]);
  if (!cfg?.enabled || !(total > 0)) return null;
  const rate = Number(preorder || total >= Number(cfg.large_amount) ? cfg.rate_preorder : cfg.rate_ready);
  const dep = Math.ceil(total * rate / 100);
  if (!(dep >= 1 && dep < total)) return null;
  return <div className="notice" style={{ display: 'grid', gap: 6 }}>
    <div>Avance à payer maintenant : <b>{fcfa(dep)}</b> ({rate} %)<br />Solde avant l’expédition : <b>{fcfa(total - dep)}</b></div>
    <small>• Annulation avant la préparation : l’avance est rendue (hors frais du prestataire).<br />
      • Annulation après le début de la préparation, ou solde non payé {cfg.balance_hours} h après « commande prête » : l’avance revient au producteur.<br />
      • Le producteur ne peut pas livrer ou la récolte est perdue : tout vous est rendu.</small>
    <label style={{ display: 'flex', flexDirection: 'row', gap: 8, alignItems: 'center', fontSize: 13 }}>
      <input type="checkbox" checked={accepted} onChange={e => onAccept(e.target.checked)} style={{ width: 20, height: 20, flex: '0 0 auto' }} />
      <span>J’accepte ces conditions d’avance.</span>
    </label>
  </div>;
}

// Bloc affiché sur une commande avec avance : situation, puis boutons selon le rôle et l'étape.
export function DepositBlock({ db, o, kind, userId, isAdmin, isSuper, reload }: { db: DB; o: any; kind: 'market' | 'coop'; userId: string; isAdmin: boolean; isSuper: boolean; reload: () => void }) {
  const [busy, setBusy] = useState(false); const [msg, setMsg] = useState(''); const [ref, setRef] = useState('');
  if (!o.deposit_amount) return null;
  const buyer = o.buyer_id === userId || isAdmin;
  const seller = o.seller_id === userId || isAdmin;
  const waiting = o.status === 'avance_payee';
  const late = waiting && o.balance_due_at && new Date(o.balance_due_at).getTime() < Date.now();
  const balance = Number(o.gross_amount) - Number(o.deposit_amount);
  // Accord d'appel d'offres : un complément peut rester à payer avant le solde.
  const tender = o.origin === 'appel_offres';
  const second = tender && o.second_amount && !o.second_paid_at ? Number(o.second_amount) : 0;
  const day = (s: string | null) => (s ? new Date(s + 'T00:00:00Z').toLocaleDateString('fr-FR', { timeZone: 'UTC' }) : '');
  async function run(action: string, confirmText: string, note?: string) {
    if (busy || !window.confirm(confirmText)) return;
    setBusy(true); setMsg('');
    const { error } = await db.rpc('deposit_order_action', { p_kind: kind, p_order: o.id, p_action: action, p_note: note ?? null });
    setBusy(false);
    if (error) setMsg(errText(error)); else { setRef(''); reload(); }
  }
  const state: Record<string, string> = { a_payer: 'à payer', versee: 'reçue', soldee: 'solde payé', rendue: 'à rendre à l’acheteur', conservee: 'conservée pour le producteur' };
  // Commande annulée sans avance payée : il n'y a plus rien à payer, ne pas afficher « à payer ».
  const unpaid = o.status === 'annulee' && o.deposit_status === 'a_payer';
  return <div style={{ marginTop: 6, fontSize: 13 }}>
    <div>Avance {Number(o.deposit_rate)} % : <b>{fcfa(o.deposit_amount)}</b> ({unpaid ? 'non payée, commande annulée' : state[o.deposit_status] || o.deposit_status}){!unpaid && !['rendue', 'conservee'].includes(o.deposit_status) && ` · ${second ? `complément : ${fcfa(second)} avant le ${day(o.second_due_date)} · ` : ''}solde : ${fcfa(balance - second)}`}</div>
    {o.cancel_reason && <div className="muted">Motif : {REASON[o.cancel_reason] || o.cancel_reason}</div>}
    {o.deposit_status === 'conservee' && (seller) && <div className="muted">Sur l’avance conservée : commission {fcfa(o.forfeit_commission)} · net producteur {fcfa(o.forfeit_net)}</div>}
    {waiting && !o.preparation_at && <div className="muted">Préparation pas encore commencée.</div>}
    {waiting && o.preparation_at && !o.ready_at && <div className="muted">{tender ? 'Producteur engagé' : 'Préparation en cours'} depuis le {fwhen(o.preparation_at)}.</div>}
    {waiting && o.ready_at && <div className="notice">Commande prête. Solde à payer avant le <b>{fwhen(o.balance_due_at)}</b>{late ? ' : délai dépassé.' : '.'}</div>}
    {msg && <div className="notice">{msg}</div>}
    <div className="row" style={{ gap: 8, justifyContent: 'flex-start', flexWrap: 'wrap', marginTop: 8 }}>
      {waiting && seller && !o.preparation_at && <button className="secondary" disabled={busy} onClick={() => run('preparer', 'Commencer la préparation (ou la récolte) ?\n\nEnsuite, l’acheteur ne pourra plus récupérer son avance s’il annule.')}>Commencer la préparation</button>}
      {waiting && seller && !o.ready_at && <button className="primary" disabled={busy} onClick={() => run('prete', 'La commande est prête ? L’acheteur sera prié de payer le solde.')}>Commande prête</button>}
      {waiting && buyer && !o.preparation_at && <button className="secondary" disabled={busy} onClick={() => run('annuler_avec_avance', 'Annuler la commande ? Votre avance sera à vous rendre (hors frais du prestataire).')}>Annuler et récupérer l’avance</button>}
      {waiting && buyer && o.preparation_at && <button className="secondary" disabled={busy} onClick={() => run('abandonner', `Abandonner la commande ?\n\nVous PERDEZ l’avance de ${fcfa(o.deposit_amount)}.`)}>Abandonner (l’avance est perdue)</button>}
      {late && seller && <button className="secondary" disabled={busy} onClick={() => run('solde_non_paye', 'Annuler pour solde non payé et conserver l’avance ?')}>Annuler : solde non payé</button>}
      {['avance_payee', 'paye'].includes(o.status) && seller && <button className="secondary" disabled={busy} onClick={() => run('annuler_vendeur', 'Vous ne pouvez pas livrer ? Tout sera à rendre à l’acheteur.')}>Je ne peux pas livrer</button>}
      {['avance_payee', 'paye'].includes(o.status) && seller && <button className="secondary" disabled={busy} onClick={() => run('recolte_perdue', 'Récolte perdue ? Tout sera à rendre à l’acheteur, sans pénalité.')}>Récolte perdue</button>}
    </div>
    {waiting && isSuper && <div style={{ marginTop: 8, display: 'grid', gap: 6 }}>
      <RefField label="Référence du solde reçu (secours)" value={ref} onChange={setRef} />
      <button className="secondary" disabled={busy || ref.trim().length < 4} onClick={() => run('marquer_solde', 'Confirmer que le solde a bien été reçu ?', ref.trim())}>Marquer le solde payé (secours)</button>
    </div>}
  </div>;
}
