-- Lot 86 / V4-25 : assistant d'aide automatique (base de réponses modifiable + questions sans réponse) et contacts des fournisseurs (inscrits seulement).
-- Idempotent. Aucune suppression de donnée.

create table if not exists public.help_entries (
  id uuid primary key default gen_random_uuid(),
  category text not null default 'general',
  question text not null check (char_length(question) between 5 and 200),
  answer text not null check (char_length(answer) between 10 and 2000),
  keywords text not null default '' check (char_length(keywords) <= 600),
  audience text[] null,            -- null = tous ; sinon liste parmi visiteur, producteur, acheteur, ouvrier, admin
  active boolean not null default true,
  sort_order int not null default 100,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.help_entries enable row level security;

create table if not exists public.help_questions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid null references auth.users(id) on delete set null,
  role text null,
  question text not null check (char_length(question) between 3 and 500),
  status text not null default 'nouvelle' check (status in ('nouvelle','traitee')),
  created_at timestamptz not null default now()
);
alter table public.help_questions enable row level security;

create table if not exists public.input_product_contacts (
  product_id uuid primary key references public.input_products(id) on delete cascade,
  phone text not null check (char_length(phone) between 6 and 30),
  updated_at timestamptz not null default now()
);
alter table public.input_product_contacts enable row level security;

do $$ begin
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='help_entries' and policyname='help_entries_read') then
    create policy help_entries_read on public.help_entries for select to anon, authenticated using (active or public.is_admin());
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='help_entries' and policyname='help_entries_admin_write') then
    create policy help_entries_admin_write on public.help_entries for all to authenticated using (public.is_admin()) with check (public.is_admin());
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='help_questions' and policyname='help_questions_admin') then
    create policy help_questions_admin on public.help_questions for all to authenticated using (public.is_admin()) with check (public.is_admin());
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='input_product_contacts' and policyname='ipc_read_members') then
    create policy ipc_read_members on public.input_product_contacts for select to authenticated using (true);
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='input_product_contacts' and policyname='ipc_admin_write') then
    create policy ipc_admin_write on public.input_product_contacts for all to authenticated using (public.is_admin()) with check (public.is_admin());
  end if;
end $$;

-- Enregistrement d'une question restée sans réponse (anonyme ou connecté), avec limite d'abus.
create or replace function public.help_log_question(p_question text, p_role text default null)
returns void language plpgsql security definer set search_path = public as $$
declare q text := btrim(coalesce(p_question,'')); n int;
begin
  if char_length(q) < 3 or char_length(q) > 500 then raise exception 'Question trop courte ou trop longue'; end if;
  if auth.uid() is not null then
    select count(*) into n from help_questions where user_id = auth.uid() and created_at > now() - interval '1 hour';
    if n >= 15 then raise exception 'Trop de questions, réessayez plus tard'; end if;
  else
    select count(*) into n from help_questions where user_id is null and created_at > now() - interval '1 hour';
    if n >= 60 then raise exception 'Service occupé, réessayez plus tard'; end if;
  end if;
  insert into help_questions(user_id, role, question) values (auth.uid(), left(p_role, 20), q);
end $$;
revoke all on function public.help_log_question(text, text) from public;
grant execute on function public.help_log_question(text, text) to anon, authenticated;

grant select on public.help_entries to anon, authenticated;
grant select on public.input_product_contacts to authenticated;

-- Réponses de départ (n'écrase rien : insérées seulement si la table est vide)
insert into public.help_entries(category, question, answer, keywords, audience, sort_order)
select * from (values
('plateforme','À quoi sert DulyAgrivia ?','DulyAgrivia est une plateforme agricole et d''élevage. Le producteur gère sa ferme, ses champs et son équipe, suit ses cultures et ses récoltes, consulte des fiches techniques et des fiches maladies, et vend ses produits. L''acheteur trouve des produits, répond ou lance des appels d''offres. Tous peuvent échanger dans la Communauté et acheter des intrants et du matériel dans la Boutique.','utile plateforme application site but objectif presentation quoi sert fonctionne',null::text[],1),
('plateforme','Est-ce gratuit ?','Créer un compte et utiliser la gestion de ferme est gratuit. Pour vendre sur le Marché, il faut l''abonnement PRO : les tarifs de votre zone sont affichés dans le menu PRO. Une commission peut s''appliquer sur certaines ventes ; elle est annoncée avant la validation.','gratuit prix tarif cout payant abonnement pro commission combien',null,2),
('securite','La plateforme est-elle sécurisée ?','Oui, voici ce qui est en place : connexion en HTTPS ; mots de passe stockés de façon chiffrée par le service d''authentification (nous ne les voyons jamais) ; chacun ne voit que ses propres données, selon son rôle (producteur, acheteur, ouvrier) ; un journal d''audit garde la trace des actions sensibles ; les paiements passent par le prestataire Notch Pay et DulyAgrivia ne stocke aucun numéro de carte ni code secret. Vous pouvez demander l''export ou la suppression de vos données dans Profil > Mes données personnelles. Aucune plateforme n''est sûre à 100 % : choisissez un mot de passe unique et ne le partagez jamais.','securite securise sur fiable confiance donnees protection arnaque piratage mot passe confidentiel',null,3),
('compte','Comment créer un compte ?','Sur l''écran de connexion, touchez « Créer un compte », choisissez votre profil (producteur ou acheteur), puis saisissez votre nom, votre e-mail et un mot de passe d''au moins 8 caractères avec majuscule, minuscule, chiffre et symbole.','creer compte inscription inscrire enregistrer nouveau s inscrire',null,10),
('compte','J''ai oublié mon mot de passe','Sur l''écran de connexion, touchez « Mot de passe oublié », saisissez votre e-mail : vous recevez un lien pour choisir un nouveau mot de passe. Pensez à vérifier les courriers indésirables. Si votre compte a été créé avec un numéro de téléphone (ouvrier), demandez à votre employeur de générer un nouveau mot de passe dans Champ > Équipe.','oublie mot passe perdu reinitialiser nouveau mdp connexion impossible',null,11),
('compte','Je n''arrive pas à me connecter','Vérifiez l''e-mail ou le numéro saisi et le mot de passe (touchez l''œil pour l''afficher). Ouvrier ou employé : utilisez l''onglet « Ouvrier / employé ». Si le problème continue, utilisez « Mot de passe oublié » ou écrivez-nous dans le menu « Votre avis ».','connecter connexion login erreur impossible bloque identifiant',null,12),
('compte','Comment changer mon mot de passe ?','Allez dans Profil et utilisez la zone de changement de mot de passe. À la première connexion avec un mot de passe provisoire, le changement est demandé automatiquement.','changer modifier mot passe profil provisoire',null,13),
('compte','Comment supprimer mon compte ou récupérer mes données ?','Dans Profil > « Mes données personnelles », vous pouvez exporter vos données ou envoyer une demande de suppression. L''administration la traite ; certaines informations financières (paiements, ventes) peuvent être conservées pour des raisons légales.','supprimer compte donnees personnelles export rgpd effacer',null,14),
('ferme','Comment créer ma ferme et mes champs ?','Menu « Ma ferme » : créez d''abord une exploitation (l''entreprise ou le site), puis ajoutez des champs (les parcelles). Vous pouvez tracer le champ sur la carte pour obtenir la surface. Chaque champ a sa page : culture, cycle, travaux, équipe, coûts.','ferme champ parcelle exploitation creer ajouter cultiver tracer carte',array['producteur','admin'],20),
('ferme','Comment ajouter un ouvrier ?','Dans la page d''un champ, onglet « Équipe » : créez le compte de l''ouvrier avec son téléphone. Vous recevez un message prêt à envoyer par WhatsApp ou SMS avec ses identifiants. Cochez ensuite les champs auxquels il a accès : il ne voit que ceux-là. À sa première connexion il doit changer son mot de passe.','ouvrier employe equipe ajouter inviter travailleur compte tache assigner',array['producteur','admin'],21),
('ferme','Comment suivre une récolte et mes coûts ?','Dans la page du champ, onglet « Cycle et récoltes » : démarrez un cycle, enregistrez les récoltes (avec les pertes) et les observations. L''onglet « Coûts et stock » est réservé au propriétaire : il calcule le coût par kilo récolté.','recolte cout stock cycle perte rendement suivi',array['producteur','admin'],22),
('ferme','À quoi servent les fiches culture et les fiches maladies ?','Ce sont des repères techniques pour chaque culture et chaque maladie. Elles sont indicatives : tant qu''une fiche affiche « Non validée », le comité technique ne l''a pas encore examinée. Elles ne remplacent pas l''avis d''un technicien. Elles ne donnent aucune dose de produit : suivez toujours l''étiquette du produit homologué.','fiche culture maladie validee comite technique conseil traitement dose fiabilite',null,23),
('ferme','Comment fonctionne le diagnostic par photo ?','Dans « Diagnostic IA », choisissez le champ, prenez ou choisissez une photo de la feuille ou du fruit atteint, puis lancez l''analyse. Le résultat est une aide, pas un diagnostic certain : confirmez avec un technicien. Si l''analyse automatique est momentanément indisponible, votre photo est quand même enregistrée dans l''historique.','diagnostic ia photo analyse maladie feuille plante intelligence artificielle',null,24),
('marche','Comment vendre mes produits ?','Il faut un compte producteur avec l''abonnement PRO. Allez dans Place de marché > Marché des producteurs et publiez une offre avec au moins 3 photos (6 au maximum), la quantité, l''unité et le prix. L''offre est examinée avant d''être visible.','vendre vente publier offre marche produit photos pro vendeur',array['producteur','admin','visiteur'],30),
('marche','Comment acheter ?','Parcourez la Place de marché : le Marché des producteurs (accord direct avec le vendeur), la Boutique (achat en ligne chez les partenaires), les Appels d''offres et les Ventes groupées. Il faut un compte pour commander.','acheter achat commander commande panier produit marche boutique',null,31),
('marche','Comment fonctionne un appel d''offres ?','L''acheteur décrit ce qu''il cherche (produit, quantité, conditionnement, date). Les producteurs envoient leurs propositions avec leurs champs ; l''acheteur compare et choisit. Le producteur suit l''état de ses propositions dans « Mes propositions envoyées ».','appel offre tender proposition acheteur comparer repondre',null,32),
('marche','Qu''est-ce qu''une vente groupée ?','Plusieurs producteurs s''engagent ensemble sur une grosse commande pour la satisfaire ensemble. Elle est visible dans Place de marché > Ventes groupées : on s''engage sur une quantité et on suit la progression jusqu''à la validation.','vente groupee cooperative grouper ensemble engagement quantite',array['producteur','admin','visiteur'],33),
('paiement','Comment payer en ligne ?','Pour la Boutique : ajoutez au panier, validez la commande, puis dans « Mes commandes » touchez « Payer en ligne ». Le paiement se fait par Mobile Money (Orange, MTN) ou carte via Notch Pay. Le partenaire expédie, puis vous confirmez la réception. Le paiement en ligne est en cours d''ouverture : s''il n''est pas encore disponible pour votre compte, il le sera au lancement officiel.','payer paiement mobile money orange mtn carte notch pay en ligne reglement',null,40),
('paiement','Mon paiement n''apparaît pas','Après le paiement, revenez sur le site et touchez « Vérifier mon paiement » dans Mes commandes (ou dans PRO). La confirmation peut prendre quelques minutes. Gardez la référence du paiement et écrivez-nous via « Votre avis » si le problème persiste.','paiement pas confirme apparait verifier reference debite echoue erreur',null,41),
('paiement','Comment obtenir un remboursement ?','Si une commande n''est pas livrée ou n''est pas conforme, signalez un litige dans Mes commandes avant de confirmer la réception : le paiement est alors retenu le temps de l''examen par l''administration.','rembourser remboursement litige probleme commande non livree retour',null,42),
('boutique','Je n''arrive pas à commander un produit de l''annuaire','Les fiches « annuaire » sont des fournisseurs locaux avec un prix indicatif : on ne les achète pas en ligne, on les contacte directement (bouton Contacter). Seuls les produits « Achat en ligne » peuvent être mis au panier.','annuaire fournisseur commander impossible bouton fongicide cuivre contacter',null,43),
('boutique','Comment devenir partenaire vendeur ?','Dans Boutique > Espace partenaire, déposez votre candidature (entreprise, références, compte de reversement) et acceptez les conditions. L''administration valide votre dossier, puis chaque produit est examiné avant publication. Les produits phytosanitaires et vétérinaires exigent un numéro d''homologation ou d''AMM.','partenaire vendeur fournisseur devenir boutique vendre candidature homologation',null,44),
('ouvrier','Je suis ouvrier : que puis-je faire ?','Vous voyez vos tâches (Mes tâches), vous les commencez puis vous les terminez avec une remarque, et vous faites des diagnostics par photo sur vos champs. Vous pouvez dicter vos remarques avec le bouton micro. Votre employeur valide votre travail.','ouvrier employe taches travail remarque terminer champ droits',array['ouvrier','visiteur'],50),
('outils','Comment faire lire l''écran à voix haute ?','Touchez le bouton rond vert « Écouter » en bas à droite : la page est lue à voix haute (en français). Touchez de nouveau pour arrêter. Pour dicter une remarque, utilisez le bouton « Dicter » sous le champ de texte.','ecouter voix lire audio dicter micro parler vocal analphabete',null,60),
('outils','Le site s''affiche mal sur mon téléphone','Dans Chrome, ouvrez le menu (trois points) et décochez « Site pour ordinateur ». Fermez puis rouvrez l''onglet pour vider l''ancienne version.','affichage mal telephone coupe decale ordinateur mobile zoom',null,61),
('communaute','Où poser une question à d''autres agriculteurs ?','Dans « Communauté » : posez une question, partagez un problème ou un conseil. Les autres producteurs répondent. Les messages ne sont pas modérés à l''avance : signalez avec 🚩 tout contenu inapproprié et ne partagez jamais de mot de passe.','communaute question forum echanger conseil agriculteurs discuter signaler',null,70),
('communaute','Comment rejoindre le comité technique ?','Les producteurs peuvent déposer une candidature dans Profil > carte « Comité technique », en décrivant leur domaine de compétence. Les membres du comité votent ; la décision vous est notifiée.','comite technique candidature rejoindre membre voter expert',array['producteur','admin'],71),
('financement','Où trouver un financement ?','Le menu « Financements » liste les organismes et programmes. Les contacts sont réservés aux inscrits : créez un compte pour les consulter.','financement credit pret subvention banque aide argent',null,80),
('contact','Comment contacter l''équipe ?','Utilisez « Votre avis » dans le menu pour nous écrire : votre message est lu par l''administration. Si votre question n''a pas de réponse ici, elle est aussi transmise à l''équipe.','contact equipe support aide ecrire joindre telephone probleme avis',null,90)
) as v(category, question, answer, keywords, audience, sort_order)
where not exists (select 1 from public.help_entries);
