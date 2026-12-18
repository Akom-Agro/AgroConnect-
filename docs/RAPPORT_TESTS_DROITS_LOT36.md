# Rapport de tests des droits — lot 36 (18/12/2026), partie 1 : fiches et cultures

Méthode : sessions simulées en base avec les vrais comptes (producteur, ouvrier, acheteur, super admin), puis annulation par exception (aucune donnée conservée).

| Test | Producteur | Ouvrier | Acheteur | Super admin |
|---|---|---|---|---|
| Lire fiches culture (12) et fiches maladies (17) | oui | oui | oui | oui |
| Voir les demandes de fiche (crop_info_requests) | non (0) | non (0) | non (0) | oui |
| Modifier une fiche culture | refusé (0 ligne) | refusé | refusé | oui |
| Valider une fiche culture / maladie | refusé | refusé | refusé | oui (membre du comité) |
| Créer une fiche maladie | refusé | refusé | refusé | oui |
| Insérer une demande de fiche directement | refusé | refusé | refusé | refusé (seul le déclencheur serveur crée) |
| Créer une culture personnalisée | oui | **était autorisé → corrigé : refusé** | **était autorisé → corrigé : refusé** | oui |

## Faille corrigée (docs/migration_v4_7_cultures_perso_producteur.sql, appliquée et retestée)
Un ouvrier ou un acheteur pouvait créer une culture « personnalisée » (visible de tous les producteurs, non modérée) et générer une demande de fiche. La règle crops_insert_custom exige désormais un rôle producteur, admin ou super admin. Retest : producteur autorisé, ouvrier et acheteur refusés.

## Points ouverts
- Le comité technique contient actuellement 3 comptes : le super admin et 2 producteurs (probablement des comptes de test). Le promoteur doit nommer le vrai comité et retirer les autres, car ces comptes peuvent valider les fiches.
- Isolement producteur A / B toujours non testé avec 2 producteurs réels sur les nouvelles tables (les fiches sont communes, sans donnée privée).
- Partie 2 à faire : tests écran par écran dans le navigateur par le promoteur (liste dans CLAUDE.md).

---

# Partie 2 (18/12/2026) — toutes les tables, par rôle

Méthode : (1) grille de lecture sur les 43 tables non vides, vues par anonyme, acheteur, ouvrier, producteur ; (2) revue des 87 règles d'écriture (INSERT/UPDATE/DELETE) ; (3) tentatives d'écriture chez autrui, annulées par exception.

## Résultats
- RLS activée sur toutes les tables du schéma public ; aucune écriture n'est ouverte sans condition (admin, propriétaire, membre de la ferme ou super admin).
- Anonyme (vitrine) : lit seulement le catalogue (cultures), les intrants et financements actifs (sans colonne de contact), les appels d'offres ouverts, les offres du marché publiées, la coopérative (offres), les barèmes et les prix de référence. Aucune table privée (profils, fermes, champs, paiements, tâches, journaux) n'est lisible.
- Acheteur / ouvrier / producteur : seuls leurs propres paiements, notifications, tâches, fermes et champs apparaissent ; journaux d'audit, journal de paiement, historique de gouvernance, attributions PRO : 0 ligne pour ces rôles.
- Tentatives d'écriture chez autrui (producteur, ouvrier, acheteur) : 0 ligne modifiée ou refus pour profils d'autrui, messages de la communauté d'autrui, notifications d'autrui, appels d'offres d'autrui, offres du marché d'autrui, réponses aux appels d'offres, engagements, champs d'autrui, tâches, intrants d'autrui, barèmes de prix et de commission, passerelle de paiement (live_enabled), comité, règles agronomiques (producteur hors comité).
- Les comptes producteurs de test qui sont membres du comité peuvent modifier les règles agronomiques et valider les fiches : conforme à la règle, mais voir le point ouvert sur le comité.

## Points faibles mineurs (non corrigés, décision du promoteur)
- Vitrine publique : les offres du marché exposent aux visiteurs les identifiants internes seller_id et farm_id (UUID), et les appels d'offres buyer_id. Aucun nom ni contact n'est exposé. Réduction possible par une vue publique dédiée si le promoteur le souhaite.
- commission_config est lisible par les visiteurs (taux de commission) ; pricing_config aussi (tarifs PRO) : choix de transparence à confirmer.

## Limites
- Un seul producteur hors comité, un acheteur, deux ouvriers : isolement A/B toujours à refaire avec de vrais comptes.
- Tests en base uniquement : l'affichage par rôle dans l'application reste à confirmer par le promoteur dans le navigateur.
