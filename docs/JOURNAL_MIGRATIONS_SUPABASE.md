# Journal des migrations appliquées sur Supabase (relevé le 14/11/2026)

Source : liste des migrations du projet `iexwjycgqmwodmuxfjqd`. Ce fichier ne contient que les NOMS et dates ; le texte SQL des migrations des lots 15 à 19 n'est pas encore exporté dans le dépôt (voir lot V4-0, point B : export à compléter).

Les migrations des 11 et 12 novembre (catalogue engrais, démonstration, fiche produit) existent déjà en SQL dans `docs/`.

| Version | Nom |
|---|---|
| 20260918 à 20260919 | schéma initial (plusieurs reprises : reset_old_schema, tables, sécurité RLS) |
| 20260919082938 | harden_function_execute_grants |
| 20260919083014 | add_fk_indexes |
| 20260928094813 | grant_base_table_privileges |
| 20260928203430 | lot1_worker_invites_and_role_flow |
| 20260928203443 | lot1_public_catalog_access |
| 20260929091003 | lot1_anon_execute_role_checks |
| 20260929200127 | lot2_monetization_and_pricing |
| 20260929200329 | lot2_3_seed_and_forecast_livestock |
| 20260929200340 | lot3_forecast_rls_herds |
| 20260930031652 | lot2_monetization_pro_and_commission |
| 20260930062525 | lot3_market_reference_price_and_listings |
| 20261001224033 | lot_monetisation_parrainage_et_paiement_securise |
| 20261001224317 | fix_referrals_fk_to_profiles |
| 20261001224338 | fix_referral_trigger_order |
| 20261002040642 | ai_diagnoses_table |
| 20261005233238 | admin_create_producer_and_pro_grants_audit |
| 20261006195256 | market_moderation_workflow |
| 20261006195402 | fix_market_listings_admin_moderation_rls |
| 20261006195446 | fix_market_history_stale_note |
| 20261007012232 | input_products_add_description |
| 20261007012345 | fields_add_boundary_polygon |
| 20261007071719 | ai_diagnoses_structured_treatment |
| 20261014064428 | ma_ferme_a_gouvernance_regles_journal |
| 20261014111848 | treatments_type_elargi |
| 20261014121757 | agro_rules_types_pied_foliaire |
| 20261031165510 | securite_durcissement_fonctions |
| 20261101010747 | photos_offres_marche |
| 20261107162256 | catalogue_engrais |
| 20261110031635 | demo_coop_historique |
| 20261110031651 | coop_offer_totals |
| 20261111232248 | fiche_produit_vitrine |
| 20261111232417 | vitrine_lecture_publique |
| 20261112094958 | travaux_produits_cultures_taches_rls |
| 20261112095235 | passerelle_paiement_simulation |
| 20261112212224 | categories_produits_engrais_foliaire |
| 20261113093304 | mes_produits_materiel_par_exploitation |
| 20261113223329 | lot15_validation_taches_avis |
| 20261114001733 | lot16_roles_creation_ferme_reservee |
| 20261114060621 | lot18_photos_diagnostic_visibles_exploitant |
| 20261114115801 | lot19_correctifs_audit |

## Constats V4-0 (14/11/2026)
- 61 tables, RLS active partout, 136 politiques.
- `sim_enabled = false`. `sim_confirm_payment`, `seed_demo_data`, `purge_demo_data`, `approve_due_referrals` : exécutables par les connectés seulement (pas par le public).
- `coop_offer_totals_public` : exécutable sans connexion, voulu (vitrine) ; ne renvoie que des totaux agrégés (kg engagés, nombre de producteurs) des offres ouvertes. DÉCISION promoteur : conservée.
- Bucket `product-labels` public en lecture, écriture réservée à l'admin (politiques RLS). DÉCISION promoteur : conservé.
- Points à traiter (lot V4-1/V4-2) : `admin-create-producer` génère le mot de passe avec Math.random (à remplacer par crypto.getRandomValues) et n'impose pas le changement à la première connexion ; `diagnose-image` n'a pas de quota ni de plafond de budget ; protection contre les mots de passe compromis désactivée (offre Pro).

- 16/11/2026 — v4_5_notchpay_provider (provider notchpay autorisé) ; v4_6_pays_non_modifiable (UPDATE du pays retiré aux utilisateurs connectés). Testé en base : modification du pays refusée, ville acceptée.


## 18/12/2026
- v4_7_worker_invites_anon_fermee : `drop policy worker_invites_code_check on public.worker_invites` (faille : lecture publique des codes d'invitation). Retour arrière : recréer la politique `for select to anon using (used = false)` (déconseillé).
- v4_8_droits_donnees : table account_requests (RLS), fonction export_my_data() (SECURITY DEFINER, search_path fixé, réservée aux connectés). Fichier : docs/migration_v4_8_droits_donnees.sql. Retour arrière : `drop function public.export_my_data(); drop table public.account_requests;`.

## 18/12/2026 — matieres_actives_maladies
Table disease_active_ingredients + plant_diseases.chemical_control + 12 matières actives + 35 liaisons (docs/migration_matieres_actives_maladies.sql). Appliquée.

## 18/12/2026 — v4_9_journal_faits_cfe
Tables cfe_config (interrupteur, éteint) et cfe_outbox (journal immuable), déclencheur z_cfe_fait_paiement sur payment_intents. Appliquée. Voir docs/migration_v4_9_journal_faits_cfe.sql (version sans les lignes drop, appliquée telle quelle avec create or replace).

- 18/12/2026 — v4_10_images_application (AgroConnect) : table app_images (emplacement → photo), dépôt public app-images (3 Mo, JPEG/PNG/WebP), lecture publique, écriture administrateurs seulement (table + dépôt). Fichier : docs/migration_v4_10_images_application.sql. Testé en transaction annulée (admin écrit ; producteur, acheteur, anonyme refusés ; clés invalides refusées), puis appliqué.

- 18/12/2026 — v4_11_suppression_validees (docs/migration_v4_11_suppression_validees.sql) : déclencheur BEFORE DELETE sur agro_rules, crop_advice, crop_sheets, plant_diseases, disease_active_ingredients : suppression refusée pour tout enregistrement validé non démo. Testé en transaction annulée (brouillon supprimable, validé refusé, suspendu supprimable), puis appliqué.

- 18/12/2026 — v4_12_gouvernance_regles (docs/migration_v4_12_gouvernance_regles.sql) : statuts correction_demandee et obsolete ; colonnes next_review_date, stage, region, supersedes_id ; governance_history.reason ; tables rule_reviews (avis, en ajout seulement) et rule_test_cases ; déclencheur z_agro_rules_gov2 (validation exigeant avis d'un autre membre du comité + test réussi + date de révision ; motif obligatoire ; remplacement automatique de la version précédente). Testé en transaction annulée (19 contrôles conformes) puis appliqué.

- 2026-12-18 — v4_13_ouvrier_champs_assignes (lot 47) : table worker_fields (RLS propriétaire/admin ; l'ouvrier lit ses lignes), déclencheur de cohérence ferme/champ/ouvrier, is_field_member durcie (propriétaire, ou ouvrier de la ferme assigné au champ par worker_fields ou par une tâche assignée), policy fields_select_worker via is_field_member, table treatment_costs (propriétaire/admin), colonne treatments.cost conservée mais neutralisée par déclencheur. Reprise : les 2 ouvriers existants gardent l'accès à leur champ actuel. Fichier : docs/migration_v4_13_ouvrier_champs_assignes.sql.

- 2026-12-19 — v4_14_ma_ferme_cycles_stock_recoltes_couts (lot 48, partie base) : tables crop_cycles, field_observations, harvest_records, stock_movements (ajout seulement, met à jour stock.quantity, refuse un stock négatif), farm_costs ; fonction is_farm_owner ; déclencheur de cohérence ferme/champ/cycle. Droits : propriétaire/admin écrivent ; l'ouvrier lit cycles et récoltes de SES champs et ajoute des observations ; coûts et mouvements de stock = propriétaire/admin seulement ; anonyme refusé. Fichier : docs/migration_v4_14_ma_ferme_cycles_stock_recoltes_couts.sql.

## v4_15_elevage_lots_mortalite_alimentation_vaccins (19/12/2026, lot 49)
Tables herd_events (mouvements d'effectif, historique en ajout seulement, effectif mis à jour par déclencheur, jamais négatif), herd_feedings, herd_care (vaccin / vermifuge / soin, sans dosage). farm_id imposé par le serveur. Propriétaire et admin seulement. Fichier : docs/migration_v4_15_elevage_lots_mortalite_alimentation_vaccins.sql.

## v4_16_audit_unifie (19/12/2026, lot 50)
Fonction audit_row_change() + déclencheurs sur payment_intents, profiles (rôle/plan/PRO), farms, fields, herds (suppressions), worker_fields, harvest_records, farm_costs (suppressions), account_requests, herd_events. Écrit dans audit_logs sans jamais bloquer l'opération. Fichier : docs/migration_v4_16_audit_unifie.sql.

## v4_17_index_cles_etrangeres_lots_46_50 (19/12/2026, lot 51)
18 index (create index if not exists) sur les clés étrangères de crop_cycles, farm_costs, field_observations, harvest_records, stock_movements, worker_fields, herd_events, herd_feedings, herd_care. Aucun changement de droits.
