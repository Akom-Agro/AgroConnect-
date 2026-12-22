# Revue de sécurité — argent et ventes (lot 113, 22/12/2026)

Périmètre : Boutique, marché, ventes groupées, abonnement PRO, fonctions Notch Pay (lots 81 à 111).
Méthode : tentatives d'abus sur la base réelle dans des transactions annulées ; fonctions serveur testées avec une fausse base et une fausse Notch Pay (28 cas). Aucun paiement réel n'a été déclenché.

## Les 5 principaux problèmes trouvés (tous corrigés)
| N° | Gravité | Problème constaté | Correction |
|---|---|---|---|
| 1 | Critique | Un producteur étranger pouvait ajouter 1 000 000 kg à une vente groupée déjà validée et recevoir presque toute la part de l'argent | Engagements figés hors statut « ouvert », offre validée non modifiable (V4-38) ; l'organisateur voit et retire les participants avant de valider (V4-40) |
| 2 | Élevé | Un paiement fait sur une ancienne page Notch (remplacée par une nouvelle) était ignoré : argent reçu, commande non payée | Le webhook et « Vérifier mon paiement » contrôlent aussi les anciens paiements |
| 3 | Élevé | Un deuxième paiement d'une commande déjà payée passait inaperçu | La base prévient le super administrateur (montant, référence) pour remboursement (V4-39) |
| 4 | Élevé | Paiement tardif sur une commande du marché ou groupée annulée : aucune alerte ; stock non revérifié | Même alerte ; après 24 h le stock est revérifié avant d'accepter |
| 5 | Moyen | Le vendeur pouvait ajouter une photo à une annonce après modération | Photos modifiables seulement en brouillon ou « modification demandée » |

Autres durcissements : anciennes adresses de paiement inutilisées fermées (notchpay-coop, market_pay) ; règle de suppression des photos resserrée (précaution, la suppression n'était pas possible auparavant).

## Essais qui ont résisté avant correction
Changer le prix d'une annonce publiée, se donner le rôle admin ou le plan PRO, supprimer une offre ayant des commandes : refusés.

## Critères de test
1. Vente groupée ouverte : « Voir les participants » affiche nom, exploitation, kilos ; « Retirer » enlève la ligne.
2. Après « Valider l'offre » : plus de bouton « S'engager » ni « Retirer ».
3. Ouvrir deux pages de paiement pour une même commande (sandbox) et payer les deux : la cloche du super administrateur affiche « Argent reçu non appliqué ».

## Limites restantes
- Tout producteur peut s'engager sur une offre OUVERTE avec un volume inventé : c'est à l'organisateur de vérifier la liste avant de valider, et au super administrateur de contrôler les parts avant de reverser.
- Avance à 50 % payée deux fois : la seconde est comptée comme le solde (la commande est alors payée en entier, aucun argent perdu).
- Le remboursement reste à faire à la main dans Notch Pay (API en 403).
- Aucun essai avec un vrai paiement Notch ; webhook jamais reçu en mode test.
- Alertes connues du conseiller Supabase inchangées (fonctions d'aide, mots de passe compromis = plan Pro).
- Cette revue ne remplace pas un test d'intrusion par un tiers.
