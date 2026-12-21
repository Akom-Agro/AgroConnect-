# Corson Finance Engine (CFE) — Contrat d'interface côté DulyAgrivia (v2)

Statut : PROPOSITION À VALIDER. Rien n'est branché, aucun événement n'est envoyé.
Référence : Cahier des charges maître CFE V1.0 du 30/11/2026 (lu en entier le 18/12/2026) et décisions du promoteur (17-18/12).
Rappel du cahier (art. 33-34) : lots CFE-00 à CFE-10 ; intégration DulyAgrivia = lot CFE-06 ; aucune fonction existante supprimée ; paiements réels activés seulement après pilote et validation écrite du propriétaire.


## 0. Interface RÉELLE du CFE (lue en lecture seule dans le projet corson-finance-engine le 18/12/2026)
- Entrée : Edge Function « events » (v3) : POST /functions/v1/events (et /reconcile). Authentification = signature HMAC-SHA256, pas de JWT.
- En-têtes : x-cfe-platform (ex. DULYAGRIVIA), x-cfe-signature = « t=<unix>,v1=<hex> » calculée sur « <t>.<corps brut> » (fenêtre anti-rejeu 5 min), x-cfe-idempotency-key.
- Corps JSON : event_id (uuid), platform, type, schema_version (entier), occurred_at, idempotency_key (= l'en-tête), data (objet). Taille max 64 Ko.
- Secrets côté CFE : CFE_SECRET_<PLATEFORME> (+ _PREV pendant une rotation). Le secret de DULYAGRIVIA n'existe pas encore.
- État actuel : UNE seule plateforme enregistrée (DORELLE_STEVIA) ; DULYAGRIVIA est inconnue (réponse 403). Tables : plateformes, evenements_recus, comptes, ecritures (partie double), regles_partage, paiements_cfe, remunerations, supplements_cfe, reglements_cfe, versements_cfe. Dernière migration : cfe_10.
- Types d'événements traités aujourd'hui : paiement_en_ligne_confirme, mission_terminee, paiement_rembourse, supplement_paye / offert / rembourse, reglement_paye, versement_especes_declare / annule. TOUS sont propres à Dorelle (rendez-vous, laboratoire, préleveur) : aucun type Agrivia (abonnement PRO, vente, parrainage) n'existe encore côté CFE.
- Conséquence : brancher Agrivia exige (a) d'enregistrer DULYAGRIVIA dans plateformes, (b) un secret CFE_SECRET_DULYAGRIVIA saisi par le propriétaire, (c) d'ajouter côté CFE les types Agrivia et leurs règles (abonnement PRO, commission de vente, parrainage) dans regles_partage et le traitement des écritures.

## 1. Ce qui est déjà conforme dans Agrivia (vérifié en base le 18/12)
- Prix PRO de référence = ceux du cahier art. 21 : 2 000 / 18 000 FCFA (zone Cameroun-Afrique centrale), 4 / 35 EUR (international). Configurables (pricing_config).
- PRO accordé uniquement par le serveur après paiement confirmé (déclencheur sur « successful », lots 21-31) ; webhook signé + revérification du montant (art. 14, 21, 28).
- Paiement simulé désactivé (sim_enabled=false) : art. 12.
- Pays figé, zone tarifaire décidée côté serveur ; audit_logs alimenté ; transitions de paiement verrouillées.
- Isolation par rôle et par ferme testée (lots 36, V4-7/8).

## 2. Écarts à combler (cahier ↔ Agrivia) — rien n'est fait
| Exigence du cahier | État Agrivia | Action proposée |
|---|---|---|
| Statuts de paiement (art. 14) : créé, en attente, initié, confirmé, échoué, expiré, annulé, remboursé partiel/total, contesté, en rapprochement, réglé | Agrivia : pending, successful, failed, refunded, non_configure (42 lignes de test) | Table de correspondance dans l'adaptateur ; le CFE tient ses 12 statuts. Pas de changement des statuts Agrivia. |
| Identifiant plateforme permanent DULYAGRIVIA ; correspondance utilisateur ↔ identifiant financier, jamais fusionnée par e-mail (art. 5-6) | Absent | Table users_mapping côté CFE ; Agrivia n'envoie que son user_id interne (uuid). |
| Montants exacts, jamais flottants (art. 9) | numeric : conforme | Envoyer les montants en chaîne décimale (« 2000.00 »). |
| Commission configurable (art. 22) | commission_config = 7 % (valeur de travail, non approuvée) ; sales vide | Le CFE possède la règle ; la valeur 7 % n'est qu'indicative. |
| Modèle B « encaissement direct » (art. 13) pour les ventes entre producteur et acheteur | Aucun paiement de vente dans Agrivia (confirmation hors plateforme) | Vente = fait « commission due » (créance), pas d'encaissement. À confirmer. |
| Commandes groupées : aucun partage sur quantité seulement annoncée ; livraison/réception/litige avant libération (art. 24) | Les ventes groupées ont des engagements, mais PAS d'état « livré / reçu / contrôlé » | Ajouter ces états avant tout envoi de fait de partage (travail Agrivia à prévoir). |
| Remboursement d'une commande (art. 36) | Pas de commande d'intrants ni de remboursement de commande | À construire plus tard (commande d'intrants non faite). |
| Protections parrainage : auto-parrainage, comptes multiples, remboursements opportunistes (art. 23) | Délai de validation et statuts présents ; contrôles anti-fraude à compléter | Revue dédiée avant d'envoyer « referral_validated ». |
| Authentification forte des administrateurs (art. 28) | MFA admin non activée | À activer avant ouverture. |
| Sauvegardes et restauration testées (art. 28, CFE-00) | Non testées (plan gratuit) | Bloquant du lot CFE-00. |
| Validation juridique : encaissement pour compte de tiers, parrains, services de paiement (art. 30) | Non faite | À obtenir : conditionne les reversements aux parrains et vendeurs. |

## 3. Faits envoyés par Agrivia au CFE (art. 5 et 32)
Agrivia envoie des FAITS, jamais des soldes ni des crédits de portefeuille (art. 32 : « jamais créditer directement un portefeuille »). Le CFE recalcule répartitions, commissions et écritures.
| Fait | Déclencheur réel | Contenu |
|---|---|---|
| pro_payment_confirmed | payment_intents → successful (après vérification serveur chez Notch) | id, user_id, montant, devise, période, provider_reference, zone |
| pro_payment_refunded | → refunded | id, montant remboursé |
| pro_subscription_state | activation, renouvellement, expiration, suspension | user_id, dates |
| sale_concluded | sales | vendeur, acheteur, montant brut, volume, devise |
| group_order_delivered | (état à créer) livraison/réception confirmée par contribution | quantités CONFIRMÉES par producteur |
| referral_validated / referral_cancelled | referrals | parrain, filleul, paiement qualifiant |
Enveloppe : event_id, platform=DULYAGRIVIA, type, occurred_at UTC, version, payload, idempotency_key stable, signature HMAC-SHA256 (secret en variable d'Edge Function). Aucune donnée personnelle superflue (art. 29).

## 4. Mécanisme côté Agrivia (non construit)
1. Journal des faits en ajout seulement (aucune modification/suppression), alimenté par déclencheurs.
2. Envoi par Edge Function vers l'API versionnée du CFE ; reprise sur échec ; idempotent.
3. Interrupteur global « envoi au CFE » éteint par défaut, activé en dernier (décision du promoteur) — avec l'activation de Notch Pay réel, après pilote contrôlé (art. 34).
4. Écran admin de rapprochement faits envoyés / accusés du CFE.

## 5. Ordre proposé (conforme au plan art. 35)
CFE-00 audit et sauvegardes (bloquant) → CFE-01 à 04 moteur central (dossier à part, pas dans Agrivia) → CFE-05 Dorelle → CFE-06 Agrivia (ce document) → CFE-07 Mobile Money → CFE-08 à 10.
Décision du promoteur : finir Agrivia d'abord ; branchement Dorelle, puis Agrivia, puis AO Express.

## 6. Questions ouvertes pour le promoteur
1. Les ventes entre producteurs et acheteurs passent-elles par un paiement sur la plateforme (modèle A) ou en direct (modèle B) ? Cela décide si Agrivia encaisse pour compte de tiers (validation juridique requise).
2. Taux de commission des ventes (7 % actuellement en base : à confirmer ou changer) ; récompense de parrainage.
3. L'historique de test (49 paiements dont 1 « successful » en sandbox) : exclu de l'envoi ?
4. Hébergement : la base du CFE existe (organisation « Dorelestvia », projet corson-finance-engine, actif). Cette organisation compte déjà 2 projets actifs (CFE + dorelle-stevia-prod) ; AgroConnect est dans l'autre organisation : attention à la limite du plan gratuit sur le compte.

## 7. Critères de test (quand construit)
- Un paiement confirmé produit exactement 1 fait, même rejoué ; interrupteur éteint = 0 envoi ; secret absent = fait conservé, pas d'envoi.
- Webhook/signature falsifiés rejetés ; paiement tardif, double webhook, remboursement : cas du cahier art. 36.
- Aucun utilisateur ne lit ni n'écrit le journal ; l'admin le lit seulement.
- Aucun partage de commande groupée sans quantité confirmée et livraison enregistrée.

---

## 8. Mise à jour v3 — ÉTAT RÉEL au 21/12/2026 (remplace les mentions « non construit » ci-dessus)
- **Journal et envoi : CONSTRUITS et VALIDÉS.** Journal `cfe_outbox` (ajout seulement), interrupteur `cfe_config.envoi_actif` (allumé le 21/12), Edge Function `cfe-sender` (signature HMAC `t=,v1=`, secrets `CFE_EVENTS_URL` et `CFE_SECRET_DULYAGRIVIA` créés par le promoteur). Connexion Agrivia → CFE validée le 21/12 (fait `pro_payment_confirmed`, statut « envoyé », 2 écritures équilibrées côté CFE).
- **Envoi AUTOMATIQUE (lot 82)** : chaque insertion dans `cfe_outbox` déclenche l'envoi (jeton interne généré en base, `pg_net`) ; relance chaque minute (`pg_cron`) des faits « à envoyer / en échec » (moins de 10 essais). Le bouton manuel reste en secours. L'interrupteur reste le maître.
- **Faits couverts à ce jour** (CFE : migration `cfe_12`, appliquée le 21/12) : `pro_payment_confirmed`, `pro_payment_refunded`, `shop_order_paid`, `shop_order_refunded`, `shop_payout_made`, `sale_commission_due`, `sale_commission_paid`, `sale_commission_cancelled`. Idempotence par clé stable ; rejeu sans doublon (testé).
- **Faits NON couverts** : `sale_concluded` pour le marché entre producteurs en paiement en ligne, `group_order_delivered`, `pro_subscription_state`, `referral_*`. Le paiement en ligne du marché et des ventes groupées n'est pas encore branché (modes « direct / plateforme » en base, lot 52).
- **Commission variable (lot 81, éditeur lot 86)** : le serveur choisit le taux (`compute_commission_rate`) ; le fait CFE porte le montant de commission déjà calculé, jamais un taux fourni par le client. Éditeur et simulateur à l'écran (super admin) depuis le lot 86.
- **Données de test à retirer avant l'ouverture** : 1 fait de test (paiement sandbox de 2 000 XAF) côté CFE — script `docs/cfe_purge_donnees_test_dulyagrivia.sql` (jouer UNE fois, avant tout vrai paiement) ; côté Agrivia : partenaire et 2 produits « [TEST] » (lot 86). Tout paiement sandbox de la boutique crée aussi des faits de test à purger de la même façon.
- **Reste avant l'ouverture publique** : clés Notch LIVE, webhook Notch jamais reçu (la vérification à la demande sert de repli), validation juridique (encaissement pour compte de tiers, produits phytosanitaires), décisions « À DÉCIDER » du dossier juridique, écran de rapprochement faits envoyés / accusés (non construit).
