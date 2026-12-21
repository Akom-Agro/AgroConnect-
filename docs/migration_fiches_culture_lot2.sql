-- DulyAgrivia — fiches culture, lot 2 (lot duly-60, 21/12/2026)
-- Additif et idempotent (on conflict do nothing : une fiche existante n'est jamais écrasée).
-- Fiches NON VALIDÉES : synthèses à valider par le comité technique. Chiffres INDICATIFS (repères agronomiques courants), à adapter à la zone et à la variété.
-- Aucun produit ni dose de produit imposé. Aucun rendement chiffré (crop_guides reste vide volontairement).

with src(name, summary, climate_soil, planting, fertilization, care, pests_diseases, harvest) as (values

('Arachide',
$$Légumineuse oléagineuse et vivrière à cycle court. Elle fixe l'azote de l'air et améliore le sol ; elle est consommée en grains frais, grillés, en pâte ou transformée en huile.$$,
$$Climat chaud avec pluies régulières pendant la croissance et temps sec à la maturité. Sol léger, sableux à sablo-argileux, bien drainé, riche en calcium ; éviter les sols lourds et inondables (les gousses se forment sous terre).$$,
$$Semis direct à la saison des pluies, sur sol ameubli. Espacement indicatif : environ 40 à 50 cm entre lignes et 10 à 20 cm sur la ligne, 1 à 2 graines par poquet. Utiliser des graines saines, non abîmées ; rotation avec une céréale (maïs).$$,
$$Peu exigeante en azote (elle le fixe). Un apport de fumure organique à la préparation du sol et un sol bien pourvu en calcium et phosphore aident la formation des gousses. Doses selon l'analyse du sol : avis d'un technicien.$$,
$$Deux ou trois sarclages légers dans les premières semaines, puis butter légèrement au début de la floraison pour que les gynophores pénètrent le sol. Éviter de blesser les plantes en fleur.$$,
$$Principaux ennemis : cercosporiose (taches sur feuilles), rosette de l'arachide (virus), pourriture des gousses, rongeurs et oiseaux au semis, aflatoxines si les graines sont mal séchées ou stockées humides.$$,
$$Récolte quand les feuilles jaunissent et que l'intérieur des gousses est marqué ; arracher par temps sec. Sécher rapidement et complètement les gousses (au soleil, sur bâche, hors sol), trier, stocker au sec et aéré : un séchage insuffisant favorise les moisissures dangereuses.$$),

('Niébé',
$$Légumineuse très rustique (haricot-niébé), riche en protéines, consommée en grains secs et en feuilles. Tolère la chaleur et une sécheresse modérée ; améliore le sol par la fixation d'azote.$$,
$$Climat chaud ; supporte mieux la sécheresse que beaucoup de légumineuses mais n'aime pas l'excès d'eau. Sol léger à moyen, bien drainé, pH proche de la neutralité.$$,
$$Semis direct au début de la saison des pluies. Espacement indicatif : environ 50 à 75 cm entre lignes et 20 à 25 cm sur la ligne, 2 graines par poquet. En association avec le maïs ou le mil, réduire la densité. Rotation avec une céréale.$$,
$$Besoins en azote faibles (fixation). Un peu de phosphore et de matière organique favorise la floraison. Doses selon le sol : avis d'un technicien.$$,
$$Sarclage précoce (la culture est sensible à la concurrence au début), puis couverture rapide du sol. Surveiller les insectes dès la floraison.$$,
$$Principaux ennemis : pucerons, thrips et punaises des gousses à la floraison, charançon (bruches) des grains au stockage, virus de la mosaïque, striga dans certaines régions.$$,
$$Récolte échelonnée des gousses sèches ou en une fois selon la variété. Bien sécher les grains ; stocker en récipient hermétique et sec (sacs étanches, bidons remplis) pour limiter les bruches.$$),

('Igname',
$$Tubercule de première importance alimentaire et culturelle, cultivé sur buttes ou billons. Culture longue, exigeante en main-d'œuvre (tuteurage, buttage) mais bien valorisée sur les marchés.$$,
$$Climat chaud et humide, saison des pluies marquée suivie d'une saison sèche pour la maturation. Sol profond, meuble, fertile, bien drainé (les sols compactés ou engorgés déforment ou font pourrir les tubercules).$$,
$$Plantation de morceaux de tubercule ou de petits tubercules (semenceaux) sains sur buttes ou billons, au début des pluies. Espacement indicatif : environ 1 m entre plants. Tuteurer les lianes. Rotation avec des cultures non tubéreuses.$$,
$$Réagit à la matière organique (fumier, compost, jachère améliorée). Éviter l'excès d'azote qui favorise les lianes au détriment des tubercules. Doses selon le sol : avis d'un technicien.$$,
$$Paillage des buttes, désherbage régulier, tuteurage solide, arrosage ou irrigation d'appoint si pause pluviométrique longue.$$,
$$Principaux ennemis : nématodes et pourritures des tubercules, anthracnose du feuillage, virus, cochenilles et charançons au stockage.$$,
$$Récolte à la sénescence du feuillage (jaunissement et dessèchement des lianes) ; manipuler sans blesser les tubercules ; laisser cicatriser, puis stocker sur claie ou en hangar aéré et ombragé, avec tri régulier des tubercules atteints.$$),

('Patate douce',
$$Tubercule à croissance rapide, utile pour la sécurité alimentaire ; les variétés à chair orange sont riches en vitamine A. Les feuilles se consomment aussi.$$,
$$Climat chaud, pluies modérées. Sol léger, sablo-limoneux, meuble et profond, sans excès d'azote ; les sols lourds et engorgés déforment les tubercules.$$,
$$Plantation de boutures de tiges (environ 25 à 30 cm) sur buttes ou billons, au début des pluies. Espacement indicatif : 30 à 40 cm sur la ligne et environ 1 m entre lignes. Utiliser des boutures saines, issues de plants indemnes de virus et de charançons.$$,
$$Besoins modérés ; l'excès d'azote donne beaucoup de feuillage et peu de tubercules. Les apports de potasse et de matière organique favorisent le grossissement. Doses selon le sol : avis d'un technicien.$$,
$$Désherbage les premières semaines ; remonter la terre sur les buttes pour couvrir les tubercules (protège du charançon) ; soulever ou déplacer les lianes pour limiter l'enracinement aux nœuds.$$,
$$Principaux ennemis : charançon de la patate douce, virus (SPVD), pourritures des tubercules, rongeurs. Un sol non couvert favorise le charançon.$$,
$$Récolte environ 3 à 5 mois après la plantation selon la variété ; récolter sans blesser, laisser cicatriser quelques jours à l'ombre, trier ; les tubercules abîmés pourrissent vite et se vendent mal.$$),

('Banane douce',
$$Fruit de dessert très demandé, cultivé en association ou en plantation. Culture pérenne à récolte régulière une fois installée, sensible à l'eau, aux nématodes et aux maladies foliaires.$$,
$$Climat chaud et humide, pluies bien réparties (ou irrigation). Sol profond, riche en matière organique, bien drainé ; abri contre les vents forts qui couchent les bananiers.$$,
$$Plantation de rejets ou de vitroplants sains, en trous préparés avec de la matière organique. Espacement indicatif : environ 2,5 à 3 m. Garder 2 à 3 rejets par touffe (mère, fille, petite-fille) et éliminer les autres.$$,
$$Culture très exigeante en potasse et en matière organique ; paillage important. Apports fractionnés dans l'année. Doses selon le sol : avis d'un technicien.$$,
$$Paillage, désherbage, élimination des feuilles très malades, haubanage des pieds chargés, coupe du bourgeon mâle selon l'itinéraire, irrigation en saison sèche.$$,
$$Principaux ennemis : cercosporiose, charançon du bananier, nématodes, fusariose et bactérioses selon la région. Utiliser des rejets sains, parés avant plantation.$$,
$$Première récolte environ 10 à 14 mois après plantation selon variété et conditions, puis cycles suivants plus rapides. Cueillir le régime au stade de maturité adapté au transport ; le manipuler avec soin pour éviter les meurtrissures.$$),

('Ananas',
$$Fruit tropical de forte valeur, cultivé sur buttes ou à plat en lignes doubles. Cycle long (plus d'un an), peu exigeant en eau mais sensible à l'engorgement.$$,
$$Climat chaud avec pluies modérées. Sol léger, bien drainé, légèrement acide (pH environ 4,5 à 6) ; l'excès d'eau fait pourrir les racines (pourriture à Phytophthora).$$,
$$Plantation de rejets, de couronnes ou de bulbilles sains et calibrés (de taille homogène pour une récolte groupée). Densité indicative : lignes doubles avec environ 25 à 30 cm sur la ligne. Plantation sur sol préparé, sans étouffer le cœur de la plante.$$,
$$Besoins en azote et potasse apportés en plusieurs fois, souvent sous forme foliaire ou localisée à l'aisselle des feuilles. Doses et rythme selon le sol : avis d'un technicien. Respecter les calendriers recommandés.$$,
$$Désherbage soigneux (le système racinaire est superficiel), paillage possible, gestion de l'induction florale selon l'itinéraire technique si une récolte groupée est souhaitée.$$,
$$Principaux ennemis : pourriture du cœur et des racines (excès d'eau), cochenilles farineuses et le flétrissement associé, nématodes.$$,
$$Première récolte environ 15 à 20 mois après plantation selon variété et itinéraire. Cueillir à la coloration adaptée au marché et au transport ; l'ananas ne mûrit plus après la cueillette.$$),

('Papayer',
$$Fruitier à croissance rapide, productif dès la première année, à récolte continue. Les pieds sont mâles, femelles ou hermaphrodites : on garde de préférence les pieds femelles ou hermaphrodites.$$,
$$Climat chaud sans vent fort ; sensible au gel, aux excès d'eau et à l'engorgement (collet qui pourrit). Sol profond, meuble, très bien drainé, riche en matière organique.$$,
$$Semis en pépinière (sachets) puis plantation de jeunes plants vigoureux. Espacement indicatif : environ 2 à 2,5 m. Mettre 2 à 3 plants par trou puis éliminer les pieds mâles à la floraison, sauf quelques-uns selon la variété. Planter sur butte légère.$$,
$$Plante exigeante : matière organique abondante et apports minéraux fractionnés (azote, potasse, bore selon sol). Doses selon le sol : avis d'un technicien.$$,
$$Paillage, arrosage régulier sans excès, désherbage autour du pied sans blesser le tronc, tuteurage ou haubanage des pieds chargés, renouvellement de la plantation après quelques années.$$,
$$Principaux ennemis : pourriture du collet, virus (tache en anneaux, mosaïque), cochenilles, acariens, anthracnose des fruits. Retirer et éloigner les pieds virosés.$$,
$$Récolte échelonnée à partir de 8 à 12 mois environ après plantation ; cueillir quand le fruit commence à jaunir ; fruit fragile : manipuler avec soin, ne pas empiler.$$),

('Aubergine',
$$Légume-fruit de la famille des solanacées, cultivé en pépinière puis repiqué. Récolte étalée sur plusieurs semaines.$$,
$$Climat chaud et lumineux ; sensible aux excès d'eau et aux basses températures. Sol profond, bien drainé, riche en matière organique. Éviter les parcelles récemment cultivées en solanacées.$$,
$$Pépinière d'environ 4 à 6 semaines, puis repiquage. Espacement indicatif : environ 60 cm sur la ligne et 80 à 100 cm entre lignes. Rotation d'au moins 2 à 3 ans hors solanacées.$$,
$$Fumure organique de fond et apports minéraux fractionnés ; potasse à la floraison et à la fructification. Doses selon le sol : avis d'un technicien.$$,
$$Tuteurage léger, paillage, arrosage régulier au pied, désherbage, taille des rameaux trop vieux.$$,
$$Principaux ennemis : flétrissement bactérien, acariens, aleurodes (mouches blanches), foreurs du fruit, nématodes. Utiliser des plants sains et alterner les cultures.$$,
$$Première récolte environ 2,5 à 3,5 mois après le semis ; cueillir régulièrement les fruits lisses et brillants avant que la peau ne ternisse et que les graines durcissent.$$),

('Carotte',
$$Racine de climat plutôt frais ; semis direct en lignes. La qualité (forme droite, peau lisse) dépend surtout de la préparation du sol et de la régularité de l'eau.$$,
$$Préfère les températures modérées (altitude ou saison fraîche) ; en climat chaud, choisir des variétés adaptées. Sol profond, léger, sablo-limoneux, bien ameubli, sans cailloux ni mottes (sinon racines fourchues).$$,
$$Semis direct en lignes régulières sur planche fine ; éclaircir pour laisser quelques centimètres entre plants (environ 5 à 8 cm selon calibre voulu). Lignes espacées d'environ 20 à 30 cm. Ne pas semer trop profond.$$,
$$Éviter la fumure organique fraîche au moment du semis (racines fourchues) : l'apporter à la culture précédente. Potasse et phosphore utiles ; azote modéré. Doses selon le sol : avis d'un technicien.$$,
$$Arrosage régulier et léger (surtout pour la levée), désherbage précoce, éclaircissage, buttage léger des collets pour éviter le verdissement.$$,
$$Principaux ennemis : fonte des semis, alternariose et cercosporiose du feuillage, nématodes (racines déformées), mouche de la carotte.$$,
$$Récolte environ 3 à 4 mois après le semis selon variété ; arracher quand les racines ont le calibre souhaité ; laver à l'eau claire, couper les fanes, vendre ou stocker au frais.$$),

('Laitue',
$$Légume-feuille à cycle très court, cultivé en planches de pépinière puis repiqué ou semé en direct. Très sensible à la chaleur (montée en graine) et à l'eau.$$,
$$Préfère les températures fraîches ; en climat chaud, semer en saison fraîche ou choisir des variétés tolérantes. Sol riche, frais, bien drainé, léger.$$,
$$Pépinière puis repiquage environ 3 à 4 semaines après le semis. Espacement indicatif : environ 25 à 30 cm entre plants. Échelonner les semis pour avoir une récolte régulière.$$,
$$Culture à cycle court : apport de matière organique bien décomposée et fractionnement léger de l'azote. Éviter l'excès d'azote (feuilles fragiles). Doses selon le sol : avis d'un technicien.$$,
$$Arrosage fin et fréquent (le soir ou tôt), désherbage, paillage léger, ombrière si chaleur forte.$$,
$$Principaux ennemis : pourritures du collet, mildiou, pucerons, limaces. Les feuilles étant consommées crues, bien respecter les délais avant récolte de tout traitement.$$,
$$Récolte environ 5 à 8 semaines après le semis selon variété et saison, avant la montée en graine ; couper tôt le matin, garder au frais et à l'ombre, vendre vite.$$),

('Gombo',
$$Légume-fruit à croissance rapide, très consommé en sauces. Culture rustique de saison chaude, à récolte quotidienne ou tous les 2 jours une fois en production.$$,
$$Climat chaud et ensoleillé, tolère une sécheresse modérée mais produit mieux avec une humidité régulière. Sol profond, bien drainé, fertile.$$,
$$Semis direct à la saison chaude, 2 à 3 graines par poquet puis éclaircir (une graine peut être trempée une nuit pour hâter la levée). Espacement indicatif : environ 40 à 50 cm sur la ligne et 60 à 80 cm entre lignes.$$,
$$Réagit à la matière organique ; apports minéraux fractionnés avec attention à la potasse à la floraison. Doses selon le sol : avis d'un technicien.$$,
$$Désherbage précoce, paillage, arrosage régulier en saison sèche.$$,
$$Principaux ennemis : pucerons, jassides, mouches blanches (virus), punaises, nématodes, mildiou poudreux.$$,
$$Première récolte environ 2 à 2,5 mois après le semis ; cueillir les fruits jeunes (quelques jours après la floraison) avant qu'ils durcissent, à fréquence rapprochée ; vendre rapidement.$$),

('Soja',
$$Légumineuse oléagineuse et riche en protéines, utilisée en alimentation humaine et animale. Fixe l'azote de l'air (avec les bactéries adaptées) ; culture à cycle court.$$,
$$Climat chaud avec pluies régulières ; sensible à la sécheresse à la floraison et au remplissage des gousses. Sol bien drainé, meuble, pH proche de la neutralité.$$,
$$Semis direct à la saison des pluies, sur sol bien préparé. Espacement indicatif : environ 40 à 50 cm entre lignes et 5 à 10 cm sur la ligne. Semer peu profond. Utiliser des variétés adaptées à la zone ; rotation avec une céréale.$$,
$$Besoins en azote couverts par la fixation si la nodulation est bonne (inoculation possible selon conseil technique) ; apports de phosphore et de potasse selon le sol. Doses : avis d'un technicien.$$,
$$Sarclage précoce, couverture rapide du sol, surveillance des insectes à la floraison et à la formation des gousses.$$,
$$Principaux ennemis : rouille asiatique du soja, punaises, chenilles défoliatrices, pourritures des racines, éclatement des gousses si la récolte est trop tardive.$$,
$$Récolte quand les feuilles sont tombées et que les gousses sont sèches ; battre et vanner, sécher les grains à un taux d'humidité bas, stocker au sec dans un local aéré.$$)

)
insert into public.crop_sheets (crop_id, summary, climate_soil, planting, fertilization, care, pests_diseases, harvest, source, validated, ai_generated)
select c.id, s.summary, s.climate_soil, s.planting, s.fertilization, s.care, s.pests_diseases, s.harvest,
       'Synthèse Claude (déc. 2026) d''après connaissances agronomiques générales (IITA, FAO, CIRAD, fiches de vulgarisation) — NON VALIDÉE : à valider par le comité technique. Chiffres indicatifs.',
       false, false
from src s join public.crops c on c.name = s.name
on conflict (crop_id) do nothing;
