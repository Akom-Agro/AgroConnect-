// Ouvrir la page concernée par une notification (lot 115).
// Liste blanche d'écrans internes : aucune adresse n'est lue dans le texte, seul le numéro court de commande
// (8 caractères hexadécimaux écrits par le serveur dans le message) sert à retrouver la carte.
export type NotifTarget = { screen: string; tab?: string; ref?: string; sector?: 'agriculture' | 'elevage' };

const plain = (s: string) => String(s || '').replace(/’/g, "'");
const ORDER = /^(?:Commande (?:du )?)?(boutique|marché|vente groupée) n° ([0-9a-f]{8})/i;
// Titres reçus par le super administrateur ou par le vendeur ; tous les autres concernent l'acheteur.
const ADMIN_TITLES = ['Reversement à effectuer', 'Litige à traiter', "Argent à rendre à l'acheteur"];
const SELLER_TITLES = ['Commande payée : à expédier', 'Réception confirmée', 'Litige signalé', 'Commande remboursée', 'Reversement enregistré'];
const TENDER_TITLES = ['Nouvelle proposition reçue', 'Proposition acceptée', 'Proposition refusée'];

export function notifTarget(n: { title: string; body: string | null }, isAdmin: boolean): NotifTarget | null {
  const title = plain(n.title);
  if (title === 'Nouvelle candidature au comité technique') return { screen: 'committee', tab: 'candidatures' };
  if (title === 'Candidature acceptée') return { screen: 'committee' };
  if (title === 'Candidature non retenue') return { screen: 'profile' };
  if (TENDER_TITLES.includes(title)) return { screen: 'tenders' };
  if (title.startsWith('Nouvelle vente groupée à acheter')) {
    const r = /Réf\. ([0-9a-f]{8})\.$/.exec(String(n.body || ''));
    return { screen: 'coop', tab: 'offres', ref: r?.[1], sector: title.endsWith('(élevage)') ? 'elevage' : 'agriculture' };
  }
  const unapplied = title.startsWith('Argent reçu non appliqué');
  const m = ORDER.exec(String(n.body || ''));
  if (!m) return unapplied && isAdmin ? { screen: 'admin' } : null;
  const kind = m[1].toLowerCase();
  const ref = m[2].toLowerCase();
  if (kind === 'marché') return { screen: 'market', tab: 'cmd', ref };
  if (kind === 'vente groupée') return { screen: 'coop', tab: 'cmd', ref };
  if (isAdmin && (unapplied || ADMIN_TITLES.includes(title))) return { screen: 'admin', tab: 'commandes', ref };
  return { screen: 'boutique', tab: SELLER_TITLES.includes(title) ? 'partenaire' : 'commandes', ref };
}

// La cible reste en mémoire le temps que l'écran s'ouvre (choix de l'onglet puis défilement jusqu'à la carte).
let focus: NotifTarget | null = null;
let timer = 0;
export const peekFocus = (screen: string): NotifTarget | null => (focus && focus.screen === screen ? focus : null);

export function openFocus(t: NotifTarget) {
  focus = t;
  if (typeof window === 'undefined') return;
  window.clearInterval(timer);
  let tries = 0;
  let touched = false;
  const stop = () => { touched = true; };
  window.addEventListener('touchstart', stop, { once: true, passive: true });
  window.addEventListener('wheel', stop, { once: true, passive: true });
  if (!t.ref) window.scrollTo(0, 0);
  timer = window.setInterval(() => {
    tries += 1;
    const el = t.ref && /^[0-9a-f]{8}$/.test(t.ref) ? document.querySelector<HTMLElement>(`[data-order="${t.ref}"]`) : null;
    if (!el && tries < 40) return;
    window.clearInterval(timer);
    focus = null;
    if (!el) return;
    el.classList.add('notifFocus');
    const show = () => { if (!touched && el.isConnected) el.scrollIntoView({ block: 'start' }); };
    show();
    // Les photos situées au-dessus peuvent finir de charger après le premier défilement.
    window.setTimeout(show, 900);
  }, 200);
}
