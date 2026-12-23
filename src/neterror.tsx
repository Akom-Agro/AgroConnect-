// Avertissement réseau : quand des informations ne se chargent pas, une liste vide ne doit pas laisser croire
// qu'il n'y a rien. Aucune donnée envoyée ; le rechargement n'a lieu que si la personne touche le bouton.
import React, { useEffect, useState } from 'react';
import { LOAD_ERROR } from './frerrors';
import { siteReachable } from './netcheck';

export function NetworkBanner() {
  const [failed, setFailed] = useState(false);
  const [offline, setOffline] = useState(() => typeof navigator !== 'undefined' && navigator.onLine === false);
  const [noNetwork, setNoNetwork] = useState(false);
  const [busy, setBusy] = useState(false);
  const [still, setStill] = useState(false);
  async function retry() {
    setBusy(true); setStill(false);
    if (await siteReachable()) { window.location.reload(); return; }
    setBusy(false); setStill(true);
  }
  useEffect(() => {
    const onFail = (e: Event) => { setFailed(true); if ((e as CustomEvent).detail === 'network') setNoNetwork(true); };
    const onOffline = () => setOffline(true);
    const onOnline = () => setOffline(false);
    window.addEventListener(LOAD_ERROR, onFail);
    window.addEventListener('offline', onOffline);
    window.addEventListener('online', onOnline);
    return () => {
      window.removeEventListener(LOAD_ERROR, onFail);
      window.removeEventListener('offline', onOffline);
      window.removeEventListener('online', onOnline);
    };
  }, []);
  if (!failed && !offline) return null;
  return <div className="updatebar netbar" role="alert">
    <span>{still ? 'Toujours pas de connexion.' : offline ? 'Pas de connexion Internet.' : noNetwork ? 'Connexion Internet faible ou absente.' : 'Certaines informations n’ont pas pu être chargées.'}</span>
    <button type="button" onClick={retry} disabled={busy}>{busy ? 'Patientez…' : 'Réessayer'}</button>
    <button type="button" className="ghost" onClick={() => { setFailed(false); setOffline(false); setNoNetwork(false); setStill(false); }}>Fermer</button>
  </div>;
}
