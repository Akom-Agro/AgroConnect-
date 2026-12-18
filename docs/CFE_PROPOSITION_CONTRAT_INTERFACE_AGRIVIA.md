# Corson Finance Engine (CFE) — Proposition de contrat d'interface côté DulyAgrivia

Statut : PROPOSITION À VALIDER. Rien n'est branché. Aucun événement n'est envoyé.
Base : décisions du promoteur (17-18/12/2026). Le cahier des charges du CFE n'a pas été retrouvé dans les fichiers du projet : ce document doit être confronté à celui-ci dès qu'il est fourni.

## 1. Principes (décisions du promoteur)
1. Le CFE contrôle les finances de toutes les plateformes connectées et paie les tiers. Agrivia ne paie personne.
2. Agrivia envoie des FAITS (ce qui s'est passé), jamais des montants à répartir. Le CFE recalcule lui-même toutes les répartitions.
3. Ordre de branchement : Dorelle Stevia, Agrivia, AO Express. Envoi automatique activé en dernier, après Notch Pay réel.
4. Interface du CFE : sortie seulement quand les plateformes sont connectées.

## 2. Faits financiers d'Agrivia (sources réelles dans la base)
| Fait | Source | Quand | Données clés |
|---|---|---|---|
| pro_payment_confirmed | payment_intents → « successful » | paiement PRO confirmé | id, user_id, montant, devise, période, provider_reference, zone |
| pro_payment_refunded | payment_intents → « remboursé » | remboursement | id du paiement, montant |
| sale_concluded | sales | vente conclue (appel d'offres, vente groupée) | seller_id, buyer_id, gross_amount, commission_rate_applied, volume_kg, devise |
| referral_validated | referrals | parrainage validé (valid_after atteint) | referrer_user_id, referred_user_id, paiement qualifiant, devise |
| referral_cancelled | referrals | parrainage annulé | motif |
Le montant de commission (commission_amount) reste indicatif : le CFE le recalcule à partir du fait et de ses propres règles.

## 3. Format d'un événement (proposé)
- event_id (uuid, unique), source = « agrivia », type (voir §2), occurred_at (UTC), version du schéma, payload (JSON, champs du §2), idempotency_key stable (ex. type + id de l'objet + statut).
- Signature HMAC-SHA256 de l'enveloppe avec un secret partagé (stocké en secret d'Edge Function, jamais dans le code).
- Aucune donnée inutile : pas de téléphone, e-mail ni photo ; identifiants internes seulement.

## 4. Mécanisme côté Agrivia (proposé, non construit)
1. Table « journal des faits » (outbox) en ajout seulement : écrite par des déclencheurs au changement de statut ; ni modification ni suppression (droits retirés, RLS stricte).
2. Un envoi automatique (Edge Function) lit les faits non envoyés, les signe, les poste au CFE, marque « envoyé » ; reprise en cas d'échec, idempotent.
3. Interrupteur global « envoi au CFE » désactivé par défaut (comme live_enabled), activé en dernier.
4. Rapprochement : écran admin comparant faits envoyés / accusés de réception du CFE.

## 5. Questions pour le promoteur / le CFE
1. Adresse et authentification de l'entrée du CFE (URL, secret) ?
2. Le CFE accuse-t-il réception (code, identifiant) ? Renvoie-t-il un état de paiement aux tiers (ex. parrains) ?
3. Qui sont les « tiers » payés par le CFE pour Agrivia : parrains, producteurs vendeurs, Corson ? Sur quelle base de calcul ?
4. Devises et arrondis (XAF sans décimales ?) ; commission Agrivia sur ventes : règle exacte.
5. Reprise de l'historique existant (49 paiements, dont tests sandbox) : à envoyer ou à exclure ?

## 6. Critères de test (une fois construit)
- Un paiement « successful » crée exactement 1 fait ; rejoué deux fois, toujours 1 fait envoyé (idempotence).
- Interrupteur désactivé : 0 envoi. Secret absent : envoi refusé, fait conservé.
- Aucun utilisateur ne peut lire ni écrire le journal ; l'admin le lit seulement.
- Signature invalide côté CFE : rejet, nouvel essai plus tard.
