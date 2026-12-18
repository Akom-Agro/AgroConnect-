# Audit du « Cahier des charges — Comité scientifique et technique, Ma ferme, AgroDoctor IA, Marché » (version du 18/10/2026)

Date de l'audit : 18/12/2026. Méthode : lecture complète du cahier (16 sections), comparaison avec la base réelle (tables, règles RLS, déclencheurs) et le code (src/). Légende : FAIT = en place et vérifié ; PARTIEL = existe mais incomplet ; ABSENT = n'existe pas ; CORRIGÉ = écart trouvé et corrigé dans le lot 45.

## 1. Écarts trouvés et corrigés immédiatement (lot 45)
| # | Constat | Exigence | Correction |
|---|---|---|---|
| 1 | 4 règles de dose de la tomate (fongicide 2 kg/ha, besoin NPK 120-60-50, foliaire, 10 g/pied) étaient marquées « validée » alors que leur source dit « DÉMO — non validé ». L'écran n'affichait AUCUN avertissement dessus et un producteur les voyait avec un badge vert. | §6.5, §11 : aucune dose sans règle approuvée | L'avertissement « DÉMO — non validé » s'affiche désormais pour toute règle de démonstration, quel que soit son statut (farmtools.tsx). |
| 2 | Sans règle applicable, l'écran disait seulement « dose à confirmer ». | §15 : message de sécurité officiel | Le message exact du cahier s'affiche dans les 4 calculateurs (granulé, besoin en éléments, composé, liquide). |
| 3 | Un super admin ou un membre du comité pouvait SUPPRIMER une règle, un conseil, une fiche culture, une fiche maladie ou une matière active validés (les déclencheurs ne couvraient que l'ajout et la modification). | §2.1 : pas de modification silencieuse d'une règle validée | Migration V4-11 (appliquée, testée en transaction annulée) : suppression refusée pour tout enregistrement validé non démo ; on le suspend. Brouillon et suspendu restent supprimables ; la démo reste purgeable. |
| 4 | La surface tracée était affichée en hectares seulement, sans avertissement. | §6.2, §12 : m² et hectares + avertissement de précision | « Superficie tracée (estimation) : X m² = Y ha » + avertissement. |
| 5 | « Récolte prévue » sans mention d'estimation. | §1, §11 | « Récolte prévue (estimation) », « non garantie », « ≈ … kg (estimation) ». |

## 2. Ce qui existe déjà (FAIT, vérifié)
- Rôles visiteur, acheteur, producteur, ouvrier, comité, super admin, avec RLS sur 66 tables (toutes protégées).
- Ouvriers créés et révoqués par le propriétaire (fonctions create-worker, reset-worker-password) ; l'ouvrier ne voit ni dépenses ni paiements (table transactions : propriétaire/admin seulement).
- Comité : table committee_members ; seul un membre du comité peut valider (déclencheur) ; une entrée validée n'est plus modifiable (« créez une nouvelle version ») ; seule la suspension est possible ; historique governance_history ; réactivation = nouvelle validation.
- Règles en base : agro_rules (type, culture, territoire, paramètres, source, version, statut). 5 règles : 4 démo (voir §1), 1 suspendue.
- Blocage serveur des produits interdits ; fiches maladies, matières actives, fiches culture (toutes « non validées » tant que le comité ne les valide pas).
- Photos caméra/galerie, stockage privé des photos de diagnostic ; tracé de parcelle avec surface ; tâches ; journal de travaux (treatments : produit, dose, opérateur, délai avant récolte, règle liée) ; marché modéré avant publication ; communauté avec signalement ; journal d'audit des actions de comptes.
- Interdits du §11 : aucune dose de pesticide ni d'engrais n'est codée en dur ; l'IA ne publie aucune règle (la clé IA n'est d'ailleurs pas branchée).

## 3. Écarts restants (à planifier, par phase du cahier)
| Section | Exigence | État | Détail |
|---|---|---|---|
| §4–5 | Statuts DRAFT / IN_REVIEW / CORRECTION_REQUESTED / VALIDATED / PUBLISHED / SUSPENDED / OBSOLETE | PARTIEL | Existent : brouillon, en validation, validée, suspendue. Manquent : correction demandée, publiée (séparée de validée), obsolète. |
| §4 | Portail du comité complet | PARTIEL | Onglets existants dans « Comité technique ». Manquent : tableau de bord par statut, avis motivés, qualifications des évaluateurs, déclaration de conflit d'intérêts, pièces jointes, échéances et notifications de revue. |
| §4, §8 | Tests de référence (rule_test_cases), avis (rule_reviews), version précédente conservée | ABSENT | Aucune table. Une règle validée ne peut pas être modifiée mais il n'y a pas de chaîne de versions liée. |
| §15 | Fiche de règle : stade, pays/région, statut réglementaire du produit, date de prochaine révision, auteur/évaluateurs | PARTIEL | Existent : culture, territoire, source, version. Manquent : stade, région fine, prochaine révision, évaluateurs. |
| §2.1 | Le comité est indépendant du Super Admin | PARTIEL | Le comité contient aujourd'hui 3 comptes dont le Super Admin et 2 producteurs de test. Le vrai comité doit être nommé par le promoteur. |
| §3, §6.8 | Un ouvrier ne voit que les tâches et champs qui lui sont assignés | PARTIEL | Aujourd'hui un ouvrier voit tous les champs et tâches de la ferme (règle is_field_member). À restreindre par champ assigné. |
| §3, §8 | farm_members avec permissions et dates d'accès | PARTIEL | Équivalent actuel : propriétaire (farms.owner_id) + table workers. Pas de permissions fines ni de dates d'accès. |
| §6.3, §8 | Cycles de culture (crop_cycles) : variété, semis, repiquage, stade | PARTIEL | Les dates et le stade sont portés par le champ ; pas de table de cycles ni de variété ; un champ ne peut pas avoir l'historique de plusieurs cycles. |
| §6.3, §8 | Observations de champ avec photo, auteur, date | PARTIEL | field_photos (légende). Pas d'auteur ni de lien avec un cycle. |
| §6.10, §8 | Mouvements de stock (entrées/sorties, lots, seuils) | PARTIEL | Table stock (quantité + seuil) sans historique de mouvements ni lots. |
| §6.10, §8 | Récoltes réelles, pertes ; comparaison prévu / réel | ABSENT | Seules les prévisions existent (harvest_forecasts). |
| §6.10, §8 | Coûts par ferme, champ, cycle, catégorie | PARTIEL | Table transactions par ferme seulement, sans champ ni cycle. Colonne treatments.cost lisible par un ouvrier si elle était remplie (aujourd'hui toutes à vide, jamais affichée) : à déplacer côté propriétaire. |
| §6.7 | Différencier recommandation affichée et traitement effectué ; historique des modifications | PARTIEL | Journal des traitements existe (rule_id) ; pas d'historique des modifications importantes. |
| §6.6 | AgroDoctor IA | PARTIEL | Photo archivée et historique ; analyse impossible sans la clé Anthropic (fin de projet) ; le comportement « aucune règle validée → pas de dose » est à brancher au moment de l'activation. |
| §6.9 | Élevage : lots, vaccins, mortalité, alimentation, ventes ; blocage des posologies | PARTIEL | herds, herd_health_records, weighings. Pas de mortalité, d'alimentation ni de vaccins structurés ; aucune posologie n'est proposée. |
| §6.2 | Partage de localisation avec consentement | PARTIEL | Itinéraire / envoi de position existent ; pas de gestion du consentement ni de partage à durée limitée. Précision GPS et auteur du tracé non enregistrés. |
| §3, §8 | Journal d'audit des changements de droits et actions sensibles | PARTIEL | audit_logs couvre les comptes ouvriers, comité, producteurs ; governance_history couvre les statuts des règles. Les paiements ont leur propre journal. Pas encore de piste d'audit unifiée avec qualifications des évaluateurs. |
| §8 | Photos : liens signés à durée limitée | À VÉRIFIER | Bucket diagnostic-photos privé ; durée des liens à contrôler dans le code. |
| §9 | Synchronisation hors ligne | ABSENT | Phase 3 du projet. |
| §1, §9 | Pays, langues, unités, devises multiples | ABSENT | Cameroun, français, XAF seulement. |
| §13 | Tests automatisés, préproduction, plan de sauvegarde et retour arrière | PARTIEL | Tests de droits manuels et rapports en docs/. Pas de préproduction séparée (le plan gratuit Supabase limite à 2 projets actifs) ; pas de tests automatisés ; sauvegardes testées à faire (offre Pro). |
| §13 | Guide utilisateur en français | ABSENT | À rédiger en fin de projet. |

## 4. Règle d'organisation (cahier §0 et §16)
- Aucune fonction supprimée ; tout est additif.
- La préproduction exigée par le cahier n'existe pas : chaque lot passe par une branche et une pull request validée par le promoteur, et les migrations sont d'abord essayées en transaction annulée. À défaut de préproduction, le promoteur valide avant la fusion.

## 5. Plan d'intégration proposé (à valider par le promoteur avant de coder)
1. Lot 46 — Gouvernance des règles : statuts complets, avis motivés (rule_reviews), tests de référence (rule_test_cases), version précédente, prochaine révision, déclaration de conflit d'intérêts. Base d'abord, puis écrans du comité.
2. Lot 47 — Ouvrier : champs et tâches limités à ses affectations (RLS), coûts du traitement réservés au propriétaire.
3. Lot 48 — Ma ferme : cycles de culture, observations, mouvements de stock, récoltes réelles et pertes, coûts par champ/cycle.
4. Lot 49 — Élevage : lots, mortalité, alimentation, vaccins (sans posologie).
5. Lot 50 — Audit unifié, consentement de partage de position, durée des liens de photos.
6. En fin de projet : clé IA (AgroDoctor), sauvegardes testées, guide utilisateur, préproduction si le plan d'hébergement le permet.

## 6. Décisions et actions du promoteur
- Nommer le vrai comité (retirer les comptes de test) : tant que le comité est le Super Admin + 2 producteurs de test, l'exigence d'indépendance n'est pas respectée.
- Dire s'il faut supprimer ou suspendre les 4 règles de démonstration de la tomate maintenant (recommandé : les suspendre avant l'ouverture publique ; elles sont aujourd'hui avertissées « DÉMO »).
- Valider le plan du §5 ou l'ordre des lots.

## 7. Mise à jour — lot 46 (18/12/2026) : gouvernance des règles
Écarts du §3 traités : statuts (ajout de « correction demandée » et « obsolète » ; « validée » et « publiée » restent FUSIONNÉS : une règle validée est aussitôt active), avis motivés avec qualification et déclaration de conflit d'intérêts (rule_reviews, en ajout seulement), tests de référence avec tolérance (rule_test_cases), chaîne de versions (supersedes_id, l'ancienne version est suspendue automatiquement quand la nouvelle est validée), date de prochaine révision, stade, région, motif obligatoire (suspension, correction, obsolescence) conservé dans l'historique.
Règles appliquées côté serveur : on ne valide pas sans l'avis « approuvé » d'un AUTRE membre du comité que l'auteur, ni avec un avis de refus/correction en attente, ni sans test réussi, ni sans date de révision ; un test ne peut plus être ajouté ni modifié sur une règle validée ; les avis ne sont ni modifiables ni supprimables.
Toujours ouvert : notifications de revue et de retard, pièces jointes, tableau de bord par statut, vrai comité indépendant.
