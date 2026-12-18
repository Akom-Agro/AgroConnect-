-- DulyAgrivia — fiches culture des cultures principales (lot duly-35c, 18/12/2026)
-- Additif et idempotent (on conflict do nothing : une fiche existante n'est jamais écrasée).
-- Fiches NON VALIDÉES : synthèses à valider par le comité technique. Chiffres indicatifs, à adapter à la zone et à la variété.
-- Sources de synthèse : fiches MINADER/PARPAC et IRAD (Cameroun), IITA, FAO, CIRAD. Aucun produit ni dose de produit imposé.

with src(name, summary, climate_soil, planting, fertilization, care, pests_diseases, harvest) as (values

('Tomate',
$$Légume-fruit de la famille des solanacées, très demandé sur les marchés. Culture exigeante en soins : le rendement dépend surtout de la qualité des plants, de la fertilisation, du tuteurage et de la protection contre les maladies et la mineuse.$$,
$$Climat chaud et lumineux ; les fortes pluies et l'humidité favorisent les maladies (mildiou, alternariose, flétrissement). Sol profond, meuble, bien drainé, riche en matière organique, pH environ 6 à 6,8. Éviter les parcelles où des solanacées (tomate, piment, aubergine, pomme de terre) ont été cultivées récemment.$$,
$$Semis en pépinière ; repiquage environ 3 à 4 semaines après le semis, sur sol préparé. Espacement indicatif : 50 à 60 cm sur la ligne et 80 à 100 cm entre lignes (variétés tuteurées). Rotation d'au moins 2 à 3 ans hors solanacées. Utiliser des plants sains, sous filet en pépinière.$$,
$$Fumure organique de fond (fumier ou compost bien décomposé) et fumure minérale fractionnée : fond, puis apports d'entretien, avec davantage de potasse à la floraison et à la nouaison. Les doses dépendent du sol : utilisez le calculateur « Engrais du commerce » et l'avis d'un technicien. Éviter l'excès d'azote (feuillage au détriment des fruits).$$,
$$Tuteurage, taille des gourmands, paillage, arrosage régulier au pied (éviter les à-coups qui provoquent la nécrose apicale et l'éclatement des fruits), désherbage, retrait des feuilles basses malades.$$,
$$Principaux ennemis : mildiou, alternariose, septoriose, flétrissement bactérien, mineuse Tuta absoluta, mouche blanche (virus de l'enroulement jaune). Voir « Fiches maladies ».$$,
$$Première récolte environ 2 à 3,5 mois après le semis en pépinière selon variété ; récolte étalée sur plusieurs semaines. Cueillir à la maturité adaptée au transport (début de coloration pour les marchés éloignés). Trier, ne pas empiler en hauteur, protéger du soleil. Des rendements très supérieurs à la moyenne paysanne sont obtenus en conduite intensive (essais IRAD à Foumbot).$$),

('Piment',
$$Condiment très consommé, cultivé en pépinière puis repiqué. Culture à récolte étalée sur plusieurs semaines, sensible au même complexe de maladies que les autres solanacées.$$,
$$Climat chaud ; supporte mal les excès d'eau. Sol profond, bien drainé, riche en matière organique. Éviter les parcelles récemment cultivées en solanacées.$$,
$$Pépinière d'environ 40 à 45 jours à l'ombre légère, puis repiquage ; la récolte commence environ 3,5 à 4,5 mois après le repiquage selon variété. Espacement indicatif : 50 à 60 cm entre plants et 70 à 80 cm entre lignes.$$,
$$Fumure organique de fond ; apports minéraux fractionnés, avec de la potasse à la floraison et à la fructification. Doses selon le sol et la variété : avis d'un technicien.$$,
$$Désherbage, paillage, arrosage régulier sans excès, buttage léger, retrait des plants atteints de maladie, récoltes fréquentes pour entretenir la production.$$,
$$Principaux ennemis : flétrissement bactérien, anthracnose des fruits, pucerons et mouches blanches (virus), acariens, nématodes. Rotation et plants sains sont essentiels.$$,
$$Récolte à la couleur voulue (vert ou rouge selon la demande), tous les 5 à 10 jours pendant plusieurs semaines. Séchage possible au soleil sur claie propre.$$),

('Poivron',
$$Solanacée à gros fruits, plus exigeante que le piment : sensible à l'eau, au vent et aux maladies. Intéressante près des centres urbains et des hôtels.$$,
$$Climat doux à chaud ; éviter les pluies violentes et les températures extrêmes à la floraison. Sol profond, meuble, bien drainé, riche en matière organique.$$,
$$Pépinière de 5 à 6 semaines, puis repiquage ; première récolte environ 2 à 2,5 mois après le repiquage. Espacement indicatif : 40 à 50 cm sur la ligne, 60 à 80 cm entre lignes. Tuteurage conseillé pour limiter la casse des branches.$$,
$$Fumure organique de fond et apports minéraux fractionnés ; calcium et arrosage régulier pour limiter la nécrose apicale. Doses selon le sol : avis d'un technicien.$$,
$$Arrosage régulier au pied, paillage, désherbage, tuteurage, protection du vent.$$,
$$Principaux ennemis : flétrissement bactérien, pourriture des fruits, mouches blanches, acariens, thrips, nématodes.$$,
$$Récolte échelonnée sur environ 2 mois ; cueillir avec un petit bout de pédoncule, éviter les chocs. Vente rapide (se conserve mal en chaleur).$$),

('Pastèque',
$$Cucurbitacée rampante à cycle court, demandée en saison chaude. Culture exigeante en espace et en eau pendant le remplissage des fruits.$$,
$$Climat chaud et ensoleillé ; sol léger, sablo-limoneux, bien drainé ; pH environ 6 à 7. Sensible à l'excès d'humidité (maladies du feuillage et pourriture des fruits).$$,
$$Semis direct en poquets (2 à 3 graines, démarier à 1 ou 2 plants). Espacement indicatif : 1 à 1,5 m sur la ligne et 2 à 2,5 m entre lignes. Rotation hors cucurbitacées (3 ans).$$,
$$Fumure organique de fond ; apports minéraux fractionnés : azote au départ, puis potasse au grossissement des fruits. Doses selon le sol : avis d'un technicien.$$,
$$Désherbage tôt, paillage sous les fruits, arrosage régulier jusqu'à la maturité (réduire en fin de cycle pour la teneur en sucre), ne garder que quelques fruits par plant.$$,
$$Principaux ennemis : mildiou et oïdium, anthracnose, flétrissement fusarien, pucerons, mouches des fruits, acariens.$$,
$$Récolte environ 80 à 100 jours après le semis ; indices de maturité : vrille proche du fruit desséchée, tache de contact jaunâtre, son sourd. Manipuler sans chocs.$$),

('Oignon',
$$Légume-bulbe de saison sèche, cultivé en pépinière puis repiqué. Culture à forte demande et possibilités de stockage.$$,
$$Climat frais à tempéré pendant la croissance et sec à la maturité ; sol léger, bien drainé, pas trop acide. Craint l'excès d'eau et la forte humidité en fin de cycle.$$,
$$Pépinière de 5 à 7 semaines, puis repiquage. Espacement indicatif : 10 cm sur la ligne et 20 à 25 cm entre lignes. Rotation de 3 ans hors alliacées (oignon, ail, poireau, échalote).$$,
$$Fumure organique de fond ; azote fractionné au début de la croissance, puis réduit et arrêt de l'azote avant la formation des bulbes. Doses selon le sol : avis d'un technicien.$$,
$$Désherbage très soigné (l'oignon concurrence mal), irrigation régulière, arrêt de l'eau à l'approche de la maturité.$$,
$$Principaux ennemis : mildiou, pourriture blanche et pourriture du collet, thrips, mouche de l'oignon.$$,
$$Récolte quand environ la moitié à deux tiers des fanes sont couchées. Sécher les bulbes à l'ombre aérée quelques jours avant stockage ; stockage aéré, à l'abri de l'humidité.$$),

('Chou',
$$Légume-feuille de climat frais à tempéré, bien adapté aux hautes terres de l'Ouest. Culture sensible aux chenilles et aux maladies bactériennes en saison humide.$$,
$$Climat frais ; sol riche, profond, frais mais drainé ; pH environ 6 à 7. Éviter les parcelles récemment en crucifères (chou, navet, radis, moutarde).$$,
$$Pépinière de 4 à 5 semaines, puis repiquage. Espacement indicatif : 40 à 50 cm sur la ligne et 60 à 70 cm entre lignes. Rotation de 3 ans hors crucifères.$$,
$$Fumure organique abondante ; azote fractionné pour la formation de la pomme ; bore si carence (cœur creux). Doses selon le sol : avis d'un technicien.$$,
$$Arrosage régulier, buttage léger, désherbage, paillage, retrait des feuilles atteintes.$$,
$$Principaux ennemis : teigne des crucifères, chenilles défoliatrices, pucerons, pourriture noire (bactérie), hernie des crucifères. Les crucifères sauvages entretiennent la maladie.$$,
$$Récolte environ 2,5 à 3,5 mois après le semis, quand la pomme est ferme. Couper avec quelques feuilles d'enveloppe ; frais et à l'ombre.$$),

('Concombre',
$$Cucurbitacée à cycle très court, à récolte rapide et étalée. Bonne culture de trésorerie, sensible aux maladies du feuillage.$$,
$$Climat chaud et humide mais aéré ; sol meuble, riche en matière organique, bien drainé. Rotation hors cucurbitacées.$$,
$$Semis direct en poquets ou en godets. Espacement indicatif : 40 à 50 cm sur la ligne et 100 à 120 cm entre lignes (palissage sur treillis recommandé).$$,
$$Fumure organique de fond ; apports minéraux fractionnés tout au long de la production. Doses selon le sol : avis d'un technicien.$$,
$$Palissage, arrosage régulier (à-coups = fruits amers), paillage, désherbage, récolte fréquente.$$,
$$Principaux ennemis : mildiou et oïdium, virus de la mosaïque, pucerons, mouches blanches, acariens, mouches des fruits.$$,
$$Première récolte environ 45 à 60 jours après le semis ; cueillir tous les 2 à 3 jours, fruits encore fermes et de calibre régulier.$$),

('Haricot vert',
$$Légumineuse à gousses tendres, à cycle court, peu exigeante en azote. Culture très sensible à l'humidité excessive et aux maladies de la gousse.$$,
$$Climat doux ; sol léger, bien drainé, pH environ 6 à 7 ; craint l'engorgement. Éviter les semis en pleine saison des pluies forte.$$,
$$Semis direct en lignes ou poquets, 2 à 3 cm de profondeur. Espacement indicatif : 40 à 50 cm entre lignes et 5 à 10 cm sur la ligne (type nain), davantage pour les variétés à rames. Rotation hors légumineuses.$$,
$$Besoin limité en azote (la légumineuse fixe l'azote) ; phosphore et potasse selon le sol ; fumure organique de fond. Avis d'un technicien.$$,
$$Désherbage précoce, buttage léger, arrosage régulier sans excès, éviter de travailler la parcelle quand le feuillage est mouillé.$$,
$$Principaux ennemis : anthracnose, rouille, bactérioses, mosaïque, pucerons, mouches des semis, thrips.$$,
$$Première récolte environ 55 à 65 jours après le semis ; cueillir tous les 2 à 3 jours, gousses tendres et sans fibres. Vente rapide.$$),

('Maïs',
$$Céréale de base, cultivée de la savane à la forêt. Rendement sensible à la date de semis, à la densité, à la fertilisation et à la chenille légionnaire d'automne.$$,
$$Besoin d'eau régulier surtout de la floraison au remplissage des grains ; sol profond, bien drainé, pH 5,5 à 7. Éviter les parcelles inondables.$$,
$$Semer après une bonne pluie installée, 2 à 3 graines par poquet, puis démarier à 1 ou 2 plants. Fiche IRAD : écartement indicatif de 80 cm × 25 cm ; quantité de semences d'environ 20 à 25 kg/ha. Rotation avec une légumineuse (niébé, soja, arachide).$$,
$$Repère IRAD pour la multiplication de semences : fumure de fond d'environ 100 kg/ha de NPK (14-24-14) avec 50 kg/ha d'urée une semaine à 10 jours après la levée ; fumure de couverture d'environ 100 kg/ha d'urée avec 50 kg/ha de NPK. À adapter au sol et à la variété (avis d'un technicien).$$,
$$Désherbage et buttage précoces (premières semaines), ressemis des manquants dans les 4 jours après la levée, surveillance hebdomadaire des chenilles dans le cornet.$$,
$$Principaux ennemis : chenille légionnaire d'automne, foreurs de tiges, striure, helminthosporiose, charbon, striga dans certaines zones. Voir « Fiches maladies ».$$,
$$Récolte quand les spathes sont sèches et les grains durs (environ 3 à 4 mois selon variété). Sécher les épis ou les grains jusqu'à environ 13 % d'humidité avant stockage ; stocker au sec, à l'abri des charançons.$$),

('Manioc',
$$Culture vivrière à racines tubéreuses, très résistante à la sécheresse, récoltable à la demande. Rendement fortement lié à la qualité des boutures et à la maîtrise de la mosaïque et de la bactériose.$$,
$$Climat chaud ; accepte les sols pauvres mais préfère des sols légers, profonds et bien drainés. Craint l'engorgement. Éviter de planter en plein dessèchement : attendre que les pluies soient fiables.$$,
$$Boutures de tiges saines prélevées sur des plants âgés d'au moins 10 mois et sans symptômes ; longueur d'environ 20 à 25 cm avec plusieurs nœuds. Écartement indicatif d'environ 1 m × 1 m (essais de recherche), plantation inclinée ou à plat sur butte. Rotation et jachère.$$,
$$Répond bien à la fumure organique et à la potasse ; sur sols pauvres, apports minéraux fractionnés. Doses selon le sol : avis d'un technicien.$$,
$$Désherbage les 3 à 4 premiers mois, arrachage des plants mosaïqués dès les premiers signes, nettoyage des outils entre parcelles malades.$$,
$$Principaux ennemis : mosaïque africaine, bactériose vasculaire, cochenille farineuse, acariens verts, pourriture des racines. Voir « Fiches maladies ».$$,
$$Récolte à partir de 8 à 10 mois pour les variétés douces et à partir de 12 mois pour les variétés amères ; les racines peuvent rester en terre mais se fibrent avec le temps. Transformer ou vendre rapidement après arrachage (les racines se détériorent en quelques jours).$$),

('Plantain',
$$Culture vivrière et de rente d'Afrique centrale, pérenne par renouvellement des rejets. Rendement lié à la densité, à l'œilletonnage et à la maîtrise de la cercosporiose noire et du charançon.$$,
$$Climat chaud et humide, pluviométrie bien répartie ; sol profond, riche en matière organique, bien drainé. Craint le vent fort et l'engorgement.$$,
$$Rejets sains et parés, plantés en début ou en cours de saison des pluies. Densités testées en recherche : de 1667 à 2500 plants/ha selon variété et système. Œilletonnage précoce (garder un seul rejet successeur) pour des régimes plus gros et un retour de cycle plus rapide.$$,
$$Répond bien au paillage, au compost et à la potasse ; apports fractionnés sur plusieurs mois. Doses selon le sol : avis d'un technicien.$$,
$$Paillage, désherbage, œilletonnage, suppression des feuilles très malades, haubanage ou tuteurage des pieds chargés, protection des régimes.$$,
$$Principaux ennemis : cercosporiose noire, charançon noir du bananier, nématodes, maladie de Panama (Fusarium), flétrissement bactérien. Voir « Fiches maladies ».$$,
$$Cycle plantation–récolte d'environ 10 à 14 mois selon les conditions ; cueillir quand les doigts sont bien remplis. Retour de cycle plus court avec un bon œilletonnage.$$),

('Pomme de terre',
$$Culture des hauts plateaux frais de l'Ouest et de l'Adamaoua, très rentable mais très sensible au mildiou. Deux campagnes annuelles possibles selon la zone.$$,
$$Climat frais d'altitude ; sol volcanique meuble, riche en humus, bien drainé, pente légère. Éviter les sols lourds et inondables. Rotation sur au moins 3 à 4 ans.$$,
$$Plants de qualité (semences saines ou certifiées). Fiche MINADER : lignes écartées d'environ 75 à 80 cm, tubercules posés tous les 30 à 40 cm. Cycle d'environ 2,5 à 3,5 mois selon variété (variétés IRAD tolérantes au mildiou disponibles).$$,
$$Fumure organique de fond ; fumure minérale en deux apports : au semis, puis environ 2 à 3 semaines après la levée avec le premier buttage. Doses selon le sol : avis d'un technicien.$$,
$$Premier buttage environ 2 à 3 semaines après la levée, second buttage environ 2 semaines plus tard ; désherbage ; arrosage régulier sans excès.$$,
$$Ennemi principal : mildiou (feuilles et tubercules) ; aussi flétrissement bactérien, teigne des tubercules, virus. Variétés tolérantes et plants sains.$$,
$$Récolte après dessèchement naturel des fanes ; laisser sécher la peau quelques jours à l'ombre, trier, stocker aéré et à l'obscurité. Éviter de récolter juste après une forte pluie (risque de pourriture).$$)

)
insert into public.crop_sheets (crop_id, summary, climate_soil, planting, fertilization, care, pests_diseases, harvest, source, validated, ai_generated)
select c.id, s.summary, s.climate_soil, s.planting, s.fertilization, s.care, s.pests_diseases, s.harvest,
       'Synthèse Claude (déc. 2026) d''après fiches MINADER/PARPAC, IRAD, IITA, FAO et CIRAD — NON VALIDÉE : à valider par le comité technique. Chiffres indicatifs.',
       false, false
from src s join public.crops c on c.name = s.name
on conflict (crop_id) do nothing;
