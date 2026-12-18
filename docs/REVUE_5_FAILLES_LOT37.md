# Revue de sécurité avant mise en ligne — lot 37 (18/12/2026)

Contrôles réalisés sur la base de production : conseiller de sécurité Supabase, test d'exécution des fonctions sensibles par rôle (annulé), revue des buckets de stockage, comptage des données de démonstration.

## Conseiller Supabase (3 alertes, toutes connues et acceptées)
| Alerte | Détail | Décision |
|---|---|---|
| Fonctions SECURITY DEFINER exécutables par le public (7) | is_admin, is_pro, is_super_admin, is_committee, is_farm_member, is_field_member, coop_offer_totals_public | Nécessaires aux règles RLS (renvoient un vrai/faux sur l'appelant) ; totaux de la coopérative publics par décision du promoteur du 14/11 |
| Fonctions exécutables par les connectés (13) | dont purge_demo_data, seed_demo_data, approve_due_referrals, sim_confirm_payment, export_my_data | Testé : producteur, ouvrier et acheteur reçoivent « Réservé à l'administrateur » / « Non autorisé » / « mode simulation désactivé » |
| Protection des mots de passe compromis désactivée | Réglage Supabase (offre Pro) | Action du promoteur, à faire avec le plan Pro |

## Les 5 principaux points à traiter avant l'ouverture publique
1. **Comité technique = comptes de test.** 3 comptes (super admin + 2 producteurs) peuvent valider les fiches et modifier les règles agronomiques. Action promoteur : nommer le vrai comité, retirer les autres. Gravité : élevée (les fiches affichent « Validée » aux utilisateurs).
2. **Données de démonstration encore en base** : 4 appels d'offres, 4 offres du marché, 2 offres de coopérative, 4 messages, 7 intrants, 3 financements. Action promoteur : Administration → « Supprimer la démonstration », juste avant l'ouverture. Gravité : moyenne (fausses offres visibles dans la vitrine publique).
3. **Mots de passe compromis non bloqués** (alerte Supabase) et comptes à mot de passe provisoire à changer. Action promoteur : plan Pro, puis réglage Authentication → Providers → Email. Gravité : moyenne.
4. **Paiement réel pas encore éprouvé de bout en bout** : le webhook Notch Pay n'a jamais reçu de notification (seule la vérification à la demande est confirmée). live_enabled=false et sim_enabled=false : sans risque tant qu'ils restent ainsi. À faire au lancement : clés live saisies par le promoteur, test paiement, échec et remboursement. Gravité : élevée au lancement, nulle d'ici là.
5. **Exploitation et reprise** : sauvegardes non testées (offre Pro), SMTP Brevo et anti-robot non branchés, MFA administrateur non activée, ancien Worker `dulyahrovia` à supprimer, deux comptes de test à nettoyer (acheteur avec une ferme). Gravité : moyenne.

## Contrôles conformes
- Storage : diagnostic-photos privé (accès par dossier de l'utilisateur ou membre de la ferme) ; market-images et product-labels publics en lecture (décision du promoteur), écriture limitée au propriétaire du dossier ou à l'admin ; types d'images et tailles limités (3 à 5 Mo).
- RLS active partout, écritures cadrées (voir RAPPORT_TESTS_DROITS_LOT36.md).
- Aucune clé secrète dans le code (clés en secrets Supabase / variables Cloudflare).

## Limites
- Revue non exhaustive : pas de test d'intrusion externe, les Edge Functions n'ont pas été rejouées en attaque dans ce lot, aucun test dans un navigateur.
