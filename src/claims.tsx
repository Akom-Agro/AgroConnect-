// Réclamation « produit abîmé » avec photo (lot 105), commandes du marché et ventes groupées.
// Le délai, les droits et le blocage du reversement sont contrôlés CÔTÉ SERVEUR (order_claim_open, RLS).
// La photo est privée : elle n'est affichée qu'avec un lien signé de 15 minutes.
import React, { useEffect, useState } from 'react';
import { compressImage } from './photos';

type DB = any;
const BUCKET = 'claim-photos';
const OPENABLE = ['expediee', 'livree', 'recue', 'litige'];
export const fwhen = (ms: number | string) => new Date(ms).toLocaleString('fr-FR', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' });
const errText = (e: any): string => String(e?.message || e || 'Erreur').replace(/^(?:[A-Za-z]*Error|ERROR)\s*:\s*/, '').slice(0, 240);
const box: React.CSSProperties = { padding: 9, border: '1px solid #dfe8e2', borderRadius: 10, width: '100%', fontFamily: 'inherit' };
const STATE: Record<string, string> = { ouverte: 'en attente de décision', acceptee: 'acceptée (acheteur à rembourser)', refusee: 'refusée (paiement libéré au producteur)' };

export function ClaimBlock({ db, o, kind, userId, isAdmin, reload, onHold }: { db: DB; o: any; kind: 'market' | 'coop'; userId: string; isAdmin: boolean; reload: () => void; onHold?: (until: number | null) => void }) {
  const relevant = OPENABLE.includes(o.status) || o.status === 'remboursee';
  const [claim, setClaim] = useState<any>(undefined); // undefined : pas encore lu ; null : aucune réclamation
  const [hours, setHours] = useState(24);
  const [version, setVersion] = useState(0);
  const [form, setForm] = useState(false); const [file, setFile] = useState<File | null>(null); const [text, setText] = useState('');
  const [busy, setBusy] = useState(false); const [msg, setMsg] = useState(''); const [url, setUrl] = useState('');

  useEffect(() => {
    if (!relevant) return;
    let off = false;
    (async () => {
      const [c, cfg] = await Promise.all([
        db.from('order_claims').select('*').eq('kind', kind).eq('order_id', o.id).maybeSingle(),
        db.from('deposit_config').select('claim_hours').eq('id', 1).maybeSingle(),
      ]);
      if (off) return;
      setClaim(c.error ? undefined : c.data || null);
      if (cfg.data?.claim_hours) setHours(Number(cfg.data.claim_hours));
    })();
    return () => { off = true; };
  }, [db, kind, o.id, o.status, relevant, version]);

  const start = o.delivered_at || o.received_at;
  const end = start ? new Date(start).getTime() + hours * 3600000 : null;
  const inTime = end === null || Date.now() <= end;
  // Lot 106 : tant que l'acheteur peut réclamer, le serveur refuse le reversement ; l'écran administrateur masque le bouton.
  const holdUntil = claim === null && o.payout_status === 'a_verser' && end !== null && inTime ? end : null;
  useEffect(() => { onHold?.(holdUntil); }, [holdUntil, onHold]);

  if (!relevant || claim === undefined) return null;
  const buyer = o.buyer_id === userId;
  const seller = o.seller_id === userId;
  const payable = o.payment_status === 'paye' && o.payout_status !== 'verse' && OPENABLE.includes(o.status);

  async function send() {
    if (busy || !file || text.trim().length < 10) return;
    setBusy(true); setMsg('');
    const path = `${userId}/${crypto.randomUUID()}.jpg`;
    try {
      const blob = await compressImage(file);
      const up = await db.storage.from(BUCKET).upload(path, blob, { contentType: 'image/jpeg', upsert: false });
      if (up.error) throw up.error;
      const { error } = await db.rpc('order_claim_open', { p_kind: kind, p_order: o.id, p_description: text.trim(), p_photo_path: path });
      if (error) { await db.storage.from(BUCKET).remove([path]); throw error; }
      setForm(false); setFile(null); setText(''); setVersion(v => v + 1); reload();
    } catch (e: any) {
      setMsg(errText(e));
    } finally {
      setBusy(false);
    }
  }
  async function showPhoto() {
    setMsg('');
    const { data, error } = await db.storage.from(BUCKET).createSignedUrl(claim.photo_path, 900);
    if (error || !data?.signedUrl) setMsg('Photo illisible pour le moment.'); else setUrl(data.signedUrl);
  }

  if (claim) return <div style={{ marginTop: 8, fontSize: 13 }}>
    <div className="notice">
      <b>Réclamation avec photo</b> du {fwhen(claim.created_at)} : {STATE[claim.status] || claim.status}<br />{claim.description}
    </div>
    {claim.status === 'ouverte' && seller && <div className="muted">Le reversement est retenu jusqu’à la décision de DulyAgrivia.</div>}
    {claim.status === 'ouverte' && isAdmin && <div className="muted">Pour décider : « {kind === 'coop' ? 'Libérer aux producteurs' : 'Libérer au vendeur'} » refuse la réclamation ; « Rembourser l’acheteur » l’accepte.</div>}
    {url ? <img src={url} alt="Photo de la réclamation" style={{ display: 'block', width: '100%', maxWidth: 420, borderRadius: 10, marginTop: 6 }} />
      : <button className="secondary" style={{ marginTop: 6 }} onClick={showPhoto}>Voir la photo</button>}
    {msg && <div className="notice">{msg}</div>}
  </div>;

  if (!payable) return null;
  if (!buyer) return null;
  if (!inTime) return <div className="muted" style={{ fontSize: 13 }}>Le délai de réclamation ({hours} h après la livraison) est terminé.</div>;

  return <div style={{ marginTop: 8, fontSize: 13 }}>
    {!form && <button className="secondary" onClick={() => setForm(true)}>Produit abîmé ? Envoyer une photo</button>}
    {!form && end !== null && <div className="muted">Possible jusqu’au {fwhen(end)}.</div>}
    {form && <div style={{ display: 'grid', gap: 8 }}>
      <label style={{ display: 'grid', gap: 4, fontWeight: 600 }}><span>Photo du produit abîmé</span>
        <input type="file" accept="image/*" onChange={e => setFile(e.target.files?.[0] || null)} style={box} />
      </label>
      <label style={{ display: 'grid', gap: 4, fontWeight: 600 }}><span>Que s’est-il passé ?</span>
        <textarea value={text} onChange={e => setText(e.target.value)} maxLength={450} rows={3} placeholder="Ex. : la moitié des tomates est écrasée" style={box} />
      </label>
      {(!file || text.trim().length < 10) && <small className="muted">Ajoutez une photo et au moins 10 caractères pour activer le bouton.</small>}
      {msg && <div className="notice">{msg}</div>}
      <div className="row" style={{ gap: 8, justifyContent: 'flex-start', flexWrap: 'wrap' }}>
        <button className="primary" disabled={busy || !file || text.trim().length < 10} onClick={send}>{busy ? 'Envoi…' : 'Envoyer la réclamation'}</button>
        <button className="secondary" disabled={busy} onClick={() => { setForm(false); setMsg(''); }}>Fermer</button>
      </div>
    </div>}
  </div>;
}
