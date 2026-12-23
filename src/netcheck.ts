// Vérifie que le site répond avant de recharger : sans réseau, un rechargement afficherait la page d'erreur
// du navigateur à la place de l'application.
export async function siteReachable(timeoutMs = 8000): Promise<boolean> {
  const stop = new AbortController();
  const timer = window.setTimeout(() => stop.abort(), timeoutMs);
  try {
    const r = await fetch(`/?verif=${Date.now()}`, { cache: 'no-store', signal: stop.signal });
    return r.ok;
  } catch {
    return false;
  } finally {
    window.clearTimeout(timer);
  }
}
