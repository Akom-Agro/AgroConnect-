// Bandeau « Mettre à jour » : une page restée ouverte sur le téléphone garde l'ancienne version après un déploiement.
// On compare le fichier principal chargé avec celui annoncé par la page d'accueil du serveur. Aucune donnée envoyée.
// Le rechargement n'a lieu que si la personne touche le bouton (pas de saisie perdue sans son accord).
import React, { useEffect, useState } from 'react';

const ENTRY = /\/assets\/index-[A-Za-z0-9_-]+\.(?:js|css)/g;

// Fichiers principaux (code et style) réellement chargés par cette page.
function loadedEntries(): Set<string> {
  const urls = Array.from(document.querySelectorAll('script[src],link[rel="stylesheet"]'))
    .map(el => el.getAttribute('src') || el.getAttribute('href') || '').join(' ');
  return new Set(urls.match(ENTRY) || []);
}

export function UpdateBanner() {
  const [stale, setStale] = useState(false);
  useEffect(() => {
    const mine = loadedEntries();
    if (!mine.size) return; // serveur de développement : pas de fichier numéroté
    let stopped = false;
    let last = 0;
    const check = async () => {
      if (stopped || document.visibilityState !== 'visible' || Date.now() - last < 30000) return;
      last = Date.now();
      try {
        const r = await fetch('/', { cache: 'no-store' });
        if (!r.ok) return;
        const served: string[] = (await r.text()).match(ENTRY) || [];
        if (!stopped && served.some(file => !mine.has(file))) setStale(true);
      } catch {
        // Hors ligne : on réessaiera au prochain retour sur la page.
      }
    };
    const first = window.setTimeout(check, 3000);
    const every = window.setInterval(check, 5 * 60000);
    document.addEventListener('visibilitychange', check);
    window.addEventListener('focus', check);
    return () => {
      stopped = true;
      window.clearTimeout(first);
      window.clearInterval(every);
      document.removeEventListener('visibilitychange', check);
      window.removeEventListener('focus', check);
    };
  }, []);
  if (!stale) return null;
  return <div className="updatebar" role="status">
    <span>Une nouvelle version est disponible.</span>
    <button type="button" onClick={() => window.location.reload()}>Mettre à jour</button>
  </div>;
}
