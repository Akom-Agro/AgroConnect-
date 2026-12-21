-- DulyAgrivia — fiches culture, lot 3 : cultures pérennes et fruitiers (lot duly-61, 21/12/2026)
-- Additif et idempotent (on conflict do nothing). Fiches NON VALIDÉES, chiffres INDICATIFS, aucune dose de produit, aucun rendement.

with src(name, summary, climate_soil, planting, fertilization, care, pests_diseases, harvest) as (values

('Café',
$$Culture pérenne de rente (arabica en altitude, robusta en basse et moyenne altitude). Production à partir de la 3e année environ ; la qualité du café dépend surtout de la récolte (cerises mûres seulement) et du séchage.$$,
$$Arabica : altitude fraîche et pluies bien réparties ; robusta : climat chaud et humide. Sol profond, bien drainé, riche en matière organique, légèrement acide. Ombrage léger conseillé selon la zone.$$,
$$Plants issus de pépinière, mis en place au début des pluies dans des trous préparés avec de la matière organique. Espacement indicatif : de l'ordre de 2 à 3 m selon l'espèce et le système. Variétés sélectionnées et plants sains.$$,
$$Fumure organique régulière et apports minéraux fractionnés (azote, potasse, phosphore) selon l'âge et l'analyse du sol. Doses : avis d'un technicien.$$,
$$Taille de formation puis d'entretien (rajeunissement), gestion de l'ombrage, paillage, désherbage, élimination des rejets en excès.$$,
$$Principaux ennemis : rouille orangée, anthracnose des baies, scolyte des baies (borer), trachéomycose (robusta). Voir « Fiches maladies ». Récolter et éliminer les baies restantes limite le scolyte.$$,
$$Récolter uniquement les cerises bien mûres, en plusieurs passages. Traiter rapidement après récolte (voie sèche ou humide), sécher complètement sur claies ou bâches, stocker au sec et aéré.$$),

('Cacao',
$$Culture pérenne sous ombrage, première récolte vers la 3e à 4e année, production échelonnée. La qualité (fermentation et séchage) fait le prix.$$,
$$Climat chaud et humide, pluies bien réparties, sans vent fort. Sol profond, frais, riche en matière organique, bien drainé. Ombrage nécessaire surtout les premières années.$$,
$$Plants de pépinière ou greffés/clonés, mis en place sous ombrage (bananier, arbres d'ombrage) au début des pluies. Espacement indicatif : de l'ordre de 3 m sur 3 m. Éviter les plants de provenance douteuse.$$,
$$Matière organique abondante (compost, cabosses broyées) et apports minéraux fractionnés selon le sol. Doses : avis d'un technicien.$$,
$$Taille de formation puis d'entretien, régulation de l'ombrage, désherbage, récolte sanitaire des cabosses malades.$$,
$$Principaux ennemis : pourriture brune des cabosses (Phytophthora), mirides, swollen shoot dans certaines zones. Voir « Fiches maladies ». Enlever les cabosses malades régulièrement.$$,
$$Récolte des cabosses mûres, à la machette sans blesser les coussinets floraux ; écabossage rapide ; fermentation en tas ou caisses puis séchage lent et complet ; stockage au sec.$$),

('Palmier à huile',
$$Culture pérenne de forte valeur, production à partir de la 3e année environ, pendant 20 à 25 ans. Régimes à récolter régulièrement et à transformer vite.$$,
$$Climat chaud et humide, pluies abondantes et bien réparties. Sol profond, bien drainé, fertile ; sensible à la sécheresse prolongée.$$,
$$Plants sélectionnés issus de pépinière (graines certifiées), plantés au début des pluies en triangle. Espacement indicatif : de l'ordre de 9 m. Éviter les plants de provenance non contrôlée : la qualité des semences détermine toute la vie de la plantation.$$,
$$Plante exigeante en potasse, azote, magnésium et bore ; apports fractionnés selon l'âge et l'analyse foliaire. Doses : avis d'un technicien.$$,
$$Désherbage du cercle, élagage des palmes basses, entretien des pistes de récolte, plantes de couverture entre les rangs.$$,
$$Principaux ennemis : pourriture du cœur, fusariose (flétrissement vasculaire), coléoptères et chenilles défoliatrices, rongeurs. Plants sains et surveillance.$$,
$$Récolte des régimes mûrs (fruits détachés au sol ou couleur orangée), à intervalle régulier ; transformer dans les 24 à 48 heures pour limiter l'acidité de l'huile.$$),

('Avocat',
$$Fruitier à forte valeur, productif à partir de la 3e à 5e année selon plants greffés ou non. Floraison et nouaison sensibles au climat.$$,
$$Climat chaud tempéré selon variété ; sensible à l'engorgement (pourriture des racines), au gel et aux vents forts. Sol profond, très bien drainé, léger.$$,
$$Plants greffés de variétés adaptées, plantés au début des pluies sur butte légère dans de grands trous enrichis en matière organique. Espacement indicatif : de l'ordre de 7 à 10 m. Associer au besoin deux variétés compatibles.$$,
$$Matière organique abondante, apports minéraux fractionnés selon l'âge. Éviter l'excès d'eau. Doses : avis d'un technicien.$$,
$$Paillage (sans toucher le tronc), arrosage des jeunes plants en saison sèche, taille légère, protection contre le vent.$$,
$$Principaux ennemis : pourriture des racines (Phytophthora), anthracnose des fruits, acariens, punaises. Drainage et plants sains sont la base de la prévention.$$,
$$Récolte des fruits arrivés à maturité physiologique (le fruit mûrit après la cueillette) ; couper le pédoncule, ne pas secouer l'arbre ; trier, vendre ou conserver au frais.$$),

('Manguier',
$$Fruitier rustique à longue durée de vie, production à partir de la 3e à 5e année selon variété greffée. La floraison dépend de la saison sèche.$$,
$$Climat chaud avec une saison sèche marquée pour la floraison ; pluies à la floraison réduisent la nouaison. Sol profond, bien drainé.$$,
$$Plants greffés de variétés adaptées au marché, plantés au début des pluies. Espacement indicatif : de l'ordre de 8 à 10 m. Protéger les jeunes plants (arrosage, paillage).$$,
$$Matière organique, apports minéraux fractionnés selon l'âge et la production. Doses : avis d'un technicien.$$,
$$Taille de formation puis d'entretien, éclaircissage de l'ombre, désherbage, protection des fruits selon la pression des mouches.$$,
$$Principaux ennemis : anthracnose (fleurs et fruits), oïdium, mouches des fruits, cochenilles. Ramasser et éliminer les fruits tombés.$$,
$$Cueillir à maturité physiologique (changement de couleur de la peau et épaule bien formée) ; manipuler sans choc ; trier ; vendre vite.$$),

('Oranger',
$$Agrume de référence, production à partir de la 3e à 4e année pour les plants greffés. Culture de long terme.$$,
$$Climat chaud, pluies régulières ou irrigation. Sol profond, bien drainé, légèrement acide à neutre ; très sensible à l'engorgement.$$,
$$Plants greffés (porte-greffe adapté), plantés au début des pluies en trous enrichis. Espacement indicatif : de l'ordre de 5 à 7 m. Attention au point de greffe : ne pas l'enterrer.$$,
$$Matière organique, apports minéraux fractionnés (azote, potasse, magnésium, oligo-éléments selon sol). Doses : avis d'un technicien.$$,
$$Paillage, taille d'entretien légère, désherbage, suppression des rejets du porte-greffe.$$,
$$Principaux ennemis : gommose (Phytophthora), cochenilles, mineuse des agrumes, pucerons, maladies de dégénérescence (greening dans certaines régions). Plants sains certifiés.$$,
$$Cueillir à maturité (couleur et goût), au sécateur ; ne pas arracher le fruit ; trier et vendre rapidement ou conserver au frais.$$),

('Sésame',
$$Oléagineuse à cycle court, rustique, adaptée aux sols pauvres ; sensible aux excès d'eau. Les graines sont très demandées pour l'export.$$,
$$Climat chaud avec peu de pluie en fin de cycle ; sol léger, bien drainé ; éviter les sols lourds et inondables.$$,
$$Semis en lignes à la saison des pluies, très superficiel, graines mélangées à du sable pour mieux les répartir. Espacement indicatif : environ 40 à 50 cm entre lignes, éclaircir à 10 à 15 cm. Rotation avec des céréales.$$,
$$Peu exigeant ; une fumure organique légère suffit sur sol pauvre. Doses : avis d'un technicien.$$,
$$Sarclage précoce, éviter les sols engorgés ; surveiller les chenilles défoliatrices et les punaises.$$,
$$Principaux ennemis : chenilles défoliatrices, punaises, cercosporiose, pourritures du collet en sol humide.$$,
$$Récolter quand les capsules du bas jaunissent, couper les tiges et les rassembler debout pour finir de sécher ; secouer pour libérer les graines ; trier, bien sécher, stocker au sec.$$),

('Stévia',
$$Plante édulcorante naturelle, cultivée par plants issus de boutures ou de pépinière. Récolte des feuilles plusieurs fois par an. Culture encore peu répandue : chiffres et itinéraires à confirmer localement.$$,
$$Climat tempéré à chaud, avec lumière abondante et humidité régulière ; ne supporte ni l'engorgement ni la sécheresse prolongée. Sol léger, sablo-limoneux, bien drainé, légèrement acide à neutre.$$,
$$Multiplication par boutures ou plants de pépinière issus de plants sains, mis en place sur sol préparé. Espacement indicatif : de l'ordre de 30 à 40 cm sur la ligne. Les graines germent mal : privilégier la bouture.$$,
$$Fumure organique de fond ; apports azotés modérés pour favoriser le feuillage, sans excès. Doses : avis d'un technicien.$$,
$$Arrosage régulier sans excès, paillage, désherbage, pincement pour favoriser les ramifications, coupe avant la floraison (les feuilles sont plus riches avant).$$,
$$Surveillance des pourritures racinaires (excès d'eau), des champignons du feuillage et des insectes piqueurs-suceurs. Peu de références locales : observer et noter.$$,
$$Couper les tiges avant la floraison, sécher rapidement les feuilles à l'ombre aérée puis les conserver au sec ; plusieurs coupes par an possibles selon conditions.$$)

)
insert into public.crop_sheets (crop_id, summary, climate_soil, planting, fertilization, care, pests_diseases, harvest, source, validated, ai_generated)
select c.id, s.summary, s.climate_soil, s.planting, s.fertilization, s.care, s.pests_diseases, s.harvest,
       'Synthèse Claude (déc. 2026) d''après connaissances agronomiques générales (IITA, FAO, CIRAD, fiches de vulgarisation) — NON VALIDÉE : à valider par le comité technique. Chiffres indicatifs.',
       false, false
from src s join public.crops c on c.name = s.name
on conflict (crop_id) do nothing;
