# Lot 51 — Contrôles de la base (19/12/2026)

## Conseiller de sécurité Supabase
- 8 alertes « fonction SECURITY DEFINER exécutable par anon » : is_admin, is_committee, is_farm_member, is_farm_owner, is_field_member, is_pro, is_super_admin (aides des règles RLS : retournent seulement vrai/faux sur l'appelant) et coop_offer_totals_public (totaux agrégés publics voulus). Connues et acceptées.
- 14 alertes « exécutable par les connectés » : mêmes aides, plus approve_due_referrals, purge_demo_data, seed_demo_data, sim_confirm_payment, export_my_data, coop_offer_totals. Les fonctions sensibles contrôlent le rôle en interne (testé au lot 37).
- Mots de passe compromis : plan Pro requis.
- AUCUNE nouvelle alerte due aux lots 46 à 50 (les fonctions de déclenchement des lots 49 et 50 ont l'exécution retirée à tous).

## Conseiller de performance
- 91 clés étrangères sans index (INFO), 79 règles RLS à optimiser avec (select auth.uid()) (WARN), 69 cas de règles permissives multiples (WARN), 24 index inutilisés. Aucun n'est bloquant au volume actuel.
- FAIT (migration v4_17) : 18 index ajoutés sur les clés étrangères des tables des lots 46 à 50. Additif, sans toucher aux droits.
- NON FAIT volontairement : réécriture des règles RLS (auth.uid() → select) et fusion des règles permissives : chaque changement de règle exige de retester tous les rôles ; à faire en un lot dédié si le volume augmente.
