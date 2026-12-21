# Rapport de tests — lot 81 / V4-23 (commission variable + boutique des partenaires) — 21/12/2026

Migration appliquée sur AgroConnect le 21/12 (docs/migration_v4_23_commission_variable_boutique.sql), puis essais en transactions ANNULÉES sur la vraie base (aucune donnée de test conservée).

Conformes :
- Commission : saison déc.–fév. engrais = 9 % ; hors saison = taux de base 7 % ; tranche ≥ 100 000 = 3 % ; taux négocié avec un partenaire = 2 % (prioritaire) ; vente entre producteurs : palier 10 000–50 000 = 4 % (règle choisie par le serveur), sinon 7 %.
- Droits : un producteur ne peut ni créer ni voir les règles des autres (voit seulement la sienne) ; auto-validation partenaire refusée ; refus sans motif refusé ; produit avant validation du partenaire refusé ; auto-publication refusée ; phytosanitaire sans n° d'homologation refusé ; matière interdite (Carbofuran) refusée ; ouvrier ne commande pas ; écriture directe sur une commande refusée ; l'acheteur ne marque pas « payé » ; un autre producteur ne voit aucune commande.
- Commande : 3 × 10 000 FCFA à 2 % négocié = brut 30 000 / commission 600 / net 29 400 ; stock 50 → 47 ; stock insuffisant refusé ; réception impossible avant expédition ; litige < 10 caractères refusé ; litige → reversement retenu ; libération puis reversement ; remboursement refusé après reversement.
- Faits vers le CFE (journal cfe_outbox) : paiement de commande, reversement, commission de vente due et payée : créés une seule fois (clé d'idempotence).
- Vente directe : le déclencheur applique le taux, enregistre la règle utilisée, la commission et le net.

Point d'attention : l'essai « anonyme avant publication » a affiché 1 au lieu de 0 parce que l'identité du producteur était restée dans la session de test (la règle de lecture autorise le propriétaire) ; la lecture anonyme du produit PUBLIÉ est conforme (1). À revérifier sans identité résiduelle lors des tests sur téléphone.

NON fait / limites : migration CFE (docs/cfe_migration_12_agrivia_boutique_commissions.sql) NON appliquée (accès au CFE refusé par le connecteur) ; tant qu'elle ne l'est pas, les nouveaux faits (boutique, commissions) échoueront à l'envoi au CFE avec un motif lisible et pourront être renvoyés ; paiement en ligne de la boutique non branché à Notch Pay (confirmation manuelle par le super administrateur, avec référence) ; pas de libération automatique après X jours ; pas de notification de commande ; éditeur de règles de commission à l'écran : à faire (les règles se créent pour l'instant par le super administrateur en base) ; écrans boutique non testés sur le téléphone.
