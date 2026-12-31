# CLAUDE.md — État de DulyAgrivia (mis à jour le 18/12/2026)

## Règles de travail permanentes (voulues par le promoteur)
- Rôle : ingénieur agronome expert + ingénieur DevSecOps / lead développeur.
- Code complet et exécutable, jamais partiel. Relecture syntaxe / variables / liens / cas limites avant livraison.
- Sécurité dès la conception : validation des entrées, XSS/CSRF/injection SQL, aucun secret dans le code (clés uniquement en secrets d'Edge Function ou variables Netlify).
- Pour chaque module : critères de test précis. Pour la mise en ligne : guide pas à pas (hébergeur, base, SSL).
- Avancer composant par composant : base de données, backend, frontend, sécurité. Revue des 5 principales failles avant la mise en ligne.
- Additif : on modifie la version existante, jamais de remplacement. Déploiement par lots complets. Honnêteté : ne jamais présenter comme fonctionnel ce qui n'est pas branché.
- Identité visuelle (en fin de projet) : SaaS épuré et minimaliste + tableau de bord Agri-Tech, avec une identité propre à Duly Agrivia.
- Environnement : promoteur sur téléphone Android ; fichiers livrés pour GitHub « Upload files » (pas de copier-coller de gros fichiers).

## Stack
React + Vite + TypeScript (`src/main.tsx`, `src/farmtools.tsx`, `src/agrocalc.ts`), Supabase (Postgres, RLS, Edge Functions), Netlify (déploiement auto depuis GitHub `main`, HTTPS automatique).

## Validée (en production, testée)
- Authentification, rôles (producteur, acheteur, ouvrier, admin/super_admin), invitation ouvrier par code
- Fermes, champs, prévisions de récolte, tracé de parcelle (Leaflet)
- Marché, appels d'offres, modération du marché, PRO / commission, parrainage, paiements (confirmation manuelle sécurisée)
- Annuaires Financement et Intrants, administration (création producteur/PRO, intrants, monétisation)

## En cours
- Ma ferme (outils du champ, calculateurs granulé/liquide, comité) : build Netlify vert le 31/10 ; page Ma ferme et menu Comité vus en ligne ; test des onglets du champ à confirmer par le promoteur
- Navigation mobile : barre du bas + menu « Plus » ; bouton Retour du téléphone géré (historique) ; retour au champ depuis le diagnostic (livré 1/11, à confirmer)
- Photos obligatoires des offres du marché (3 min, 6 max) : base appliquée et testée ; interface livrée, à confirmer
- Onglet Équipe dans le champ (inviter un ouvrier, assigner des tâches) : droits testés ; interface livrée, à confirmer
- Design Ma ferme / champ : formulaires, étape de culture avec progression, onglets défilants (livré, à confirmer)
- Badge « Powered by Netlify » : à désactiver dans Netlify (Project configuration > General > Powered by Netlify badge), non gérable par le code

## Sécurité base de données (31/10/2026, appliqué et vérifié)
- Fonctions-déclencheurs : exécution publique retirée ; search_path fixé sur les 3 fonctions de parrainage ; `approve_due_referrals` réservée aux connectés (et contrôle admin interne)
- Restent volontairement appelables : `is_admin`, `is_pro`, `is_super_admin`, `is_committee`, `is_farm_member`, `is_field_member` (nécessaires aux règles RLS ; ne renvoient qu'un vrai/faux sur l'appelant)

## À faire
- Désigner les membres du comité (Super Admin) et saisir/valider les vraies règles ; supprimer les données DÉMO ensuite
- Raccordement API Plantix : accès commercial à demander ; adaptateur côté Edge Function
- Clé Anthropic pour le diagnostic IA (fin de projet, secret Edge Function)
- Refonte visuelle (identité Duly Agrivia, imagerie agricole), menu mobile
- Passerelle de paiement réelle (webhook signé)
- Sécurité : activer la protection contre les mots de passe compromis (Supabase > Authentication > Providers > Email, réglage à faire par le promoteur), revue des 5 failles principales avant la mise en ligne
- Phase 3 : coûts/stock, élevage avancé, alertes, hors-ligne, notifications push

## Hébergement (mis à jour le 05/11/2026)
- Validée : site en ligne sur Cloudflare (Workers + static assets, gratuit), Worker `dulyagrivia`, branche main de GitHub (mise en ligne automatique à chaque modification), domaine https://agrivia.corsonservices.com avec HTTPS. wrangler.jsonc à la racine. Variables de build VITE_SUPABASE_URL et VITE_SUPABASE_ANON_KEY définies dans Cloudflare.
- Netlify (dulyagrivia.netlify.app) : conservé en secours, crédits de l'équipe épuisés (équipe partagée avec Dorelle Stevia), plus de nouveaux déploiements.
- Vitrine Corson Services : page /corson du projet Vercel agent-ao-express (fichier web/app/corson/page.tsx) ; lien Agrivia mis à jour vers agrivia.corsonservices.com (validée).
- À faire : Supabase > Authentication > URL Configuration : Site URL = https://agrivia.corsonservices.com et Redirect URLs avec /** (à confirmer) ; supprimer l'ancien Worker `dulyahrovia` (nom erroné) ; changer les mots de passe provisoires des 2 comptes.


## État au 07/11/2026
- Hébergement : Supabase Auth URL configurées (Validée).
- Ma ferme tests 1–6 : OK. Tests 7 (Équipe), 8 (offres 3 photos), 9 (Comité) : À faire.
- Navigation conservée après actualisation + caméra/galerie + compression photo (main.tsx) : En cours (à confirmer après envoi).
- Catalogue engrais du commerce (table fertilizer_products + bucket product-labels, migration docs/migration_catalogue_engrais.sql, appliquée) : En cours. Analyses de départ NON vérifiées (à confirmer sur les sacs).
- Calculateur « Engrais du commerce » (sacs, passages, g/pied) + onglet admin « Engrais » (farmtools.tsx, agrocalc.ts) : En cours (à tester).
- À faire : SMTP Brevo, supprimer Worker dulyahrovia, changer mot de passe temporaire, fiches liquides/foliaires, clé Anthropic, refonte visuelle, revue top 5 vulnérabilités.


## État au 10/11/2026
- Validée : calculateur « Engrais du commerce » + catalogue engrais (testé en ligne par le promoteur).
- Démonstration (migration docs/migration_demo_coop_historique.sql, appliquée) : lignes marquées is_demo (appels d'offres, réponses, marché, ventes groupées, engagements, échanges, intrants, financements, diagnostics). Boutons « Charger / Supprimer la démonstration » dans Administration (fonctions seed_demo_data / purge_demo_data, réservées admin). À supprimer avant la mise en ligne publique.
- Appels d'offres : l'administrateur voit tous les appels et peut répondre avec ses propres champs ; le producteur voit « Mes propositions envoyées » (statut). En cours (à tester).
- Coopérative (nouvel écran, menu Plus / barre latérale) : ventes groupées (créer = producteur PRO ou admin, s'engager, progression, valider/annuler) + Échanges entre producteurs (questions, conseils, informations, réponses). En cours (à tester). Les échanges ne sont pas validés par le comité.
- Diagnostic IA : photo sauvegardée (bucket privé diagnostic-photos) + historique avec miniature, détails, téléchargement ; bouton « Enregistrer quand même la photo » quand l'analyse IA n'est pas disponible. En cours (à tester). L'analyse elle-même exige la clé Anthropic (À faire).
- À faire : notifications push pour les échanges, modération des échanges, SMTP Brevo, clé Anthropic, refonte visuelle, revue top 5 vulnérabilités.


## État au 12/11/2026
- Testés par le promoteur : Coopérative, appels d'offres, marché, intrants, financements (affichage OK).
- Diagnostic IA : bouton « Enregistrer la photo dans mon historique » visible dès qu'une photo est choisie ; archivage automatique si l'analyse échoue ; après analyse réussie la photo est rattachée automatiquement. En cours (à tester). Analyse réelle : clé Anthropic À faire.
- Fiche produit : marché (nom, description, unité cageot/carton/sac/fût/tonne…, quantité, poids unitaire, prix/kg et prix/unité), appels d'offres (caractéristiques, conditionnement), ventes groupées (description), intrants (prix, unité, photos). En cours (à tester).
- Vitrine publique (visiteurs non connectés) : Intrants (boutique), Marché, Appels d'offres, Ventes groupées, Financements, avec invitation à créer un compte pour agir. Contact des financements réservé aux inscrits. Aucun paiement/commande en ligne pour les intrants : À faire (passerelle de paiement).
- Équipe : tâche assignable à un ouvrier invité avant son inscription (transférée à l'inscription via handle_new_user). En cours (à tester avec une vraie inscription par code).
- Migrations appliquées : migration_demo_coop_historique.sql, migration_fiche_produit_vitrine.sql.

## État au 12/11/2026 (lot duly-9)
- Validée (testée en base) : correctif RLS création de tâche (admin + propriétaire).
- En cours de test utilisateur : catalogue de travaux (work_types, ~45 types), produits phyto (nom commercial → matière active, mode d'action), cultures étendues (~75, cycle_days à confirmer = cycle_verified false), cultures personnalisées par producteur, comptes ouvriers créés par l'exploitant (Edge Function create-worker), carte de champ (satellite, tracé, surface, GPS) sur la page Champ et sur la Carte (tous rôles), paiement SIMULÉ Orange Money/MTN (payment_gateway_config.sim_enabled, RPC sim_confirm_payment).
- À faire : vraie passerelle (comptes marchands + clés dans les secrets Supabase + webhook), commandes d'intrants, validation par le comité des matières actives (statut légal, délai avant récolte), valeurs de cycle des nouvelles cultures, désactiver le mode simulation avant le lancement public.

## Lot duly-10 (12/11/2026)
- CONSTAT : le lot 9 avait été envoyé dans un dossier « src. » (avec un point) : non déployé. À renvoyer dans src/ et supprimer « src. ».
- Ajouts : délai avant récolte « non renseigné », avertissement « statut non vérifié » renforcé, produit interdit non sélectionnable, « cycle indicatif, à confirmer » sur la fiche champ, mentions « non modéré » (coopérative, cultures et produits personnalisés).
- Revue : docs/REVUE_5_FAILLES_LOT10.md. Test acheteur (RLS) : ne voit que sa propre ferme.

## Lot duly-11 (12/11/2026 soir)
- CONSTAT : l'envoi du lot 10 est retombé dans « src. » (le point final du lien a été pris pour le dossier), puis « src. » supprimé : la production est revenue à l'ancien code (pré-lot 9). Tout renvoyer dans src/.
- Ajouts : tracé du champ DÈS la création (Nouveau champ > Tracer le champ sur la carte), catégorie de produit choisie explicitement (herbicide, fongicide, insecticide, acaricide, nématicide, engrais foliaire) avec liste filtrée et ajout de produit par catégorie.

## Lot duly-13 (13/11/2026)
- CAUSE « Carte indisponible » : le index.html DE LA RACINE du dépôt n'avait pas Leaflet (seul src/index.html l'avait). Corrigé : index.html racine + chargement de secours de Leaflet dans FieldMap.
- Ajouts : suppression d'un champ (page Champ) et d'une exploitation (Ma ferme) avec confirmation ; explication « exploitation = entreprise/site, champ = parcelle ».
- Rappel : « src. » et fichiers « (1) » = envois ratés ; supprimer les anciens téléchargements du téléphone avant de re-télécharger.

## Lot duly-14 (13/11/2026)
- Connexion OUVRIER : onglet « Ouvrier / employé » sur l'écran de connexion (téléphone ou e-mail + mot de passe temporaire donné par l'exploitant, créé dans Champ → Équipe).
- « Ma position » : suivi GPS en direct (point bleu + cercle de précision), bouton pour arrêter (carte générale et carte du champ).
- Produits & matériel : la plateforme n'impose AUCUN produit. Table farm_inputs (par exploitation). La plateforme ne fournit que des CATÉGORIES (herbicide, raticide, engin, outil manuel, EPI…) proposées selon le type de travail. L'exploitant saisit ses produits/matériel, les sélectionne avec dosage lors d'une tâche ou du journal ; l'ouvrier voit « À utiliser : … ».
- Limites : interdiction de matières actives = contrôle texte côté appli seulement ; GPS direct et tracé non testés avec le vrai Leaflet ; anciennes tables phyto_products/active_ingredients conservées mais non utilisées par l'interface.

## Lot duly-15 (13/11/2026)
- Identifiants ouvrier : après création, boutons WhatsApp / SMS / copier avec message prêt (PAS d'envoi automatique : un SMS automatique exige une passerelle SMS payante, non branchée).
- Mot de passe : l'ouvrier le change dans Profil ; l'employeur génère un nouveau mot de passe (Équipe → 🔑, Edge Function reset-worker-password, vérifie que l'ouvrier appartient à sa ferme). « Mot de passe oublié » par e-mail impossible pour les comptes téléphone.
- Aller au champ : remplace l'ancienne fausse carte « Localisation » ; itinéraire Google Maps / Waze / envoi de la position (utilise latitude/longitude du champ tracé).
- Tâches : l'ouvrier termine avec remarque, l'employeur VALIDE ; journal du champ filtrable par période / ouvrier / état. Colonnes tasks.completion_note, completed_by, validated_at, validated_by.
- Votre avis : écran pour tous (table app_feedback, RLS : chacun voit les siens, l'admin voit tout).
- À faire : volet social (fil d'échanges entre agriculteurs), puis élevage.

## Lot duly-16 (14/11/2026) — Rôles et interfaces séparées
| Rôle | Accès | Interdit |
|---|---|---|
| Ouvrier (créé par le producteur) | Accueil ouvrier (tâches), Diagnostic IA (rattaché à un champ, visible dans l'historique de l'employeur), Mes tâches (commencer/terminer avec remarque), Mes champs en lecture, journal de travaux du champ, Profil (changer mot de passe), Votre avis | Créer champ/ferme/troupeau, marché, appels d'offres, coopérative, intrants, équipe, produits, prévisions |
| Acheteur | Accueil acheteur, Marché, Appels d'offres (les siens), Intrants, Profil, Votre avis | Ferme, élevage, carte, coopérative, équipe |
| Producteur | Tout son espace : fermes, champs, élevage, équipe, produits/matériel, coopérative, marché (vente = PRO), PRO | Administration |
| Admin / super admin | Tout + administration | — |
- Garde-fou côté serveur : seul un producteur/admin peut créer une exploitation (policy farms_insert_owner). Champs/troupeaux/tâches/produits : propriétaire de la ferme uniquement (RLS déjà en place).
- Garde-fou côté appli : un écran non autorisé pour le rôle retombe sur l'Accueil.
- Limites : ouvrier = secteur agriculture seulement (pas d'élevage pour l'instant) ; 1 compte acheteur existant possède une ferme créée avant la règle (conservée).
- À faire : « utilisateur » = producteur (abonnement PRO pour vendre) ; niveaux/abonnements à détailler dans le cahier des charges v3.

## Lot duly-17 (14/11/2026)
- Code d'invitation ouvrier : lien « J'ai reçu un code d'invitation » visible dans les onglets « Ouvrier / employé » ET « Créer un compte » (l'ouvrier saisit code + nom + e-mail + mot de passe). Recommandé : l'employeur crée le compte (téléphone) depuis Équipe.
- Comité technique → onglet Membres (admin) : créer un membre (nom + e-mail + mot de passe provisoire affiché une fois), nouveau mot de passe, retirer ; limite serveur 15, recommandé 10-15 (Edge Function committee-members, admin uniquement). Retirer ne supprime pas le compte.
- Mot de passe : bouton œil (afficher/masquer) sur tous les champs mot de passe.
- Communauté : nouvel onglet visible (producteurs/admin) : questions, problèmes rencontrés, expériences, conseils, informations + réponses. Non modéré (avertissement affiché). Lecture seule pour les non-producteurs.
- Rappel : le lot 16 (rôles) doit être en ligne pour que l'ouvrier ait son interface propre.

## Lot duly-18 (14/11/2026)
- Diagnostic IA rendu aux OUVRIERS (outil de terrain) : menu « Diagnostic IA », champ obligatoire, analyses visibles par le producteur dans son historique (RLS ai_diagnoses_select_member) ; photos lisibles par l'exploitant (policy storage diag_photos_select_farm). Sans clé Anthropic : seule la photo est archivée (« analyse non effectuée »).

## Lot duly-19 (14/11/2026) — Correctifs issus des 2 audits
- Paiement simulé : DÉSACTIVÉ en base (sim_enabled=false). Interrupteur super-admin dans « Vue plateforme » → « Paiement simulé (tests uniquement) ».
- Droits d'exécution : retirés au public (anon) sur seed_demo_data, purge_demo_data, approve_due_referrals, sim_confirm_payment ; coop_set_author fermée. Les aides is_admin/is_committee/is_pro/is_*member restent exécutables (nécessaires aux règles RLS) : retournent seulement vrai/faux.
- Produits interdits : contrôle SERVEUR (trigger block_banned_inputs sur tasks, treatments, farm_inputs, à l'insertion ; liste = active_ingredients.legal_status='interdit' — encore seulement Carbofuran et Diméthoate, à compléter par le comité). Testé : refus d'un texte contenant « Carbofuran ».
- Mot de passe provisoire : changement OBLIGATOIRE à la première connexion (ouvrier créé, réinitialisation, membre du comité) — drapeau must_change_password.
- Traçabilité : audit_logs alimentée (create_worker, reset_worker_password, committee_add/remove/reset_password) ; colonne details.
- Communauté : bouton « 🚩 Signaler » + table coop_reports ; file de modération dans l'espace super-admin.
- IA : bandeau explicite « analyse automatique non disponible ».
- Reste à faire (hors code) : sauvegardes testées (offre Pro), SMTP Brevo, mots de passe compromis (Pro), CGU/confidentialité, nommer le comité, purger la démo, nettoyer ferme du compte acheteur, supprimer Worker dulyahrovia, changer mots de passe provisoires, clé Anthropic, vrai Mobile Money, tests avec vrais ouvriers, test d'intrusion.
- Déploiement : relier GitHub à Claude pour que le déploiement se fasse sans envoi manuel depuis le téléphone.

## Lot duly-20 / V4-0 (14/11/2026) — Mise à niveau et inventaire
- Remise à niveau de main.tsx, community.tsx et CLAUDE.md : lots 17 à 19 réellement présents sur GitHub (écran de changement de mot de passe obligatoire, file de signalements, interrupteur paiement simulé, bandeau IA).
- Ajout (additif) : sources des 5 fonctions serveur dans supabase/functions/ ; journal des migrations dans docs/JOURNAL_MIGRATIONS_SUPABASE.md.
- Déploiement : branche + pull request, validée par le promoteur (décision du 14/11).
- Décisions promoteur : coop_offer_totals_public reste publique (totaux agrégés, vitrine) ; bucket product-labels reste public en lecture (écriture admin).
- À faire (V4-1) : réserver sim_confirm_payment au super admin, grand livre de paiements, passage PRO uniquement par fonction serveur ; mot de passe de admin-create-producer via crypto ; quotas IA ; export SQL complet des migrations.

## Lot duly-21 / V4-1 (15/11/2026) — Sécurité des paiements (partie 1, appliquée en base)
- FAILLE CRITIQUE CORRIGÉE : tout connecté pouvait se donner le PRO (modifier plan / pro_expires_at / referral_code de son profil). Désormais l'utilisateur ne peut modifier que nom, téléphone, pays, ville. Testé : plan, pro_expires_at, referral_code et role refusés ; ville acceptée.
- Journal de paiement : l'acteur (identifiant) est tracé à chaque changement de statut ; le PRO n'est accordé qu'au passage vers « successful » (testé : admin → PRO accordé, journal avec acteur). Migration : docs/migration_v4_1_profiles_paiement.sql.
- Restent à faire (V4-1 partie 2) : montant du paiement fixé côté serveur (la grille pricing_config dépend de la région, tarifs à confirmer) ; interdire le retour de « successful » vers « pending » ; vraie passerelle avec webhook signé et idempotence ; sim_confirm_payment reste limité au propriétaire du paiement et inactif tant que sim_enabled=false.

## Lot duly-22 / V4-2 (15/11/2026) — Droits d'accès testés, création de producteur durcie
- Tests de droits par rôle sur les vrais comptes : voir docs/RAPPORT_TESTS_DROITS_V4_2.md (tous conformes).
- Paiements : un paiement « réussi » ne peut passer qu'à « remboursé » ; « remboursé / échoué / annulé » sont définitifs (docs/migration_v4_2_transitions_paiement.sql, appliquée, testée).
- Edge Function admin-create-producer v2 (déployée) : mot de passe par crypto, changement obligatoire à la première connexion, trace dans audit_logs, e-mail validé.
- À faire : montant du paiement fixé côté serveur (tarifs à confirmer), passerelle Mobile Money (webhook signé), SMTP Brevo + anti-robot + MFA admin, protection mots de passe compromis (plan Pro Supabase), sauvegardes testées, test avec 2 producteurs réels.

## Lot duly-23 / V4-3 (15/11/2026) — Correctif création d'ouvriers et de comptes
- CAUSE 1 (création de producteur par l'admin, « message fermé ») : la fonction admin-create-producer refusait la requête de vérification du navigateur (OPTIONS → 405). Corrigé (CORS) et déployé ; même correctif sur diagnose-image (qui aurait bloqué l'analyse IA une fois la clé ajoutée).
- CAUSE 2 (« Créer le compte » d'un ouvrier) : le numéro 652333783 (et 690215492) avait DÉJÀ un compte ouvrier (comptes de test précédents). create-worker v3 : si le compte existant est un ouvrier, il est rattaché à l'exploitation du producteur sans changer son mot de passe ; si c'est un autre type de compte (producteur, acheteur), message clair. Fonction SQL find_auth_user_id (service_role seulement).
- CAUSE 3 (code d'invitation) : l'e-mail saisi était celui du producteur lui-même (compte existant) ; l'écran affichait « Compte créé » à tort. Corrigé : message « Cette adresse a déjà un compte, le code n'a PAS été utilisé » ; contrôles avant envoi (e-mail valide, mot de passe 8 caractères, code 6+, nom) car un champ vide partait au serveur (erreur « Anonymous sign-ins are disabled »).
- Testé en base (annulé) : inscription acheteur, producteur, ouvrier par code → bons rôles et rattachement ; tentative super_admin → rétrogradée en producteur.
- Rappel de test : pour tester une invitation par code, utiliser une adresse e-mail NEUVE (jamais déjà inscrite).


## Lot duly-24 / V4-3b (15/11/2026) — Création de producteur par l'admin
- CAUSE : le mot de passe temporaire généré par admin-create-producer n'avait aucun symbole ; l'authentification (minuscule + majuscule + chiffre + symbole) le refusait → erreur 500, affichée « service non joignable ».
- Corrigé : générateur garantissant les 4 classes dans admin-create-producer (déployée v6) ; même durcissement dans create-worker, reset-worker-password, committee-members (sources du dépôt ; à redéployer). Le message d'erreur réel de la fonction est maintenant affiché dans l'écran admin.
- À tester par le promoteur : Administration → Créer un compte Producteur (avec PRO offert).


## Lot duly-25 / V4-4 (15/11/2026) — Gestion des comptes (super admin)
- Edge Function admin-manage-account (déployée v1, super_admin uniquement, tracée dans audit_logs) : liste des comptes, NOUVEAU MOT DE PASSE (mot de passe perdu), désactiver / réactiver (réversible), supprimer. Comptes admin/super_admin non gérables ; pas d'action sur son propre compte.
- Suppression : refusée si le compte possède des champs/troupeaux, ou s'il a un historique (paiements, ventes, offres, PRO accordé : clés étrangères) → on désactive à la place. Choix volontaire : conserver l'historique financier.
- Écran : Administration → « Gérer les comptes ». Comité : boutons « Retirer du comité » (le compte reste) et « Supprimer le compte ».
- À tester par le promoteur : nouveau mot de passe du compte créé, suppression d'un compte de test vide.


## Lot duly-26 / V4-5 (15/11/2026) — Notch Pay (sandbox), partie 2 du lot paiements
- Edge Functions déployées : notchpay-create (JWT ; montant lu dans pricing_config côté serveur ; bloquée pour le public tant que payment_gateway_config.live_enabled=false, seul le super admin teste) et notchpay-webhook (sans JWT ; signature HMAC-SHA256 x-notch-signature + revérification du paiement via l'API Notch + contrôle du montant ; idempotente). Le PRO est accordé par le déclencheur existant au passage « successful ». Migration docs/migration_v4_5_notchpay.sql (provider notchpay), appliquée.
- Secrets attendus (Supabase > Edge Functions > Secrets) : NOTCHPAY_SECRET_KEY (ou NOTCHPAY_KEY) et NOTCHPAY_HASH. URL du webhook à saisir dans Notch Pay : https://iexwjycgqmwodmuxfjqd.supabase.co/functions/v1/notchpay-webhook
- NON TESTÉ de bout en bout (le bac à sable n'atteint pas Notch Pay) : format exact de la réponse/événements Notch à confirmer au premier paiement sandbox ; clé publique vs privée à confirmer.
- Limite connue : la zone (local/international) est choisie par l'utilisateur côté écran ; à fiabiliser avant l'ouverture publique (live_enabled).


## Lot duly-27 (15/11/2026) — Menu « Test paiement PRO » pour le super admin
- Constat : le menu PRO n'existait que pour le rôle producteur, donc le super admin ne voyait pas le bouton Notch Pay (réservé à lui tant que live_enabled=false). Producteur : il ne voit que les boutons d'information, normal tant que le paiement n'est pas ouvert au public.


## Lot duly-29 (15/11/2026) — Notch Pay : clé publique, affichage des erreurs, menu
- CAUSE du refus « Invalid API credentials » (401) : la doc Notch Pay demande la clé PUBLIQUE (pk_…) dans l'en-tête Authorization (la clé privée sk_… sert à X-Grant). Les fonctions utilisent désormais le secret NOTCHPAY_PUBLIC_KEY (ou NOTCHPAY_KEY s'il commence par pk_). NOTCHPAY_HASH reste la clé de signature du webhook. Fonctions redéployées (create v3, webhook v2).
- Écran PRO : le message d'erreur/succès s'affiche maintenant juste sous « Moyen de paiement » (il était tout en bas de page, d'où « rien ne s'affiche »). Menu latéral (ordinateur) : entrée « Test paiement PRO » pour le super admin (existait seulement dans le menu « Plus » mobile).
- Reste : premier paiement sandbox réussi à confirmer.


## Lot duly-30 (16/11/2026) — Notch Pay : vérification à la demande
- CONSTAT honnête : la création du paiement Notch Pay FONCTIONNE (référence trx.test_… obtenue, page de paiement ouverte). Mais aucune notification n'est arrivée au webhook (seulement 2 GET 405 le 15/11 à 20:23 UTC) : le paiement test reste « pending » et le compte super admin n'est pas devenu PRO. Le PRO n'est donc PAS encore confirmé de bout en bout.
- Ajout : action « verify » (notchpay-create v5) + bouton « Vérifier mon paiement » + vérification automatique au retour (?paiement=retour) : interroge Notch Pay pour le dernier paiement de l'utilisateur et active le PRO si « complete » (montant contrôlé). Le webhook reste le chemin principal ; à vérifier : adresse du webhook enregistrée côté Notch (mode sandbox) et événements cochés (payment.complete…).


## Lot duly-31 (16/11/2026) — Notch Pay sandbox : PRO confirmé via « Vérifier mon paiement »
- VALIDÉ (testé par le promoteur + vérifié en base) : paiement sandbox 2000 XAF « terminé » chez Notch → payment_intents « successful » (16/11 03:36 UTC) → compte passé PRO 30 jours, via l'action verify. Le chemin webhook reste NON confirmé (aucun POST reçu) : à tester avec un nouveau paiement après vérification de l'adresse du webhook dans Notch.
- Reste avant l'ouverture publique (live_enabled) : clés LIVE Notch (secrets), webhook confirmé, zone tarifaire non modifiable côté client, retrait des cartes d'information Orange/MTN/Stripe, test remboursement/échec.


## Lot duly-32 (16/11/2026) — Zone tarifaire côté serveur, cartes d'information
- notchpay-create v6 : la zone (local / international) est décidée par le serveur d'après le pays du profil (Cameroun, Gabon, Congo, Tchad, Centrafrique, Guinée équatoriale ou pays vide = local ; sinon international) ; le navigateur ne la choisit plus (seul le super admin peut la forcer pour tester). Écran PRO : sélecteur de zone visible du super admin seulement.
- Limite honnête : le pays du profil reste modifiable par l'utilisateur (nom, téléphone, pays, ville) ; contrôle de cohérence à renforcer avant l'ouverture publique (ex. pays figé après inscription, ou vérification du moyen de paiement).
- Cartes Orange/MTN/Stripe (demande manuelle) : affichées seulement tant que le paiement Notch n'est pas ouvert à l'utilisateur ; elles disparaîtront d'elles-mêmes à l'ouverture (live_enabled).


## Lot duly-33 / V4-6 (16/11/2026) — Pays figé
- Le pays du profil (qui décide la zone tarifaire PRO) n'est plus modifiable par l'utilisateur (droit UPDATE retiré, migration docs/migration_v4_6_pays_non_modifiable.sql, appliquée). Testé en base : pays refusé, ville acceptée. L'interface ne modifiait déjà pas le pays.
- Limite honnête : tous les comptes actuels sont « Cameroun » (valeur par défaut) ; l'inscription ne demande pas le pays. À faire avant l'ouverture à l'international : choix du pays à l'inscription.


## Lot duly-34 (18/12/2026) — Fiches maladies de la tomate + correctif mot de passe oublié
- DÉCISION promoteur (18/12) : paiement réel (clés Notch Pay) activé EN DERNIER, lancement commun avec Dorelle Stevia et les autres projets ; contrat d'interface avec le moteur financier CFE seulement après finalisation d'Agrivia.
- CONSTAT : la table plant_diseases était vide et aucun écran ne la lisait. Ajouts : nouvel écran « Fiches maladies » (menu Plus / barre latérale, producteurs et admins ; recherche + filtre par culture ; texte brut, aucun HTML injecté) dans src/diseases.tsx.
- Base (appliquée le 18/12, docs/migration_fiches_maladies_tomate.sql, idempotente) : 6 fiches de tomate — alternariose, septoriose, mildiou, nécrose apicale, flétrissement bactérien, flétrissement fusarien. TOUTES « NON VALIDÉES » (validated=false) : synthèses de fiches universitaires de vulgarisation, À VALIDER par le comité technique. Aucune dose ni marque de produit (la plateforme n'impose aucun produit).
- CORRECTIF (bogue réel trouvé par contrôle de types) : l'écran « Nouveau mot de passe » du lien « mot de passe oublié » (UpdatePassword) utilisait une variable `mode` inexistante → plantage à l'affichage. Corrigé (autoComplete="new-password").
- Contrôles : build Vite OK avec variables VITE_* (sans elles, le build écarte tout le code applicatif : normal) ; contrôle de types : aucune erreur dans diseases.tsx ; erreurs restantes = anciens avertissements de typage (prop key) sans effet à l'exécution.
- Limites honnêtes : écran non testé dans un navigateur par le promoteur ; fiches animales non faites ; fiches autres cultures (café, cacao, maïs, haricot, manioc, plantain…) à ajouter ; pas encore de lien depuis le diagnostic IA vers les fiches.
- À faire ensuite : tests utilisateur restants (Équipe, offres 3 photos, Comité), clé Anthropic (diagnostic IA) en fin de projet, purge de la démo, revue top 5 failles, refonte visuelle, paiement réel en dernier.


## Lot duly-35 (18/12/2026) — Fiches maladies et ravageurs, autres cultures
- Base (appliquée le 18/12, docs/migration_fiches_maladies_cultures.sql, idempotente) : 11 fiches ajoutées — tomate (mineuse Tuta absoluta, virus TYLCV), cacao (pourriture brune), café (rouille orangée, anthracnose des baies), maïs (chenille légionnaire d'automne, striure), manioc (mosaïque africaine, bactériose), plantain (cercosporiose noire, charançon noir). Total 17 fiches, TOUTES « NON VALIDÉES » (validated=false) : à valider par le comité technique.
- Aucune dose ni marque de produit ; sources de synthèse : FAO, IRD/IFCC, CIRAD, CTA/IITA, publications scientifiques.
- Aucun changement de code : l'écran « Fiches maladies » (lot 34) lit ces fiches. Noms de culture alignés sur la table crops (Tomate, Cacao, Café, Maïs, Manioc, Plantain) pour le filtre.
- Limites honnêtes : fiches animales non faites ; haricot, piment, pomme de terre, banane douce, etc. à ajouter ; pas encore de lien depuis le diagnostic IA vers les fiches ; cacao : mirides et pourriture noire non couverts.
- À faire ensuite : lot 36 (tests de droits par rôle et par écran).


## Lot duly-35b (18/12/2026) — Catalogue de cultures étendu + fiches culture + cultures personnalisées
- Base (appliquée le 18/12, docs/migration_catalogue_cultures_fiches.sql, idempotente) : catalogue passé de 79 à 162 cultures. Nouvelles catégories : Céréales (blé, orge, fonio, maïs doux, mil, sorgho, riz, maïs), Aromates/épices/plantes utiles (basilic, menthe, citronnelle, aloe vera, artemisia, neem, muscadier, giroflier…), Fourrages (brachiaria, herbe à éléphant, panicum, mucuna, leucaena). Ajouts : petit pois, pois mangetout, pois d'angole, haricot kilomètre, chou-fleur, brocoli, chou de Chine, melon, échalote, oignon vert, épinard, blette, chicorée, roquette, aubergine africaine, corète (folon), baselle, célosie, chayotte, margose, luffa, calebasse, courge musquée, bissap, tomate cerise, fraisier, vigne, pommier, pêcher, prunier, grenadier, tamarinier, jacquier, ramboutan, mangoustan, macadamia, dattier, tournesol, colza, ricin, bambou, raphia, eucalyptus, andok, pébé, aiélé, etc.
- Durées de cycle (cycle_days = jours de la plantation à la première récolte/production) corrigées pour 59 cultures qui étaient restées à la valeur par défaut de 90 jours (ex. manioc 365, palmier à huile 1095, ananas 540). TOUTES restent « indicatives » (cycle_verified=false), à confirmer par le comité. Cultures déjà « vérifiées » non touchées.
- Cultures personnalisées : quand un producteur saisit une culture absente de la liste, une demande est créée automatiquement (table crop_info_requests, déclencheur serveur). L'admin rédige la fiche dans Administration → « Fiches culture et demandes des producteurs » (table crop_sheets : en bref, climat/sol, plantation, fertilisation, entretien, maladies, récolte). La fiche s'affiche sur la page du champ (badge Validée / Non validée). Seul un membre du comité peut valider ; une fiche validée modifiée par un non-membre repasse en « non validée ». Testé en base (annulé) : demande créée, clôturée à la publication, validation refusée à un non-comité.
- Code : src/cropsheet.tsx (CropSheetCard, CropSheetsAdmin), main.tsx (import, groupes de catégories, carte sur la page champ, bloc admin).
- Limites honnêtes : aucune fiche culture rédigée pour l'instant (la table est vide : le champ affiche « pas encore disponible ») ; crop_guides est vide (rendement attendu par culture = prévision de volume non calculée) ; génération automatique par IA des fiches des cultures personnalisées : à brancher avec la clé Anthropic (fin de projet) ; avocat noté « cycle vérifié 180 jours » : valeur douteuse, à contrôler par le comité ; écran non testé dans un navigateur.
- À faire ensuite : rédiger les fiches des cultures principales (lot 35c), rendements indicatifs par culture (crop_guides), puis lot 36 (tests de droits).


## Lot duly-35c (18/12/2026) — Fiches culture des cultures principales
- Base (appliquée le 18/12, docs/migration_fiches_culture_principales.sql, idempotente, n'écrase jamais une fiche existante) : 12 fiches culture dans crop_sheets — tomate, piment, poivron, pastèque, oignon, chou, concombre, haricot vert, maïs, manioc, plantain, pomme de terre. TOUTES « NON VALIDÉES » (comité à valider). Affichées sur la page du champ (CropSheetCard).
- Sources de synthèse : fiches MINADER/PARPAC et IRAD (Cameroun), IITA, FAO, CIRAD. Seuls chiffres sourcés : écartement et fumure du maïs (fiche IRAD), lignes et buttages de la pomme de terre (fiche MINADER), récolte du manioc doux/amer, densités testées du plantain. Les autres espacements et durées sont des repères agronomiques courants, indicatifs. Aucune dose de produit phytosanitaire.
- NON FAIT volontairement : crop_guides (rendement attendu par culture, qui alimente la prévision de volume) — un chiffre faux fausserait les prévisions et les ventes groupées ; à fixer avec le comité ou avec des rendements observés. Aucun rendement inventé.
- À faire ensuite : fiches des ~150 autres cultures (par lots de 10-12, priorité arachide, niébé, igname, patate douce, banane douce, ananas, papayer, aubergine, carotte, laitue, gombo, café, cacao, palmier), puis lot 36 (tests de droits).


## Lot duly-36 (18/12/2026) — Tests de droits, partie 1 (fiches et cultures)
- Rapport : docs/RAPPORT_TESTS_DROITS_LOT36.md. Tous conformes sauf 1 faille corrigée : un ouvrier ou un acheteur pouvait créer une culture personnalisée (règle crops_insert_custom). Corrigé et retesté (docs/migration_v4_7_cultures_perso_producteur.sql, appliquée).
- Constat : le comité contient 3 comptes (super admin + 2 producteurs, sans doute des comptes de test) qui peuvent valider les fiches. À faire (promoteur) : nommer le vrai comité, retirer les autres.
- À faire : partie 2 (tests des autres tables sensibles par rôle), puis lot 37 (sécurité finale).
- Lot 36 partie 2 (18/12/2026) : grille de lecture (anonyme, acheteur, ouvrier, producteur) sur 43 tables, revue de 87 règles d'écriture, tentatives d'écriture chez autrui : aucune faille supplémentaire (rapport dans docs/RAPPORT_TESTS_DROITS_LOT36.md). Mineur, à décider : vitrine publique expose seller_id / farm_id / buyer_id (UUID) ; commission_config et pricing_config lisibles par les visiteurs.
- Prochain : lot 37 (sécurité finale : alertes du conseiller Supabase, revue des 5 failles, purge de la démo, comptes provisoires, Worker dulyahrovia).

## Lot duly-37 (18/12/2026) — Revue de sécurité (rapport docs/REVUE_5_FAILLES_LOT37.md)
- Conseiller Supabase : 3 alertes connues et acceptées (fonctions d'aide RLS, totaux coopérative publics, mots de passe compromis = plan Pro). Fonctions sensibles testées par rôle : toutes refusent.
- Top 5 : (1) comité = comptes de test, (2) démonstration à purger avant ouverture, (3) mots de passe compromis + mots de passe provisoires, (4) webhook Notch Pay jamais confirmé (live_enabled=false), (5) sauvegardes / SMTP / MFA admin / Worker dulyahrovia.
- Aucun changement de code ni de base dans ce lot. Actions du promoteur : nommer le comité, purger la démo en dernier, plan Pro.
- Suivant : lot 38 (refonte visuelle, identité Duly Agrivia, menu mobile).

## Lot duly-38b (18/12/2026) — Identité visuelle Duly Agrivia (PR #23, mise à jour avec main le soir du 18/12)
- Nouveau fichier src/identity.css, importé APRÈS styles.css (additif, aucun composant modifié) : palette « sillon et jeune pousse » (vert forêt, vert feuille, vert pousse, or de récolte, fond crème), logo jeune pousse (remplace la lettre D par CSS), menu latéral à motif de sillons, bandeau d'accueil, cartes chiffres à liseré, boutons, barre du bas mobile et feuille « Plus » redessinées, favicon SVG, theme-color et manifest mis à jour.
- CONSTAT : les écrans de connexion, de démarrage, de configuration et la vitrine publique (classes authpage, authvisual, authcard, splash) n'avaient AUCUN style dans styles.css : ils sont maintenant stylés.
- Contrôle : build Vite OK ; captures réelles de l'accueil producteur, de la vitrine publique et de la connexion en version ordinateur (1280 px) et mobile (390 px), avec un faux serveur de données (aucune donnée réelle).
- NON vérifié : écrans internes (Ma ferme, champ, marché, appels d'offres, coopérative, administration, comité) avec de vraies données ; contraste complet ; test sur le vrai téléphone du promoteur. Pas d'imagerie agricole photographique (aucune image externe, pour éviter tout droit d'auteur).
- Texte existant à valider par le promoteur : « DULYAGRIVIA • VIP » sur l'écran de connexion.
- À faire : retours du promoteur après test sur téléphone, puis lot 39 (décision phase 3) et lot 40 (lancement commun).

## Lot V4-7 + V4-8 (18/12/2026, branche duly-34-droits-donnees) — Faille invitations, droits sur les données, base restaurée
- Hébergement base : le plan gratuit Supabase n'autorise que 2 projets ACTIFS. AgroConnect avait été mis en pause (site hors service). Le 18/12 : agent-ao-express mis en pause, AgroConnect restauré (actif, données et 8 fonctions serveur vérifiées). footprob reste actif en attendant son déménagement ; agent-ao-express se restaure quand la place est libre.
- FAILLE CORRIGÉE (V4-7) : la politique worker_invites_code_check laissait un visiteur non connecté lire les codes d'invitation ouvrier. Supprimée ; l'inscription par code passe par handle_new_user (SECURITY DEFINER), testée.
- V4-8 : export des données (RPC export_my_data) et demandes de suppression (table account_requests, RLS) ; écrans : Profil > « Mes données personnelles », Administration > « Demandes de données et de suppression ». Migration docs/migration_v4_8_droits_donnees.sql (appliquée). Interface à confirmer à l'écran.
- Tests A/B réels sur 3 producteurs : docs/RAPPORT_TESTS_V4_7_V4_8.md (tous conformes après correction).
- Rapport d'écart FAIT / PARTIEL / BLOQUÉ : docs/RAPPORT_ECART_18-12-2026.md.
- BLOQUÉ : document du CFE (Corson Finance NG) introuvable ; à fournir par le promoteur avant tout raccordement.


## Lot duly-38 (18/12/2026) — Matières actives par maladie (sans marque, sans dose)
- DEMANDE promoteur : la plateforme ne vend aucun produit ; sur chaque fiche maladie, indiquer les MATIÈRES ACTIVES les plus efficaces, pas les marques.
- Base (appliquée, docs/migration_matieres_actives_maladies.sql, idempotente) : table disease_active_ingredients (rôle préventif/systémique/biologique, rang, groupe FRAC/IRAC, note de résistance, statut a_valider/valide/rejete), colonne plant_diseases.chemical_control (possible/aucune/non_renseigne), 12 matières actives ajoutées (statut légal NON vérifié), 35 liaisons sur 10 fiches. 7 fiches (virus, bactéries, nécrose apicale) = « aucune matière active ne guérit ».
- Sécurité : lecture par tout connecté, mais les matières « interdit » et les liaisons rejetées sont masquées ; écriture admin/comité ; passage « valide » réservé au comité (déclencheur dai_guard). Testé (annulé) : acheteur/ouvrier = lecture seule, 0 interdit visible, écriture refusée ; anonyme refusé.
- Écran : src/diseases.tsx, bloc « Matières actives possibles (indicatif) » ; boutons Valider/Rejeter pour le comité.
- Limites honnêtes : TOUT est « à valider » ; l'ordre d'efficacité est indicatif (connaissance agronomique générale FRAC/IRAC), à confirmer par le comité ; homologation au Cameroun non vérifiée ; aucune dose ; écran non testé dans un navigateur. Le comité = 3 comptes dont 2 producteurs de test (lot 36).


## Lot V4-9 (18/12/2026) — CFE côté Agrivia : journal des faits + envoi (ÉTEINT, appliqué)
- Lu : cahier des charges maître CFE V1.0 ; base du CFE (projet corson-finance-engine, organisation Dorelestvia). Contrat : docs/CFE_PROPOSITION_CONTRAT_INTERFACE_AGRIVIA.md.
- CFE : migration cfe_11 APPLIQUÉE le 18/12 (plateforme DULYAGRIVIA créée INACTIVE ; événements pro_payment_confirmed / pro_payment_refunded ; compte PRODUIT_ABONNEMENT_PRO). Testée en transaction annulée avant application.
- Agrivia : APPLIQUÉ le 18/12 à 20:50 (migration v4_9_journal_faits_cfe ; Edge Function cfe-sender v1 déployée, verify_jwt) après essai en transaction annulée (tous contrôles conformes : producteur 0 ligne, insertion/suppression/modification refusées, anonyme refusé, super admin voit le journal) : docs/migration_v4_9_journal_faits_cfe.sql (journal cfe_outbox en ajout seulement, interrupteur cfe_config.envoi_actif=false, déclencheur sur payment_intents), Edge Function supabase/functions/cfe-sender (super admin, signature HMAC « t=,v1= » compatible CFE vérifiée par calcul), carte « Envoi des faits financiers au CFE » dans l'administration.
- Limites honnêtes : fonction déployée mais NON testée en envoi réel (secrets absents, interrupteur éteint : elle répondrait « interrupteur_eteint » ou « not_configured ») ; secrets CFE_EVENTS_URL et CFE_SECRET_DULYAGRIVIA à créer par le promoteur (côté CFE : CFE_SECRET_DULYAGRIVIA identique) ; plateforme à activer côté CFE ; envoi manuel (bouton), pas d'envoi planifié ; paiements en euros rejetés par le CFE ; ventes et parrainage non couverts (décisions du promoteur en attente : modèle A/B, commission).
- Lot 38b, mise à jour du 18/12 (soir) : la branche identité a été fusionnée avec main (lots 34 à 37, matières actives, V4-9) ; seul CLAUDE.md était en conflit (les deux sections conservées). Build Vite revérifié après fusion : OK. Aucun autre changement de code.


## Lot duly-41 (18/12/2026) — Design CHOISI appliqué (docs/identity-styleguide.png)
- CONSTAT honnête : le lot 38b (identité « sillon et or ») ne reprenait PAS le design retenu à l'audit (styleguide AgroConnect 2.0 : palette #16A34A/#15803D/#F59E0B/#2563EB/#F3F4F6/#111827, police Poppins, grande carte verte « Prochaine récolte », cartes à visuel, icônes en traits fins) : il recolorait l'existant, d'où « pas de changement visible » (constaté par le promoteur sur capture, 18/12 21:19).
- Ajouts (additifs) : src/design-choisi.css (palette, Poppins, boutons plein/contour, carte verte, vitrine publique, états chargement/vide), src/icons.tsx (icônes SVG en traits fins qui remplacent les emojis de navigation ; illustrations vectorielles par catégorie d'intrant), dépendance @fontsource/poppins (police embarquée, aucun appel externe), main.tsx (imports, icônes dans barre latérale / barre du bas / menu Plus / cloche, carte « Prochaine récolte » avec jours en grand, illustration d'intrant à la place de la boîte unique, puces de la vitrine).
- Contrôle : build Vite OK ; capture réelle de la vitrine publique en 390 px (logo visible, barre du haut sans débordement, Poppins actif) ; correction de 2 défauts vus sur capture (logo vide, bouton coupé).
- NON vérifié : accueil producteur, Ma ferme, champ, marché, appels d'offres, admin avec données réelles ; test sur le téléphone du promoteur.
- Pas de photos : aucune banque libre de droits ici. Illustrations vectorielles à la place ; les vraies photos du promoteur (champs, cultures) remplaceront les illustrations. Cartes champ/culture avec visuel : à faire (lot 42), ainsi que illustrations des cultures du marché.


## Lot duly-42 (18/12/2026) — Illustrations de cultures et d'animaux (en attendant les vraies photos)
- DEMANDE promoteur (18/12, 21:34) : visuels attirants qui reflètent le projet, à remplacer progressivement par ses propres photos de champs, en choisissant quelle image va où.
- Fait : src/art.tsx = 22 illustrations de cultures (tomate, maïs, plantain, cacao, café, légumes feuilles, piment, pastèque, avocat, manioc, tubercules, pomme de terre, légumineuses, ananas, fruits, oignon, carotte, palmier, agrumes, aubergine, concombre, pousse par défaut) + 7 animaux (bovins, volaille, caprins, porcins, poisson, ovins, lapin), 100 % SVG intégré (aucun droit d'auteur). Reconnaissance par mots-clés du nom de culture (162 cultures du catalogue couvertes ou ramenées à « pousse »). Les anciennes tables cropEmoji / livestockEmoji de main.tsx renvoient maintenant ces illustrations : champs, offres du marché, appels d'offres, troupeaux, vitrine publique. Composant ArtPic prêt à afficher une PHOTO si elle est fournie (paramètre photo).
- Correctifs vus sur les captures du promoteur : formulaire « Exploitations » écrasé (compte super admin) ; carte « Prochaine récolte » affichait « 0 jours » pour une récolte déjà passée (affiche « ✓ à récolter »).
- Contrôle : build OK ; planche contact rendue dans un vrai navigateur (29 illustrations) vérifiée à l'œil.
- NON FAIT (lot 43) : choix des photos par le promoteur (écran admin « Images de l'application » : téléverser une photo par culture/animal/emplacement, stockage + table + droits admin). Tant que ce n'est pas fait, aucune photo réelle ne peut remplacer une illustration sans modifier le code.


## Lot duly-43 / V4-10 (18/12/2026) — « Images de l'application » : le promoteur choisit ses photos
- Base (APPLIQUÉE le 18/12, docs/migration_v4_10_images_application.sql) : table app_images (slot_key = group:<famille> ou crop:<culture>, storage_path), dépôt public app-images (3 Mo, JPEG/PNG/WebP). Lecture publique (la vitrine affiche les photos aux visiteurs) ; écriture réservée aux administrateurs (table ET dépôt). Testé en transaction annulée : super admin écrit ; producteur, acheteur : lecture seule, insert/update/delete/dépôt refusés ; anonyme : lecture seule ; clé invalide et chemin « .. » refusés. Après application : 7 profils, 49 paiements inchangés.
- Code : src/art.tsx (AppImagesProvider charge les photos une fois ; ArtPic affiche la photo de la culture précise, sinon de la famille, sinon l'illustration ; ART_GROUPS = 22 familles de cultures + 7 d'animaux), src/adminimages.tsx (Administration → « Images de l'application » : Choisir / Changer / Rétablir, culture précise prioritaire sur la famille, compression 1280 px JPEG 80 % côté téléphone, ménage de l'ancienne photo), main.tsx (fournisseur autour de l'application, bloc dans Administration), design-choisi.css.
- Contrôle : build OK ; parcours testé dans un vrai navigateur avec une fausse base (refus d'un fichier non image ; photo « Tomate » → « Tomate cerise » en hérite, « Maïs » inchangé ; photo pour une culture précise ; Rétablir supprime la bonne ligne ; aucune erreur de page) ; rendu mobile 390 px vérifié.
- NON vérifié : envoi réel vers le dépôt Supabase depuis un compte administrateur sur le site en ligne (à faire par le promoteur : Administration → Images de l'application → choisir une photo) ; photos prises par le téléphone (grandes) : compression prévue mais non testée sur le vrai appareil.
- Limites honnêtes : une seule photo par emplacement (pas de galerie) ; photos affichées partout où la culture apparaît, pas par champ individuel ; photo d'un champ précis (par exploitation) : possible plus tard (lot ultérieur).


## Lot duly-44 (18/12/2026) — Visuels sur l'accueil
- CONSTAT (capture du promoteur, 22:11) : l'accueil producteur n'avait AUCUNE image ; les illustrations du lot 42 n'étaient que dans les cartes champ, marché, appels d'offres. PR #29 (lot 43) fusionnée : l'outil « Images de l'application » est en ligne, mais aucune photo n'est encore choisie.
- Ajouts (additifs) : scène de champs (soleil, collines, sillons, jeunes pousses) dans le bandeau vert de TOUS les accueils (CSS, design-choisi.css) ; image de la culture dans la carte « Prochaine récolte » ; rangée « Mes champs » (jusqu'à 6, image de la culture, ouvre la page du champ) sur l'accueil producteur. Les photos choisies par l'administrateur remplacent les illustrations (ArtPic).
- Contrôle : build OK ; rendu vérifié dans un vrai navigateur (1100 px et 390 px) avec des données fictives. NON vérifié : accueil réel avec les vraies données du promoteur ; accueil éleveur/acheteur/ouvrier (seul le bandeau change).


## Lot duly-45 / V4-11 (18/12/2026) — Audit du cahier « Comité technique / Ma ferme » (version 18/10/2026)
- Cahier retrouvé et lu en entier (16 sections). Rapport complet : docs/AUDIT_CAHIER_COMITE_18-12-2026.md (FAIT / PARTIEL / ABSENT, plan de lots 46 à 50).
- 5 écarts corrigés : (1) règles de dose de démonstration de la tomate marquées « validée » donc sans avertissement à l'écran → avertissement DÉMO affiché pour toute règle de démo ; (2) message de sécurité officiel du cahier (§15) affiché quand aucune règle validée ne s'applique (4 calculateurs) ; (3) suppression d'un enregistrement validé interdite en base (migration V4-11, appliquée, testée en transaction annulée) : règles, conseils, fiches culture, fiches maladie, matières actives ; (4) surface en m² et hectares + avertissement de précision ; (5) prévisions étiquetées « estimation, non garantie ».
- Limites honnêtes : les 4 règles de démo restent en base (statut validée, is_demo) : à suspendre avant l'ouverture publique, décision du promoteur ; le comité reste composé de comptes de test ; écrans non testés avec de vraies données ; pas de préproduction séparée ; l'ouvrier voit encore tous les champs de la ferme (lot 47).
- Prochain : validation du plan par le promoteur, puis lot 46 (gouvernance des règles).


## Lot duly-46 / V4-12 (18/12/2026) — Gouvernance des règles (cahier comité §4, §5, §8, §15)
- Ordre laissé au jugement de l'ingénieur par le promoteur (18/12, 22:37) : lots 46 à 50 du plan docs/AUDIT_CAHIER_COMITE_18-12-2026.md (gouvernance, ouvrier restreint, Ma ferme, élevage, audit unifié).
- Base (APPLIQUÉE, docs/migration_v4_12_gouvernance_regles.sql) : statuts correction_demandee et obsolete ; rule_reviews (avis motivés + qualification + conflit d'intérêts, en ajout seulement) ; rule_test_cases (entrées, attendu, tolérance, obtenu) ; prochaine révision, stade, région, version précédente ; motif conservé dans governance_history. Règles serveur : validation impossible sans avis « approuvé » d'un AUTRE membre du comité que l'auteur, sans test réussi, sans date de révision, ou avec un refus en attente ; suspension / correction / obsolescence = motif obligatoire ; nouvelle version validée → ancienne suspendue automatiquement. Testé en transaction annulée (19 contrôles conformes) + test des droits par rôle (producteur : 0 ligne, écriture refusée ; anonyme refusé ; tests non modifiables après validation).
- Écran : src/rulegov.tsx (bouton « Revue et actions » sur chaque règle, Comité technique → Règles) : actions de statut avec motif, périmètre et date de révision, tests (comparaison automatique attendu / obtenu avec tolérance), avis, historique. Testé dans un vrai navigateur avec une fausse base (JSON invalide refusé, motif exigé, validation refusée sans test, avis puis validation acceptés).
- Limites honnêtes : « validée » et « publiée » sont fusionnés ; le résultat obtenu d'un test est saisi à la main (pas de moteur qui calcule seul) ; pas de notifications de revue ni de pièces jointes ; le comité reste composé de comptes de test (le contrôle « autre membre » est donc contournable avec 2 comptes d'une même personne) ; les 4 règles de démo de la tomate restent validées mais signalées DÉMO ; l'écran n'est pas testé avec de vraies données.
- Prochain : lot 47 (ouvrier limité à ses champs et tâches assignés ; coûts réservés au propriétaire).


## Lot duly-47 / V4-13 (18/12/2026) — L'ouvrier ne voit que ses champs ; coûts réservés au propriétaire
- Base (APPLIQUÉE, docs/migration_v4_13_ouvrier_champs_assignes.sql) : table worker_fields (le propriétaire coche les champs de chaque ouvrier) ; is_field_member = propriétaire, OU ouvrier de la ferme assigné au champ (case cochée ou tâche assignée) ; touche aussi travaux, diagnostics, prévisions et photos de diagnostic. Coûts : table treatment_costs (propriétaire/admin seulement) ; treatments.cost conservée mais forcée à null par déclencheur (aucune suppression de colonne).
- Testé en transaction annulée (14 contrôles conformes) : ouvrier 1 voit 1 champ sur 2 puis 2 après une tâche assignée ; ouvrier d'une autre ferme : 0 ; auto-assignation refusée ; mauvais couple ferme/champ et non-ouvrier refusés par le serveur ; coûts illisibles pour l'ouvrier et l'anonyme.
- Écran : Champ → Équipe → case « Accès à ce champ » par ouvrier (src/farmtools.tsx). Un nouvel ouvrier n'a accès à aucun champ tant que le propriétaire ne l'a pas coché ou qu'aucune tâche ne lui est assignée.
- Limites honnêtes : aucun écran de saisie des coûts n'existe encore (table prête pour le lot 48) ; l'ouvrier voit encore les produits/matériel de l'exploitation (farm_inputs) ; écran non testé sur le téléphone du promoteur ; test fait sur les 2 comptes ouvriers existants seulement.


## Correctif duly-47b (19/12/2026) — Bouton Waze (« Aller au champ »)
- CONSTAT (capture du promoteur, 03:45) : le bouton Waze ouvrait waze.com/ul et affichait « 403 Forbidden ». Corrigé : ouverture directe de l'appli Waze (waze://) ; si l'appli ne s'ouvre pas en 1,8 s, repli automatique sur l'itinéraire Google Maps.
- Limite honnête : testé à la compilation seulement ; le comportement dépend de la présence de l'appli Waze sur le téléphone (à confirmer par le promoteur).


## Lot duly-48 / V4-14 (19/12/2026) — Ma ferme : cycles, observations, stock, récoltes réelles, coûts (partie 1 : base ; partie 2 : écrans, voir plus bas)
- Base (APPLIQUÉE, docs/migration_v4_14_ma_ferme_cycles_stock_recoltes_couts.sql) : crop_cycles, field_observations, harvest_records (quantité récoltée + pertes + motif, pertes ≤ récolte), stock_movements (entrée/sortie/ajustement, historique en ajout seulement, stock jamais négatif), farm_costs (par catégorie, champ et cycle ; montants ≥ 0).
- Testé en transaction annulée (23 contrôles conformes) : cycle, récolte, pertes > récolte refusées, quantité négative refusée, champ d'une autre ferme refusé, stock 10 − 4 + 5 = 11, sortie > stock refusée, mouvements non modifiables ni supprimables, coûts illisibles pour l'ouvrier, observation ajoutée par l'ouvrier sur son champ seulement (pas au nom d'un autre), ouvrier d'une autre ferme et anonyme : 0 ligne.
- AUCUN ÉCRAN pour l'instant : ces tables ne sont pas encore branchées à l'interface (à ne pas présenter comme fonctionnel). Partie 2 : écrans Ma ferme (cycle, récolte réelle et pertes, stock, coûts, observations).
- Limite : le propriétaire peut encore modifier stock.quantity directement (règle historique) sans passer par un mouvement ; l'écran de la partie 2 passera toujours par les mouvements.


## Lot duly-48 partie 2 (19/12/2026) — Écrans Ma ferme (cycle, récoltes, observations, coûts, stock)
- Nouveau fichier src/fieldledger.tsx, branché dans la page Champ (farmtools.tsx, FieldTools) : onglet « 🌱 Cycle et récoltes » (tous les rôles ; propriétaire/admin gèrent cycle et récoltes, l'ouvrier ne peut qu'AJOUTER des observations) et onglet « 💰 Coûts et stock » (propriétaire/admin seulement : coûts par catégorie, coût par kg net récolté, produits en stock, mouvements entrée/sortie/ajustement avec stock jamais négatif).
- Contrôles à l'écran : pertes ≤ récolte, montants ≥ 0, quantité > 0, textes bornés ; textes affichés en texte brut (test : « <b> » saisi reste du texte). Confirmations avant terminer/abandonner un cycle et avant suppression.
- Testé dans un vrai navigateur avec une fausse base (390 px) : cycle, récolte 100 kg dont 20 de pertes (20 %, net 80 kg), refus pertes > récolte, observation vide refusée, coût négatif refusé, coût 48 000 → 600 FCFA/kg, stock 10 puis sortie 999 refusée puis sortie 4 → 6 kg, vue ouvrier sans formulaire de récolte, sans coûts, avec observation. BOGUE trouvé et corrigé pendant ce test : import de React manquant (l'onglet aurait planté).
- Limites honnêtes : jamais testé avec la vraie base depuis le téléphone du promoteur ; un seul cycle « en cours » par champ (voulu) ; le stock est au niveau de l'exploitation (vu depuis chaque champ) ; pas de graphiques ni d'export ; pas de lien automatique entre travaux et mouvements de stock (saisie manuelle) ; les coûts n'incluent pas encore les salaires calculés.
- Prochain : lot 49 (élevage : lots, mortalité, alimentation, vaccins, sans dosage).


## Lot duly-49 / V4-15 (19/12/2026) — Élevage : mouvements, mortalité, alimentation, vaccins et soins (sans dosage)
- Base (APPLIQUÉE, docs/migration_v4_15_elevage_lots_mortalite_alimentation_vaccins.sql) : herd_events (naissance, achat, vente, mortalité, abattage, autre sortie ; l'effectif du troupeau est mis à jour par le serveur, jamais négatif, historique non modifiable ni supprimable), herd_feedings (aliment, kg), herd_care (vaccin / vermifuge / soin, date, rappel). farm_id imposé par le serveur (non falsifiable). Aucune colonne de dose.
- Testé en transaction annulée (17 contrôles conformes) : 10−3=7, +5=12, vente de 99 refusée, quantité 0 / kg négatif / rappel avant l'acte refusés, modification et suppression des mouvements = 0 ligne, autre producteur : 0 ligne et écriture refusée, ouvrier : 0 ligne, anonyme refusé.
- Écran : src/herdledger.tsx, branché sous « Historique sanitaire » de la page Troupeau (HerdDetail) : effectif, mortalité en %, aliment donné, rappels à venir / en retard, 3 formulaires. Testé dans un vrai navigateur avec une fausse base (390 px) : refus vente > effectif, texte HTML reste du texte, rappels, suppression, 0 erreur de page.
- Limites honnêtes : jamais testé avec la vraie base depuis le téléphone ; l'ouvrier n'a aucun accès à l'élevage (herds propriétaire seulement) ; pas de lien alimentation ↔ stock ; pas de graphiques ni d'export ; pas de fiches maladies animales ; rappels affichés seulement à l'écran (pas de notification).
- Prochain : lot 50 (audit unifié, consentement de partage de position, durée des liens signés des photos).


## Lot duly-50 / V4-16 (19/12/2026) — Audit unifié, consentement de position, liens de photos
- Base (APPLIQUÉE, docs/migration_v4_16_audit_unifie.sql) : déclencheurs d'audit sur paiements (statut, montant), profils (rôle, abonnement, fin PRO), suppressions d'exploitations / champs / troupeaux / récoltes / coûts, accès champ des ouvriers, demandes de données, mouvements d'élevage. Détails avant/après, auteur = auth.uid(). Un échec d'audit ne bloque jamais l'opération (simple avertissement serveur).
- Testé en transaction annulée : mortalité journalisée, suppression de troupeau journalisée avec son nom, changement de plan journalisé (gratuit → pro), mise à jour sans changement = aucune ligne, super admin lit, producteur : 0 ligne, insertion refusée, modification et suppression = 0 ligne, anonyme refusé.
- Écran : Administration → « Journal d'audit » (src/adminaudit.tsx, 200 derniers événements, filtre, texte brut ; un admin simple ne voit rien, seul le super admin lit). Testé dans un vrai navigateur avec une fausse base.
- « Ma position » (carte générale et carte du champ) : demande de consentement avant le suivi GPS (« reste sur votre téléphone, non enregistrée »). Vérifié dans le code : aucune position n'est envoyée au serveur.
- Liens signés des photos de diagnostic : 1 h → 15 min.
- Limites honnêtes : l'audit ne couvre pas encore les lectures ni les modifications ordinaires (champs, tâches, marché) ; les anciennes actions (Edge Functions) gardent leur format ; pas d'export ni de purge du journal ; non testé sur le téléphone du promoteur.
- Prochain : lot 51 (tests de bout en bout, préparation de la mise en ligne).


## Lot duly-51 (19/12/2026) — Contrôles et guide de mise en ligne
- Conseiller de sécurité Supabase relu : aucune nouvelle alerte due aux lots 46 à 50 (alertes connues et acceptées seulement). Conseiller de performance : 18 index ajoutés (migration v4_17, appliquée) ; réécriture des règles RLS reportée (voir docs/RAPPORT_LOT51_CONTROLES_19-12-2026.md).
- Nouveau guide pas à pas : docs/GUIDE_MISE_EN_LIGNE.md (Cloudflare, Supabase, données, paiement réel en dernier, contrôles finaux, retour arrière).
- Constat capture du promoteur (04:58) : l'accueil s'affichait en « version ordinateur » (menu latéral et contenu coupé à droite) sur le téléphone : réglage « Site pour ordinateur » du navigateur ; la balise viewport du site est correcte.
- Prochain : tests de bout en bout par le promoteur des écrans livrés (lots 46 à 50), puis décisions en attente (règles de démo, comité, modèle A/B du CFE).


## Décisions du promoteur (19/12/2026, 05:43)
- Règles de démonstration de la tomate : SUSPENDUES en base (4 règles is_demo, motif enregistré). Elles ne s'appliquent plus ; les calculateurs affichent le message de sécurité tant qu'aucune règle validée n'existe.
- Comité technique : pas de nomination immédiate. Les membres s'inscriront sur le site, puis seront votés selon leurs compétences techniques ; constitution progressive. Les comptes de test restent au comité en attendant. À construire plus tard (lot dédié, sur accord) : candidature au comité + vote.
- Moteur financier (CFE) : choix du modèle A (paiement des ventes sur la plateforme) ou B (paiement direct, commission facturée) EN ATTENTE ; rappel du contenu fourni au promoteur le 19/12.


## Lot duly-52 / V4-18 (19/12/2026) — Ventes : deux modes de paiement en parallèle (décision du promoteur 05:50)
- Décision : modèle B (paiement direct au producteur, commission due) ET modèle A (paiement sur la plateforme) coexistent, par vente.
- Base (APPLIQUÉE, docs/migration_v4_18_ventes_deux_modes_paiement.sql) : sales.payment_mode (direct|plateforme), delivery_status (a_livrer|livree|recue|litige), commission_status (due|payee|retenue). Un vendeur ne peut créer qu'une vente « direct / commission due » ; seul l'admin positionne le mode plateforme ou règle la commission. Testé en transaction annulée : vendeur refusé sur plateforme et commission payée, acheteur lit mais ne modifie pas, statut invalide refusé, admin OK.
- Écran « Mes ventes » : affiche le mode et l'état de la commission.
- NON FAIT : mode plateforme réellement utilisable (paiement en ligne des ventes, reversement, litiges) = en dernier avec les clés Notch Pay live et la validation juridique ; faits de vente vers le CFE (désactivés) ; taux 7 % à confirmer.
- Diagnostic IA : fonction diagnose-image prête, attend le secret ANTHROPIC_API_KEY (à créer par le promoteur dans Supabase > Edge Functions > Secrets).


## Lot duly-53 (19/12/2026) — Lecture à voix haute (bouton audio)
- ORIGINE : rapport d'audit du 14/11 (ouvriers peu alphabétisés : pictogrammes, voix, langues locales). Demande du promoteur le 19/12.
- Ajout : src/speak.tsx (synthèse vocale du téléphone, aucune clé ni service externe, rien n'est envoyé). Bouton rond « 🔊 Écouter » sur chaque écran (lit le contenu affiché ; s'arrête au changement d'écran) + bouton « 🔊 Écouter » sur le résultat du diagnostic IA.
- Testé dans un vrai navigateur avec une voix simulée : bon texte envoyé, arrêt/fin gérés, 0 erreur. NON testé : voix réelle du téléphone du promoteur (dépend des voix françaises installées sur Android).
- Limites honnêtes : français seulement (pas de langues locales camerounaises) ; pas de saisie vocale des remarques (à faire) ; lit tout l'écran, pas une zone choisie.


## État au 20/12/2026 — Clés et e-mails
- VALIDÉ (testé par le promoteur, 22:07) : e-mails d'authentification via Brevo (SMTP personnalisé Supabase) : « Mot de passe oublié » reçu. Cause du premier échec : identifiants SMTP refusés (erreur 535), corrigée par une nouvelle clé SMTP.
- Clé Anthropic (ANTHROPIC_API_KEY) créée par le promoteur ; essai du diagnostic IA avec une vraie photo : À CONFIRMER (aucun appel dans les journaux au 20/12 10:00). Le crédit du compte Anthropic doit être approvisionné.
- Lots 51, 52 et 53 fusionnés dans main (PR 37 à 40).
- Reste (promoteur) : secrets CFE, supprimer Worker dulyahrovia, mots de passe provisoires, MFA admin, CGU/confidentialité, photos (Images de l'application), purge de la démo en dernier, clés Notch Pay réelles en dernier.


## Lot duly-55 (20/12/2026) — Dictée vocale des remarques
- Ajout : DictateButton (src/speak.tsx), bouton « 🎤 Dicter » sous les champs de remarque : fin de tâche de l'ouvrier, remarque du diagnostic IA, observation du champ (fieldledger.tsx). Français (fr-FR), le texte dicté s'ajoute au texte existant, limites de longueur respectées ; le bouton n'apparaît que si le navigateur gère la reconnaissance vocale.
- Testé dans un vrai navigateur avec une reconnaissance simulée : texte ajouté correctement. NON testé : vrai micro du téléphone du promoteur.
- Limites honnêtes : sur Chrome Android, l'audio est traité par le service vocal de Google (pas par DulyAgrivia, rien n'est enregistré chez nous) ; nécessite Internet et l'autorisation du micro ; français seulement ; une phrase à la fois.
- E-mails : modèles français (mot de passe oublié, inscription, invitation, changement d'adresse) fournis au promoteur, à coller dans Supabase > Authentication > Emails > Templates (non modifiables par Claude) ; fait par le promoteur le 20/12 (« tout est ok »).


## Correctif duly-56 (20/12/2026) — Micro sur toutes les remarques
- CONSTAT (capture du promoteur, 22:59) : le bouton « 🎤 Dicter » n'existait que sous « Ce que vous avez constaté » ; le champ « Remarque » du cycle n'en avait pas. Ajouté sous toutes les remarques : cycle, récolte, observation, travaux (2), alimentation et soins du troupeau. Bouton « Écouter » rendu plus petit et plus transparent (il masquait du texte).
- NON testé : vrai micro du téléphone.


## Correctif duly-57 (21/12/2026) — Micro : demande d'autorisation et messages précis
- CONSTAT (capture du promoteur, 05:10) : « Dicter » affichait « Micro refusé » sans jamais montrer la fenêtre d'autorisation ; « Écouter » (voix) fonctionnait. Le code d'erreur « not-allowed » regroupait plusieurs causes.
- Corrigé (src/speak.tsx) : le bouton demande d'abord l'autorisation du micro (getUserMedia) pour faire apparaître la fenêtre du navigateur ; messages distincts : micro bloqué pour le site (avec le chemin cadenas > Autorisations > Micro), service vocal Google indisponible, aucun micro, micro occupé, pas d'Internet.
- NON testé sur le vrai téléphone. Si le micro du site a été refusé auparavant, il faut l'autoriser à la main dans les réglages du site.


## Correctif duly-58 (21/12/2026) — VRAIE cause du micro bloqué
- CAUSE : public/_headers contenait `Permissions-Policy: microphone=()` (micro interdit à tous, y compris au site lui-même) : Chrome refusait le micro sans jamais afficher la fenêtre d'autorisation, malgré les bons réglages Android et Chrome du promoteur (captures 05:27 et 05:36).
- Corrigé : `microphone=(self)` (le site seul peut demander le micro ; aucun site tiers). Caméra et position inchangées, paiement toujours interdit.
- NON testé sur le téléphone : à confirmer après mise en ligne (la fenêtre « Autoriser le micro » doit apparaître).


## Lot duly-59 (21/12/2026) — Garde-fou contre le décalage latéral
- VALIDÉ (promoteur, 06:20) : la dictée vocale fonctionne sur son téléphone (texte « bonjour bonjour… » écrit dans la remarque). Cause réelle du blocage : Permissions-Policy microphone=() (lot 58).
- CONSTAT (même capture) : page décalée, bord droit coupé. Cause exacte non reproduite. Garde-fou additif dans design-choisi.css : html/body sans défilement latéral, .content borné à la largeur de l'écran. À confirmer sur le téléphone ; si le décalage revient, relever l'écran concerné.


## Lot duly-60 (21/12/2026) — Fiches culture, lot 2
- Base (APPLIQUÉE le 21/12, docs/migration_fiches_culture_lot2.sql, idempotente, n'écrase aucune fiche) : 12 fiches ajoutées dans crop_sheets — arachide, niébé, igname, patate douce, banane douce, ananas, papayer, aubergine, carotte, laitue, gombo, soja. Total 24 fiches, TOUTES « NON VALIDÉES » (vérifié en base : 0 validée). Affichées sur la page du champ (CropSheetCard), aucun changement de code.
- Sources : connaissances agronomiques générales (IITA, FAO, CIRAD, vulgarisation), SANS chiffre sourcé précisément : espacements et durées = repères indicatifs. Aucune dose de produit, aucun rendement.
- À faire ensuite : cultures pérennes (café, cacao, palmier à huile) et autres cultures du catalogue (≈ 125 restantes), validation par le comité.


## Lot duly-62 (21/12/2026) — Fiches culture : le catalogue est complet (162 / 162)
- DEMANDE promoteur (21/12, 06:45) : que tout soit en place pour que le comité n'ait qu'à examiner et valider.
- Base (APPLIQUÉE le 21/12, 6 migrations : fiches_culture_lot4 à lot9) : 130 fiches ajoutées (céréales, fourrages, fruitiers, maraîchers, vivriers, rente, forestiers, épices). Contrôle en base : 162 cultures, 162 fiches, 0 validée, 0 fiche incomplète (7 rubriques remplies), 0 culture sans fiche. Export de contrôle : docs/migration_fiches_culture_complet_instantane.sql.
- Recherches : sources consultées sur anacardier (CIRAD/FIRCA/INRAB), hévéa (CIRAD/IRCA, FIRCA), okok/Gnetum (FAO, CIFOR-ICRAF, bouturage), njansang (CIFOR-ICRAF). Le reste : connaissances agronomiques générales (IITA, FAO, CIRAD).
- Limites honnêtes : TOUTES « non validées » ; écartements = repères indicatifs, aucune dose de produit, aucun rendement (crop_guides toujours vide : volontaire) ; fiches « Légumes » = fiche générique ; fiches des espèces forestières peu documentées (aiélé, pébé, bitter kola) disent « peu de références locales » ; écran non revérifié dans un navigateur.
- À faire : fiches maladies des autres cultures (17 fiches pour 6 cultures seulement), rendements avec le comité, validation par le comité.
- Fiches maladies (même lot, appliquées le 21/12, instantané : docs/migration_fiches_maladies_instantane.sql) : 27 fiches ajoutées, total 44 pour 25 cultures (pomme de terre, piment, haricot, oignon, chou, concombre, pastèque, arachide, niébé, igname, patate douce, ananas, papayer, aubergine, riz, cacao, oranger, manguier, avocat, gombo en plus des 6 précédentes). 0 validée, aucune dose ni marque. Limites : textes courts, matières actives non rattachées (à faire avec le comité) ; ~137 cultures sans fiche maladie.

## Lot duly-61 (21/12/2026) — Fiches culture, lot 3 (pérennes et fruitiers)
- Base (APPLIQUÉE le 21/12, docs/migration_fiches_culture_lot3.sql, idempotente) : 8 fiches ajoutées — café, cacao, palmier à huile, avocat, manguier, oranger, sésame, stévia. Total 32 fiches, TOUTES « NON VALIDÉES » (vérifié : 0 validée). Aucun changement de code.
- Chiffres indicatifs, sans dose de produit ni rendement. Stévia : peu de références locales, la fiche le dit.
- À faire ensuite : autres fruitiers et cultures de rente du catalogue (≈ 90 sans fiche), validation par le comité.


## Lot duly-63 (21/12/2026) — Fiches maladies animales
- Base (APPLIQUÉE le 21/12, docs/migration_fiches_maladies_animales.sql) : colonne plant_diseases.sector (agriculture | elevage) ; 13 fiches élevage (bovins : fièvre aphteuse, trypanosomose, tiques ; volaille : Newcastle, Gumboro, coccidiose, variole aviaire ; caprins : PPR, parasites ; porcins : peste porcine africaine, parasites ; aquaculture : qualité de l'eau, maladies bactériennes/parasites). TOUTES « NON VALIDÉES » ; aucun médicament, aucune dose ; renvoi systématique au vétérinaire ; maladies à déclaration obligatoire signalées.
- Écran : src/diseases.tsx lit les fiches selon le secteur (Élevage = fiches animales, plus de message « à venir ») ; bloc « matières actives » réservé à l'agriculture. Build OK ; non testé dans un navigateur ni sur le téléphone.
- Limites honnêtes : 13 fiches seulement (pas d'ovins, de lapins) ; textes courts ; à valider par le comité (vétérinaire à inclure).


## Lot duly-64 / V4-19 (21/12/2026) — File de revue du comité technique
- DEMANDE promoteur (21/12, 08:00) : que tout soit en place pour que le comité n'ait qu'à examiner, valider ou invalider.
- CONSTAT : seul un administrateur pouvait écrire dans les fiches culture, fiches maladies et cycles ; un vrai membre du comité non administrateur n'aurait rien pu valider.
- Base (APPLIQUÉE le 21/12, docs/migration_v4_19_revue_comite.sql) : table content_reviews (journal des décisions, ajout seulement, lisible par admin/comité, motif obligatoire pour correction ou refus) ; fonctions committee_review (valider / demander une correction / refuser, jusqu'à 200 éléments) et committee_set_cycle (corriger et confirmer une durée de cycle), réservées aux membres du comité. Testé en transaction annulée (15 contrôles conformes) : producteur, acheteur, anonyme refusés ; refus sans motif refusé ; journal ni modifiable ni supprimable ; plus de 200 éléments refusé ; cycle 0 refusé.
- Écran : Comité technique → onglet « Revue » (src/committeereview.tsx) : fiches culture (162), fiches maladies (79), matières actives (35 liaisons), durées de cycle (154 à confirmer) ; filtres À examiner / Validés / Tous, recherche, catégorie ; cases à cocher et validation groupée ; dernière décision affichée. Testé dans un vrai navigateur (390 px) avec une fausse base : motif exigé, texte brut, validation, cycle 0 refusé, 0 erreur.
- DÉCISION HONNÊTE : rien n'est marqué « validé » en base. Toutes les fiches restent « non validées » tant que le comité ne les a pas examinées ; les contourner serait faux et le serveur l'interdit. Tout est prêt pour que le comité n'ait que des clics à faire.
- Limites : écran non testé avec la vraie base ni sur le téléphone ; le comité reste composé de 3 comptes de test ; pas encore d'écran de candidature et de vote ; rendements (crop_guides) toujours vides, à fixer par le comité.


## Lot duly-65 / V4-20 (21/12/2026) — Candidature au comité et vote des membres
- DEMANDE promoteur (19/12) puis ACCORD (21/12, « Oui ») : les membres s'inscrivent sur le site, puis sont votés selon leurs compétences techniques.
- Base (APPLIQUÉE le 21/12, docs/migration_v4_20_candidature_vote_comite.sql) : tables committee_candidates et committee_votes (aucune écriture directe, tout passe par les fonctions committee_apply / committee_withdraw / committee_vote / committee_close). Règles serveur : seul un producteur candidate (pas déjà membre, une seule candidature en cours, textes 20 à 1500 caractères, domaine de compétence parmi 7) ; seul un membre vote, une fois, jamais pour lui-même ; le super administrateur clôture ; ACCEPTÉ si « pour » > moitié des membres (les abstentions comptent comme non) ; clôture possible seulement si majorité atteinte, refus certain, tous ont voté ou 14 jours écoulés ; comité vide = le super admin peut amorcer ; maximum 15 membres ; décision journalisée dans audit_logs. Le candidat ne voit pas les votes.
- Testé en transaction annulée (24 contrôles conformes) : acheteur et anonyme refusés, textes courts et domaine inconnu refusés, double candidature refusée, retrait, écriture directe refusée, double vote refusé, membre ne clôture pas, clôture trop tôt refusée (1 pour sur 3), clôture acceptée avec ajout au comité, re-clôture refusée, audit écrit, déjà membre ne candidate pas.
- Écrans : Profil (producteur) → carte « Comité technique » : poser / retirer sa candidature (src/committeevote.tsx, CandidacyCard) ; Comité technique → onglet « Candidatures » : détails, votes pour / contre / abstention avec commentaire, résultat, bouton « Clôturer le vote » (super admin). Testé dans un vrai navigateur (390 px) avec une fausse base : texte trop court refusé, texte HTML reste du texte, vote, clôture refusée avec message, retrait, 0 erreur.
- Limites honnêtes : écrans non testés avec la vraie base ni sur le téléphone ; le comité actuel = 3 comptes de test (la majorité = 2 votes « pour » de ces comptes) ; pas de notification au candidat ni aux membres (à consulter à l'écran) ; pas de justificatif joint (diplômes) ; le super administrateur clôture à la main (pas de clôture automatique).


## Lot duly-66 (21/12/2026) — Fiches maladies, lot 5 (76 fiches)
- Base (APPLIQUÉE le 21/12, instantané docs/migration_fiches_maladies_lot5.sql, idempotent) : 76 fiches maladies/ravageurs ajoutées (75 cultures nouvellement couvertes : 119 → 44 sans fiche) (crucifères : teigne, altises, hernie ; cucurbitacées : oïdium ; betterave/blette, épinard, poireau, échalote/oignon vert, céleri ; légumes-feuilles : fonte des semis ; solanacées : flétrissement bactérien, mildiou ; céréales ; fruitiers : anthracnose, gommose des agrumes, vigne, pommier, pêcher, fruit de la passion, jacquier, framboisier ; rente : coton, canne, thé, tournesol, colza, tabac, poivre, vanille, curcuma, karité, stévia ; vivriers : légumineuses, taro, macabo ; aromates ; eucalyptus, leucaena). Total fiches agriculture : 142, TOUTES « NON VALIDÉES » (0 validée). Aucune dose, aucun produit imposé.
- 44 cultures n'ont toujours AUCUNE fiche maladie, volontairement : espèces forestières et peu documentées (aiélé, andok, bitter kola, ndolé, njansang, okok, pébé, kola, raphia, bambou), cultures marginales (aneth, fenouil, ciboulette, cannelier, giroflier, muscadier, neem, artemisia, moringa, ricin, dattier, figuier, grenadier, letchi, macadamia, mangoustan, ramboutan, tamarinier, physalis, prunier, carambolier, safoutier), fourrages (brachiaria, herbe à éléphant, mucuna, panicum), fonio, dolique, égousi, souchet, chayotte, chicorée, bissap, « Légumes ». Inventer des fiches sans référence serait faux.
- Limites honnêtes : textes courts et génériques par groupe de culture (un même texte sert plusieurs cultures d'une famille) ; matières actives non rattachées (avec le comité) ; non testé sur le téléphone ; fiches à valider par le comité (agronome et phytopathologiste).


## Lot duly-67 (21/12/2026) — Ovins et lapins : espèces + fiches maladies animales
- Base (APPLIQUÉE le 21/12, docs/migration_fiches_maladies_ovins_lapins.sql, idempotente) : 2 espèces ajoutées dans livestock_types (Ovins 150 j, Lapins 31 j ; cycles indicatifs) et 10 fiches élevage — ovins (PPR, vers gastro-intestinaux, piétin, gale et poux, maladies respiratoires), lapins (coccidiose, pasteurellose, gale des oreilles, diarrhées, maladie hémorragique virale). Total fiches élevage : 23 pour 7 espèces, TOUTES « NON VALIDÉES » (0 validée, vérifié en base). Aucun médicament, aucune dose ; renvoi au vétérinaire ; maladies à déclaration signalées.
- Aucun changement de code (l'écran Fiches maladies lit le secteur élevage ; les illustrations ovin/lapin existaient déjà dans art.tsx). Les nouvelles espèces apparaissent aussi dans les listes de troupeaux, marché et coopérative.
- Limites honnêtes : textes courts ; cycles des 2 espèces à confirmer par le comité ; non testé sur le téléphone ; à valider par le comité (vétérinaire à inclure).
- Reste : rattacher les matières actives aux fiches des cultures (avec le comité), fiches pour les 44 cultures sans fiche maladie (référence sérieuse requise).


## Lot duly-68 (21/12/2026) — Matières actives rattachées aux fiches maladies (lot 2)
- Base (APPLIQUÉE le 21/12, docs/migration_matieres_actives_fiches_lot2.sql, idempotente ; essai à blanc avant application) : 202 liaisons ajoutées dans disease_active_ingredients, TOUTES « a_valider » (total 237 liaisons sur 68 fiches ; 0 liaison validée, 0 matière interdite). Familles couvertes : mildiou, oïdium, rouille, anthracnose, cercosporiose, alternariose/septoriose, tavelure, pyriculariose, gommose, teigne des crucifères, chenille légionnaire. Même matières et même logique que les fiches de tomate (lot 38) : contact préventif puis systémique, groupes FRAC/IRAC, note de résistance ; aucune dose, aucune marque.
- chemical_control : 68 fiches « possible » ; 25 fiches « aucune » (virus, flétrissements, bactérioses, fusarioses, Panama, greening : aucune matière active ne guérit) ; 49 fiches restent « non renseigné » (pas d'avis sérieux : pucerons, altises, mirides, pourritures, nématodes, fiches basilic/coriandre/stévia, etc.).
- Limites honnêtes : ordre d'efficacité INDICATIF ; homologation au Cameroun et délais avant récolte NON vérifiés ; choix de matières limité au catalogue existant (pas de soufre, tricyclazole, etc.) ; mêmes matières pour toutes les cultures d'une famille de maladie (à affiner par culture avec le comité) ; non testé sur le téléphone ; apparaissent dans Comité → Revue → « Matières actives » (à examiner).


## Lot duly-69 (21/12/2026) — Guide du comité (docs/GUIDE_COMITE_REVUE.md)
- Guide d'examen pour le comité : où cliquer, quantités à examiner (relevées en base), ordre conseillé, points de vigilance (matières actives, fiches génériques, élevage avec vétérinaire, rendements non inventés), règles appliquées par le serveur, limites.
- CONSTAT en base (21/12, 08:24 locale) : 1 fiche culture validée = TOMATE, par le super admin (compte membre du comité) depuis Comité → Revue ; décision journalisée dans content_reviews. C'est la première utilisation réelle de l'écran Revue (validation légitime). Autres fiches : 0 validée. Aucun changement de code ni de base dans ce lot.


## Lot duly-70 (21/12/2026) — Fiches maladies, lot 6 (35 fiches, 28 cultures)
- DEMANDE promoteur (21/12, 08:53) : ajouter les fiches maladies pour les cultures encore sans fiche.
- Base (APPLIQUÉE le 21/12, docs/migration_fiches_maladies_lot6.sql, idempotente) : 35 fiches pour 28 cultures — moringa, neem, ricin, dattier (bayoud, cochenille), figuier, grenadier, letchi, ramboutan, mangoustan, macadamia, giroflier, kola (charançons), ciboulette, aneth, fenouil, brachiaria et panicum (cercopes), herbe à éléphant (charbon), dolique (Maruca), chayotte, chicorée, bissap (nématodes, pourriture du collet), physalis, prunier, carambolier (mouches des fruits), tamarinier (bruches), fonio, artemisia. Total fiches agriculture : 177, TOUTES « NON VALIDÉES » (0 validée). Aucune dose, aucun produit imposé, chemical_control « non renseigné ».
- Recherche web faite avant rédaction : aucun résultat exploitable pour ces cultures ; les fiches reposent sur des connaissances agronomiques générales et le disent dans le champ source (« références locales limitées »).
- 16 cultures restent SANS fiche, volontairement (pas de référence sérieuse) : aiélé, andok, bambou, bitter kola, cannelier, égousi, « Légumes », mucuna, muscadier, ndolé, njansang, okok, pébé, raphia, safoutier, souchet.
- Limites honnêtes : textes courts ; fiches fonio et artemisia les moins documentées ; mangoustan = problème surtout physiologique ; aucun test sur téléphone ; à valider par le comité (agronome et phytopathologiste). Guide du comité mis à jour (177 fiches ; 16 cultures sans fiche).


## Lot duly-71 / V4-21 (21/12/2026) — Revue de sécurité des écrans du comité
- Rapport : docs/REVUE_SECURITE_COMITE_LOT71.md. Fonctions et écrans conformes (pas d'injection HTML, anonyme refusé, rôles contrôlés).
- FAILLE LATENTE CORRIGÉE (appliquée en base) : tout administrateur pouvait écrire dans committee_members (contournement du vote). Désormais super admin seulement + plafond 15 par déclencheur (docs/migration_v4_21_comite_membres_super_admin.sql).
- Limites : vérifié par relecture (pas de compte admin simple pour simuler) ; comité = comptes de test.
- Complément lot 71 : Edge Function committee-members déployée v10 : réservée au super admin (avant : admin simple aussi) + mot de passe provisoire avec symbole (la v9 en ligne l'avait encore sans symbole : la création d'un membre du comité aurait échoué). Non testée en envoi réel depuis l'écran.


## Lot duly-72 (21/12/2026) — Fonctions serveur remises à niveau avec le dépôt
- CONSTAT : 3 Edge Functions en ligne avaient encore l'ancien générateur de mot de passe provisoire (lettres + « - » + chiffres) : committee-members v9, reset-worker-password v9, create-worker v10. Redéployées avec le générateur du dépôt qui garantit minuscule + majuscule + chiffre + symbole : committee-members v10, reset-worker-password v10, create-worker v11.
- CORRECTION HONNÊTE : j'avais écrit dans le complément du lot 71 que l'ancienne version « aurait fait échouer » la création d'un membre. C'est exagéré : l'ancien mot de passe contenait déjà « - » et des chiffres ; il n'échouait que dans de rares cas (toutes les lettres de même casse, environ 1 fois sur 500). Le correctif rend la règle certaine, sans plus.
- admin-create-producer (v11), cfe-sender, notchpay-*, diagnose-image, admin-manage-account : non modifiés dans ce lot. Aucun test d'envoi réel (créer un compte en ferait un vrai).


## Lot duly-73 (21/12/2026) — Écrans du comité à 390 px
- Contrôle dans un vrai navigateur (390 px, fausse base) des écrans Profil → carte Comité, Comité → Candidatures et Comité → Revue, avec textes longs et du HTML saisi : aucun débordement latéral (seuls les onglets défilants dépassent, voulu) ; textes affichés en texte brut ; noms longs à la ligne ; 0 erreur de page.
- Défaut corrigé : le champ « Motif » de la Revue était écrasé à côté de son intitulé ; il occupe maintenant toute la largeur (src/committeereview.tsx).
- Limites : fausse base, pas la vraie ; non testé sur le téléphone du promoteur ; la validation « texte trop court » de la candidature n'a pas été rejouée (testée au lot 65).


## Lot duly-74 (21/12/2026) — Diagnostic IA : fiches de la bibliothèque liées au résultat
- CONTEXTE promoteur (21/12, 09:25) : la clé Anthropic est créée et copiée dans les secrets Supabase ; seul le CRÉDIT du compte Anthropic reste à acheter. Aucun changement de code nécessaire de ce côté ; l'essai réel du diagnostic reste À CONFIRMER après l'achat du crédit.
- Ajout (additif, src/diseases.tsx + une ligne dans main.tsx) : sous un résultat du diagnostic IA, le composant RelatedSheets propose jusqu'à 3 fiches maladies correspondantes (rapprochement par mots du nom de la maladie, sans accents, mots vides ignorés ; secteur agriculture ou élevage). Texte brut, lecture seule, badge Validée / Non validée, mention « vérifiez que la fiche correspond ». Aucun résultat = rien n'est affiché.
- Testé : fonction de classement sur 8 libellés (mildiou de la tomate → Tomate en premier, puis Pomme de terre ; « Carence en azote » et « Feuilles de tomate saines » → aucune fiche) ; build OK ; aucune erreur de type dans diseases.tsx.
- Limites honnêtes : rapprochement par le NOM seulement (pas de compréhension de l'image) ; si l'IA écrit un nom très différent de celui de la fiche, rien ne s'affiche ; non testé avec un vrai résultat IA (crédit manquant) ni sur le téléphone.


## Lot duly-75 (21/12/2026) — Contrôle d'affichage du lot 74 + contrôle de santé
- Lot 74 testé dans un vrai navigateur (390 px, fausse base) : 2 fiches proposées pour « Mildiou probable de la tomate » (Tomate Validée, Pomme de terre Non validée), dépliage OK, texte « <b> » saisi reste du texte (0 balise réelle), « Carence en azote » et erreur de lecture = rien d'affiché, 0 erreur de page. Le seul 414 px relevé venait des marges de la page de test.


## Lot duly-76 / V4-22 (21/12/2026) — Notifications du comité technique
- Base (APPLIQUÉE le 21/12 ~10:35, docs/migration_v4_22_notifications_comite.sql) : déclencheur trg_committee_notify_candidacy sur committee_candidates. Dépôt d'une candidature → une notification à chaque membre du comité (sauf le candidat) ; décision « accepté » ou « refusé » → une notification au candidat, RÉSULTAT SEULEMENT (ni votes ni commentaires) ; retrait = aucune notification. Un échec de notification ne bloque jamais la candidature ni la clôture (avertissement serveur). Fonction non appelable de l'extérieur (anon et connectés : refusé). Les notifications s'affichent dans la cloche existante.
- Testé en transaction annulée sur la vraie base (3 membres) : dépôt = 3 notifications, 0 pour le candidat ; refus = 1 pour le candidat ; retrait = 0 de plus. Après application : déclencheur présent (1), droits d'exécution retirés, 0 candidature et 0 notification de test.
- NOTE d'application : apply_migration a expiré deux fois (la demande de confirmation de Supabase, probablement due à la ligne « drop trigger if exists », n'a pas reçu de réponse à temps) ; appliqué avec execute_sql sans cette ligne (aucun déclencheur n'existait). La migration n'apparaît donc PAS dans la liste des migrations Supabase ; le fichier du dépôt fait foi (idempotent).
- Limites honnêtes : pas de notification push ni e-mail (cloche seulement) ; pas de notification lors d'un vote individuel ; non testé avec une vraie candidature depuis l'écran ni sur le téléphone.


## Lot duly-77 (21/12/2026) — Revue des 5 points de sécurité mise à jour
- Rapport : docs/REVUE_5_FAILLES_LOT77.md (remplace l'état du lot 37). Chiffres relevés en base le 21/12 : comité 3 comptes (test), 1 fiche culture validée (tomate), 0 fiche maladie validée, démonstration présente (36 lignes réparties sur 10 tables), paiement simulé / paiement réel / envoi CFE tous ÉTEINTS, 8 comptes dont 1 avec mot de passe provisoire à changer.
- Aucun changement de code ni de base. Journaux d'erreurs du serveur non relus (requête non aboutie) : aucun constat affirmé.


## Lot duly-78 (21/12/2026) — Démonstration purgée, relecture du cahier, état du raccordement CFE
- DEMANDE promoteur (21/12, 10:47) : relire le dernier cahier (design), purger la démonstration, brancher le site sur le CFE ; seules attendent la clé/crédit Anthropic et les clés Notch Pay.
- Cahier DulyAgrivia 2.1 + maquette relus (docs/*.docx) : le design demandé = « moderne, fortement visuel, photos/icônes de cultures, cartes, indicateurs » ; couleur et logo « à fixer avec l'identité finale ». Rien de nouveau à construire : couvert par les lots 41 à 44 (palette, Poppins, icônes, illustrations, photos choisies par l'admin). Le contrat CFE (docs/CFE_PROPOSITION_CONTRAT_INTERFACE_AGRIVIA.md) ne parle pas de design.
- PURGE FAITE en base (essai à blanc annulé puis exécution) : toutes les lignes is_demo supprimées (échanges 4 + réponses 3, offres groupées 2 + engagements 5, appels d'offres 4 + réponses 3, marché 4, intrants 7, financements 3, diagnostics 2, règles de démo de la tomate 4). Vérifié : 0 ligne démo. Restent des lignes NON démo saisies par le promoteur (1 offre marché, 1 appel d'offres, 1 intrant, 1 échange, 3 diagnostics, 1 règle) : conservées. Les boutons « Charger la démonstration » existent encore dans Administration : ne pas les utiliser.
- CFE : côté Agrivia, tout est prêt et ÉTEINT (cfe_config.envoi_actif=false, journal cfe_outbox vide, fonction cfe-sender déployée). L'historique de test (49 paiements dont 1 « successful » sandbox) n'est PAS envoyé : seul un NOUVEAU changement de statut crée un fait.
- NON FAIT (dépend du promoteur) : créer les secrets CFE_EVENTS_URL et CFE_SECRET_DULYAGRIVIA (Supabase Agrivia) et CFE_SECRET_DULYAGRIVIA identique côté CFE, puis activer la plateforme côté CFE et allumer l'interrupteur. Aucun secret n'est créé par Claude.


## Lot duly-79 (21/12/2026) — Diagnostic IA : cause de l'échec rendue visible
- CONSTAT (capture du promoteur, 12:47) : « Analyse cette photo » → « Le service d'analyse n'est pas joignable » ; photo archivée. Journaux : 2 POST diagnose-image → 502 (11:46 et 11:47 UTC) : la fonction joint bien Anthropic, qui refuse. Cause exacte NON connue (le détail n'était ni journalisé ni affiché) ; hypothèse la plus probable : crédit Anthropic pas encore acheté.
- Corrigé : diagnose-image v12 (déployée) journalise le statut et le message du refus (sans la clé), renvoie un message clair (crédit épuisé, clé refusée, modèle indisponible, trop sollicité, image refusée), et essaie claude-sonnet-5-5 si claude-sonnet-4-6 renvoie 404. Écran (src/main.tsx) : affiche ce message au lieu de « pas joignable ». À fusionner (PR) pour l'écran ; la fonction est déjà en ligne.
- À faire par le promoteur : refaire un essai ; si le message dit « crédit », approvisionner le compte Anthropic.


## Lot duly-80 (21/12/2026) — Agrivia → CFE : connexion VALIDÉE
- VALIDÉ (16:28 locale) : le fait pro_payment_confirmed (paiement sandbox 2 000 XAF) est passé « envoyé / traité » ; vérifié côté CFE : 1 événement reçu, 1 abonnement, 2 écritures équilibrées (plateforme DULYAGRIVIA, active).
- CAUSES du refus 401, dans l'ordre : (1) CFE_EVENTS_URL fausse (la requête n'atteignait pas la fonction events ; 401 sans message) ; (2) valeur de CFE_SECRET_DULYAGRIVIA différente des deux côtés (motif « signature »). Comparaison par l'empreinte SHA256 affichée dans Supabase > Secrets.
- Redéploiements : CFE events v5 (code identique, verify_jwt false) ; Agrivia cfe-sender v7 (conserve le motif du refus dans cfe_outbox.last_error).
- DÉCISION promoteur (16:38) : retirer ce paiement de test avant l'ouverture publique, option la plus propre. Script docs/cfe_purge_donnees_test_dulyagrivia.sql (écritures/événements verrouillés : le script suspend puis réactive les déclencheurs). Essai à blanc fait (annulé) ; NON exécuté. À jouer UNE fois avant tout vrai paiement ; tout nouveau paiement sandbox crée un autre fait test à purger de même.
- Limites : envoi manuel (bouton), pas d'envoi planifié ; accès Supabase du connecteur intermittent (alternance Agrivia/CFE).


## Lot duly-81 / V4-23 (21/12/2026) — Commission variable, boutique des partenaires, dossier juridique
- DEMANDE promoteur (21/12, 16:51) : taux de commission variable (saison, tranche de prix, négociation) ; boutique où des partenaires publient (validation par l'administrateur), vendent, reçoivent leur argent moins la commission ; faits financiers gérés par le CFE ; coquille des documents juridiques en Word/PDF pour un juriste.
- Base (APPLIQUÉE le 21/12, docs/migration_v4_23_commission_variable_boutique.sql) : commission_rules (catégorie, tranche de prix, mois de saison, dates, partenaire négocié, priorité ; écriture super admin) + compute_commission_rate (négocié > priorité > précision > récent, sinon taux de base) ; ventes entre producteurs : taux choisi par le serveur et règle conservée (sales.commission_rule_id) ; shop_partners, shop_products, shop_orders, shop_order_items ; fonctions shop_apply_partner, shop_place_order (prix/stock/commission calculés par le serveur), shop_order_action ; faits CFE (shop_order_paid, shop_order_refunded, shop_payout_made, sale_commission_due/paid/cancelled). Essais annulés : docs/RAPPORT_TESTS_V4_23.md (tous conformes).
- Écrans : src/boutique.tsx (catalogue, panier, mes commandes, espace partenaire avec photos et n° d'homologation, administration partenaires/produits/commandes pour le super admin), src/legal.tsx (Conditions et mentions, acceptation des conditions partenaires), menu Boutique et Conditions.
- Dossier juridique : src/legal/legaldocs.json (7 textes + note au juriste, PROJETS à valider) ; scripts/build_legal_docs.py ; Word + PDF dans docs/juridique/.
- CFE (APPLIQUÉ le 21/12 ~17:30, docs/cfe_migration_12_agrivia_boutique_commissions.sql) : relu contre les fonctions réelles, essai annulé conforme (commande payée 30 000 = 29 400 dû partenaire + 600 commission, équilibre 0 ; rejeu idempotent ; reversement ; remboursement refusé après reversement ; montants incohérents refusés ; commission due puis payée ; solde global 0). Script de purge étendu aux 2 nouvelles tables.
- NON FAIT / limites : paiement en ligne de la boutique non branché (confirmation manuelle) ; pas d'éditeur de règles de commission à l'écran ; pas de libération automatique ni de notifications de commande ; encaissement pour compte de tiers et vente de produits phytosanitaires : validation juridique requise avant ouverture ; écrans non testés sur téléphone.


## Lot duly-82 / V4-24 (21/12/2026) — Envoi automatique au CFE + paiement en ligne de la boutique (APPLIQUÉ ET DÉPLOYÉ le 21/12 ~17:40)
- DEMANDE promoteur (21/12, 17:24) : tout fait financier part AUTOMATIQUEMENT au CFE (le bouton reste en secours) ; tous les achats de la boutique se paient EN LIGNE (Notch Pay) ; conditions de vente et de remboursement dans le dossier juridique.
- Code écrit (docs/migration_v4_24_envoi_auto_cfe_paiement_boutique.sql, NON APPLIQUÉE : connecteur Supabase Agrivia à reconnecter) : jeton interne généré en base (table cfe_auto_secret, aucun droit client), fonction cfe_kick (pg_net) déclenchée à chaque insertion dans cfe_outbox + relance chaque minute (pg_cron) des faits « à envoyer / en échec » (< 10 essais) ; table shop_payments ; fonction shop_mark_paid_system (service_role seulement : refuse montant différent, commande déjà payée ou non « créée »).
- Fonctions (NON DÉPLOYÉES) : cfe-sender (accepte le jeton interne OU le super admin ; à déployer avec verify_jwt = false car elle s'authentifie elle-même ; l'interrupteur envoi_actif reste le maître), notchpay-create (actions shop_pay et shop_verify : montant lu en base), notchpay-webhook (référence « shop-<id> », revérification auprès de Notch, contrôle du montant).
- Écran : Mes commandes → « Payer en ligne » + « Vérifier mon paiement » ; retour de paiement ouvre la Boutique ; « Marquer payée (secours) » réservé au super admin.
- Dossier juridique mis à jour (CGV : paiement en ligne, prix/reçu, annulation/remboursement, litiges ; partenaires : reversement ; commission : modes ; confidentialité : transmission au CFE) ; version « projet-2026-12-21b », 32 points à décider.
- Limites honnêtes : rien testé en base ni de bout en bout ; paiement boutique bloqué pour le public tant que live_enabled=false (seul le super admin teste en sandbox) ; clés Notch live et webhook non confirmé ; libération automatique et annulation automatique des commandes impayées non faites.
- MISE EN LIGNE (21/12, ~17:40, après reconnexion du connecteur) : migration v4_24 APPLIQUÉE (pg_net, pg_cron, cfe_auto_secret, cfe_kick, déclencheur z_cfe_outbox_kick, tâche cfe-retry-pending chaque minute, shop_payments, shop_mark_paid_system) ; fonctions déployées : cfe-sender v12 (verify_jwt=false, auth interne), notchpay-create v17 (verify_jwt=true), notchpay-webhook v14 (verify_jwt=false).
- Vérifié sur la vraie base : chaîne base → fonction avec jeton interne = 200 {envoyes:0, echecs:0} ; mauvais jeton et appel sans jeton = 401 ; shop_mark_paid_system (essai annulé) : montant différent, référence courte, commande annulée refusés ; paiement OK ; rejeu = « deja_paye » ; 1 seul fait CFE shop_order_paid ; audit écrit ; authenticated ne peut pas l'exécuter, service_role oui.
- NON testé : paiement Notch réel de la boutique (sandbox) depuis l'écran ; envoi automatique d'un vrai fait jusqu'au CFE (aucun nouveau fait n'a été créé pour ne pas polluer le CFE) ; webhook Notch jamais reçu.


## Lot duly-83 (21/12/2026) — Une seule Boutique (fusion des 3 pages)
- DEMANDE promoteur (21/12, 17:50) : les pages « Intrants », « Boutique » et la vitrine publique « Boutique d'intrants » se contredisaient ; tout organiser en un seul ensemble cohérent.
- Modèle retenu (additif, aucune table ni donnée modifiée) : UNE entrée de menu « Boutique » (l'ancienne entrée « Intrants » est retirée des menus ; l'ancien écran « intrants » ouvre la Boutique pour ne casser aucun lien). Le catalogue de la Boutique montre deux types d'offres, filtrables (« Tout / Achat en ligne / Annuaire fournisseurs ») : (1) ACHAT EN LIGNE = produits des partenaires validés (shop_products), panier, paiement Notch Pay, commission, faits CFE ; (2) ANNUAIRE FOURNISSEURS = fiches indicatives existantes (input_products), prix « à partir de », contact direct, SANS achat en ligne (étiquette « annuaire »). Les intrants déjà saisis par l'admin restent visibles.
- Vitrine publique : une seule section « Boutique » (ShopShowcase) qui affiche les deux types ; bouton « Créer un compte pour commander en ligne » ; l'achat reste réservé aux inscrits.
- Contrôle : build OK, aucune erreur de type dans boutique.tsx. NON testé : affichage sur le téléphone avec de vraies données.
- Limite honnête : les fiches de l'annuaire ne sont pas achetables ; pour qu'un fournisseur vende en ligne, il devient partenaire (candidature, validation admin).


## Lot duly-84 (21/12/2026) — Place de marché unique (menu + vitrine)
- CONSTAT : la PR 71 (lot 83) avait été fusionnée vers l'ancienne branche, pas vers main : le site en ligne n'avait pas la Boutique unifiée. Le lot 83 est repris ici, branché sur main.
- DEMANDE promoteur (21/12, 18:07) : marché, intrants, boutique, appels d'offres = quatre pages qui vendent ; il veut une seule vitrine claire, et que l'utilisateur connecté voie où cliquer.
- Fait : une seule entrée de menu « Place de marché » (barre latérale, barre du bas, menu Plus). Barre d'onglets en haut des 4 écrans : Marché des producteurs / Boutique (intrants, matériel : achat en ligne + annuaire) / Appels d'offres / Ventes groupées (producteurs et admins). Ouvrier : aucun accès. Anciens écrans et liens conservés.
- Vitrine publique : phrase d'explication, puces Marché / Boutique / Appels d'offres / Ventes groupées / Financement, sections dans le même ordre ; achat réservé aux inscrits ; paiements numériques via Notch Pay, accords directs possibles entre producteurs.
- Limites : paiement du marché entre producteurs et ventes groupées pas encore en ligne via Notch Pay (modes direct / plateforme existent en base, lot 52) ; écrans non testés sur téléphone.
- Correctif 18:25 : onglets de la Place de marché sur plusieurs lignes (plus de coupure à droite), libellés courts dans la barre du bas (Ferme, Marché, Cheptel).

## Correctif duly-85 (21/12/2026, 19:25) — Administration plantait (« profile is not defined »)
- CAUSE : le bloc « Boutique » du lot 81 utilisait `profile` dans l'écran Administration, où cette variable n'existait pas : toute la page Administration s'effondrait (capture du promoteur, 19:19). Corrigé : Admin reçoit `profile`.
- CONSTAT sur nos contrôles : la commande de contrôle de types utilisée jusqu'ici ne lisait aucun fichier de configuration et ne signalait donc rien ; l'erreur n'a pas été vue. Contrôle désormais lancé avec options explicites (tsc --noEmit --jsx react-jsx --skipLibCheck --target es2020 --moduleResolution bundler --module esnext --strict false src/main.tsx).


## Lot duly-86 / V4-25 (21/12/2026) — Assistant d'aide, produits de test, fiches d'annuaire, règles de commission
- DEMANDE promoteur (21/12, 19:34) : répondre au message de la Communauté ; boîte de conversation qui répond automatiquement aux questions des visiteurs et utilisateurs ; test d'achat en ligne impossible (« Fongicide à base de cuivre » ne réagit pas, plus rien à acheter depuis la purge de la démo) ; puis éditeur de commission.
- CAUSE du « cuivre » : c'est une fiche d'ANNUAIRE (table input_products), sans bouton ni achat. Corrigé (boutique.tsx) : bouton « Voir le détail », boutons « Appeler » et « WhatsApp » (numéro lu dans la table input_product_contacts, visible des INSCRITS seulement) ; si aucun numéro : message clair. Champ « Téléphone du fournisseur » ajouté au formulaire Intrants de l'administration.
- Produits de test (APPLIQUÉS en base, essai à blanc d'abord) : partenaire « Partenaire TEST (à retirer avant ouverture) » (compte AKOM Dorelle Stevia, validé) + 2 produits publiés : « [TEST] Sachet de graines » 500 FCFA (stock 20) et « [TEST] Houe de démonstration » 1 000 FCFA (stock 10). Le super admin (seul autorisé à payer tant que live_enabled=false) peut les commander : Place de marché > Boutique. À SUPPRIMER avant l'ouverture publique (partenaire + 2 produits + commandes de test).
- Assistant d'aide : bouton « 💬 Aide » (en bas à gauche, partout, y compris visiteurs) ; src/helpchat.tsx + helpchat.css. NE FAIT PAS d'IA : compare les mots de la question à des mots-clés (29 réponses de départ, table help_entries, lisible par tous, modifiable par les admins). Sans réponse ou « 👎 Non » : la question est enregistrée (RPC help_log_question, limites 15/h par compte, 60/h anonymes, table help_questions lisible par les admins seulement) et l'utilisateur est prévenu. Texte brut, aucune donnée gardée dans le navigateur. Administration > « Assistant d'aide » (src/adminhelp.tsx) : transformer une question en réponse, modifier, désactiver.
- Règles de commission : Administration > « Règles de commission » (super admin ; src/admincommission.tsx) : création / activation / suppression, simulateur (appelle compute_commission_rate comme le serveur). Essai à blanc en base : base 7 %, semences 5 %, saison nov→fév 6 %, partenaire négocié 2 % prioritaire, taux 60 % refusé.
- Migration : docs/migration_v4_25_aide_contacts.sql (APPLIQUÉE). Contrôles : tsc explicite sans TS2304/2552 ; build OK ; moteur de réponses testé sur 14 questions ; écrans testés dans un vrai navigateur (390 px, fausse base) : 0 erreur, 0 débordement, HTML saisi = texte.
- Limites honnêtes : l'assistant ne comprend pas le sens des phrases (mots-clés) ; il ne répond qu'à ce que contient sa base ; une réponse sur le paiement dit que le paiement en ligne est en cours d'ouverture (live_enabled=false) ; la fiche « Fongicide à base de cuivre » n'a toujours pas de numéro (à saisir) ; paiement Notch de la boutique jamais testé de bout en bout (à faire par le promoteur avec les produits de test) ; écrans non testés sur le téléphone ; une IA (clé Anthropic) pourrait compléter l'assistant plus tard, crédit à acheter.


## Correctif duly-88 (21/12/2026, 20:20) — Assistant : politesse + boutons flottants
- CONSTAT (captures du promoteur, 20:12) : « Merci pour votre réponse » était enregistré comme question sans réponse ; les boutons « Aide » et « Écouter » masquaient le bas de la page (bouton « Vérifier mon paiement »).
- Corrigé : mots de politesse (merci, ok, au revoir…) reçoivent une réponse aimable sans être transmis à l'équipe (une vraie question contenant « merci » reçoit sa réponse) ; marge de 96 px sous le contenu sur mobile. La ligne de test a été supprimée de help_questions.
- Commande de test du promoteur (n° 38849a6b, 6 × Houe [TEST] = 6 000 FCFA) : créée, AUCUN paiement lancé à 20:12 (shop_payments vide). Premier paiement sandbox boutique : à confirmer.


## Correctif duly-89 (21/12/2026, 20:35) — « Payer en ligne » : Erreur serveur
- CAUSE (capture du promoteur, 20:21) : notchpay-create (action shop_pay) appelait `admin.auth.getUserById`, qui n'existe pas (c'est `admin.auth.admin.getUserById`) : la fonction plantait avant d'appeler Notch Pay. L'abonnement PRO utilisait déjà la bonne écriture (testé le 16/11).
- Corrigé et DÉPLOYÉ : notchpay-create v18 ; l'erreur réelle est maintenant journalisée (notchpay_create_exception). Webhook relu : pas la même faute.
- NON testé : paiement boutique réel en sandbox (à refaire par le promoteur : Payer en ligne).


## VALIDÉ (21/12/2026, 20:37) — Premier achat boutique en ligne, de bout en bout (sandbox Notch Pay)
- Testé par le promoteur + vérifié en base : commande 38849a6b (6 × Houe [TEST] = 6 000 FCFA) → page Notch Pay (mode test, frais 61 XAF affichés en plus) → « Vérifier mon paiement » → commande « payée » (paid_at 19:37:42 UTC), commission 420 (7 %), net partenaire 5 580, payout_status « non_du ».
- Fait CFE shop_order_paid créé et ENVOYÉ AUTOMATIQUEMENT en 2,6 s (statut envoyé / traité, 1 essai) : la chaîne base → cfe-sender → CFE fonctionne pour un fait réel.
- Webhook Notch toujours NON confirmé (c'est « Vérifier mon paiement » qui a confirmé) ; frais Notch (61 XAF) : qui les supporte, à décider ; reste : expédition / livraison / reversement au partenaire (non testés), purge des données de test (commande, partenaire TEST, 2 produits, faits CFE de test) avant l'ouverture publique.


## Lot duly-90 (21/12/2026, 21:00) — Suite de la commande boutique + frais Notch à la charge du client
- DÉCISION promoteur (21/12, 20:55) : les frais du prestataire de paiement (Notch Pay) sont supportés par le CLIENT. Déjà le cas en sandbox (Notch affiche 6 000 + 61 = 6 061 XAF ; nous encaissons 6 000, contrôle de montant OK) : aucun changement de code. Inscrit dans le dossier juridique (CGV « Prix, taxes, reçu » et remboursement ; version Word/PDF régénérée). Reste à décider : frais non récupérables en cas de remboursement.
- ESSAI À BLANC (annulé) sur la vraie commande 38849a6b avec les vrais comptes : tiers → expédier refusé ; partenaire → recevoir et livrer avant expédition refusés ; expédier → « expediee » ; livrer → « livree » ; partenaire ne peut pas marquer reversé ; acheteur reçoit → « recue » + payout « a_verser » ; super admin marque reversé (réf. obligatoire) → « verse » ; double reversement et remboursement après reversement refusés ; fait CFE shop_payout_made créé. Tout conforme.
- Écran (src/boutique.tsx) : le rôle admin a maintenant les boutons « Marquer expédiée » / « Marquer livrée » dans Administration > Boutique > Commandes (le serveur l'autorisait déjà ; l'écran non), pour tester avec un seul compte.
- Fichiers : notchpay-create (source alignée sur la v18 déployée) ; CLAUDE.md.


## Lot duly-91 (21/12/2026, 22:10) — Remboursement boutique : test et avertissement
- ESSAI À BLANC (annulé) sur une commande fictive : remboursement refusé si non payée ou si reversement fait ; commande payée puis expédiée → « remboursée » / paiement « rembourse » / reversement « non_du » ; stock remis (17 → 20) ; double remboursement, réception et expédition après remboursement refusés ; faits CFE shop_order_paid et shop_order_refunded créés.
- LIMITE HONNÊTE : « Rembourser l'acheteur » ne rend PAS l'argent (aucun appel à l'API de remboursement Notch Pay) : statuts, stock et fait CFE seulement. Le remboursement réel se fait dans Notch Pay (Business suite > Payments > Refunds, avec la référence de paiement).
- Ajout (src/boutique.tsx) : message de confirmation explicite, rappel permanent « À FAIRE : rembourser le client dans Notch Pay » sur une commande remboursée (admin), mention de délai pour l'acheteur.
- À faire plus tard (avec les clés live) : remboursement automatique via l'API Notch (clé privée en secret Supabase, créée par le promoteur) ; décision sur les frais Notch non récupérables.


## Lot duly-92 (21/12/2026, 22:15) — Boutons « Aide » et « Écouter » plus discrets sur téléphone
- CONSTAT (captures du promoteur, 21:16 à 21:35) : les deux boutons flottants recouvraient encore le bas des cartes. Corrigé (src/helpchat.css) : sur écran < 900 px, boutons ronds de 42 px, icône seule (le libellé reste pour les lecteurs d'écran), un peu plus bas. Ordinateur inchangé.
- NON vérifié sur le téléphone du promoteur (compilation seulement).
- Retour automatique après paiement Notch (sandbox) : cause toujours inconnue ; adresse de retour correcte dans le code ; un seul paiement existe, aucun doublon possible (serveur refuse de repayer une commande non « cree »). En attente d'une capture juste après « Payer » sur la page Notch.


## Lot duly-93 / V4-26 (21/12/2026) — Paiement en ligne du marché entre producteurs
- DEMANDE promoteur (21/12, 22:07). Même chaîne que la Boutique, pour les offres du marché.
- Base (APPLIQUÉE, docs/migration_v4_26_paiement_marche.sql) : market_orders, market_payments, market_units_left, market_place_order (prix, commission via compute_commission_rate('vente_producteur') et stock calculés par le serveur ; stock réservé 24 h pour une commande non payée), market_order_action, market_mark_paid_system (service_role seulement), déclencheur de faits CFE (types shop_* avec origine 'marche' : aucune migration CFE).
- Essai à blanc (annulé) conforme : 3 sacs × 20 000 = 60 000, commission 7 % = 4 200, net 55 800 ; survente, quantité 0, adresse courte, auto-commande, ouvrier, anonyme, tiers, vendeur qui reçoit/reverse, livrer avant expédier, double reversement, remboursement après reversement : tous refusés ; montant faux / référence courte refusés, rejeu = « deja_paye » ; remboursement remet le stock ; expiration 24 h et annulation libèrent le stock ; faits CFE paid / payout / refunded créés.
- Fonctions déployées : notchpay-create v19 (actions market_pay / market_verify ; commande de plus de 24 h refusée), notchpay-webhook v15 (références « shop- » ou « market- »).
- Écran : src/marketorders.tsx ; Place de marché > Marché : onglet « Mes commandes du marché », bouton « Commander et payer en ligne » sous chaque offre. Testé dans un vrai navigateur (fausse base, 390 px) : quantité > stock refusée, commande envoyée, message du serveur affiché, HTML en texte brut.
- LIMITES : jamais testé avec un vrai paiement Notch ni sur le téléphone ; paiement fermé au public (live_enabled=false) : seul le super admin teste ; « Rembourser » ne rend pas l'argent (à faire dans Notch) ; offres sans poids unitaire (sacs sans unit_weight_kg) ou en autre devise : pas de paiement en ligne ; pas de notification de commande ; la seule offre existante est « modification demandée », donc rien à acheter tant qu'une offre n'est pas publiée ; données de test à purger avant l'ouverture.


## Lot duly-94 / V4-27 (22/12/2026) — Remboursement automatique Notch Pay + paiement en ligne des ventes groupées
- DEMANDE promoteur (22/12, 03:20) : remboursement automatique et paiement des ventes groupées.
- REMBOURSEMENT : Edge Function notchpay-refund (v2, super admin seulement ; POST api.notchpay.co/refunds avec clé publique en Authorization ET clé PRIVÉE en X-Grant). Table payment_refunds (un seul remboursement actif par commande, journal). Écran : sur une commande « remboursée » (boutique, marché, vente groupée), bloc « Rembourser via Notch Pay » (src/marketorders.tsx, RefundPanel) avec suivi d'état. Il faut d'abord marquer la commande « remboursée » (stock remis, fait CFE), puis demander le remboursement réel. Frais Notch du client en général non remboursés.
- À FAIRE PAR LE PROMOTEUR : créer le secret NOTCHPAY_PRIVATE_KEY (clé privée sk_…) dans Supabase > Edge Functions > Secrets. Sans lui, la fonction répond « non configuré » et rien ne bouge. NON TESTÉ avec un vrai remboursement (aucune clé privée côté serveur au 22/12) ; format de réponse Notch pris dans la documentation.
- VENTES GROUPÉES (hypothèse documentée) : un ACHETEUR commande des kg d'une offre « validée », dans la limite des engagements actifs moins les kg déjà vendus ou réservés 24 h. Prix, commission (scope « groupee », 7 % de base) et part de chaque producteur engagé (au prorata, arrondis au dernier) sont calculés par le serveur. Le vendeur (seller_id) = propriétaire de l'exploitation qui a créé l'offre (il expédie / livre). Le participant (organisateur ou engagé) ne peut pas acheter sa propre offre. Reversement : le super admin marque « reversé » UNE fois pour la commande (référence) ; les parts sont affichées aux producteurs (coop_order_shares).
- Base (APPLIQUÉE, docs/migration_v4_27_paiement_ventes_groupees.sql) : coop_orders, coop_order_shares, coop_payments, coop_kg_left, coop_place_order, coop_order_action, coop_mark_paid_system (service_role), cfe_fait_groupee (faits shop_order_paid / refunded / payout_made, origine « groupee », clés agrivia:coop:<id>:…). Essai annulé conforme : 50 kg × 200 = 10 000, commission 700, parts 6 000 / 4 000 (30 / 20 kg) ; offre non validée, survente, quantité 0, adresse courte, organisateur, producteur engagé, ouvrier refusés ; ouvrier voit 0 commande ; montant faux / référence courte refusés, rejeu = deja_paye ; acheteur ne peut pas expédier, vendeur ne peut pas reverser ; double reversement et remboursement après reversement refusés ; faits CFE paid et payout créés ; remboursement libère les kg.
- Fonctions : notchpay-coop v1 (coop_pay / coop_verify), notchpay-webhook v16 (préfixe coop-), notchpay-refund v2. Écran : src/cooporders.tsx ; Coopérative > onglet « Commandes groupées » + bouton « Acheter cette vente groupée » sous une offre validée ; retour de paiement ?paiement=groupee.
- LIMITES : jamais testé avec un vrai paiement Notch ni sur téléphone ; paiement fermé au public (live_enabled=false), seul le super admin teste ; le partage entre producteurs est enregistré mais le versement réel à chacun reste manuel ; collecte pour compte de tiers : validation juridique requise ; offres sans prix (price_per_kg vide) non achetables ; données de test à purger avant ouverture.


## Lot duly-95 (22/12/2026) — Essais réels : webhook, remboursement, offre groupée de test
- Webhook Notch : endpoint AgroConnect créé par le promoteur (la vérification manuelle a d'abord répondu 401 bad_signature, puis est passée après correction de la clé). Aucune livraison de webhook de paiement en mode test (onglet « Livraisons » vide) : à valider avec les clés LIVE. Les paiements sont confirmés par le retour automatique / « Vérifier mon paiement ».
- Paiement boutique sandbox b18fa181 (2 500 FCFA) : confirmé ; marqué remboursé ; faits CFE paid et refunded « envoyé / traité ».
- Remboursement API : Notch répond 403 Forbidden (4 essais). Cause NON connue (clé privée ou remboursements non activés en test). notchpay-refund redéployée : lit data.refund (format de la documentation), nettoie les espaces des clés, indique si la clé lue est de type privé (sans la montrer).
- Offre groupée de test (en base, à PURGER) : « [TEST] Vente groupée de tomates » (id 4552c981-deb7-40cf-8332-01314a5f6fc7), organisateur et engagement = exploitation AKOM, 100 kg à 30 FCFA/kg, validée. Le paiement groupé n'est pas encore testé de bout en bout.


## Lot duly-96 / V4-28 (22/12/2026) — PRO impossible sans paiement (2 failles fermées)
- FAILLE 1 : sim_enabled était de nouveau à true en base (cause inconnue) et sim_confirm_payment ouverte à tout connecté → PRO gratuit possible. Corrigé : simulation coupée et réservée au super admin. Aucune référence « SIM- » en base : jamais utilisée.
- FAILLE 2 : un utilisateur pouvait créer une demande « notchpay » avec la référence d'un paiement réel déjà utilisé puis la faire vérifier (PRO rejoué). Corrigé : RLS (pas de notchpay ni de référence côté navigateur) + référence unique.
- Testé avec un compte producteur (annulé) : rejeu, référence libre, simulation, changement de statut, interrupteur, écriture dans les paiements boutique / marché : refusés ; demande normale acceptée. Migration : docs/migration_v4_28_securite_paiement_pro.sql.
- À revérifier avant l'ouverture publique : sim_enabled=false ; montant des demandes manuelles encore fourni par le navigateur (à contrôler avant toute validation par l'admin).
- Vente groupée de test : commande essayée à blanc avec le super admin (50 kg = 1 500 FCFA), paiement Notch pas encore essayé.


## Lot duly-97 / V4-29 (22/12/2026) — Montant PRO fixé par le serveur
- Corrige le point restant du lot 96 : le navigateur envoyait le montant d'une demande PRO manuelle (la commission de parrainage est calculée dessus). Un déclencheur (guard_payment_amount) impose désormais montant et devise d'après pricing_config et le pays du profil ; objet limité à « abonnement_pro », période obligatoire. Les fonctions serveur (Notch Pay) ne sont pas touchées.
- Testé en base (annulé) : montant 1 et 999 999 999 remplacés par 2 000 et 18 000 FCFA ; « France » = 4 EUR ; « Guinée Équatoriale » = local ; super admin peut choisir l'international ; sans période ou autre objet = refusé. Les demandes déjà en base avaient des montants conformes au tarif.
- Correction du lot 95 : l'offre groupée de test (4552c981) est rattachée à l'exploitation « Chat de Bad John » (autre producteur), pas à AKOM. À purger avec son engagement.


## Lot duly-98 (22/12/2026) — Netlify désactivé, aperçus Cloudflare
- Netlify : constructions annulées par « ignore = exit 0 » dans netlify.toml (les deux projets liés à ce dépôt : dulyagrivia et steady-griffin-a8592c). Le dernier site déjà publié sur netlify.app reste en ligne tant que les projets ne sont pas supprimés. Dorelle Stevia n'est pas concerné. Remplace la mention « Netlify conservé en secours ».
- Contrôle « Workers Builds » en échec sur toutes les branches : bloc « previews » (exigé par wrangler preview, absent) ajouté dans wrangler.jsonc.


## Lot duly-99 / V4-30 (22/12/2026) — Notifications de commandes
- Base (APPLIQUÉE, docs/migration_v4_30_notifications_commandes.sql) : déclencheur notify_order_change sur shop_orders, market_orders, coop_orders (payée, expédiée, livrée, reçue, litige, annulée, remboursée, reversement enregistré). Destinataires : acheteur, vendeur, producteurs engagés (part nette, vente groupée payée), super admin (reversement / litige). Aucune adresse ni téléphone dans les messages ; un échec de notification ne bloque jamais la commande. Essai à blanc (annulé) conforme.
- Écran : point rouge sur la cloche s'il y a des notifications non lues.
- CORRECTIF : l'écran Notifications ne filtrait pas par compte ; l'administrateur (autorisé à tout lire par la règle RLS) y voyait les notifications des autres et pouvait les marquer lues. Filtré par user_id côté écran ; la règle RLS n'est pas modifiée.
- Limites : cloche dans l'application seulement (pas de notification push, SMS ni e-mail) ; le point se met à jour au changement d'écran ; pas de notification à la création d'une commande non payée ; écran non testé sur téléphone.



## Lot duly-100 (22/12/2026) — Cloche visible, formulaires de commande, icônes des ventes groupées
- VALIDÉ (promoteur, 15:32-15:38 + vérifié en base) : première vente groupée payée de bout en bout en sandbox (commande be8a2d7f, 30 FCFA) : payée → expédiée → livrée → reçue, reversement « à reverser » ; fait CFE « traité » en 3 s ; 6 notifications créées.
- CONSTAT (captures) : aucun point sur la cloche malgré des notifications non lues ; le téléphone saisi dans la case « Note » (cases sans titre) ; carré vide à la place de l'image sur les ventes groupées (design-choisi.css masquait les symboles).
- Corrigé : pastille avec le nombre sur la cloche, relue toutes les 20 s tant que l'application est visible (cause exacte de l'absence non confirmée : le compteur n'était lu qu'au changement d'écran) ; titres au-dessus des cases Adresse / Téléphone / Note (marché et ventes groupées) ; illustration de la culture sur les ventes groupées ; symboles des autres cartes de nouveau visibles.
- Contrôle : build OK ; testé dans un navigateur à 390 px avec une fausse base (pastille après 20 s sans changer d'écran, titres, image, pas de débordement). NON testé sur le téléphone.
- Remboursement API Notch : toujours 403 avec une clé privée ; question à poser à Notch Pay (hello@notchpay.co), référence trx.test_aUk7hKMN2jHSM3jQQWHZ9gmM.


## Lot duly-101 / V4-31 (22/12/2026) — Avance obligatoire sur les commandes du marché et des ventes groupées
- DEMANDE promoteur (22/12, 15:55) : pas de commande acceptée sans garantie ; ACCORD (15:58) sur 30 % / 50 %.
- Règles : avance 30 % (produit disponible) ; 50 % avant récolte ou montant >= 100 000 FCFA ; solde payé en ligne avant expédition, au plus tard 48 h après « commande prête » ; annulation avant préparation = avance rendue (hors frais Notch) ; annulation après le début de la préparation ou solde non payé = avance au producteur moins commission ; producteur incapable de livrer ou récolte perdue = tout rendu. Avance non payée sous 24 h = stock libéré. La Boutique reste à 100 %. Réglages : table deposit_config.
- Base (APPLIQUÉE, docs/migration_v4_31_garantie_commandes.sql) : montants calculés par le serveur ; une même référence de paiement ne compte jamais deux fois ; actions deposit_order_action (preparer, prete, annuler_avec_avance, abandonner, solde_non_paye, annuler_vendeur, recolte_perdue, marquer_solde). Les offres « bientôt disponible » et « programmée » sont désormais commandables (avance 50 %).
- Fonctions : notchpay-order v1 (nouvelle : avance puis solde), notchpay-refund v9 (rembourse chaque paiement séparément). Le webhook existant ne change pas. Les anciennes actions market_pay (notchpay-create) et notchpay-coop ne sont plus appelées par l'application (elles n'acceptent que le paiement complet d'une commande non payée).
- Écran : src/deposit.tsx (aperçu avec accord obligatoire, suivi et boutons), src/marketorders.tsx, src/cooporders.tsx. CGU : section « 6 bis » (version projet-2026-12-22, 33 points à décider).
- Testé en transaction annulée : 30 % et 50 %, mauvais montant refusé, rejeu = deja_paye, abandon / solde non payé / kg libérés / parts des producteurs / faits CFE conformes ; fonctions de paiement non appelables par un connecté ; aucune écriture directe sur les commandes. Navigateur (390 px, fausse base) : accord obligatoire, avance affichée, boutons, pas de débordement. NON testé : paiement Notch réel de l'avance et du solde, téléphone du promoteur.
- Limites : réclamation « produit abîmé avec photo sous 24 h » NON construite ; le CFE ne reçoit un fait qu'au paiement complet ou à la conservation de l'avance (rien pour une avance reçue ou rendue) ; remboursement API Notch toujours 403 (à faire à la main) ; deux paiements peuvent doubler les frais Notch du client ; validation juridique requise avant ouverture.


## Lot duly-102 (22/12/2026) — Bouton « Mettre à jour »
- VALIDÉ (promoteur, 16:52 + vérifié en base, lot 101) : avance 300 puis solde 700 en sandbox Notch Pay sur la commande e513bb7b → expédiée, livrée, reçue ; fait CFE envoyé. Annulation par le vendeur (e1af79de) : avance à rendre, remboursement API Notch toujours 403. Reste : « Marquer reversé » sur e513bb7b.
- CONSTAT : une page restée ouverte sur le téléphone gardait l'ancienne version après un déploiement (le bouton d'avance était introuvable).
- Ajout : src/update.tsx (bandeau « Une nouvelle version est disponible » + « Mettre à jour »). Compare les fichiers principaux (code et style) chargés avec ceux de la page d'accueil du serveur, au retour sur l'application et toutes les 5 min. Pas de rechargement sans que la personne touche le bouton.
- Testé dans un navigateur à 390 px : même version = pas de bandeau ; nouveau code ou nouveau style = bandeau ; le toucher recharge ; pas de débordement.
- Limite : les pages ouvertes AVANT cette mise en ligne n'ont pas encore le bandeau (fermer et rouvrir une dernière fois). Non testé sur le téléphone ; hors ligne : rien ne s'affiche.


## Lot duly-103 (22/12/2026) — Filtres de la Boutique et onglets de la Place de marché
- CONSTAT (captures du promoteur, 17:04-17:05) : listes de la Boutique écrasées (« To ») sur l'application, recherche réduite à une petite case en version ordinateur, onglet « Ventes groupées » coupé.
- CAUSES : la règle commune donnait 100 % de largeur à chaque liste sur une seule ligne ; les onglets avaient une largeur « au contenu », qui empêchait le retour à la ligne.
- Corrigé : recherche sur sa ligne, listes en dessous (empilées sur téléphone, côte à côte sur grand écran) ; onglets à la ligne.
- Testé à 360, 390 et 980 px avec une fausse base : aucun débordement, aucune erreur. Non testé sur le téléphone.
- Bouton « Mettre à jour » (lot 102) : pas encore vu sur le téléphone (aucune version plus récente depuis son installation) ; cette mise en ligne est son premier essai réel.

## Lot duly-104 (22/12/2026) — Case « Référence » et commande annulée
- VALIDÉ (capture du promoteur, 17:24) : filtres de la Boutique et onglets de la Place de marché lisibles sur son téléphone (lot 103).
- CONSTAT (captures, 17:29) : « Marquer reversé » paraissait en panne (bouton pâle : case vide, sans titre, texte d'aide coupé) ; une commande annulée affichait « avance à payer ».
- Corrigé : case avec titre et indication « au moins 4 caractères » (marché, ventes groupées, Boutique, solde de secours) ; commande annulée sans avance payée = « non payée, commande annulée », sans solde. Affichage seulement : aucun changement en base ni des règles serveur.
- Testé à 390 px avec une fausse base (écran du marché) : bouton inactif puis actif après saisie, action transmise, pas de débordement, aucune erreur. Ventes groupées et Boutique : compilation seulement. Non testé sur le téléphone.
- Bouton « Mettre à jour » (lot 102) : toujours pas observé sur le téléphone du promoteur.
- VALIDÉ (capture du promoteur, 22/12, 17:35) : le bandeau « Une nouvelle version est disponible » est apparu sur son téléphone après la mise en ligne du lot 104 (lot 102 validé).
- VALIDÉ (promoteur + vérifié en base, 22/12) : commande e513bb7b reversée (réf. TEST-REV-001) ; fait CFE shop_payout_made « envoyé ». La chaîne avance → solde → expédition → livraison → réception → reversement est testée en sandbox (argent de test, aucun versement réel).

## Lot duly-105 / V4-32 (22/12/2026) — Réclamation « produit abîmé » avec photo
- DEMANDE promoteur (22/12, 17:39, « Continué » sur la proposition).
- Règles : marché et ventes groupées (pas la Boutique) ; acheteur, commande payée ; photo obligatoire ; 24 h après la livraison (ou après « reçue » si jamais marquée livrée), réglage deposit_config.claim_hours ; impossible si le producteur est déjà payé ; une seule réclamation par commande. Elle met la commande en litige et retient le reversement. Décision : « Libérer au vendeur » = refusée, « Rembourser » = acceptée (super admin).
- Base (APPLIQUÉE, docs/migration_v4_32_reclamation_produit_abime.sql) : table order_claims (lecture acheteur / vendeur / admin, aucune écriture directe), dépôt PRIVÉ claim-photos (3 Mo, JPEG, dossier de l'utilisateur), fonction order_claim_open, déclencheur x_close_claim.
- Testé en transaction annulée : anonyme, tiers, vendeur, texte court, sans photo, dossier d'autrui, écriture directe, délai dépassé, déjà reversé, non payée, double réclamation = refusés ; litige/retenu ; vendeur voit la photo, tiers 0 ; libérer = refusée ; rembourser = acceptée ; ventes groupées idem (libérer).
- Écran : src/claims.tsx (marché et ventes groupées), photo compressée, affichée par lien signé 15 min ; avertissement admin « attendez avant de reverser » pendant le délai (simple avis : le serveur ne bloque le reversement QUE s'il y a réclamation). Navigateur 390 px, fausse base, écran du marché : conforme. Ventes groupées : compilation seulement.
- CGU 6 bis complétées (version projet-2026-12-22b, à valider par le juriste).
- NON testé : envoi réel d'une photo depuis le téléphone. Limites : une photo seulement ; le remboursement de l'argent reste à faire à la main (API Notch en 403) ; le bouton de litige sans photo reste disponible ; pas de purge des photos.


## Lot duly-106 / V4-33 (22/12/2026) — Reversement bloqué pendant le délai de réclamation
- PR 91 (lot 105) fusionnée et en ligne le 22/12 ; réclamation avec photo pas encore essayée par le promoteur.
- Suite au « Continué » du promoteur sur le point resté ouvert : on ne peut plus marquer « reversé » tant que l'acheteur peut réclamer (24 h après la livraison), marché et ventes groupées.
- Base (APPLIQUÉE, docs/migration_v4_33_reversement_bloque_delai_reclamation.sql) : déclencheur b_guard_payout_claim. Non concernés : avance conservée (jamais livrée), commande avec réclamation déjà tranchée, Boutique.
- Testé en transaction annulée : refus dans le délai (marché et groupée), accepté après le délai, après réclamation tranchée et pour une avance conservée. Navigateur 390 px (fausse base, les deux écrans) : bouton masqué avec la date, visible sinon.
- CGU 6 bis complétées (version projet-2026-12-22c, à valider par le juriste).


## Lot duly-107 / V4-34 (22/12/2026) — Boutique : une commande non payée libère le stock
- CONSTAT : une commande Boutique non payée gardait le stock bloqué sans limite.
- Base (APPLIQUÉE, docs/migration_v4_34_boutique_commandes_impayees.sql) : colonne shop_orders.expired_at ; shop_release_expired() (non appelable par les utilisateurs) annule après 24 h, ou 72 h si un paiement lancé attend confirmation, et remet le stock ; tâche pg_cron « shop-release-expired » toutes les heures (dans la base du site). Paiement arrivé après annulation : commande reprise si le produit est encore disponible, sinon alerte au super admin (rembourser à la main dans Notch Pay).
- Fonction notchpay-create redéployée (v25) : refuse de payer une commande de plus de 24 h ; état « refund_due » si l'argent arrive sur une commande impossible à reprendre.
- Écran : date limite affichée, « Annulée (non payée à temps) » avec « Vérifier mon paiement ».
- CGV boutique complétées (version projet-2026-12-22d, à valider par le juriste).
- Testé en transaction annulée : 24 h, 72 h, lignes en double, reprise tardive, plus de stock, annulation manuelle, rejeu, droits. Navigateur 390 px (fausse base). NON testé : paiement Notch réel tardif, téléphone du promoteur.

## Lot duly-108 / V4-35 (22/12/2026) — Montant minimum de paiement (100 FCFA)
- CONSTAT (capture du promoteur, 19:04) : avance de 9 FCFA refusée par la page Notch Pay (« Moyen de paiement indisponible »). La documentation Notch indique 100 FCFA minimum pour MTN et Orange Cameroun. Cause probable, non prouvée : le mode test a accepté 18 et 30 FCFA.
- Base (APPLIQUÉE, docs/migration_v4_35_montant_minimum_paiement.sql) : deposit_config.min_payment = 100 ; déclencheur différé order_min_payment sur shop_orders, market_orders, coop_orders : refuse la commande si le total, l'avance ou le solde est sous le minimum. Aucun changement d'écran (le message du serveur s'affiche).
- Testé en transaction annulée : vente groupée à 30 FCFA/kg : 1, 6, 11 kg refusés, 12 kg accepté ; Boutique 40 refusé, 500 accepté ; marché valide accepté.
- Les commandes déjà créées ne sont pas touchées (7a1543af avance 9, 0a057ef3 solde 42 : données de test).
- NON testé : message à l'écran sur le téléphone.

## Lot duly-109 / V4-36 (22/12/2026) — Faits CFE des avances (préparé ; ÉTEINT)
- CONSTAT : une avance reçue ou rendue ne produisait aucun fait CFE, contrairement à la demande du 21/12 (tout fait financier part automatiquement).
- Agrivia (APPLIQUÉE, docs/migration_v4_36_faits_cfe_avances.sql) : cfe_config.avances_actif=false ; faits order_deposit_paid / order_deposit_refunded ; cfe_activer_avances() (non appelable par les utilisateurs) allume et rattrape les avances détenues. Testé en transaction annulée : éteint = aucun fait ; rattrapage ; rejeu sans doublon ; reçue puis rendue ; solde payé = vente au total ; avance conservée = vente au montant de l'avance ; marché et ventes groupées.
- CFE (NON APPLIQUÉE, docs/cfe_migration_13_agrivia_avances.sql) : compte AVANCE_CLIENT, table avances_cfe, avance imputée sur la vente. Raison : le connecteur Supabase n'a pas accès au projet CFE (« permission refusée »). Testée seulement sur une base locale reconstituée (cfe_12 + cfe_13 avec des tables simplifiées) : scénarios équilibrés. À relire contre les fonctions en ligne avant application (voir l'en-tête du fichier).
- Ordre obligatoire : appliquer cfe_13 sur le CFE, PUIS select public.cfe_activer_avances(); sur AgroConnect.

## Lot duly-110 (22/12/2026) — CFE : avances acceptées
- CFE (APPLIQUÉE le 22/12, migration cfe_13_agrivia_avances) après relecture de la base en ligne (identique à cfe_12, aucune liste de types dans la fonction « events »).
- Essai sur la vraie base entièrement annulé : avance rendue ; avance + solde + reversement ; avance conservée ; payée puis remboursée ; « rendue » arrivée avant « reçue » (reprise ensuite) ; vente sans avance. Aucun journal déséquilibré, droits fermés. Vérifié après application : 0 avance, 10 faits inchangés.
- ALLUMÉ le 22/12 à 19:51 (cfe_activer_avances(), 1 avance détenue reprise : commande groupée 0a057ef3, 18 FCFA de test) : fait order_deposit_paid « envoyé / traité » par le CFE au premier essai. cfe_config.avances_actif=true. Non encore observé en réel : un fait order_deposit_refunded.

## Lot duly-111 / V4-37 (22/12/2026) — Contrôle CFE dans l'Administration
- Demande : « Continué » (suite du 21/12 : tout fait financier doit partir automatiquement au CFE). Les déclencheurs peuvent échouer sans bloquer la commande (simple avertissement serveur) : un contrôle était nécessaire.
- Base (APPLIQUÉE, docs/migration_v4_37_controle_cfe.sql) : fonction cfe_controle() en lecture seule, super administrateur seulement (anonyme : pas de droit d'exécution). Signale : mouvement sans fait (abonnement PRO, Boutique, marché, ventes groupées, avances, commissions directes), envoi en échec, en attente depuis plus de 10 minutes, ou reçu mais non traité. Mouvements antérieurs au 18/12/2026 ignorés. 50 lignes au plus.
- Écran : src/cfecontrol.tsx, dans la carte « Envoi des faits financiers au CFE » (Vue plateforme).
- Testé en transaction annulée : 6 anomalies fabriquées signalées, ancien mouvement ignoré, envoi en échec / bloqué / non traité signalés, producteur et anonyme refusés. Vraies données le 22/12 : 11 faits traités sur 11, 0 anomalie. Navigateur 390 px (fausses données) : conforme.
- Conseiller de sécurité : nouvelle alerte attendue (fonction SECURITY DEFINER appelable par un connecté, contrôle du rôle à l'intérieur).
- Limites : ne lit pas la base du CFE (s'appuie sur la réponse à l'envoi) ; pas d'alerte automatique (à consulter à l'écran) ; commissions directes non testées (aucune vente en base) ; écran non testé sur le téléphone.

## Lot duly-112 (22/12/2026) — Onglets coupés à droite
- VALIDÉ (capture du promoteur, 22/12, 20:03 + lot 111) : le contrôle CFE affiche « Aucune anomalie, 11 faits traités sur 11 » sur son téléphone.
- CONSTAT (même capture) : onglet « Commandes » de la Boutique des partenaires coupé. CAUSE : la règle commune `.tabs` avait une largeur « au contenu » sans retour à la ligne.
- Corrigé (design-choisi.css) : tous les onglets `.tabs` passent à la ligne et ne dépassent plus. La Boutique (« Espace partenaire ») avait le même défaut à 360 px.
- Testé dans un navigateur à 360, 390 et 980 px avec les vraies feuilles de style et des onglets reproduits (pas l'écran avec de vraies données). NON testé sur le téléphone.

## Lot duly-113 / V4-38 à V4-40 (22/12/2026) — Revue de sécurité de l'argent et des ventes
- Rapport : docs/REVUE_SECURITE_PAIEMENTS_LOT113.md.
- FAILLE CRITIQUE CORRIGÉE : un producteur étranger pouvait ajouter des kilos à une vente groupée validée et capter l'argent.
- V4-38 (APPLIQUÉE) : engagements et offres figés après validation ; photos d'annonce figées après soumission.
- V4-39 (APPLIQUÉE) : tout paiement reçu mais non applicable (double, commande annulée, montant différent, stock revendu) notifie le super administrateur.
- V4-40 (APPLIQUÉE) : coop_offer_participants + écran « Voir les participants » / « Retirer ».
- Fonctions déployées : notchpay-webhook v22, notchpay-order v2, notchpay-create v26, notchpay-coop v7 (fermée, 410) ; market_pay / market_verify fermées.
- Testé : transactions annulées en base ; 28 cas sur les fonctions avec fausse base et fausse Notch Pay ; liste des participants à 360, 390 et 980 px. NON testé : paiement Notch réel, téléphone du promoteur.

## Lot duly-114 (22/12/2026) — Qui payer, combien, sur quel numéro
- CONSTAT : avant « Marquer reversé », le super administrateur ne voyait qu'un code de producteur (ventes groupées) et aucun nom ni numéro (marché, Boutique).
- CONSTAT (argent) : après une avance conservée, le marché et les ventes groupées affichaient le net de la commande entière au lieu du net de l'avance.
- Ajout : src/payout.tsx (bénéficiaire, montant, téléphone, compte du partenaire ; parts par producteur avec alerte si la somme ne correspond pas) ; le montant figure dans la confirmation. Aucun changement en base : lecture avec les droits existants (vérifié : super admin lit, utilisateur ordinaire ne voit pas les profils d'autrui).
- Testé : navigateur à 360, 390 et 980 px avec une fausse base (montants, HTML en texte brut, numéro absent, erreur de lecture, parts incohérentes). NON testé : téléphone du promoteur, vraies commandes à l'écran.
- Limite : le numéro vient du profil (modifiable par la personne) : appeler avant d'envoyer l'argent. Le versement reste manuel.

## Lot duly-115 / V4-41 (23/12/2026) — Notifications qui ouvrent la page, corrections vues pendant les essais
- VALIDÉ (essais du promoteur le 23/12, 03:07-03:25 + vérifié en base) : « À payer » avant reversement (lot 114), liste des participants (lot 113), réclamation avec photo puis « Libérer au vendeur » (commande be8a2d7f, lot 105), reversement enregistré, avance puis solde payés en sandbox (commande 0a057ef3).
- Notification touchée = page concernée ouverte (src/notiflink.ts) : bon onglet, défilement jusqu'à la commande entourée en orange ; « Ouvrir › » sur les lignes concernées. Liste blanche d'écrans, aucun lien lu dans le texte. Liste des notifications sans bordures grises.
- CONSTAT : « Marquer payée (secours) » utilisé sur la commande 7a1543af (aucun argent reçu) l'a passée « payée » avec « avance à payer ». Corrigé : confirmation avec le montant exact ; l'avance passe « soldée » (V4-41). La commande de test reste en l'état.
- CONSTAT : « Reversement à effectuer » indiquait le total (1 000) au lieu du montant à envoyer (930). Corrigé (V4-41, APPLIQUÉE après essai annulé). Les anciennes notifications gardent leur texte.
- CONSTAT : messages du serveur coupés au premier « : » (« vérifiez-le d'abord… »). Corrigé.
- Testé : application entière dans un navigateur à 360 et 390 px avec une fausse base (super admin et producteur), 8 notifications. NON testé : téléphone du promoteur.
- Constat non traité (décision du promoteur) : un compte « acheteur » n'a pas accès à l'écran des ventes groupées.

## Lot duly-116 / V4-42 (23/12/2026) — Les acheteurs achètent les ventes groupées
- DÉCISION promoteur (23/12, 03:46) : les ventes groupées sont destinées aux acheteurs externes (partenaires, entreprises), pas seulement aux producteurs.
- CAUSES : l'écran n'était pas autorisé aux comptes « acheteur », et la règle RLS ne montrait à un non-organisateur que les offres « ouvert » (une offre validée, la seule achetable, était invisible).
- Base (APPLIQUÉE, docs/migration_v4_42_acheteurs_ventes_groupees.sql) : lecture des offres « validé » pour les rôles acheteur et producteur. Testé en transaction annulée : acheteur voit et commande (puis annule), ne modifie pas, ne voit pas les parts ; autre producteur voit, ne peut ni modifier ni ajouter de kilos ; ouvrier et anonyme ne voient pas.
- Écran : onglet « Ventes groupées » pour l'acheteur (« À acheter » / « Mes commandes », sans engagement ni échanges), « À vendre » avec kilos disponibles, « Tout vendu », « En préparation » ; raccourci sur son accueil.
- Testé : application entière à 360 et 390 px avec un compte acheteur simulé (commande, message de paiement, retour) ; NON testé : téléphone du promoteur, paiement réel.
- Limites : paiement toujours réservé au super administrateur tant que live_enabled=false ; la vitrine publique (non connectés) montre seulement les offres « ouvert » ; pas de notification aux acheteurs quand une offre est mise en vente.

## Lot duly-117 / V4-43 (23/12/2026) — Les visiteurs voient les ventes groupées « À vendre »
- DÉCISION promoteur (23/12, 04:07) : oui, les personnes sans compte voient aussi les offres à vendre (statut validé).
- Base (APPLIQUÉE, docs/migration_v4_43_vitrine_ventes_a_vendre.sql) : lecture anonyme des offres « validé » sauf démonstration et description commençant par [TEST] ; fonction coop_available_public() (kilos restants seulement). Testé en transaction annulée : offre de test cachée, offre réelle visible (96 kg), engagements et commandes illisibles, modification et commande refusées.
- Conseiller de sécurité : nouvelle alerte attendue (fonction SECURITY DEFINER appelable sans compte, ne renvoie que des totaux).
- Vitrine : carte « À VENDRE » (kilos, prix, « Créer un compte pour acheter ») ; épuisées ou sans prix = masquées. Sur téléphone, les boutons des cartes passent sous le texte (design-choisi.css).
- Testé : navigateur à 360, 390 et 980 px avec une fausse base. NON testé : téléphone du promoteur. L'offre [TEST] 4552c981 reste en base (à purger avant l'ouverture) : aucune vente réelle n'apparaît donc pour l'instant.

## Lot duly-118 (23/12/2026) — En-tête de la page visiteur
- VALIDÉ (capture du promoteur, 23/12, 05:54, lot 117) : sans compte, l'offre [TEST] n'apparaît pas dans « Ventes groupées ».
- CONSTAT (même capture) : « Se connecter » recouvrait la fin de « DulyAgrivia » (reproduit à 320 et 360 px).
- Corrigé : boutons « Connexion » et « S’inscrire » ; si le texte est agrandi ou l'écran très étroit, ils passent sous le nom. Message vide : « Aucune vente groupée pour le moment. »
- Testé : navigateur à 320, 360 (texte normal, +15 %, +30 %), 390 et 980 px. NON testé : téléphone du promoteur.

## Lot duly-119 / V4-44 (23/12/2026) — Trois défauts trouvés en contrôlant les essais d'administration
- CONTRÔLE en base des essais du 23/12 au matin : photo « Tomate » ajoutée puis rétablie ; partenaire TEST suspendu / refusé / validé, laissé « refusé » ; un compte producteur supprimé, un autre désactivé ; suppression d'un ouvrier refusée (historique de diagnostic : normal).
- CORRIGÉ 1 : « Paiements en attente de confirmation manuelle » était toujours vide (lecture refusée : aucun lien payment_intents → profiles). Liste des demandes manuelles (sans Notch Pay), nom du demandeur, confirmation avant validation, 5 lignes puis « Voir les … ».
- CORRIGÉ 2 : « Rétablir » une photo ne supprimait pas le fichier du dépôt public (droit de lecture manquant). V4-44 APPLIQUÉE ; droits testés en transaction annulée (admin oui, producteur et anonyme non). Un fichier ancien reste dans app-images/slots (crop-tomate-…) : à supprimer depuis Supabase > Storage.
- CORRIGÉ 3 : les produits d'un partenaire refusé ou suspendu restaient affichés (la commande était déjà refusée par le serveur). Fonction shop_valid_partners() (identifiants des partenaires validés).
- À purger avant l'ouverture : les demandes PRO manuelles d'essai (payment_intents « non_configure »).
- Testé : navigateur à 360 et 390 px avec une fausse base ; build OK. NON testé : téléphone du promoteur, suppression réelle d'un fichier après V4-44.

## Lot duly-120 / V4-45 (23/12/2026) — Modifier une fiche d'intrant (annuaire)
- VALIDÉ (capture du promoteur, 06:39 + journaux) : liste des demandes manuelles affichée (lot 119) ; « Rétablir » supprime bien le fichier (photo ananas 06:37-06:38).
- Avec l'accord du promoteur (06:41) : les 42 anciennes demandes PRO manuelles d'essai sont passées « failed » (rejetées, historique conservé) ; aucun PRO ni fait CFE modifié (essai annulé avant).
- CONSTAT (06:54) : aucune fiche d'intrant ne pouvait être modifiée (ajout et masquage seulement), alors que je lui avais demandé d'y ajouter un téléphone.
- Ajout : bouton « Modifier » (ou toucher le nom) : le formulaire se remplit, « Enregistrer les modifications » / « Annuler » ; photos retirables ; téléphone modifiable ou effaçable ; « Unité de vente » refuse un nombre seul (« 4000 » avait été saisi à la place du prix).
- Base (APPLIQUÉE, docs/migration_v4_45_menage_photos_intrants.sql) : lecture admin du dépôt product-labels, sans quoi la suppression d'une photo ne supprime rien. Testé en transaction annulée.
- Testé : navigateur à 360, 390 et 980 px avec une fausse base. NON testé : téléphone du promoteur, vraie suppression d'une photo d'intrant.
- Reste : ancien fichier app-images/slots/crop-tomate-1798003104390.jpg (lot 119).

## Lot duly-121 / V4-46 et V4-47 (23/12/2026) — Photos du marché réellement supprimables ; acheteurs prévenus d'une vente groupée
- VALIDÉ (promoteur + vérifié en base, 23/12) : « Modifier » une fiche d'intrant (lot 120) ; les 2 fiches ont un téléphone. « Fonge ici » a encore « 4000 » dans « Unité de vente » (à déplacer dans le prix).
- V4-46 (APPLIQUÉE) : le dépôt market-images n'avait pas de droit de lecture, donc la suppression d'une photo ne supprimait rien (même défaut que les lots 119 et 120). Aucun fichier orphelin en base au 23/12.
- V4-47 (APPLIQUÉE) : quand une vente groupée passe « validé » (avec prix et kilos engagés), les comptes acheteurs reçoivent une notification dans la cloche, une seule fois par offre. La toucher ouvre « Ventes groupées » (bon secteur) sur l'offre.
- Testé : transaction annulée (1 notification, pas de doublon à la revalidation, démonstration et offre sans prix ignorées ; photos visibles seulement par leur auteur et l'admin) ; navigateur à 360 et 390 px avec une fausse base. NON testé : téléphone, suppression réelle d'une photo d'annonce.
- Limites : cloche seulement (ni SMS ni e-mail) ; les offres déjà validées avant ce lot ne notifient personne.

## Lot duly-122 (23/12/2026) — Barre de recherche « Que cherchez-vous ? »
- VALIDÉ (lot 121 fusionné le 23/12, PR 107) ; notification acheteur à essayer par le promoteur.
- DEMANDE promoteur (23/12, 07:22) : retrouver facilement les onglets et les boutons, surtout sur téléphone et pour une mauvaise vue.
- Fait : src/search.tsx, barre visible sur toutes les pages (connecté), grandes lignes, bouton « Dicter ». Une ligne touchée ouvre la page, l'onglet, et entoure en orange le titre ou le bouton. La recherche ne touche jamais un bouton d'action. Pour les outils d'un champ ou d'un troupeau : message « Touchez d'abord votre champ / troupeau », puis l'onglet s'ouvre. Résultats limités aux écrans autorisés pour le rôle. Liste fixe dans le code : aucune requête, rien d'enregistré.
- Règle : tout nouvel écran, onglet ou bouton important doit être ajouté à la liste ENTRIES de src/search.tsx.
- Testé : navigateur (fausse base) producteur PRO et non PRO, acheteur, ouvrier, super admin, à 320, 360, 390 et 980 px ; bouton Retour. NON testé : téléphone du promoteur, vraie dictée.
- Limites : trouve des pages et des boutons, pas une offre ou un produit précis ; absente de la vitrine publique (non connectés).

## Lot duly-123 (23/12/2026) — Recherche : exemple lisible
- VALIDÉ (capture du promoteur, 23/12, 07:49) : la barre de recherche du lot 122 (PR 108, fusionnée) s'ouvre sur son téléphone avec « Dicter » et « Les plus utilisés ». La saisie et la dictée ne sont pas encore observées.
- CONSTAT (même capture) : l'exemple dans la case était coupé. Corrigé : « Ex. : vendre » ; la ligne « Accueil » n'est plus répétée deux fois.

## Lot duly-124 (23/12/2026) — Vente groupée : pas de validation sans prix ni kilos
- VALIDÉ (captures du promoteur, 07:57-08:01 ; lots 122-123, PR 108-109) : recherche « engrais » → message « Touchez d'abord votre champ » → champ → onglet Calculateurs. Dictée non observée.
- CONSTAT (essai du lot 121, vérifié en base) : l'offre be16edd5 a été validée SANS prix ; aucun acheteur prévenu, aucun achat possible, et la validation est définitive. L'écran ne le signalait pas assez.
- Corrigé (src/community.tsx) : le prix est obligatoire à la création ; « Valider l'offre » est refusé avec un message si le prix manque ou si aucun kilo n'est engagé.
- Testé : composant dans un navigateur à 360 px avec une fausse base. NON testé : téléphone, notification acheteur réelle (à refaire avec un prix).
- Limite : contrôle à l'écran seulement (la base accepte toujours une offre sans prix). Offres de test à purger avant l'ouverture : 7fee57ff, 81425236 (annulées), be16edd5 (validée sans prix).

## Lot duly-125 / V4-48 (23/12/2026) — Notifications plus claires (captures de 09:04)
- VALIDÉ (capture du promoteur, 23/12) : toucher une notification ouvre la bonne commande (cadre orange, lot 115).
- QUESTION du promoteur : le compte AKOM a 19 notifications sans rien faire. Vérifié en base : elles sont à lui (vendeur des produits [TEST], acheteur = super admin) ; un autre producteur en voit 0.
- CORRECTION d'une note du lot 97 : l'exploitation « Chat de Bad John » (vente groupée de test 4552c981) APPARTIENT à AKOM.
- V4-48 (APPLIQUÉE, docs/migration_v4_48_message_vendeur_reception.sql) : au vendeur, « Réception confirmée » dit maintenant que DulyAgrivia reverse l'argent et qu'il n'a rien à faire. Testé en transaction annulée. Les anciennes notifications gardent leur texte.
- Écrans : bouton « Tout marquer comme lu » (compte connecté seulement ; ajouté à la recherche), rôle en français sur le Profil, espace entre les deux boutons « Mes données personnelles », plus de « solde » affiché sur une avance rendue ou conservée.
- Testé : application dans un navigateur à 360 px avec une fausse base (compte producteur). NON testé : téléphone du promoteur ; affichage du solde vérifié par relecture et compilation seulement.

## Lot duly-126 (23/12/2026) — Relire le prix avant de valider ; retirer une vente groupée
- VALIDÉ (captures du promoteur, 09:54 ; lot 121) : le compte acheteur reçoit « Nouvelle vente groupée à acheter » ; « Tout marquer comme lu » s'affiche (lot 125).
- CONSTAT (même capture, vérifié en base) : offre de test 3926ac91 validée à 100 500 FCFA/kg (201 000 000 FCFA pour 2 000 kg), description « Test » sans crochets (donc visible des visiteurs), et aucun bouton pour la retirer après validation.
- Corrigé (src/community.tsx) : la validation affiche kilos, prix au kg et total à relire ; aperçu du total à la création ; bouton « Retirer de la vente » sur une offre validée (organisateur ou admin ; statut « annulé », déjà autorisé par le serveur). Ajouté à la recherche.
- Testé : composant dans un navigateur à 360 px avec une fausse base (refus = aucune écriture ; retrait = statut annulé). NON testé : téléphone du promoteur, retrait réel.
- Limite : les commandes déjà passées sur une offre retirée restent à traiter à la main ; l'offre 3926ac91 reste en ligne tant que le promoteur ne la retire pas.

## Lot duly-127 (23/12/2026) — Offre annulée lisible, onglet « Échanges » visible
- VALIDÉ (capture du promoteur, 15:10 + vérifié en base ; lot 126) : « Retirer de la vente » fonctionne ; l'offre 3926ac91 est « annulé », aucune commande.
- CONSTAT (même capture) : l'offre annulée affichait « 0 kg engagés » et « dont vous : 2 000 kg » (le serveur ne calcule pas le total des offres annulées) ; l'onglet « Échanges » sortait de l'écran.
- Corrigé : une offre annulée affiche seulement « Offre annulée : elle n'est plus en vente. » ; les onglets de la Coopérative passent à la ligne. Aucun changement en base.
- Testé : composant dans un navigateur à 320, 360, 390 et 980 px avec une fausse base. NON testé : téléphone du promoteur.
- L'offre be16edd5 (Banane douce, sans prix) reste « validé » : à retirer avec le même bouton.

## Lot duly-128 / V4-49 (23/12/2026) — Audit général
- DEMANDE promoteur (23/12, 15:23) : tester tout le site (bons et mauvais usages), corriger, et lister ce qu'il doit faire. Rapport : docs/AUDIT_GENERAL_23-12-2026.md.
- V4-49 (APPLIQUÉE, docs/migration_v4_49_audit_general.sql) : propositions d'appels d'offres, tâches d'ouvrier, ajout d'ouvriers, marque démo, ventes saisies et annonces protégées côté serveur ; 69 contrôles de valeurs et de longueurs (NOT VALID) ; inscription d'un ouvrier avec tâche préassignée réparée. Écritures de l'application revérifiées en transaction annulée (annonce, vente PRO, proposition, tâche : acceptées).
- Application : échappement HTML dans la carte (src/safe.ts), écran admin fermé aux non-administrateurs, messages en français (src/frerrors.ts), bandeau de panne (src/neterror.tsx), anti double envoi (src/antidouble.ts), nom obligatoire à l'inscription, dates avec année, nombres français, étiquettes, textes longs.
- public/_headers : Content-Security-Policy. TOUTE nouvelle source externe (script, style, API) doit y être ajoutée, sinon le navigateur la bloque.
- Testé : navigateur avec faux serveur (tous rôles, comptes vides, pannes, textes longs, CSP) ; build OK ; types : 19 anciennes erreurs, aucune nouvelle. NON testé : téléphone, paiements réels, photos réelles, dictée, e-mails, diagnostic IA.

## Lot duly-129 (23/12/2026) — Démarrage sans réseau
- CONSTAT (captures du promoteur, 16:53 et 16:57) : hors connexion, écran « Connexion impossible » qui demandait de contacter l'administrateur et ne proposait que « Se déconnecter » (impossible de se reconnecter sans réseau). Le message hors connexion du lot 128 s'affiche bien.
- Corrigé : écran « Pas de connexion » avec « Réessayer » (nouvel essai automatique au retour du réseau) ; « contactez l'administrateur » seulement si le profil n'existe pas ; bouton sur l'écran d'attente après 8 s ; session expirée sans réseau = plus de page visiteur ; « Réessayer » ne recharge que si le site répond (sinon page d'erreur du navigateur) ; plus d'écran d'erreur passager juste après la connexion. Aucun changement en base.
- Fichiers : src/offline.tsx, src/netcheck.ts, src/neterror.tsx, src/frerrors.ts, src/main.tsx, src/design-choisi.css.
- Testé : navigateur à 360 px avec une fausse base (15 cas). NON testé : téléphone du promoteur.
- Limite : sans réseau, le site ne s'ouvre pas s'il n'est pas déjà ouvert (pas de mode hors ligne).

## Lot duly-130 (23/12/2026) — Sans réseau : jamais de « 0 » trompeur
- VALIDÉ (promoteur, 23/12, 17:18-17:23, lot 129) : photos, images et carte s'affichent bien (politique de sécurité du contenu confirmée) ; sans réseau, le message apparaît sur l'accueil. Le bouton « Réessayer » après retour du réseau n'est pas encore signalé.
- CONSTAT (reproduit à partir de sa capture) : après environ 7 s sans réseau, l'accueil affichait « 0 ha, 0 ferme, Créez votre premier champ ». Même défaut sur Ma ferme, Cheptel, Mes tâches (« Aucune tâche »).
- Corrigé (src/main.tsx) : « Vos informations ne sont pas chargées. Rien n'est effacé » + bouton « Recharger mes informations » ; pas de « aucun champ / troupeau » pendant le chargement.
- CONSTAT : le menu du bas de l'ouvrier affichait deux fois « Mes » ; il affiche « Tâches » et « Champs ».
- Testé : navigateur à 360 px avec une fausse base (accueil, Ma ferme, cheptel, ouvrier ; réseau coupé puis rétabli ; comptes vides). NON testé : téléphone.
- Limite : les autres listes (marché, appels d'offres, notifications…) s'appuient sur le bandeau.

## Lot duly-131 / V4-50 (23/12/2026) — Alertes du quotidien et accueil du producteur
- DEMANDE promoteur (23/12, 17:47-17:53) : poursuivre selon les cahiers des charges ; « Oui » au secteur proposé (alertes, cahier §18 : 2 types sur 8 existaient ; accueil producteur, maquette §8).
- Base (APPLIQUÉE, docs/migration_v4_50_alertes_quotidiennes.sql) : appels d'offres sur les cultures / élevages du producteur (1 par acheteur, produit et jour, 5 au plus par jour, sans texte libre de l'acheteur) ; tâche nouvelle / modifiée / annulée pour l'ouvrier, tâche terminée pour l'exploitant ; `daily_alerts()` chaque jour à 06 h (heure de Douala, tâche pg_cron `daily-alerts`) : récolte proche, délai avant récolte, travail à refaire, tâche en retard, fin d'abonnement PRO. Clé anti-doublon dans `alert_log` (aucun droit client). L'utilisateur ne peut plus modifier que `read_at` d'une notification. Délai avant récolte borné à 0-365 jours.
- Écrans : accueil producteur (agriculture et élevage) « À faire aujourd’hui » et « Appels d’offres pour vous » en haut (src/alerts.tsx) ; chaque alerte ouvre le bon champ, onglet ou carte ; case facultative « Délai avant récolte » dans le journal des travaux (produits phytosanitaires) : sans elle, les alertes de délai ne peuvent pas exister ; onglet ouvert toujours visible ; recherche complétée.
- Testé : transactions annulées en base ; navigateur à 320, 360 et 980 px avec une fausse base (33 contrôles) ; conseiller de sécurité : seul ajout attendu (`alert_log` sans règle). Essai annulé de `daily_alerts()` sur la vraie base le 23/12 : 0 alerte due.
- NON testé : téléphone du promoteur ; premier passage réel de 06 h.
- Limites : cloche de l'application seulement (ni SMS, ni e-mail, ni notification du téléphone) ; le délai avant récolte est saisi par la personne d'après l'étiquette.

## Lot duly-132 / V4-51 (23/12/2026) — Cartes écrasées sur téléphone ; tâches sans ouvrier
- CONSTAT (promoteur, 18:23) : après une réponse à un appel d'offres, texte en colonne verticale sur toute la page. REPRODUIT : sur la carte, image, texte et boutons restaient sur une seule ligne (carte de 404 px sur un écran de 360 px).
- Corrigé (design-choisi.css, téléphone) : les boutons des cartes passent sous le texte ; propositions et listes d'administration ne s'écrasent plus. Même défaut sur « Mes tâches » (ouvrier), Boutique, ventes, champ.
- Règle : un détecteur de texte écrasé (tous écrans, tous rôles, 360 px, texte agrandi de 30 %) est passé de 65 constats à 0. Ne pas mettre texte + boutons sur une ligne sans retour à la ligne.
- CONSTAT : une tâche déjà créée ne pouvait être confiée à personne (seulement annulée). Ajout : « Confier à un ouvrier » / « Changer d’ouvrier », « Remettre la tâche » (annulée), mention « compte désactivé » (non choisissable).
- Base (APPLIQUÉE, docs/migration_v4_51_ouvriers_desactives.sql) : farm_disabled_workers(p_farm) (exploitant ou admin seulement) ; l'ouvrier est prévenu quand une tâche annulée lui est remise. Essai annulé conforme.
- Testé : navigateur à 320, 360 et 980 px avec une fausse base ; anciens essais alertes et recherche repassés ; types : 19 anciennes erreurs, aucune nouvelle. NON testé : téléphone du promoteur.

## Lot duly-133 (23/12/2026) — Cadre « Aucune proposition » et dates du journal des tâches
- VALIDÉ (captures du promoteur, 18:52 et 18:54, lot 132) : « Remettre la tâche » puis Dady sur Dessouchage ; carte Tomate des appels d'offres lisible.
- CONSTAT (captures) : « Aucune proposition reçue » collé au bord de son cadre ; « Du / Au » rempli avec 24-25/12 vide le journal (ces dates filtrent la création ou la fin, pas l'échéance).
- Corrigé : marge dans le cadre ; phrase d'explication sous « Du / Au ». Aucun changement en base.
- Testé : navigateur à 320, 360 et 980 px avec une fausse base. NON testé : téléphone du promoteur.
- Ouvert : pas d'écran pour changer l'échéance d'une tâche (proposé, en attente d'accord).

## Lot duly-134 / V4-52 (23/12/2026) — La date d'une tâche ne se change pas ; retard visible
- RÈGLE du promoteur (19:08) : la tâche se fait le jour prévu ; un retard peut se compter en heures, pas en jours ; on ne change pas la date (cela fausserait le suivi). NE PAS construire de bouton « Changer la date ».
- Base (APPLIQUÉE, docs/migration_v4_52_date_tache_verrouillee.sql) : la date prévue est refusée en modification (exploitant, ouvrier, admin) ; l'heure de fin est posée par le serveur et ne se modifie pas. Testé en transaction annulée.
- Écrans (src/late.ts) : « En retard de N jour(s) » / « Faite avec N jour(s) de retard » dans le journal du champ, l'accueil et « Mes tâches » de l'ouvrier.
- Limites : une tâche peut encore être annulée puis recréée avec une autre date (l'annulation reste au journal) ; pas de rappel à l'ouvrier le jour même (proposé, en attente d'accord).
- PR 119 (lot 133) fusionnée et en ligne.

## Lot duly-135 / V4-53 (23/12/2026) — Rappel le matin même de la tâche
- ACCORD du promoteur (19:15) après la règle du lot 134.
- Base (APPLIQUÉE, docs/migration_v4_53_rappel_tache_du_jour.sql) : `daily_task_reminders()`, tâche pg_cron `daily-task-reminders` à 06 h (Douala). Tâche prévue ce jour, non terminée : « Tâche à faire aujourd’hui » à l'ouvrier actif ; sinon « Tâche du jour sans ouvrier » à l'exploitant. Une seule fois par tâche. Non appelable par les utilisateurs.
- Écran : toucher le rappel ouvre « Mes tâches » (ouvrier) ou Champ → Équipe (exploitant).
- Testé : transaction annulée (ouvrier, demain, sans ouvrier, désactivé, rejeu) ; navigateur à 360 px avec une fausse base. NON testé : premier passage réel de 06 h, téléphone.
- Limites : cloche de l'application seulement (ni SMS, ni notification du téléphone) : l'ouvrier doit ouvrir l'application ; aucune tâche n'était prévue ce jour au moment de l'essai.
- PR 120 (lot 134) fusionnée et en ligne.


## Lot duly-136 / V4-54 (23/12/2026) — Sonnerie de l'ouvrier, rappels du téléphone, tâches répétées
- DEMANDE promoteur (23/12, 19:17) : alertes quotidiennes (arrosage, traitement, rappel après 3 / 5 / 7 / 14 jours), avec sonnerie, qui continuent tant que la tâche n'est pas terminée.
- CONSTAT : la répétition des tâches (« tous les … jours ») était enregistrée mais jamais exécutée : aucune tâche suivante n'était créée. Aucune tâche n'avait ce réglage le 23/12.
- Base (APPLIQUÉE, docs/migration_v4_54_taches_repetees_et_alertes.sql) : `spawn_recurring_tasks()` (06 h Douala, avant le rappel du matin) crée la tâche suivante de chaque série, même si la précédente n'est pas faite ; la série s'arrête si la dernière est annulée ou la répétition retirée ; `series_id` et `started_at` posés par le serveur ; répétition = date obligatoire, 1 à 365 jours.
- Ouvrier (src/taskalarm.tsx) : bandeau rouge sur toutes ses pages ; sonnerie + vibreur toutes les 10 s tant qu'une tâche due n'est pas terminée ; « Commencer » = 1 h de calme ; silence de 20 h à 6 h. Le navigateur exige un premier toucher pour autoriser le son (bouton « Activer la sonnerie »).
- Application fermée (Web Push : public/sw.js, src/push.ts, fonction `task-push`, cron `task-push` 06:05-18:35 toutes les 30 min) : une notification répétée, PAS une sonnerie continue. Clés VAPID créées par la fonction et gardées en base sans droit côté navigateur ; adresses limitées aux services de notification connus ; abonnement supprimé à la déconnexion.
- Exploitant (Champ → Équipe) : boutons de date rapide (aujourd'hui, demain, 3, 5, 7, 14 jours), « Répéter ce travail », « Arrêter la répétition ».
- Testé : transactions annulées en base ; navigateur à 320, 360 et 980 px avec une fausse base (son simulé, horloge simulée) ; affichage de la notification par sw.js dans Chromium ; envoi serveur jusqu'à Google avec une fausse adresse (refusée puis supprimée) ; appels sans identité refusés (401).
- NON testé : son réel, vibration et notification sur un vrai téléphone ; premier passage réel de 06 h.
- Limites : un téléphone en économie de batterie peut retarder les notifications ; hors ligne, rien n'arrive ; l'exploitant ne reçoit pas cette sonnerie.

## Lot duly-137 (23/12/2026) — « Écouter » et « Aide » dans la barre du haut
- PR 121 et 122 (lots 135-136) fusionnées, construction réussie. Sonnerie et notification pas encore essayées sur téléphone.
- CONSTAT (captures du promoteur, 19:43-19:44) : barre du menu au milieu de l'écran = Chrome montrait une image figée de la page (« Aperçu » dans la barre d'adresse), explication probable ; sur le site en marche (essai navigateur), la barre reste en bas. Aucun changement de code pour cela.
- CONSTAT (mêmes captures) : les boutons ronds « Aide » et « Écouter » recouvraient « Voir » et le texte des tâches.
- Corrigé : connecté, les deux boutons sont dans la barre du haut (toujours visible) ; la fenêtre d'aide a son bouton ✕ ; sous 360 px, seul le logo s'affiche. La page visiteur garde le bouton « Aide » flottant.
- Base : réponse de l'aide sur la lecture à voix haute mise à jour (docs/migration_v4_55_aide_bouton_ecouter.sql, appliquée).
- Testé : navigateur à 320, 360, 390 et 980 px avec une fausse base (producteur, ouvrier, acheteur, super admin, visiteur). NON testé : téléphone du promoteur.

## Lot duly-138 / V4-56 (23/12/2026) — Marché : zone de production et filtres
- « Continué » du promoteur : secteur choisi d'après le cahier des charges §7 et §14 (filtres du marché, zone de production), qui n'étaient pas faits (recherche par nom de culture seulement).
- Base (APPLIQUÉE, docs/migration_v4_56_zone_offres_marche.sql) : market_listings.region (liste fixe) et locality (60 caractères). Saisie par le vendeur, aucune position GPS. Essai annulé conforme : région hors liste et ville trop longue refusées ; modifiable en brouillon, figée après soumission.
- Écrans (src/marketfilters.tsx) : recherche (produit ou ville, sans tenir compte des accents), filtres zone / quantité minimale / date / statut, zone sur les cartes, la vitrine et la modération.
- Ajout : « Modifier » une offre en brouillon ou « modification demandée » (avant, le vendeur ne pouvait qu'ajouter des photos).
- Corrigé : la barre du bas recouvrait le bas de toutes les fenêtres de saisie ; erreur du serveur cachée derrière la fenêtre de publication ; lecture impossible affichée comme « aucune offre ».
- Testé : navigateur à 320, 360 et 980 px avec une fausse base ; recherche du site. NON testé : téléphone du promoteur, vraie publication avec photos.
- Limites : pas de filtre par distance ; les offres sans zone n'apparaissent pas quand une zone est choisie ; la quantité filtrée est la quantité annoncée.

## Lot duly-139 / V4-57 (23/12/2026) — Réponses aux appels d'offres : dates comparées, motif de refus
- « Continué » : secteur choisi dans le cahier des charges §8 et la maquette 15-16 (fonction centrale restée incomplète).
- CONSTAT 1 : la date de récolte n'était ni calculée ni comparée ; on pouvait répondre avec un champ d'une autre culture.
- CONSTAT 2 : l'application calculait les dates de récolte un jour trop tôt (heure locale puis UTC). Corrigé ; les prévisions automatiques déjà enregistrées ont été décalées d'un jour (les corrections faites par le producteur ne sont pas touchées).
- Règle (choix de l'ingénieur, modifiable) : réponse BLOQUÉE si la récolte (d'après le champ ou annoncée) arrive après la date limite + tolérance ; SIGNALÉE si elle est prête avant la période.
- Base (APPLIQUÉE, docs/migration_v4_57_reponses_appels_offres.sql) : culture / espèce contrôlée, `field_harvest_date` posée par le serveur, `refusal_reason` (acheteur seulement, 300 caractères), motif repris dans la notification, date « Au » jamais avant « Du ». Testé en transaction annulée.
- Écrans (src/tenderfit.tsx) : date calculée et verdict avant l'envoi, confirmation, erreur visible dans la fenêtre ; acheteur : compatibilité, date d'après le champ, commentaire, confirmation avant d'accepter, motif facultatif au refus, avertissement au-delà de 6 mois.
- Testé : navigateur à 320, 360 et 980 px avec une fausse base. NON testé : téléphone du promoteur.
- Limites : pour l'élevage, pas de date calculée sans prévision enregistrée ; les propositions déjà en base ne sont pas recontrôlées ; « plantation réelle après acceptation » (cahier §8) non construite.

## Lot duly-140 / V4-58 (23/12/2026) — Après acceptation d'un appel d'offres : mise en relation et suivi de plantation
- « Continué » : secteur choisi dans le cahier des charges §8 (ce qui se passe après l'acceptation n'existait pas : aucune coordonnée, aucun suivi).
- Règles : rien n'est partagé sans le choix de chaque personne (acheteur et producteur séparément, administrateur compris) ; numéro obligatoire pour partager ; partage retirable ; date réelle de plantation saisie une seule fois par le producteur (proposition acceptée avec un champ, entre aujourd'hui moins 2 ans et aujourd'hui), récolte estimée calculée par le serveur d'après le cycle de la culture ; la date de plantation de la fiche du champ n'est pas modifiée.
- Base (APPLIQUÉE, docs/migration_v4_58_mise_en_relation_plantation.sql) : colonnes de partage et de plantation sur tender_responses, déclencheur tender_response_follow, fonction tender_contacts() (nom et numéro seulement, propositions acceptées et consenties), notifications « Plantation enregistrée » et « Numéro partagé ». Testé en transaction annulée (22 contrôles conformes).
- Écrans : bloc « Mise en relation » (src/afteraccept.tsx : Appeler, WhatsApp, partager / ne plus montrer, plantation), case facultative (décochée) dans la réponse à un appel, « Mes coordonnées » sur le Profil (les ouvriers ne l'ont pas), recherche complétée, notification qui ouvre la carte.
- Politique de confidentialité complétée (version projet-2026-12-23, à valider par le juriste).
- Testé : navigateur à 320, 360 et 980 px avec une fausse base (144 contrôles) ; anciens essais (lots 135, 137, 138, 139) repassés ; types : 19 anciennes erreurs, aucune nouvelle. NON testé : téléphone du promoteur, vrais appels / WhatsApp.
- Limites : pas de messagerie dans l'application ; une plantation saisie par erreur ne se corrige pas à l'écran ; élevage : mise en relation seulement, pas de suivi de plantation.
- Lot 139 : mis en ligne après un nouvel essai manuel dans Cloudflare (jeton de construction remplacé).

## Lot duly-141 / V4-59 (23/12/2026) — Les numéros ne sont plus échangés entre acheteur et vendeur
- DEMANDE promoteur (23/12, 21:57) : risque que le marché se fasse hors de la plateforme ; il faut un modérateur entre acheteur et producteur.
- DÉCISION promoteur (23/12, 22:06) : l'argent des avances reste bloqué jusqu'à la livraison. Ordre : (a) masquage des numéros, (b) avances sur appels d'offres, (c) messagerie modérée.
- Base (APPLIQUÉE, docs/migration_v4_59_masquage_numeros.sql) : vendeur et partenaire ne voient une commande (adresse, téléphone) qu'après paiement ; partage des numéros après acceptation arrêté (`tender_contacts()` ne renvoie plus rien) ; numéros camerounais, e-mails et liens WhatsApp / Telegram masqués à l'écriture dans les annonces, appels d'offres, propositions, ventes groupées et produits ; à l'acceptation, le super administrateur reçoit « Mise en relation à faire ».
- Écrans : bloc « Mise en relation » sans partage ; le modérateur (administrateur) voit les noms et numéros des deux parties avec Appeler / WhatsApp ; case de partage retirée de la réponse ; textes de la vitrine sur la négociation directe retirés.
- Juridique (version projet-2026-12-23b, à valider) : confidentialité et CGU section 6 (mise en relation, interdiction de contourner la plateforme).
- Testé : transactions annulées en base (15 textes, droits de lecture, acceptation) ; navigateur à 320, 360 et 980 px avec une fausse base. NON testé : téléphone du promoteur.
- Limites : le masquage ne voit pas un numéro écrit en lettres, découpé de façon inhabituelle ou placé sur une photo ; les textes déjà enregistrés avant le lot ne sont pas réécrits ; l'annuaire fournisseurs et la Communauté ne sont pas masqués ; un numéro déjà vu reste connu ; tant que la messagerie et l'avance sur appels d'offres ne sont pas construites, le modérateur fait le lien par téléphone.


## Lot duly-142 / V4-60 (23/12/2026) — Accord garanti sur appel d'offres ; numéro de l'acheteur réservé à DulyAgrivia
- DEMANDE promoteur (23/12, 22:02 et 22:06) : garantie pour éviter qu'un produit se gâte au champ ; l'argent reste bloqué jusqu'à la livraison.
- Règles : prix au kilo obligatoire dans la réponse du producteur ; après acceptation l'acheteur confirme l'accord ; avance 30 % sous 48 h puis complément 20 % au plus tard 15 jours avant la récolte (50 % d'un coup si la récolte est proche) ; solde 48 h après « commande prête » ; le numéro de l'acheteur n'est plus montré au producteur.
- Base (APPLIQUÉE, docs/migration_v4_60_garantie_appels_offres.sql) : l'accord réutilise la commande du marché (origin « appel_offres ») ; table order_contacts ; montants calculés par le serveur ; tâche pg_cron tender-deals-tick.
- Fonctions déployées : notchpay-order v3, notchpay-refund v10.
- CFE : docs/cfe_migration_14_agrivia_complement.sql NON APPLIQUÉE (projet CFE non accessible). Après application : select public.cfe_activer_complements(); sur AgroConnect.
- Testé : transactions annulées en base ; navigateur à 320, 360 et 980 px avec une fausse base. NON testé : paiement Notch réel du complément, téléphone du promoteur.
- Limites : paiement fermé au public (live_enabled=false) ; conservation de fonds pour des tiers à valider par le juriste (zone CEMAC).

## Lot duly-143 / V4-61 (23/12/2026) — Messagerie gérée par DulyAgrivia
- DEMANDE promoteur (23/12, 22:25) : c'est lui qui met en relation ; tout passe par la plateforme.
- Base (APPLIQUÉE, docs/migration_v4_61_messagerie.sql) : chat_threads / chat_messages / chat_reads / chat_reports, SANS aucun droit direct (tout passe par des fonctions qui vérifient le rôle) ; dépôt privé chat-photos.
- Règles : ouvriers exclus ; vendeur d'une commande seulement après paiement ; proposition refusée = plus d'écriture ; numéros et e-mails masqués (sauf administration) ; 30 messages / 10 min ; signalement, retrait, fermeture (journalisés).
- Écrans : src/messages.tsx (menu Plus / barre latérale, propositions, commandes payées, notifications, bandeau des non lus sur l'accueil), recherche complétée.
- Juridique : CGU « 6 quater » et confidentialité (version projet-2026-12-23d, à valider).
- Testé : transactions annulées en base (droits, masquage, photos) ; navigateur à 320, 360 et 980 px avec une fausse base ; conseiller de sécurité : ajouts attendus seulement (4 tables sans règle, fonctions chat_*). NON testé : téléphone du promoteur, vraie photo.
- Limites : pas de sonnerie ni de notification téléphone pour les messages (cloche et compteur dans l'application) ; rafraîchissement toutes les 15 à 20 s ; le masquage ne lit pas le contenu des photos.

## Lot duly-144 / V4-62 (23/12/2026) — Carnet des acheteurs à démarcher
- DEMANDE promoteur (23/12, 22:25) : but premier de la plateforme = trouver des clients, partenaires et industries et les mettre en relation avec les producteurs.
- Base (APPLIQUÉE, docs/migration_v4_62_carnet_acheteurs.sql) : table buyer_prospects, RLS super administrateur seulement ; 5 fiches de départ issues de la presse, « à vérifier », sans aucun numéro ni e-mail inventé.
- Écran (src/prospects.tsx, menu Plus / barre latérale) : ajouter, chercher, statut, relance, produits en vente rapprochés, message préparé (WhatsApp, e-mail, copie). La plateforme n'envoie rien : le promoteur envoie lui-même.
- Testé : droits en transaction annulée ; navigateur à 320, 360 et 980 px avec une fausse base. NON testé : téléphone, vrai envoi WhatsApp.
- Limites : pas de recherche automatique d'entreprises ; la relance s'affiche dans le carnet seulement (pas de notification).

## Lot duly-145 / V4-63 (23/12/2026) — Messages, Communauté et Votre avis réunis
- DEMANDE promoteur (23/12, 23:22, capture du menu « Plus ») : trois entrées qui se ressemblent, n'en garder qu'une pour les trois.
- Écran : une seule entrée « Messages » (menu Plus et barre latérale) avec les onglets « Privés », « Communauté », « Votre avis » et une phrase qui dit qui lit. Acheteur : Privés et Votre avis. Ouvrier : « Votre avis » seul (pas de messagerie). Rien n'est supprimé : mêmes écrans, mêmes données, notifications et recherche inchangées.
- Administration : sur un avis reçu, bouton « Répondre » qui ouvre la conversation privée avec la personne (pas pour un ouvrier, exclu de la messagerie).
- Aide : 4 réponses mises à jour (docs/migration_v4_63_aide_messages.sql).
- Administration (écran de gestion) reste à part : ce n'est pas un outil d'échange. Coopérative > « Échanges » montre toujours le même fil que « Communauté » (raccourci laissé).
- Testé : navigateur à 320, 360 et 980 px avec une fausse base (producteur, acheteur, ouvrier, super admin, 172 contrôles) ; essai messagerie (lot 143) repassé. NON testé : téléphone du promoteur.

## Lot duly-146 / V4-64 (31/12/2026) — CFE réactivé, réveil automatique, complément d'avance
- DEMANDE promoteur (31/12) : réactiver le CFE, l'empêcher de se remettre en pause (il l'a demandé explicitement, via GitHub ou autrement), annuler 4 vieilles tâches d'ouvrier.
- CFE (projet anpqemhipazuljpsayrn, compte Supabase « Dorelstevia ») : était en pause (inactivité) ; restauré. 16 faits DulyAgrivia intacts. Un fait DORELLE_STEVIA « non_traitable » présent (non traité ici).
- Réveil : fonction « reveil » (verify_jwt=false, une lecture, aucune donnée, aucune clé) sur AgroConnect ET sur le CFE ; tâche pg_cron `cfe-reveil` toutes les 3 h (AgroConnect → CFE) avec notification « Le CFE ne répond pas » au super admin (1 par jour au plus) ; workflow GitHub `.github/workflows/reveil.yml` toutes les 6 h vers les deux projets (échec = e-mail GitHub). docs/migration_v4_64_reveil_cfe.sql (appliquée).
- CFE cfe_14 (complément d'avance) APPLIQUÉE après essai annulé (débit = crédit) ; sur AgroConnect : cfe_activer_complements() exécuté.
- Base AgroConnect : 4 tâches de test de novembre passées « cancelled ».
- Limites : Supabase ne garantit pas qu'un projet gratuit reste actif (seul le plan Pro le garantit) ; le planning GitHub d'un dépôt public s'arrête après 60 jours sans activité sur le dépôt ; non encore observé sur 7 jours.

## Lot duly-147 (31/12/2026) — « Signaler » visible et petits défauts vus aux tests
- CONSTAT (essais du promoteur) : « Signaler » semblait sans effet. Vérifié en base : aucun signalement enregistré. La fonction serveur marche (essai annulé) ; le message d'erreur (3 lettres minimum) ou de réussite s'affichait tout en bas, hors de l'écran.
- Corrigé (src/messages.tsx) : saisie sous le message concerné, choix rapides, erreur et « ✓ Signalé » au même endroit. Aucun changement en base.
- Aussi : bouton « Dicter » mis en forme ; « d’Avocat » au lieu de « de Avocat » ; accueil : « À définir » au lieu de « 0 t » quand aucun volume n'est connu.
- Testé : navigateur à 320, 360 et 980 px avec une fausse base (essai messagerie du lot 143 mis à jour, 0 échec) ; build OK. NON testé : téléphone du promoteur.
- Reste : appel d'offres dépassé encore « Ouvert » ; récolte des arbres fruitiers calculée une seule fois après la plantation.

## Lot duly-148 (31/12/2026) — Signalement sur un message déjà retiré
- VALIDÉ (essais du promoteur + vérifié en base, lot 147, PR 131) : « Signaler » (A5), « Retirer » (A6), « Fermer » puis « Rouvrir » la conversation (A7).
- CONSTAT : un message déjà retiré pouvait encore être signalé, et ce signalement ne pouvait pas être classé (« 1 signalé » restait dans la liste).
- Corrigé (src/messages.tsx) : plus de « Signaler » sur un message retiré ; bouton « Classer le signalement » pour l'administrateur (le message reste retiré). Aucun changement en base.
- Testé : navigateur à 320, 360 et 980 px avec une fausse base (0 échec). NON testé : téléphone du promoteur.

## Lot duly-149 / V4-65 (31/12/2026) — Sécurité des fonctions (EN COURS : attend l'accord du promoteur)
- RELEVÉ du 31/12 (conseiller sécurité + lecture des fonctions, règles et Edge Functions) : base saine. Toutes les tables ont RLS ; colonnes sensibles de profiles (role, plan, pro_expires_at, country) non modifiables par l'utilisateur ; sim_confirm_payment réservée au super admin et simulation coupée ; Edge Functions sans JWT (notchpay-webhook, cfe-sender, task-push, reveil) vérifient elles-mêmes signature ou jeton (reveil ne renvoie rien).
- Changement de décision par rapport au 31/10 : is_committee, is_farm_member, is_farm_owner, is_field_member, is_pro, is_super_admin ne sont plus appelables par anon (aucune règle lue par un visiteur ne s'en sert). is_admin reste ouverte à anon (règles help_entries, shop_products lues par les visiteurs).
- compute_commission_rate : plus lisible par les comptes connectés (un partenaire pouvait lire les taux négociés des autres). Le simulateur admin passe par admin_compute_commission_rate (contrôle is_admin). Les commandes (fonctions SECURITY DEFINER) l'utilisent toujours.
- Fichiers : docs/migration_v4_65_securite_fonctions.sql (avec bloc de retour arrière) ; src/admincommission.tsx (appel admin_compute_commission_rate).
- Testé : copie locale des fonctions et droits (Postgres 16) : 11 essais avant/après + retour arrière + double application OK. NON appliqué sur la base AgroConnect.
- Ordre de mise en ligne : appliquer la migration, puis fusionner la PR (sinon le simulateur de commission affiche une erreur entre les deux).
- Limite connue : protection contre les mots de passe divulgués = plan Supabase Pro seulement (organisation en plan gratuit). Règle de mot de passe actuelle (minuscule, majuscule, chiffre, symbole) conservée.
- Acceptés (risque faible) : help_log_question ouverte aux visiteurs avec plafond global 60/h ; coop_available_public, coop_offer_totals_public, shop_valid_partners publiques par conception ; 9 tables sans règle = accès par fonctions seulement.
