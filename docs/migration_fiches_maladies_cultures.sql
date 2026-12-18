-- DulyAgrivia — fiches maladies et ravageurs : tomate (compléments), cacao, café, maïs, manioc, plantain (lot duly-35, 18/12/2026)
-- Additif et idempotent. Fiches NON VALIDÉES (validated=false) : à valider par le comité technique.
-- Sources de synthèse : FAO (gestion de la chenille légionnaire d'automne), Mansour et al. 2018 (Tuta absoluta en Afrique),
-- travaux IRD/IFCC sur la pourriture brune des cabosses au Cameroun, brochures IRD/CIRAD sur les rouilles du caféier,
-- CTA/IITA sur la mosaïque et la bactériose du manioc, CIRAD/FAO sur les maladies du bananier et du plantain.
-- Aucune dose ni marque de produit : la plateforme n'impose aucun produit.

create unique index if not exists plant_diseases_plant_disease_uidx on public.plant_diseases (plant_name, disease_name);

with src(plant_name, disease_name, region, symptoms, treatment, products, precautions) as (values

('Tomate','Mineuse de la tomate (Tuta absoluta)','Toutes zones de culture de la tomate',
$$Mines (galeries) claires puis brunes dans les feuilles, d'abord translucides, avec des chenilles et des excréments noirs à l'intérieur. Sur les fruits : petits trous d'entrée, souvent au niveau du calice, et galeries qui ouvrent la voie aux pourritures. Les tiges et les bourgeons terminaux peuvent aussi être minés.
Papillon nocturne minuscule (moins de 1 cm), plusieurs générations par an en climat chaud : les dégâts s'aggravent très vite. Le ravageur voyage avec les plants, les cageots et les emballages usagés.$$,
$$1) Contrôler les plants avant repiquage ; ne pas introduire de plants ni de cageots d'origine douteuse.
2) Inspecter la parcelle chaque semaine : feuilles minées, chenilles, papillons sur pièges collants ou à phéromone.
3) Retirer et détruire (sac fermé, enfouissement profond ou brûlage) les feuilles et fruits attaqués ; ne pas les laisser en tas au champ.
4) Rotation avec des cultures non solanacées ; éliminer les solanacées sauvages (morelles) hôtes du ravageur.
5) Pièges à phéromone et pièges lumineux pour surveiller et réduire les populations de papillons.
6) Filets anti-insectes en pépinière ; arrêter l'irrigation et nettoyer la parcelle à la fin de culture.
7) Favoriser les ennemis naturels (punaises prédatrices, parasitoïdes) en évitant les traitements à large spectre inutiles.
8) Varier les familles de matières actives si un traitement est nécessaire : la résistance aux insecticides est fréquente chez ce ravageur.$$,
$$Aucun produit imposé par la plateforme. Si un traitement est jugé nécessaire : produit homologué dans votre pays, étiquette du fabricant (dose, délai avant récolte), alternance des modes d'action, avis d'un technicien agréé.$$,
$$Ne pas confondre avec d'autres mineuses (galeries plus fines et sinueuses) ni avec une carence. Une attaque non maîtrisée peut détruire la quasi-totalité de la récolte : agir dès les premiers signes.$$),

('Tomate','Virus de l''enroulement jaune en cuillère (TYLCV)','Toutes zones de culture de la tomate',
$$Folioles petites, déformées, enroulées vers le haut en forme de cuillère, jaunissement des bords, feuillage raide et épaissi. Plant rabougri, port buissonnant, très peu de fleurs ; fleurs qui tombent, fruits rares et petits.
Plus l'infection est précoce, plus la perte est grande (jusqu'à la perte totale sur jeunes plants). Le virus est transmis par la mouche blanche (Bemisia tabaci) ; il ne se transmet ni par les outils ni par le contact.$$,
$$1) Protéger la pépinière sous filet anti-insectes à maille fine ; ne repiquer que des plants indemnes.
2) Surveiller les mouches blanches (pièges collants jaunes) et limiter leurs populations dès le début.
3) Arracher et détruire (sac fermé) les plants atteints dès l'apparition des symptômes, surtout en début de culture.
4) Éliminer les adventices et plantes hôtes autour de la parcelle ; ne pas implanter de tomate près d'une parcelle déjà infectée ou de résidus infectés.
5) Éviter les cultures de tomate en continu toute l'année ; prévoir un vide cultural.
6) Variétés tolérantes ou résistantes au TYLCV si disponibles localement.$$,
$$Aucun produit imposé par la plateforme. Aucun traitement ne guérit une plante virosée : seule la prévention (vecteur, plants sains, variétés tolérantes) est efficace.$$,
$$Ressemble à certaines phytotoxicités (herbicides hormonaux) et à des carences : un technicien peut confirmer le diagnostic.$$),

('Cacao','Pourriture brune des cabosses (Phytophthora)','Zones de culture du cacaoyer (Cameroun et Afrique de l''Ouest)',
$$Tache brun chocolat qui apparaît sur la cabosse à tout stade, s'étend rapidement jusqu'à couvrir tout le fruit ; feutrage blanchâtre de spores en surface par temps humide. Les fèves à l'intérieur pourrissent et noircissent.
Peut aussi provoquer un chancre sur le tronc et le dessèchement de jeunes pousses. En Afrique centrale, l'espèce Phytophthora megakarya est la plus agressive. La maladie est favorisée par l'humidité, l'ombrage dense et les pluies ; elle est considérée comme la principale maladie du cacaoyer au Cameroun, avec des pertes pouvant être très élevées.$$,
$$1) Récolte sanitaire : cueillir TOUTES les cabosses mûres et retirer fréquemment (toutes les 1 à 2 semaines en saison des pluies) les cabosses malades ; les enfouir ou les couvrir de feuilles pour limiter la dispersion des spores.
2) Réduire l'humidité : élaguer le cacaoyer, régler l'ombrage, tailler les gourmands, désherber, drainer les bas-fonds.
3) Éviter les blessures de cabosses aux outils ; limiter les fourmis et insectes qui disséminent les spores.
4) Planter du matériel végétal sélectionné pour sa tolérance (variétés recommandées par la recherche cacaoyère locale).
5) Entretenir la densité et l'hygiène de la cacaoyère.
6) Lutte chimique : seulement en complément de la récolte sanitaire, sur avis d'un technicien ; l'efficacité dépend du calendrier et du matériel de traitement.$$,
$$Aucun produit imposé par la plateforme. Respecter les règles et produits autorisés pour le cacao dans votre pays (filière, exigences des acheteurs), l'étiquette du fabricant et le délai avant récolte.$$,
$$Les exigences des acheteurs sur les résidus de pesticides sont strictes : vérifier la liste des produits acceptés avant tout traitement.$$),

('Café','Rouille orangée du caféier (Hemileia vastatrix)','Zones de culture du caféier (arabica surtout)',
$$Taches jaunes à jaune-orangé sur la face supérieure des feuilles ; au revers, poudre orange (spores) qui se détache au toucher. Les taches s'étendent, brunissent au centre et les feuilles tombent. Défoliation, rameaux dénudés, mauvaise fructification l'année suivante.
Attaque surtout sur arabica, plus marquée en altitude basse et par temps humide ; elle est favorisée par une forte charge en fruits et un affaiblissement du plant.$$,
$$1) Planter des variétés résistantes ou tolérantes à la rouille quand elles existent localement.
2) Nutrition équilibrée (fumure adaptée, matière organique) pour garder des plants vigoureux ; éviter l'épuisement par excès de charge.
3) Ombrage régulé et taille pour aérer la plantation ; limiter l'humidité stagnante.
4) Désherbage et espacement suffisants pour la circulation de l'air.
5) Surveillance régulière : compter la part de feuilles atteintes sur quelques arbres représentatifs avant de décider d'un traitement.
6) Lutte chimique préventive sur avis technique, selon la pression de la maladie.$$,
$$Aucun produit imposé par la plateforme ; l'étiquette du fabricant et le conseil d'un technicien guident le choix et le calendrier.$$,
$$À distinguer de la rouille farineuse (Hemileia coffeicola), plus discrète, sans nécrose marquée.$$),

('Café','Anthracnose des baies du caféier arabica (CBD)','Zones d''altitude de l''arabica (Ouest Cameroun)',
$$Taches brunes à noires, enfoncées, sur les cerises vertes ; les baies noircissent, se momifient et restent accrochées ou tombent. Peut aussi toucher les fleurs et jeunes baies. Les dégâts augmentent par temps frais et humide, en altitude.
C'est une des maladies majeures de l'arabica en zones d'altitude humides du Cameroun.$$,
$$1) Récolter sanitaire : enlever et détruire les baies momifiées et les baies tombées.
2) Éclaircir et tailler pour aérer l'arbre ; régler l'ombrage.
3) Variétés résistantes ou tolérantes lorsque disponibles.
4) Traitement protecteur à l'époque des fleurs et jeunes baies, sur avis technique et selon la météo.
5) Surveiller la pluviométrie et l'humidité pour anticiper les périodes à risque.$$,
$$Aucun produit imposé par la plateforme ; suivre l'étiquette du fabricant et les recommandations des services d'appui de la filière café.$$,
$$Peut être confondue avec des dégâts de scolytes ou une carence ; l'observation des taches sur les baies aide à trancher.$$),

('Maïs','Chenille légionnaire d''automne (Spodoptera frugiperda)','Toutes zones de culture du maïs',
$$Feuilles trouées en rangées de petites fenêtres, puis grands trous ; dans le cornet, excréments qui ressemblent à de la sciure humide, chenilles de couleur brun-vert avec un Y inversé net sur la tête. Sur jeunes plants, le point de croissance peut être détruit (« cœur mort »). Épis attaqués par les chenilles tardives.
Ravageur transfrontalier arrivé en Afrique en 2016 : très mobile, plusieurs générations, ponte en grappes d'œufs sous les feuilles.$$,
$$1) Éviter les semis tardifs et les semis échelonnés ; semer dans la fenêtre recommandée localement.
2) Diversifier : cultures intercalaires (maïs / manioc / légumineuses selon le contexte).
3) Inspecter chaque semaine : compter les plants présentant des dégâts récents sur un échantillon de 25 plants (voir guides FAO).
4) Détruire à la main les grappes d'œufs et les jeunes chenilles quand l'attaque est limitée.
5) Favoriser les ennemis naturels (éviter les traitements inutiles ; eau sucrée pour attirer les auxiliaires, selon les pratiques recommandées).
6) Si un traitement est nécessaire, cibler tôt les jeunes chenilles dans le cornet (le soir), avec rotation des matières actives.$$,
$$Aucun produit imposé par la plateforme. Utiliser uniquement des produits homologués pour le maïs dans votre pays, étiquette du fabricant, protection de l'applicateur (EPI) et respect du délai avant récolte.$$,
$$À ne pas confondre avec les foreurs de tiges (trous dans la tige, sciure) ni avec les dégâts de grêle.$$),

('Maïs','Striure du maïs (Maize streak virus)','Toutes zones de culture du maïs',
$$Fines stries jaunes pâles parallèles aux nervures, qui forment des lignes continues sur les feuilles ; plants rabougris, épis petits ou absents. Les jeunes plants atteints sont les plus touchés.
Maladie virale transmise par les cicadelles (Cicadulina) ; pas de transmission par les semences.$$,
$$1) Utiliser des variétés tolérantes ou résistantes à la striure.
2) Semer tôt et de façon groupée dans la zone pour limiter les populations de cicadelles.
3) Éliminer les graminées sauvages et repousses hôtes du virus autour de la parcelle.
4) Arracher les jeunes plants atteints en début de culture.
5) Éviter de semer à côté de champs de maïs déjà infectés.$$,
$$Aucun produit imposé par la plateforme ; aucun traitement ne guérit un plant virosé.$$,
$$Peut être confondue avec des carences en magnésium ou en zinc (stries irrégulières) ; la striure suit les nervures de façon régulière.$$),

('Manioc','Mosaïque africaine du manioc (CMD)','Toutes zones de culture du manioc',
$$Feuilles à mosaïque jaune-vert, déformées, enroulées ou rétrécies ; plants rabougris, tubercules petits et peu nombreux. Les symptômes sont plus nets sur les jeunes feuilles et varient selon la température.
Virus (géminivirus) transmis par la mouche blanche (Bemisia tabaci) ET par les boutures prélevées sur des plants malades : le matériel de plantation est la voie la plus fréquente de dispersion.$$,
$$1) Utiliser des boutures saines, prélevées sur des plants sans symptômes ; ne jamais replanter des boutures de plants mosaïqués.
2) Planter des variétés résistantes ou tolérantes à la mosaïque quand elles sont disponibles (service de vulgarisation, centres de recherche).
3) Arracher et détruire les plants malades dès les premiers signes (« roguing »), surtout au début de la culture.
4) Surveiller la mouche blanche ; limiter les adventices hôtes.
5) Rotation et jachères propres ; ne pas planter près de vieux champs très atteints.$$,
$$Aucun produit imposé par la plateforme ; la lutte repose sur la prévention (boutures saines, variétés tolérantes).$$,
$$Peut être confondue avec la bactériose (taches angulaires, flétrissement) ou des carences. L'observation de plusieurs plants et le conseil d'un technicien aident à confirmer.$$),

('Manioc','Bactériose vasculaire du manioc (Xanthomonas)','Toutes zones de culture du manioc',
$$Taches angulaires d'aspect huileux sur les feuilles, bordées d'un halo jaune ; flétrissement et chute des jeunes feuilles, puis dessèchement des rameaux (« mort des pousses »). Exsudat gommeux sur tiges et pétioles. Dans les tiges coupées, brunissement des vaisseaux.
Les symptômes progressent en saison des pluies ; la bactérie se transmet par les boutures infectées, les outils et les éclaboussures de pluie.$$,
$$1) Utiliser des boutures saines, prélevées sur la partie basse de tiges de plants sans symptôme.
2) Variétés tolérantes à la bactériose quand elles existent localement.
3) Désinfecter ou nettoyer les outils (machette) entre plants ; éviter de travailler en terrain humide dans les parcelles atteintes.
4) Brûler ou enfouir profondément les résidus des plants atteints ; ne pas les mettre en compost.
5) Rotation avec des cultures non hôtes et jachère propre.$$,
$$Aucun produit imposé par la plateforme ; aucun traitement chimique ne guérit la maladie.$$,
$$Ne pas confondre avec la mosaïque (déformation sans taches angulaires) ni avec un flétrissement dû à la sécheresse ou à un ravageur.$$),

('Plantain','Cercosporiose noire (Pseudocercospora fijiensis)','Toutes zones de culture du plantain et de la banane',
$$Petites stries brun-rouge sur le revers des jeunes feuilles, puis taches noires allongées avec halo jaune, qui s'étendent et se rejoignent ; la feuille se dessèche en grandes plages noires. Les feuilles meurent prématurément ; le régime est petit, les fruits mûrissent trop tôt ou de façon irrégulière.
La maladie est favorisée par l'humidité, la chaleur et la densité du feuillage ; les spores se dispersent par le vent et la pluie. La phase d'incubation peut durer 2 à 3 semaines avant les symptômes visibles.$$,
$$1) Effeuillage sanitaire : couper les feuilles très atteintes et les laisser sécher à plat sur le sol (ou les éliminer hors de la parcelle) pour réduire la production de spores.
2) Réduire l'humidité : espacement correct, désherbage, drainage ; limiter les rejets en excès.
3) Variétés tolérantes ou moins sensibles lorsque disponibles.
4) Nutrition équilibrée (azote et potasse notamment) pour des plants robustes.
5) Surveiller l'avancement de la maladie sur les feuilles jeunes avant de décider d'une intervention chimique.
6) Protection chimique éventuelle sur avis technique, en alternant les modes d'action.$$,
$$Aucun produit imposé par la plateforme ; suivre l'étiquette du fabricant et les consignes de la filière.$$,
$$À distinguer de la cercosporiose jaune (stries plus claires, moins agressive) et d'autres taches foliaires.$$),

('Plantain','Charançon noir du bananier (Cosmopolites sordidus)','Toutes zones de culture du plantain et de la banane',
$$Larves blanches à tête brune qui creusent des galeries dans le bulbe (souche) ; plants affaiblis, jaunissement, feuilles courtes, régimes petits, chute de plants par temps de vent. Adultes noirs, nocturnes, cachés sous les gaines et résidus au pied.
Les populations sont plus élevées avec de nombreux résidus de souches et des plants âgés ; les rejets infestés propagent le ravageur.$$,
$$1) Utiliser des rejets sains, parés (retrait des racines et des parties galeriées) avant plantation.
2) Piéger les adultes avec des pièges à base de souche ou de pseudo-tronc fendu placés au sol et les vider régulièrement.
3) Couper et enlever les résidus de souches et pseudo-troncs après récolte ; ne pas laisser de bois pourri en tas.
4) Rotation, jachère propre et éloignement des vieilles plantations infestées.
5) Si un traitement est jugé nécessaire : de façon localisée et sur avis technique.$$,
$$Aucun produit imposé par la plateforme ; protection de l'applicateur et étiquette du fabricant obligatoires.$$,
$$Peut être confondu avec la maladie de Panama (jaunissement et brunissement interne des vaisseaux) : fendre la souche pour vérifier la présence de galeries ou de larves.$$)

)
insert into public.plant_diseases (plant_name, disease_name, symptoms, treatment, products, dosage_per_ha, dosage_per_16l, precautions, region, source, validated)
select s.plant_name, s.disease_name, s.symptoms, s.treatment, s.products, null, null, s.precautions,
       s.region,
       'Synthèse Claude de documents FAO, IRD, CIRAD, CTA/IITA et publications scientifiques (déc. 2026) — NON VALIDÉE : à valider par le comité technique',
       false
from src s
where not exists (select 1 from public.plant_diseases d where d.plant_name = s.plant_name and d.disease_name = s.disease_name);
