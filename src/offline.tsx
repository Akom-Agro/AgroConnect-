// Écrans de démarrage sans réseau : la personne reste connectée et peut réessayer sans recharger la page.
import React, { useEffect, useRef, useState } from 'react';
import { siteReachable } from './netcheck';

export function Splash() {
  const [slow, setSlow] = useState(false);
  const [busy, setBusy] = useState(false);
  const [still, setStill] = useState(false);
  useEffect(() => {
    const t = window.setTimeout(() => setSlow(true), 8000);
    return () => window.clearTimeout(t);
  }, []);
  async function retry() {
    setBusy(true); setStill(false);
    if (await siteReachable()) { window.location.reload(); return; }
    setBusy(false); setStill(true);
  }
  return <div className="splash">
    <div className="logoMark">D</div>
    <h1>DulyAgrivia</h1>
    <p>L’agriculture et l’élevage connectés au marché.</p>
    {slow && <div className="splashslow" role="status">
      <p>{still ? 'Toujours pas de connexion. Réessayez dans un instant.' : 'La connexion est lente ou absente.'}</p>
      <button type="button" onClick={retry} disabled={busy}>{busy ? 'Patientez…' : 'Réessayer'}</button>
    </div>}
  </div>;
}

export function OfflineScreen({ network, detail, onRetry, signOut }: {
  network: boolean; detail?: string; onRetry: () => Promise<void>; signOut?: () => void;
}) {
  const [busy, setBusy] = useState(false);
  const [tried, setTried] = useState(false);
  const running = useRef(false);
  const retryRef = useRef(onRetry);
  retryRef.current = onRetry;
  async function retry() {
    if (running.current) return;
    running.current = true; setBusy(true); setTried(false);
    try { await retryRef.current(); } finally { running.current = false; setBusy(false); setTried(true); }
  }
  // Nouvel essai automatique quand le réseau revient ou que la personne revient sur l'application.
  useEffect(() => {
    const back = () => { if (document.visibilityState === 'visible') void retry(); };
    window.addEventListener('online', back);
    document.addEventListener('visibilitychange', back);
    return () => {
      window.removeEventListener('online', back);
      document.removeEventListener('visibilitychange', back);
    };
  }, []);
  return <div className="authpage"><div className="authcard offlinecard">
    <div className="logoMark">D</div>
    <h1>{network ? 'Pas de connexion' : 'Chargement impossible'}</h1>
    <p>{network
      ? 'Vérifiez vos données mobiles ou le Wi-Fi, puis touchez Réessayer. Vous restez connecté à votre compte.'
      : 'Vos informations n’ont pas pu être chargées. Touchez Réessayer.'}{!network && detail ? ` (${detail})` : ''}</p>
    {tried && !busy && <div className="notice" role="status">Toujours impossible. Réessayez dans un instant.</div>}
    <button type="button" className="primary wide" onClick={retry} disabled={busy}>{busy ? 'Patientez…' : 'Réessayer'}</button>
    {signOut && !network && <button type="button" className="linkbtn" onClick={signOut}>Se déconnecter</button>}
  </div></div>;
}
