# Audit général DulyAgrivia — 23/12/2026

## Ce qui a été contrôlé
- 376 appels à la base comparés à la structure réelle : tous cohérents.
- Parcours automatique dans un navigateur (faux serveur, données d'essai) : comptes producteur, PRO, acheteur, ouvrier, comité, admin, super admin et visiteur ; environ 2 000 actions, aucun plantage.
- Comptes vides et pannes du serveur simulées : 112 ouvertures de pages.
- Textes très longs : aucun écran ne déborde à 360 px.
- Essais d'attaque sur la vraie base (tous annulés ensuite), règles RLS, dépôts de fichiers, conseiller de sécurité Supabase.
- Relecture des textes français : pas de faute importante trouvée.

## Trouvé et corrigé
### Sécurité (base de données, migration V4-49 appliquée)
1. Un producteur pouvait accepter lui-même sa proposition à un appel d'offres.
2. Un acheteur pouvait changer les volumes proposés par le producteur.
3. Un ouvrier pouvait valider lui-même sa tâche ou la modifier.
4. Un producteur pouvait ajouter un inconnu comme ouvrier.
5. Des valeurs négatives et des textes énormes étaient acceptés (69 contrôles ajoutés ; aucune donnée existante en défaut).
6. Protections ajoutées : marque « démonstration », acheteur d'une vente saisie, annonce toujours créée en brouillon.

### Sécurité (application)
7. Un nom de champ contenant du code était exécuté sur la carte (XSS).
8. L'écran d'administration pouvait être affiché par un non-administrateur en modifiant son navigateur (le serveur refusait les actions).
9. Politique de sécurité du contenu (CSP) ajoutée dans public/_headers.

### Bogues et affichage
10. Un ouvrier invité avec une tâche déjà attribuée ne pouvait pas s'inscrire.
11. En cas de panne ou de coupure, des pages restaient vides sans message : bandeau avec « Réessayer ».
12. Messages du serveur en anglais : traduits.
13. Inscription acceptée sans nom : refusée.
14. Protection contre le double toucher sur les formulaires.
15. Dates d'une autre année affichées sans l'année.
16. Nombres à l'anglaise : écrits à la française.
17. Champs sans nom pour les lecteurs d'écran ; nombres négatifs bloqués à la saisie.

## Non vérifié
Vrai téléphone, vrais paiements Notch Pay, envoi de vraies photos, dictée vocale, e-mails, diagnostic IA (crédit manquant). La carte a été testée avec des images de fond factices.

## Critères de test (promoteur)
1. Carte agricole : le fond de carte et les marqueurs s'affichent ; les photos s'affichent.
2. Mode avion puis ouverture du Marché : message « Pas de connexion Internet » ou « informations non chargées ».
3. Inscription sans nom : refusée avec « Saisissez votre nom ».
4. Nouveau champ, deux touchers rapides sur Enregistrer : un seul champ créé.
5. Ouvrier : commencer puis terminer une tâche ; l'exploitant la valide.
6. Producteur : répondre à un appel d'offres ; l'acheteur accepte.
7. Annonce du marché avec 3 photos : soumise, puis publiée par l'administrateur.
8. « Payer en ligne » sur un produit [TEST] : la page Notch Pay s'ouvre.

## À faire par le promoteur
- Fusionner la demande de fusion, puis les tests ci-dessus.
- Nommer le vrai comité (aujourd'hui : comptes de test).
- Changer les mots de passe provisoires.
- Acheter le crédit Anthropic.
- Écrire à hello@notchpay.co au sujet du remboursement refusé (403), référence trx.test_aUk7hKMN2jHSM3jQQWHZ9gmM.
- Fiche « Fonge ici » : mettre 4000 dans le prix et non dans « Unité de vente ».
- Retirer l'offre de test « Banane douce » sans prix (Coopérative > Retirer de la vente).
- Supprimer le Worker dulyahrovia.
- Avant l'ouverture : donner l'accord pour purger les données de test ; faire valider les conditions par un juriste ; clés Notch Pay réelles et webhook ; protection des mots de passe compromis (plan Pro Supabase).
