// Recherche « Que cherchez-vous ? » (lot 122) : trouver un écran, un onglet ou un bouton sans le chercher dans les menus.
// Tout est local : une liste fixe écrite ici, aucune requête, rien n'est envoyé ni enregistré.
// La recherche ouvre un onglet et entoure le bouton voulu ; elle ne touche JAMAIS un bouton d'action à la place de la personne.
import React, { useEffect, useMemo, useRef, useState } from 'react';
import { DictateButton } from './speak';

export type SearchContext = {
  role: string;
  isPro: boolean;
  isCommittee: boolean;
  sector: 'agriculture' | 'elevage';
  current: string;
  allowed: string[];
};

// tab : onglet à ouvrir ; mark : titre ou bouton à montrer. « on » = écran sur lequel l'étape a lieu.
type Step = { on: string; tab?: string; mark?: string };
type Entry = {
  label: string;
  where: string;
  words: string;
  screen: string;
  sector?: 'agriculture' | 'elevage';
  steps?: Step[];
  hint?: string;
  top?: boolean;
  who?: (c: SearchContext) => boolean;
};

const admin = (c: SearchContext) => c.role === 'admin' || c.role === 'super_admin';
const superAdmin = (c: SearchContext) => c.role === 'super_admin';
const worker = (c: SearchContext) => c.role === 'ouvrier';
const buyer = (c: SearchContext) => c.role === 'acheteur';
const full = (c: SearchContext) => !worker(c) && !buyer(c);
const producer = (c: SearchContext) => c.role === 'producteur';
const owner = (c: SearchContext) => producer(c) || admin(c);
const seller = (c: SearchContext) => admin(c) || (producer(c) && c.isPro);
const committee = (c: SearchContext) => admin(c) || c.isCommittee;

const FIELD_HINT = 'Touchez d’abord votre champ.';
const HERD_HINT = 'Touchez d’abord votre troupeau.';

// Outil rangé dans la page d'un champ : on passe par « Ma ferme », puis l'onglet s'ouvre quand le champ est choisi.
function fieldTool(label: string, tab: string, words: string, who?: Entry['who']): Entry {
  return { label, where: `Ma ferme › votre champ › ${tab}`, words, screen: 'farm', hint: FIELD_HINT, steps: [{ on: 'field', tab, mark: 'Outils du champ' }], who };
}
function herdTool(label: string, mark: string, words: string): Entry {
  return { label, where: 'Mon cheptel › votre troupeau', words, screen: 'herds', sector: 'elevage', hint: HERD_HINT, steps: [{ on: 'herd', mark }], who: full };
}
function adminBlock(label: string, mark: string, words: string, who: Entry['who'] = admin): Entry {
  return { label, where: `Administration › ${mark}`, words, screen: 'admin', steps: [{ on: 'admin', mark }], who };
}

const ENTRIES: Entry[] = [
  { label: 'Accueil', where: 'Accueil', words: 'debut tableau de bord retour principal', screen: 'home', top: true },
  { label: 'À faire aujourd’hui', where: 'Accueil › À faire aujourd’hui', words: 'alerte alertes urgent retard recolte tache traitement commande rappel', screen: 'home', steps: [{ on: 'home', mark: 'À faire aujourd’hui' }], top: true, who: producer },
  { label: 'Alertes de travail (sonnerie)', where: 'Accueil › Alertes de travail', words: 'alarme sonnerie son bruit notification telephone rappel activer alerte', screen: 'home', top: true, who: worker, steps: [{ on: 'home', mark: 'Alertes de travail' }] },
  { label: 'Appels d’offres pour vous', where: 'Accueil › Appels d’offres pour vous', words: 'opportunite demande acheteur mes cultures repondre', screen: 'home', steps: [{ on: 'home', mark: 'Appels d’offres pour vous' }], who: producer },

  // Vendre et acheter
  { label: 'Voir les offres du marché', where: 'Place de marché › Marché', words: 'acheter marche produits sacs cageots prix offres legumes', screen: 'market', top: true, who: c => !worker(c) },
  { label: 'Filtrer les offres du marché', where: 'Place de marché › Marché › Filtrer les offres', words: 'filtre chercher zone region ville quantite date statut trier acheter', screen: 'market', steps: [{ on: 'market', mark: 'Filtrer les offres' }], who: c => !worker(c) },
  { label: 'Publier une offre (vendre mes produits)', where: 'Place de marché › Marché › Publier une offre', words: 'vendre vente mettre publier sac sacs produits annonce photo ma recolte', screen: 'market', steps: [{ on: 'market', mark: 'Publier une offre' }], top: true, who: seller },
  { label: 'Vendre au marché (réservé aux comptes PRO)', where: 'Passer à PRO', words: 'vendre vente publier offre annonce sac sacs', screen: 'pro', who: c => producer(c) && !c.isPro },
  { label: 'Mes commandes du marché', where: 'Place de marché › Marché › Mes commandes', words: 'commande avance solde payer livraison reclamation abime recu expedier', screen: 'market', steps: [{ on: 'market', tab: 'Mes commandes' }], who: c => !worker(c) },
  { label: 'Boutique : semences, engrais, matériel', where: 'Place de marché › Boutique', words: 'acheter intrant intrants semence graine engrais produit phyto pesticide houe outil fournisseur magasin', screen: 'boutique', steps: [{ on: 'boutique', tab: 'Catalogue' }], top: true, who: c => !worker(c) },
  { label: 'Mes commandes de la Boutique', where: 'Place de marché › Boutique › Mes commandes', words: 'commande payer paiement livraison suivi', screen: 'boutique', steps: [{ on: 'boutique', tab: 'Mes commandes' }], who: c => !worker(c) },
  { label: 'Vendre dans la Boutique (espace partenaire)', where: 'Place de marché › Boutique › Espace partenaire', words: 'partenaire vendre fournisseur devenir mes produits candidature boutique', screen: 'boutique', steps: [{ on: 'boutique', tab: 'Espace partenaire' }], who: producer },
  { label: 'Messages (écrire via DulyAgrivia)', where: 'Messages', words: 'message messagerie discuter parler contacter ecrire chat conversation acheteur producteur vendeur signaler probleme aide moderateur', screen: 'messages', top: true, who: c => !worker(c) },
  { label: 'Appels d’offres', where: 'Place de marché › Appels d’offres', words: 'appel offre besoin demande proposition acheteur', screen: 'tenders', who: c => !worker(c) },
  { label: 'Mise en relation (proposition acceptée)', where: 'Appels d’offres › Mise en relation', words: 'contacter moderateur appeler whatsapp numero acheteur producteur acceptee plantation planter date', screen: 'tenders', hint: 'La mise en relation apparaît sous une proposition acceptée.', steps: [{ on: 'tenders', mark: 'Mise en relation' }], who: c => !worker(c) },
  { label: 'Publier un appel d’offres (ce que je veux acheter)', where: 'Appels d’offres › Créer un appel', words: 'creer publier besoin demander acheter commander quantite', screen: 'tenders', steps: [{ on: 'tenders', mark: 'Créer un appel' }], who: c => buyer(c) || admin(c) },
  { label: 'Accord garanti et avance (appel d’offres)', where: 'Appels d’offres › Accord garanti', words: 'avance garantie payer complement solde accord prix kilo proposition acceptee confirmer', screen: 'tenders', hint: 'L’accord garanti apparaît sous une proposition acceptée.', who: c => !worker(c), steps: [{ on: 'tenders', mark: 'Accord garanti' }] },
  { label: 'Acheter en gros (ventes groupées)', where: 'Place de marché › Ventes groupées › À acheter', words: 'groupe gros quantite cooperative acheter entreprise', screen: 'coop', steps: [{ on: 'coop', tab: 'À acheter' }], top: true, who: buyer },
  { label: 'Ventes groupées (coopérative)', where: 'Place de marché › Ventes groupées', words: 'groupe cooperative ensemble engager valider participants', screen: 'coop', steps: [{ on: 'coop', tab: 'Ventes groupées' }], top: true, who: full },
  { label: 'Créer une offre groupée', where: 'Ventes groupées › Créer une offre groupée', words: 'nouvelle vente groupee cooperative creer publier kilos', screen: 'coop', steps: [{ on: 'coop', tab: 'Ventes groupées' }, { on: 'coop', mark: 'Créer une offre groupée' }], who: seller },
  { label: 'Retirer une offre de la vente', where: 'Ventes groupées › Retirer de la vente', words: 'retirer annuler enlever offre groupee erreur prix vente', screen: 'coop', steps: [{ on: 'coop', tab: 'Ventes groupées' }, { on: 'coop', mark: 'Retirer de la vente' }], who: seller },
  { label: 'Commandes des ventes groupées', where: 'Ventes groupées › Commandes', words: 'commande avance solde payer groupee reclamation livraison', screen: 'coop', steps: [{ on: 'coop', tab: 'ommandes' }], who: c => !worker(c) },
  { label: 'Échanges de la coopérative', where: 'Ventes groupées › Échanges', words: 'echanger question conseil information entre producteurs', screen: 'coop', steps: [{ on: 'coop', tab: 'Échanges' }], who: full },
  { label: 'Mes ventes', where: 'Mes ventes', words: 'argent recu vendu commission historique revenu', screen: 'sales', who: c => producer(c) && c.isPro },

  // Ferme et champ
  { label: 'Ma ferme et mes champs', where: 'Ma ferme', words: 'ferme champ champs parcelle exploitation culture plantation', screen: 'farm', top: true, who: full },
  { label: 'Mes champs', where: 'Mes champs', words: 'champ parcelle culture', screen: 'farm', top: true, who: worker },
  { label: 'Ajouter un nouveau champ', where: 'Ma ferme › Nouveau champ', words: 'creer ajouter champ parcelle nouveau planter culture', screen: 'farm', steps: [{ on: 'farm', mark: 'Nouveau champ' }], who: owner },
  { label: 'Tracer mon champ sur la carte', where: 'Ma ferme › votre champ › Carte', words: 'tracer gps surface hectare limite position carte', screen: 'farm', hint: FIELD_HINT, steps: [{ on: 'field', mark: 'Carte et position GPS du champ' }], who: owner },
  { label: 'Aller au champ (itinéraire)', where: 'Ma ferme › votre champ › Aller au champ', words: 'itineraire route waze google maps chemin position', screen: 'farm', hint: FIELD_HINT, steps: [{ on: 'field', mark: 'Aller au champ' }], who: full },
  fieldTool('Noter un travail fait au champ', 'Travaux', 'journal travail traitement sarclage semis note remarque'),
  fieldTool('Calculer la dose d’engrais ou de produit', 'Calculateurs', 'calcul calculer dose engrais sacs pulverisateur litre grammes pied'),
  fieldTool('Conseils pour ma culture', 'Conseils', 'conseil aide culture fiche comment'),
  fieldTool('Santé du champ', 'Santé', 'sante maladie diagnostic feuille probleme'),
  fieldTool('Cycle, récoltes et pertes', 'Cycle et récoltes', 'recolte pertes cycle kilos observation production'),
  fieldTool('Coûts et stock', 'Coûts et stock', 'depense cout argent stock magasin provision', owner),
  fieldTool('Équipe du champ : inviter un ouvrier, donner une tâche', 'Équipe', 'ouvrier employe travailleur inviter tache assigner compte confier changer annulee remettre', owner),
  { label: 'Mon équipe (ouvriers)', where: 'Mon équipe', words: 'ouvrier employe travailleur inviter code equipe', screen: 'team', who: producer },
  { label: 'Mes tâches', where: 'Mes tâches', words: 'tache travail a faire terminer consigne', screen: 'tasks', top: true, who: worker },
  { label: 'Carte agricole', where: 'Carte', words: 'carte gps position localisation satellite', screen: 'map', who: full },

  // Élevage
  { label: 'Mon cheptel', where: 'Mon cheptel', words: 'elevage animaux troupeau betail volaille porc boeuf chevre poisson lapin mouton', screen: 'herds', sector: 'elevage', who: full },
  { label: 'Ajouter un troupeau', where: 'Mon cheptel › Nouveau troupeau', words: 'creer ajouter troupeau animaux nouveau', screen: 'herds', sector: 'elevage', steps: [{ on: 'herds', mark: 'Nouveau troupeau' }], who: owner },
  herdTool('Mortalité, naissances, ventes d’animaux', 'Mouvements et mortalité', 'mort mortalite naissance achat vente effectif animaux'),
  herdTool('Alimentation du troupeau', 'Alimentation', 'aliment nourriture provende manger kilos'),
  herdTool('Vaccins et soins des animaux', 'Vaccins, vermifuges et soins', 'vaccin vermifuge soin rappel traitement animaux'),

  // Santé et conseils
  { label: 'Diagnostic IA (photo d’une plante)', where: 'Diagnostic IA', words: 'photo maladie plante feuille analyse intelligence docteur agrodoctor', screen: 'ai', sector: 'agriculture', top: true, who: c => !buyer(c) },
  { label: 'Diagnostic IA (photo d’un animal)', where: 'Diagnostic IA', words: 'photo maladie animal analyse intelligence docteur vetodoctor', screen: 'ai', sector: 'elevage', who: full },
  { label: 'Fiches maladies', where: 'Fiches maladies', words: 'maladie ravageur insecte symptome traitement mildiou chenille', screen: 'diseases', top: true, who: full },
  { label: 'Communauté : questions et réponses', where: 'Messages › Communauté', words: 'question reponse forum echanger discuter probleme experience', screen: 'community', who: full },
  { label: 'Financement', where: 'Financement', words: 'argent credit pret subvention programme appui aide', screen: 'financement', who: full },

  // Compte
  { label: 'Notifications', where: 'Notifications (la cloche)', words: 'cloche message alerte nouveau', screen: 'notifications', top: true },
  { label: 'Tout marquer comme lu', where: 'Notifications (la cloche)', words: 'cloche notification effacer lire pastille rouge chiffre', screen: 'notifications', steps: [{ on: 'notifications', mark: 'Tout marquer comme lu' }] },
  { label: 'Mon profil', where: 'Profil', words: 'compte nom telephone deconnecter sortir', screen: 'profile', top: true },
  { label: 'Mes coordonnées (nom et téléphone)', where: 'Profil › Mes coordonnées', words: 'numero telephone nom whatsapp ajouter changer modifier contact', screen: 'profile', steps: [{ on: 'profile', mark: 'Mes coordonnées' }], who: c => !worker(c) },
  { label: 'Changer mon mot de passe', where: 'Profil › Mot de passe', words: 'mot de passe securite code connexion', screen: 'profile', steps: [{ on: 'profile', mark: 'Changer mon mot de passe' }] },
  { label: 'Mes données personnelles', where: 'Profil › Mes données', words: 'donnees telecharger supprimer compte vie privee', screen: 'profile', steps: [{ on: 'profile', mark: 'Mes données personnelles' }] },
  { label: 'Devenir membre du comité technique', where: 'Profil › Comité technique', words: 'candidature comite vote membre agronome veterinaire', screen: 'profile', steps: [{ on: 'profile', mark: 'Comité technique' }], who: producer },
  { label: 'Abonnement PRO', where: 'Passer à PRO', words: 'pro abonnement payer premium parrainage', screen: 'pro', who: c => producer(c) || superAdmin(c) },
  { label: 'Donner mon avis', where: 'Messages › Votre avis', words: 'avis suggestion reclamation probleme application message', screen: 'avis', who: c => !worker(c) },
  { label: 'Donner mon avis', where: 'Votre avis', words: 'avis suggestion reclamation probleme application', screen: 'avis', who: c => worker(c) },
  { label: 'Conditions et mentions', where: 'Conditions et mentions', words: 'conditions vente remboursement confidentialite legal juridique regles', screen: 'legal' },

  // Comité technique
  { label: 'Comité : examiner et valider les fiches', where: 'Comité technique › Revue', words: 'comite revue valider refuser fiche culture maladie', screen: 'committee', steps: [{ on: 'committee', tab: 'Revue' }], who: committee },
  { label: 'Comité : candidatures et votes', where: 'Comité technique › Candidatures', words: 'comite vote candidature membre', screen: 'committee', steps: [{ on: 'committee', tab: 'Candidatures' }], who: committee },
  { label: 'Comité : règles de dose', where: 'Comité technique › Règles', words: 'comite regle dose test validation', screen: 'committee', steps: [{ on: 'committee', tab: 'Règles' }], who: committee },
  { label: 'Comité : créer ou retirer un membre', where: 'Comité technique › Membres', words: 'comite membre compte mot de passe', screen: 'committee', steps: [{ on: 'committee', tab: 'Membres' }], who: admin },

  // Administration
  { label: 'Acheteurs à démarcher (entreprises)', where: 'Acheteurs à démarcher', words: 'acheteur client entreprise industrie demarcher prospect carnet vendre relancer contact whatsapp', screen: 'prospects', top: true, who: superAdmin },
  { label: 'Administration', where: 'Administration', words: 'admin gestion plateforme', screen: 'admin', top: true, who: admin },
  adminBlock('Gérer les comptes', 'Gérer les comptes', 'compte utilisateur desactiver supprimer mot de passe perdu', superAdmin),
  adminBlock('Créer un compte producteur', 'Créer un compte Producteur', 'creer compte producteur inscrire'),
  adminBlock('Paiements à confirmer', 'Paiements en attente', 'paiement attente confirmer pro manuel'),
  adminBlock('Ajouter ou modifier un intrant (annuaire)', 'Intrants — ajout et gestion', 'intrant fournisseur telephone prix modifier annuaire'),
  adminBlock('Modérer le marché', 'Modération du Marché', 'moderation offre valider refuser marche'),
  adminBlock('Boutique des partenaires : valider', 'Boutique des partenaires', 'partenaire produit valider commande boutique reverser'),
  adminBlock('Règles de commission', 'Règles de commission', 'commission taux saison'),
  adminBlock('Images de l’application', 'Images de l’application', 'photo image changer culture animal'),
  adminBlock('Assistant d’aide (réponses)', 'Assistant d\'aide', 'aide question reponse automatique'),
  adminBlock('Journal d’audit', 'Journal d’audit', 'audit historique qui a fait'),
  adminBlock('Fiches culture demandées', 'Fiches culture et demandes', 'fiche culture demande producteur rediger'),
  adminBlock('Tarifs PRO', 'Tarifs PRO', 'tarif prix abonnement'),
];

export const plain = (s: string) => String(s || '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/’/g, "'").toLowerCase();
const STOP = new Set('je veux voudrais cherche chercher trouver ou est sont comment pour des les une aux dans sur avec mon mes ma la le de du un et a au en faire voir aller svp bonjour page onglet bouton'.split(' '));
const stem = (w: string) => (w.length > 3 ? w.replace(/[sx]$/, '') : w);
const split = (s: string) => plain(s).split(/[^a-z0-9]+/).filter(Boolean).map(stem);

export function findEntries(query: string, ctx: SearchContext): Entry[] {
  const visible = ENTRIES.filter(e => ctx.allowed.includes(e.screen) && (!e.who || e.who(ctx)) && (!e.sector || e.sector === 'agriculture' || !worker(ctx)));
  const all = split(query);
  const tokens = all.filter(t => t.length > 1 && !STOP.has(t));
  if (!tokens.length) return visible.filter(e => e.top);
  const scored = visible.map(e => {
    const label = split(e.label);
    const rest = split(`${e.words} ${e.where}`);
    let score = 0, hits = 0;
    for (const t of tokens) {
      const match = (w: string) => w === t || (t.length >= 3 && w.startsWith(t)) || (w.length >= 4 && t.startsWith(w));
      if (label.some(match)) { score += 3; hits += 1; } else if (rest.some(match)) { score += 1; hits += 1; }
    }
    return { e, score, hits };
  }).filter(x => x.hits > 0);
  // D'abord les réponses qui contiennent tous les mots ; sinon, celles qui en contiennent le plus.
  const best = Math.max(0, ...scored.map(x => x.hits));
  return scored.filter(x => x.hits === best).sort((a, b) => b.score - a.score).slice(0, 8).map(x => x.e);
}

// ---------- Conduire la personne jusqu'au bouton ----------
let timer = 0;
let marked: HTMLElement | null = null;
function clearGuide() {
  window.clearInterval(timer);
  marked?.removeAttribute('data-search-focus');
  marked = null;
  document.querySelector('.searchHint')?.remove();
}
function showHint(text: string) {
  const box = document.createElement('div');
  box.className = 'searchHint';
  box.setAttribute('role', 'status');
  const span = document.createElement('span');
  span.textContent = `👉 ${text}`;
  const close = document.createElement('button');
  close.type = 'button';
  close.textContent = '✕';
  close.setAttribute('aria-label', 'Fermer le message');
  close.onclick = clearGuide;
  box.append(span, close);
  document.body.appendChild(box);
}
function find(selector: string, text: string): HTMLElement | null {
  const wanted = plain(text);
  return Array.from(document.querySelectorAll<HTMLElement>(selector)).find(el => plain(el.textContent || '').includes(wanted)) || null;
}
export function runGuide(steps: Step[], hint?: string, list?: string) {
  clearGuide();
  if (hint) showHint(hint);
  let listShown = !list;
  let index = 0;
  // Avec un message, la personne doit d'abord choisir son champ ou son troupeau : on lui laisse 2 minutes.
  let deadline = Date.now() + (hint ? 120000 : 8000);
  timer = window.setInterval(() => {
    const step = steps[index];
    if (!step || Date.now() > deadline) { window.clearInterval(timer); document.querySelector('.searchHint')?.remove(); return; }
    if (!listShown) {
      // Les listes arrivent après le chargement : on les montre dès qu'elles sont là, une seule fois.
      const title = find('.content h2', list as string);
      if (title) { listShown = true; title.scrollIntoView({ block: 'start' }); }
    }
    const root = document.querySelector<HTMLElement>(`.content[data-screen="${step.on}"]`);
    if (!root) return;
    const scope = `.content[data-screen="${step.on}"]`;
    let done = false;
    if (step.tab) {
      // Seuls les onglets sont touchés automatiquement, jamais un bouton d'action.
      const tab = find(`${scope} .tabs button, ${scope} .toolstabs button`, step.tab);
      // L’écran peut reconstruire ses onglets après le clic : on reprend celui qui est affiché.
      if (tab) { tab.click(); done = true; if (!step.mark) marked = tab.isConnected ? tab : find(`${scope} .tabs button, ${scope} .toolstabs button`, step.tab); }
    }
    if (step.mark && (!step.tab || done)) {
      const el = find(`${scope} h1, ${scope} h2, ${scope} h3, ${scope} summary, ${scope} button, ${scope} b`, step.mark);
      if (el) { marked = el; done = true; } else if (!step.tab) return;
    }
    if (!done) return;
    index += 1;
    deadline = Date.now() + 8000;
    document.querySelector('.searchHint')?.remove();
    if (index < steps.length) return;
    window.clearInterval(timer);
    window.setTimeout(() => highlight(step), 200);
  }, 250);
}
function highlight(step: Step) {
  if (marked && !marked.isConnected && step.tab && !step.mark) marked = find(`.content[data-screen="${step.on}"] .tabs button, .content[data-screen="${step.on}"] .toolstabs button`, step.tab);
  const target = marked;
  if (!target) return;
  target.setAttribute('data-search-focus', '1');
  const show = () => { if (target.isConnected) target.scrollIntoView({ block: 'center' }); };
  show();
  window.setTimeout(show, 700);
  window.setTimeout(() => target.removeAttribute('data-search-focus'), 9000);
}

// ---------- Barre et panneau ----------
export function AppSearch({ ctx, onGo }: { ctx: SearchContext; onGo: (screen: string, sector?: 'agriculture' | 'elevage') => void }) {
  const [open, setOpen] = useState(false);
  const [query, setQuery] = useState('');
  const pending = useRef<null | (() => void)>(null);
  const input = useRef<HTMLInputElement>(null);
  const results = useMemo(() => (open ? findEntries(query, ctx) : []), [open, query, ctx.role, ctx.isPro, ctx.isCommittee, ctx.sector, ctx.allowed.length]);

  // Le bouton Retour du téléphone ferme la recherche sans quitter la page.
  useEffect(() => {
    if (!open) return;
    const onPop = () => { setOpen(false); const next = pending.current; pending.current = null; next?.(); };
    window.addEventListener('popstate', onPop);
    return () => window.removeEventListener('popstate', onPop);
  }, [open]);

  function show() {
    clearGuide();
    setQuery('');
    try { history.pushState({ ...(history.state || {}), dulySearch: 1 }, ''); } catch { /* historique indisponible */ }
    setOpen(true);
    window.setTimeout(() => input.current?.focus(), 50);
  }
  function close(then?: () => void) {
    if ((history.state as { dulySearch?: number } | null)?.dulySearch) { pending.current = then || null; history.back(); }
    else { setOpen(false); then?.(); }
  }
  function choose(e: Entry) {
    close(() => {
      // Déjà sur la page d'un champ ou d'un troupeau : on y reste au lieu de repasser par la liste.
      const here = e.steps?.length && e.steps[0].on === ctx.current && (ctx.current === 'field' || ctx.current === 'herd');
      if (!here) onGo(e.screen, e.sector);
      window.scrollTo(0, 0);
      const hint = here ? undefined : e.hint;
      if (e.steps) runGuide(e.steps, hint, hint ? (e.screen === 'herds' ? 'troupeau' : 'Mes champs') : undefined);
    });
  }

  return <>
    <div className="searchbar">
      <button type="button" onClick={show} aria-haspopup="dialog"><span aria-hidden="true">🔍</span> Que cherchez-vous ?</button>
    </div>
    {open && <div className="searchpanel" role="dialog" aria-modal="true" aria-label="Rechercher dans l’application" onKeyDown={ev => { if (ev.key === 'Escape') close(); }}>
      <div className="searchbox">
        <div className="searchhead">
          <input ref={input} type="search" value={query} maxLength={60} enterKeyHint="search" aria-label="Ce que vous cherchez" placeholder="Ex. : vendre" onChange={ev => setQuery(ev.target.value)} onKeyDown={ev => { if (ev.key === 'Enter' && results[0]) choose(results[0]); }} />
          <button type="button" className="searchclose" onClick={() => close()}>Fermer</button>
        </div>
        <DictateButton onText={t => setQuery(t.slice(0, 60))} />
        <p className="searchtitle" aria-live="polite">{query.trim() ? (results.length ? 'Touchez la bonne ligne :' : 'Rien trouvé. Essayez un autre mot : vendre, acheter, champ, commande, photo.') : 'Les plus utilisés :'}</p>
        <ul>
          {results.map(e => <li key={e.label}><button type="button" onClick={() => choose(e)}><b>{e.label}</b>{e.where !== e.label && <small>{e.where}</small>}</button></li>)}
        </ul>
      </div>
    </div>}
  </>;
}
