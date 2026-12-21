-- DulyAgrivia — lot duly-67 (21/12/2026) : espèces Ovins et Lapins + 10 fiches maladies animales (NON VALIDÉES).
-- Idempotent. Aucun médicament, aucune dose : avis d'un vétérinaire agréé. À valider par le comité (vétérinaire inclus).
insert into public.livestock_types (name, icon, cycle_days, active)
select v.name, v.icon, v.cycle_days, true
from (values ('Ovins','🐑',150),('Lapins','🐇',31)) as v(name,icon,cycle_days)
where not exists (select 1 from public.livestock_types t where t.name = v.name);

with src(plant_name, disease_name, symptoms, treatment, precautions, region) as (values
('Ovins','Peste des petits ruminants (PPR)',
 'Fièvre, écoulements des yeux et du nez, plaies dans la bouche, diarrhée, toux, mortalité élevée surtout chez les jeunes.',
 '1) Vaccination selon les campagnes officielles et le vétérinaire. 2) Isoler les animaux malades. 3) Quarantaine à l''achat. 4) Éviter les marchés et points d''eau communs pendant les foyers. 5) Prévenir les services vétérinaires.',
 'Maladie contagieuse à déclaration obligatoire dans de nombreux pays.','Toutes zones d''élevage de petits ruminants'),
('Ovins','Parasites internes (vers gastro-intestinaux)',
 'Amaigrissement, poil ou laine terne, diarrhée, anémie (muqueuse de l''œil pâle), gonflement sous la mâchoire, retard de croissance.',
 '1) Rotation des pâturages et repos des parcelles. 2) Éviter la surcharge d''animaux. 3) Suivre l''état des muqueuses de l''œil. 4) Faire examiner les crottes et faire établir un plan de déparasitage par un vétérinaire. 5) Garder à part les jeunes les plus touchés.',
 'Une mauvaise utilisation des vermifuges crée des résistances : ne traiter que sur avis vétérinaire.','Toutes zones, surtout en saison des pluies'),
('Ovins','Piétin (boiterie, pieds malades)',
 'Boiterie, pied chaud et gonflé, odeur forte entre les onglons, animal qui broute à genoux, amaigrissement.',
 '1) Garder les sols et abris secs et propres. 2) Parer les onglons régulièrement. 3) Isoler les animaux boiteux. 4) Quarantaine des nouveaux animaux. 5) Demander l''avis d''un vétérinaire pour le traitement.',
 'Maladie contagieuse dans le troupeau : ne pas faire marcher les malades avec les sains.','Zones humides et boueuses'),
('Ovins','Gale et poux (parasites de la peau)',
 'Démangeaisons, grattage, perte de laine ou de poil, croûtes, peau épaissie, amaigrissement.',
 '1) Isoler les animaux atteints. 2) Nettoyer et désinfecter les abris et les murs. 3) Éviter le contact avec d''autres troupeaux. 4) Demander à un vétérinaire le traitement adapté.',
 'Contagieux entre animaux et par le matériel de tonte ou de contention.','Toutes zones'),
('Ovins','Maladies respiratoires (pneumonie, pasteurellose)',
 'Toux, nez qui coule, respiration rapide ou difficile, fièvre, perte d''appétit, abattement.',
 '1) Abri aéré mais sans courant d''air, sans humidité ni poussière. 2) Éviter le surpeuplement et le stress (transport, changement brutal d''aliment). 3) Isoler les malades. 4) Faire examiner l''animal par un vétérinaire sans attendre.',
 'Peut tuer rapidement les jeunes : consulter vite.','Toutes zones, surtout en saison fraîche et humide'),
('Lapins','Coccidiose',
 'Diarrhée, ventre ballonné, poil ébouriffé, perte d''appétit, amaigrissement, mortalité des jeunes après le sevrage.',
 '1) Cages propres et sèches, nettoyage fréquent des crottes. 2) Éviter le sol humide et la litière souillée. 3) Séparer les jeunes malades. 4) Eau propre, aliment non souillé. 5) Demander un traitement et un plan de prévention à un vétérinaire.',
 'Très fréquente en élevage dense : l''hygiène est la première protection.','Toutes zones'),
('Lapins','Pasteurellose (rhume du lapin)',
 'Éternuements, nez qui coule (écoulement blanc ou jaune), pattes avant humides et sales, respiration bruyante, tête penchée dans certains cas.',
 '1) Abri bien aéré, sans courant d''air ni forte odeur d''ammoniac. 2) Éviter le surpeuplement. 3) Isoler et ne pas utiliser les animaux malades pour la reproduction. 4) Quarantaine des nouveaux lapins. 5) Avis d''un vétérinaire pour le traitement.',
 'Souvent chronique : un lapin porteur peut contaminer tout l''élevage.','Toutes zones'),
('Lapins','Gale des oreilles',
 'Croûtes jaunâtres dans les oreilles, secouements de tête, grattage, oreilles pendantes ou sensibles, parfois croûtes sur les pattes ou le museau.',
 '1) Isoler les animaux atteints. 2) Nettoyer et désinfecter cages et matériel. 3) Examiner régulièrement les oreilles de tous les lapins. 4) Demander un traitement à un vétérinaire.',
 'Très contagieuse entre lapins : traiter tout le groupe en contact sur avis vétérinaire.','Toutes zones'),
('Lapins','Diarrhées et troubles digestifs',
 'Diarrhée, ventre gonflé, crottes molles ou avec mucus, arrêt de l''appétit, abattement, amaigrissement rapide.',
 '1) Éviter les changements brusques d''aliment. 2) Donner du foin ou des fourrages secs en quantité suffisante, ne pas donner de fourrage mouillé ou fermenté. 3) Eau propre à volonté. 4) Séparer les malades. 5) Consulter un vétérinaire rapidement, surtout pour les jeunes.',
 'Peut devenir mortelle en 1 à 2 jours chez les jeunes lapins.','Toutes zones'),
('Lapins','Maladie hémorragique virale (VHD)',
 'Mort brutale, souvent sans signe visible ; parfois fièvre, abattement, saignement du nez, cris avant la mort.',
 '1) Vaccination selon l''avis d''un vétérinaire là où le vaccin est disponible. 2) Quarantaine des nouveaux lapins. 3) Désinfecter cages et matériel, limiter les visites. 4) Ne pas introduire de viande, peau ou herbe provenant d''élevages malades. 5) Prévenir un vétérinaire en cas de morts soudaines.',
 'Maladie très contagieuse : prévenir les services vétérinaires en cas de suspicion.','Toutes zones d''élevage de lapins')
)
insert into public.plant_diseases (plant_name, disease_name, symptoms, treatment, products, precautions, region, source, validated, chemical_control, sector)
select s.plant_name, s.disease_name, s.symptoms, s.treatment,
 'Aucun médicament imposé par la plateforme. Avis d''un vétérinaire agréé.',
 s.precautions, s.region,
 'Synthèse Claude de documents FAO, OIE/OMSA, CIRAD-IEMVT, INRAE et publications vétérinaires (déc. 2026) — NON VALIDÉE : à valider par le comité technique',
 false, 'non_renseigne', 'elevage'
from src s
on conflict (plant_name, disease_name) do nothing;
