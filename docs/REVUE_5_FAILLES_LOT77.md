# Revue des 5 principaux points de sécurité avant mise en ligne — mise à jour du 21/12/2026 (lot 77)

Remplace l'état de docs/REVUE_5_FAILLES_LOT37.md (18/12). Les chiffres ci-dessous ont été relevés en base le 21/12/2026 vers 10:40 (heure locale).

## Ce qui a changé depuis le 18/12 (corrigé et vérifié)
- Paiements : un utilisateur ne peut plus se donner le PRO ; transitions de statut verrouillées ; montant lu côté serveur ; pays figé (lots 21, 22, 26, 32, 33).
- Invitations ouvrier : un visiteur ne peut plus lire les codes (V4-7).
- Comité : plus aucun administrateur simple ne peut s'ajouter au comité ; plafond 15 par déclencheur ; fonction committee-members réservée au super admin (lot 71).
- Droits d'accès testés par rôle sur 43 tables (lot 36) et sur les écrans des lots 46 à 50.
- Conseiller de sécurité Supabase relu le 21/12 : uniquement les alertes déjà connues et acceptées (8 fonctions d'aide appelables par le public qui ne renvoient que vrai/faux ou des totaux agrégés ; 20 fonctions appelables par les connectés, toutes avec contrôle de rôle interne ; protection des mots de passe compromis désactivée = plan Pro).

## Les 5 points à traiter avant l'ouverture publique

| # | Point | État relevé le 21/12 | Qui |
|---|---|---|---|
| 1 | **Comité = comptes de test** : 3 membres (le super admin et 2 producteurs de test). La règle « un AUTRE membre valide » est contournable avec 2 comptes d'une même personne. 1 fiche culture validée (tomate), 0 fiche maladie validée. | Ouvert | Promoteur : candidatures + votes (écrans livrés), puis retirer les comptes de test |
| 2 | **Données de démonstration encore en base** : règles (4), diagnostics (2), engagements (3), échanges (4), ventes groupées (2), financements (3), intrants (7), annonces du marché (4), appels d'offres (4), réponses (3). | Ouvert | Promoteur : bouton « Supprimer la démonstration » EN DERNIER |
| 3 | **Mots de passe** : protection contre les mots de passe compromis désactivée (nécessite le plan Pro Supabase) ; 1 compte sur 8 a encore un mot de passe provisoire à changer ; MFA administrateur non activée. | Ouvert | Promoteur |
| 4 | **Paiement réel** : interrupteurs vérifiés en base : paiement simulé = ÉTEINT, paiement réel (live_enabled) = ÉTEINT, envoi CFE = ÉTEINT. Le chemin webhook de Notch Pay n'a JAMAIS reçu de notification (seul « Vérifier mon paiement » est confirmé). Clés live non créées. | Ouvert, volontairement en dernier | Promoteur + moi (test webhook sandbox) |
| 5 | **Exploitation** : sauvegardes non testées (plan gratuit) ; Worker de secours `dulyahrovia` à supprimer ; secrets CFE non créés ; CGU / politique de confidentialité non rédigées ; essai réel du diagnostic IA impossible tant que le crédit Anthropic n'est pas acheté. | Ouvert | Promoteur |

## Ce que cette revue ne couvre PAS
- Aucun test d'intrusion externe ; les tests de droits sont faits sur de vrais comptes mais peu nombreux (3 producteurs, 2 ouvriers, 1 acheteur).
- Les écrans n'ont pas tous été vus avec de vraies données sur le téléphone du promoteur.
- Les journaux d'erreurs du serveur n'ont pas pu être relus ce jour (requête de journaux non aboutie) : aucun constat d'erreur récente n'est donc affirmé.

## Ordre conseillé
1. Constituer le comité (point 1) et le faire valider les fiches ; 2. acheter le crédit Anthropic et essayer le diagnostic ; 3. points 3 et 5 (réglages dans les tableaux de bord) ; 4. paiement réel (point 4) ; 5. purger la démonstration (point 2) ; 6. ouverture.
