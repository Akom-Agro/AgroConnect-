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
