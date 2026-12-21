-- DulyAgrivia — lot duly-63 (21/12/2026) : colonne sector sur plant_diseases + 13 fiches maladies animales (NON VALIDÉES).
-- Appliquée via apply_migration (fiches_maladies_animales). Le texte des 13 fiches est en base ; ce fichier consigne la structure.
alter table public.plant_diseases add column if not exists sector text not null default 'agriculture';
alter table public.plant_diseases add constraint plant_diseases_sector_chk check (sector in ('agriculture','elevage'));
-- Fiches : Bovins (fièvre aphteuse, trypanosomose, maladies des tiques), Volaille (Newcastle, Gumboro, coccidiose, variole aviaire),
-- Caprins (PPR, parasites internes), Porcins (peste porcine africaine, parasites), Aquaculture (qualité de l'eau, maladies bactériennes et parasites).
-- plant_name = nom de l'espèce (table livestock_types). Aucun médicament ni dose : avis d'un vétérinaire agréé.
