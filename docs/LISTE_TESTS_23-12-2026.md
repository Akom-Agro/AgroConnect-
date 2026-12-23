# Tests à faire sur DulyAgrivia (23/12/2026)

Faites les tests dans l'ordre. Si le résultat n'est pas celui attendu, envoyez une capture avec le numéro du test (exemple : « B3 »).

## Avant de commencer
1. Fusionnez la dernière demande sur GitHub.
2. Attendez 5 minutes, ouvrez le site, touchez « Mettre à jour » s'il s'affiche.
3. Préparez 4 comptes : **vous** (super administrateur), **un producteur**, **un acheteur**, **un ouvrier**.
4. Argent : mode test seulement. Pour l'instant, seul votre compte peut payer.

## A. Messagerie
- **A1.** Compte acheteur : Appels d'offres, sous une proposition reçue, « Écrire un message ». Envoyez « Bonjour ». Attendu : le message s'affiche.
- **A2.** Même conversation : écrivez « Appelez-moi au 690 11 22 33 ». Attendu : le numéro est remplacé par « [masqué] ».
- **A3.** Envoyez une photo. Attendu : la photo s'affiche.
- **A4.** Compte producteur : regardez la cloche et « Plus ». Attendu : un message non lu. Ouvrez, répondez.
- **A5.** Compte producteur : « Signaler » sur un message. Attendu : « Message signalé ».
- **A6.** Votre compte : « Plus » puis « Messages ». Attendu : les deux noms et « 1 signalé ». Ouvrez, touchez « Retirer ». Attendu : l'acheteur et le producteur ne voient plus le texte.
- **A7.** « Fermer la conversation ». Attendu : les autres ne peuvent plus écrire.
- **A8.** Compte acheteur : « Messages », « Écrire à DulyAgrivia ». Attendu : vous recevez le message.
- **A9.** Compte ouvrier : « Plus ». Attendu : pas de « Messages ».

## B. Accord garanti sur appel d'offres
Ici, **vous** jouez l'acheteur.
- **B1.** Votre compte : Appels d'offres, « ＋ Créer un appel » (petite quantité, dates dans 2 à 3 mois).
- **B2.** Compte producteur : « Répondre ». Attendu : le prix au kilo est demandé.
- **B3.** Votre compte : « Accepter ». Attendu : un bloc « Accord garanti » avec les montants des avances et du solde.
- **B4.** Remplissez le lieu et le téléphone, cochez « J'accepte ces conditions », « Confirmer l'accord ». Attendu : la commande apparaît dans « Mes commandes du marché ».
- **B5.** « Payer l'avance » (paiement test). Attendu au retour : « avance reçue ».
- **B6.** Compte producteur : ouvrez la commande. Attendu : avance reçue, **pas** votre numéro de téléphone.
- **B7.** Payez le complément, puis le producteur : « Commencer la préparation », puis « Commande prête ». Vous : payez le solde. Producteur : « Marquer expédiée », « Marquer livrée ». Attendu : chaque étape change l'état de la commande.

## C. Acheteurs à démarcher
- **C1.** Votre compte : « Plus », « Acheteurs à démarcher ». Attendu : 5 entreprises marquées « à vérifier ».
- **C2.** « + Ajouter une entreprise », mettez **votre propre numéro**, enregistrez.
- **C3.** « WhatsApp ». Attendu : WhatsApp s'ouvre avec un message déjà écrit. Rien n'est parti tout seul.
- **C4.** « J'ai contacté ». Attendu : statut « Contacté », relance dans 7 jours.
- **C5.** « Modifier », puis « Supprimer » la fiche d'essai.
- **C6.** Comptes producteur et acheteur : « Plus ». Attendu : pas de carnet.

## D. Marché et numéros
- **D1.** Compte producteur : publiez une offre avec région et ville, et un numéro dans la note. Attendu : numéro masqué.
- **D2.** Marché : cherchez une ville, puis filtrez par région. Attendu : la bonne offre.
- **D3.** Offre en brouillon : « Modifier ». Attendu : le changement est gardé.
- **D4.** Appel d'offres : un champ dont la récolte arrive après la date limite. Attendu : réponse bloquée avec explication.

## E. Tâches, alertes et sonnerie
- **E1.** Producteur : dans un champ, donnez une tâche à l'ouvrier pour aujourd'hui (entre 6 h et 20 h).
- **E2.** Ouvrier : attendu, bandeau rouge. Touchez « Activer la sonnerie ». Attendu : sonnerie toutes les 10 secondes.
- **E3.** « Commencer ». Attendu : calme pendant 1 heure.
- **E4.** « Terminer ». Attendu : plus de sonnerie ; le producteur est prévenu.
- **E5.** Ouvrier, « Mes tâches » : « Activer les alertes du téléphone », acceptez. Fermez l'application et laissez une tâche non faite. Attendu : une notification dans les 30 minutes environ.
- **E6.** Producteur : tâche avec « Répéter ce travail ». Attendu : la suivante est créée à la date prévue.
- **E7.** Tâche non faite la veille. Attendu : « En retard de 1 jour ». La date ne peut pas être changée.
- **E8.** Le lendemain matin : attendu, rappel dans la cloche à partir de 6 h.

## F. Affichage
- **F1.** Les boutons « Écouter » et « Aide » sont en haut et ne cachent plus rien.
- **F2.** Sur chaque page, rien n'est coupé à droite et aucun texte n'est écrit à la verticale.
- **F3.** La barre « Que cherchez-vous ? » : tapez « message », puis « acheteur ».

## Ce que vous seul pouvez faire
- Acheter le crédit Anthropic (diagnostic par photo).
- Écrire à Notch Pay (hello@notchpay.co) : remboursement refusé (403) et conservation de l'argent des clients.
- Faire valider les textes par un juriste, surtout la garde de l'argent et la lecture des messages.
- Reconnecter le projet CFE à Claude.
- Changer les mots de passe provisoires et nommer le vrai comité.
- Vérifier les 5 entreprises du carnet avant de les contacter.
- Avant l'ouverture : me donner votre accord pour effacer les données d'essai, puis les vraies clés Notch Pay.

## Pas encore possible ou pas encore essayé
- Aucun paiement réel : le paiement reste fermé au public.
- Les messages ne font pas sonner le téléphone.
- La plateforme ne cherche pas les entreprises toute seule.
