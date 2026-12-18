-- DulyAgrivia — fiches maladies de la tomate (lot duly-34, 18/12/2026)
-- Additif et idempotent. Fiches NON VALIDÉES (validated=false) : à valider par le comité technique.
-- Sources de synthèse : fiches de vulgarisation universitaires (Oklahoma State, NC State, UMass, Cornell,
-- UC IPM, Univ. of Illinois, UF/IFAS, Univ. of Minnesota, Clemson) et littérature sur le flétrissement
-- bactérien en Afrique subsaharienne. Aucune dose ni marque de produit : la plateforme n'impose aucun produit.

create unique index if not exists plant_diseases_plant_disease_uidx on public.plant_diseases (plant_name, disease_name);

with src(plant_name, disease_name, symptoms, treatment, products, precautions) as (values
('Tomate','Alternariose (brûlure précoce)',
$$Taches brunes arrondies d'abord sur les VIEILLES feuilles du bas, avec des anneaux concentriques (aspect « cible ») et un halo jaune. Les feuilles jaunissent, brunissent et tombent, de bas en haut.
Sur plantules : chancre brun au collet. Sur plants âgés : chancre brun d'un seul côté de la tige. Sur fruits : lésions sèches, enfoncées, souvent côté pédoncule, parfois avec anneaux.
Le défeuillage expose les fruits aux coups de soleil. Maladie favorisée par les pluies et les fortes rosées ; le champignon survit sur les résidus de culture et les morelles.$$,
$$1) Rotation des cultures et destruction des résidus en fin de cycle.
2) Plants sains au repiquage ; contrôler les plantules avant plantation.
3) Espacer et tuteurer pour que le feuillage sèche vite ; supprimer les gourmands.
4) Pailler et arroser au pied (éviter l'aspersion) pour limiter les éclaboussures de terre.
5) Retirer les feuilles basses atteintes et nettoyer les outils.
6) Éliminer les morelles et solanacées sauvages autour de la parcelle.
7) Préférer les variétés moins sensibles.$$,
$$Aucun produit imposé par la plateforme. Si un traitement est jugé nécessaire : choisir un produit homologué dans votre pays, suivre l'étiquette du fabricant (dose, délai avant récolte) et demander l'avis d'un technicien agréé ou du comité technique.$$,
$$À ne pas confondre avec la septoriose (taches plus petites, sans anneaux) ni avec le mildiou (taches huileuses, extension très rapide). En cas de doute, photographiez la feuille dans AgroDoctor IA et demandez conseil.$$),

('Tomate','Septoriose (taches foliaires à Septoria)',
$$Nombreuses PETITES taches (environ 2 à 6 mm), d'abord d'aspect imbibé d'eau, puis à centre blanc-beige ou gris et bord brun foncé, souvent entourées d'un halo jaune. Pas d'anneaux concentriques.
Au centre des taches, de minuscules points noirs (pycnides) visibles à la loupe. Les taches apparaissent d'abord sur les feuilles basses, surtout après la nouaison, puis le feuillage jaunit, brunit et tombe.
Les fruits sont rarement touchés, mais la perte de feuilles provoque des coups de soleil et une maturation irrégulière. Très fréquente en saison humide.$$,
$$1) Rotation d'au moins 1 à 2 ans sans tomate (ni autre solanacée sensible) sur la parcelle.
2) Éliminer les résidus de culture et les solanacées sauvages (morelles).
3) Espacer, tuteurer et aérer ; ne pas serrer les plants.
4) Arroser au pied, pailler ; ne pas travailler dans le feuillage mouillé.
5) Retirer les feuilles basses atteintes ; nettoyer outils et matériel.
6) Surveiller dès le bas des plants : toutes les variétés sont sensibles, la prévention est essentielle.$$,
$$Aucun produit imposé par la plateforme. Si un traitement protecteur est envisagé : produit homologué localement, étiquette du fabricant respectée (dose, délai avant récolte), avis d'un technicien agréé ou du comité technique.$$,
$$Souvent présente en même temps que l'alternariose : les deux se gèrent de façon proche. Distinction : petites taches uniformes sans anneaux = septoriose ; grandes taches en cible = alternariose.$$),

('Tomate','Mildiou (Phytophthora infestans)',
$$Taches d'abord imbibées d'eau, vert-gris, qui deviennent brun-violacé d'aspect huileux et s'étendent très vite. Par temps humide, un duvet blanc apparaît sur le pourtour des taches (face inférieure des feuilles).
Les tiges et pétioles brunissent. Sur fruits : plages brunes, fermes, à partir des « épaules ». Un plant peut s'effondrer en quelques jours, comme gelé, par temps frais et très humide.
Les spores voyagent avec le vent. Le parasite survit sur les repousses de tomate et de pomme de terre, les morelles et les déchets de culture.$$,
$$1) Surveiller dès que le temps devient frais et très humide ; détecter tôt est décisif.
2) Plants sains uniquement ; contrôler les plantules avant plantation.
3) Arracher et détruire les repousses de tomate et de pomme de terre, et les solanacées sauvages voisines.
4) Éviter de mouiller le feuillage ; espacer et aérer.
5) Retirer et enfermer dans un sac les plants atteints ; ne pas les composter.
6) Choisir des variétés tolérantes (même résistantes, elles peuvent montrer des symptômes si les conditions sont très favorables).
7) Éviter de placer les tomates près de champs de pomme de terre atteints.$$,
$$Aucun produit imposé par la plateforme. La lutte chimique doit être faite avec un produit homologué, selon l'étiquette du fabricant (dose, délai avant récolte), après avis d'un technicien agréé ou du comité technique.$$,
$$Maladie très destructrice et très contagieuse : agir dès les premiers symptômes. Ne jamais déplacer des plants ou fruits atteints vers d'autres parcelles.$$),

('Tomate','Nécrose apicale (pourriture apicale du fruit)',
$$Tache beige à vert-brun à l'extrémité du fruit opposée au pédoncule (côté fleur), d'abord imbibée d'eau, qui grandit, devient brun foncé à noire, sèche, enfoncée et coriace. Touche souvent les premiers fruits de la saison.
Des champignons ou bactéries peuvent s'installer ensuite sur la zone abîmée.
Ce n'est PAS une maladie contagieuse : c'est un désordre physiologique lié à un manque de calcium dans le fruit, rarement dû à un sol pauvre en calcium.$$,
$$1) Régulariser l'eau : arrosages réguliers, éviter alternance sécheresse / excès d'eau ; pailler le sol.
2) Faire une analyse de sol : viser un pH d'environ 6 à 7 ; si le sol est acide et pauvre en calcium, corriger selon l'analyse (chaux ou gypse).
3) Éviter l'excès d'azote (surtout ammoniacal) et les excès de potasse et magnésie, qui gênent l'absorption du calcium.
4) Ne pas abîmer les racines (binage profond, sol compacté ou engorgé).
5) Retirer les fruits atteints : ils ne guérissent pas. Les nouveaux fruits seront sains si l'alimentation en eau est corrigée.$$,
$$Aucun fongicide ni insecticide n'est utile contre la cause. Les pulvérisations de calcium sur les feuilles n'ont pas montré d'efficacité fiable ; un apport au sol n'a de sens que si l'analyse le justifie.$$,
$$Ne pas confondre avec une maladie parasitaire. Variétés à fruits allongés (type Roma) souvent plus sensibles.$$),

('Tomate','Flétrissement bactérien (Ralstonia solanacearum)',
$$Flétrissement brusque du plant, souvent SANS jaunissement préalable, qui progresse du haut vers le bas ; au début le plant peut reprendre le soir, puis il meurt.
En coupant la base de la tige : vaisseaux bruns et, parfois, suintement blanchâtre laiteux. Un morceau de tige placé dans un verre d'eau claire peut laisser échapper un filet laiteux (test indicatif, à confirmer par un technicien).
Bactérie du sol, aussi transmise par l'eau, les outils et les plants ; touche tomate, aubergine, piment, pomme de terre et de nombreuses plantes ; signalée en Afrique, y compris au Cameroun.$$,
$$Il n'existe PAS de traitement curatif.
1) Ne pas replanter tomate ni solanacée sur une parcelle atteinte ; faire une rotation longue avec des cultures non solanacées.
2) Plants sains, issus de pépinière propre.
3) Arracher les plants atteints avec la motte, les sortir de la parcelle et les détruire ; ne pas les composter.
4) Désinfecter outils et chaussures ; ne pas utiliser l'eau de ruissellement d'une parcelle atteinte.
5) Soigner le drainage ; éviter les blessures de racines.
6) Les porte-greffes résistants (greffage) sont une option à étudier avec un technicien.$$,
$$Aucun produit chimique ne guérit cette maladie. Ne pas se fier aux promesses de « remède miracle ». En cas de suspicion, demander l'avis d'un technicien agréé.$$,
$$À distinguer du flétrissement fusarien : ici le flétrissement est rapide et part du haut, sans jaunissement ; le fusarium jaunit d'abord les feuilles basses.$$),

('Tomate','Flétrissement fusarien (Fusarium oxysporum f. sp. lycopersici)',
$$Jaunissement des feuilles du BAS, souvent d'un seul côté de la plante ou d'une seule branche (« drapeau jaune »), puis flétrissement aux heures chaudes avec reprise partielle le soir au début. Les symptômes apparaissent souvent après la floraison, quand les fruits grossissent.
En coupe longitudinale de la tige : brunissement foncé des vaisseaux, loin vers le haut. Le plant finit par mourir.
Champignon du sol qui survit de nombreuses années ; favorisé par la chaleur ; transmis par plants, outils et terre.$$,
$$Il n'existe pas de solution chimique efficace : tout repose sur la prévention.
1) Variétés résistantes (lettres F ou FF sur le sachet) ; une résistance à une race du champignon peut ne pas protéger contre les autres (races 1, 2, 3).
2) Rotation longue (3 à 5 ans et plus) hors tomate, aubergine et piment, avec bon désherbage.
3) Éviter l'excès d'azote ; en sol acide, remonter le pH vers 6,5-7 selon l'analyse.
4) Plants sains ; nettoyer outils et engins avant de passer d'une parcelle à l'autre.
5) Arracher et détruire les plants atteints.
6) Greffage sur porte-greffes résistants : option à étudier avec un technicien.$$,
$$Aucun produit imposé par la plateforme ; la lutte chimique n'est pas une solution fiable contre cette maladie.$$,
$$Peut ressembler au flétrissement verticillien (diagnostic de laboratoire parfois nécessaire).$$)
)
insert into public.plant_diseases (plant_name, disease_name, symptoms, treatment, products, dosage_per_ha, dosage_per_16l, precautions, region, source, validated)
select s.plant_name, s.disease_name, s.symptoms, s.treatment, s.products, null, null, s.precautions,
       'Toutes zones de culture de la tomate',
       'Synthèse Claude de fiches de vulgarisation universitaires (déc. 2026) — NON VALIDÉE : à valider par le comité technique',
       false
from src s
where not exists (select 1 from public.plant_diseases d where d.plant_name = s.plant_name and d.disease_name = s.disease_name);
