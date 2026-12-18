-- DulyAgrivia — catalogue de cultures étendu + fiches culture + demandes pour cultures personnalisées (lot duly-36, 18/12/2026)
-- Additif et idempotent.
-- cycle_days = jours entre la plantation/le semis et la PREMIÈRE récolte (annuelles) ou la première production (pérennes).
-- Toutes les valeurs sont INDICATIVES : cycle_verified reste false (le comité technique confirme).

-- 1) Catégorie « céréales » pour les céréales déjà présentes
update public.crops set category = 'cereale' where name in ('Maïs','Mil','Riz','Sorgho') and category <> 'cereale';

-- 2) Nouvelles cultures
with src(name, icon, category, cycle_days) as (values
 -- Céréales
 ('Blé','🌾','cereale',120),('Orge','🌾','cereale',100),('Fonio','🌾','cereale',90),('Maïs doux','🌽','cereale',80),
 -- Légumineuses, tubercules et autres vivriers
 ('Petit pois','🫛','vivrier',75),('Pois mangetout','🫛','vivrier',70),('Pois d''angole','🫘','vivrier',180),
 ('Haricot kilomètre','🫛','vivrier',70),('Dolique (lablab)','🫘','vivrier',120),('Haricot de Lima','🫘','vivrier',120),
 ('Haricot ailé','🫘','vivrier',120),('Souchet (pois sucré)','🌱','vivrier',120),
 -- Maraîchage
 ('Chou-fleur','🥦','maraicher',100),('Brocoli','🥦','maraicher',90),('Chou de Chine (pé-tsaï)','🥬','maraicher',55),
 ('Chou frisé (kale)','🥬','maraicher',70),('Melon','🍈','maraicher',85),('Échalote','🧅','maraicher',90),
 ('Oignon vert (ciboule)','🧅','maraicher',60),('Fenouil','🌱','maraicher',100),('Épinard','🥬','maraicher',45),
 ('Blette (bette)','🥬','maraicher',60),('Chicorée / endive','🥬','maraicher',80),('Roquette','🥬','maraicher',40),
 ('Aubergine africaine (djakatou)','🍆','maraicher',100),('Corète potagère (folon)','🌱','maraicher',45),
 ('Baselle (épinard de Malabar)','🌱','maraicher',70),('Célosie (épinard de Lagos)','🌱','maraicher',45),
 ('Chayotte','🌱','maraicher',150),('Margose (concombre amer)','🥒','maraicher',70),('Luffa (éponge végétale)','🥒','maraicher',90),
 ('Calebasse (gourde)','🎃','maraicher',100),('Courge musquée','🎃','maraicher',110),('Oseille de Guinée (bissap)','🌺','maraicher',130),
 ('Tomate cerise','🍅','maraicher',80),
 -- Aromates, épices et plantes utiles
 ('Basilic','🌿','epice',60),('Menthe','🌿','epice',60),('Coriandre','🌿','epice',45),('Thym','🌿','epice',90),
 ('Ciboulette','🌿','epice',80),('Aneth','🌿','epice',55),('Romarin','🌿','epice',150),('Citronnelle','🌿','epice',120),
 ('Aloe vera','🌿','epice',540),('Artemisia annua','🌿','epice',150),('Neem','🌳','epice',1095),
 ('Muscadier','🌰','epice',2555),('Giroflier','🌰','epice',2555),('Cannelier','🌿','epice',1095),
 -- Arbres fruitiers
 ('Pommier','🍎','fruitier',1460),('Pêcher','🍑','fruitier',1095),('Prunier','🌳','fruitier',1095),('Fraisier','🍓','fruitier',100),
 ('Framboisier','🌱','fruitier',365),('Vigne','🍇','fruitier',730),('Grenadier','🌳','fruitier',1095),('Tamarinier','🌳','fruitier',2190),
 ('Limettier (citron vert)','🍋','fruitier',1095),('Jacquier','🌳','fruitier',1460),('Arbre à pain','🌳','fruitier',1460),
 ('Pomme cannelle (annone)','🌳','fruitier',1095),('Mangoustan','🌳','fruitier',2555),('Ramboutan','🌳','fruitier',1825),
 ('Carambolier','🌳','fruitier',1095),('Figuier','🌳','fruitier',730),('Physalis','🌱','fruitier',150),
 ('Tamarillo (tomate en arbre)','🌳','fruitier',365),('Macadamia','🌰','fruitier',2555),('Dattier','🌴','fruitier',2555),
 -- Cultures de rente et industrielles
 ('Tournesol','🌻','rente',110),('Colza','🌱','rente',120),('Ricin','🌱','rente',150),('Bambou','🎋','rente',1095),('Raphia','🌴','rente',2555),
 -- Autres (arbres utiles, produits forestiers non ligneux)
 ('Eucalyptus','🌳','autre',1825),('Andok (mangue sauvage)','🌳','autre',2555),('Pébé (muscadier d''Afrique)','🌰','autre',2555),
 ('Aiélé (Canarium)','🌳','autre',2555),
 -- Fourrages
 ('Brachiaria','🌾','fourrage',90),('Herbe à éléphant (Pennisetum)','🌾','fourrage',90),('Panicum maximum','🌾','fourrage',90),
 ('Mucuna','🌱','fourrage',120),('Leucaena','🌳','fourrage',365)
)
insert into public.crops (name, icon, category, cycle_days, active, is_custom, cycle_verified)
select s.name, s.icon, s.category, s.cycle_days, true, false, false from src s
on conflict (name) do nothing;

-- 3) Durées de cycle indicatives pour les cultures existantes restées à la valeur par défaut (90 jours, non vérifiée)
with fix(name, cycle_days) as (values
 ('Ail',120),('Amarante',35),('Aubergine',100),('Betterave',70),('Céleri',120),('Citrouille / Courge',100),('Concombre',55),
 ('Courgette',50),('Épinard africain',40),('Gingembre',240),('Gombo',60),('Haricot vert',60),('Laitue',50),('Morelle noire (Songa)',50),
 ('Navet',55),('Oignon',120),('Persil',75),('Piment',110),('Poireau',120),('Poivron',100),('Radis',30),
 ('Ananas',540),('Citronnier',1095),('Cocotier',2190),('Corossol',1095),('Fruit de la passion',240),('Goyavier',730),('Letchi',1825),
 ('Mandarinier',1095),('Manguier',1460),('Oranger',1095),('Pamplemoussier',1460),('Papayer',270),('Safoutier',1095),
 ('Bitter kola',2555),('Ndolé',365),('Njansang',2555),('Okok / Eru (Gnetum)',365),
 ('Anacardier (noix de cajou)',1095),('Canne à sucre',365),('Coton',160),('Curcuma',270),('Hévéa',2190),('Karité',5475),('Kola',2555),
 ('Moringa',180),('Palmier à huile',1095),('Poivre',1095),('Sésame',100),('Tabac',100),('Thé',1095),('Vanille',1095),
 ('Arachide',105),('Banane douce',365),('Égousi (pistache)',120),('Haricot sec',80),('Igname',270),('Macabo',270),('Manioc',365),
 ('Mil',100),('Niébé',75),('Patate douce',120),('Pomme de terre',100),('Riz',130),('Soja',110),('Sorgho',120),('Taro',240),
 ('Voandzou (pois de terre)',120)
)
update public.crops c set cycle_days = f.cycle_days
from fix f
where c.name = f.name and c.cycle_verified = false and c.cycle_days = 90 and f.cycle_days <> 90;

-- 4) Fiches culture (informations agronomiques par culture)
create table if not exists public.crop_sheets (
  crop_id uuid primary key references public.crops(id) on delete cascade,
  summary text,
  climate_soil text,
  planting text,
  fertilization text,
  care text,
  pests_diseases text,
  harvest text,
  source text,
  validated boolean not null default false,
  ai_generated boolean not null default false,
  updated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now()
);
alter table public.crop_sheets enable row level security;
drop policy if exists crop_sheets_read on public.crop_sheets;
create policy crop_sheets_read on public.crop_sheets for select to authenticated using (true);
drop policy if exists crop_sheets_admin_write on public.crop_sheets;
create policy crop_sheets_admin_write on public.crop_sheets for all to authenticated using (public.is_admin()) with check (public.is_admin());

create or replace function public.crop_sheet_guard() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.validated and (tg_op = 'INSERT' or not old.validated) and not public.is_committee() then
    raise exception 'Seul un membre du comité technique peut valider une fiche culture.';
  end if;
  -- Une fiche déjà validée modifiée par un non-membre du comité repasse en « non validée »
  if tg_op = 'UPDATE' and old.validated and not public.is_committee()
     and (to_jsonb(new) - 'validated' - 'updated_at' - 'updated_by') <> (to_jsonb(old) - 'validated' - 'updated_at' - 'updated_by') then
    new.validated := false;
  end if;
  new.updated_at := now();
  new.updated_by := auth.uid();
  return new;
end; $$;
drop trigger if exists crop_sheet_guard on public.crop_sheets;
create trigger crop_sheet_guard before insert or update on public.crop_sheets for each row execute function public.crop_sheet_guard();

-- 5) Demandes d'information pour les cultures ajoutées par les producteurs
create table if not exists public.crop_info_requests (
  id uuid primary key default gen_random_uuid(),
  crop_id uuid not null unique references public.crops(id) on delete cascade,
  requested_by uuid references auth.users(id) on delete set null,
  status text not null default 'en_attente' check (status in ('en_attente','fiche_publiee','refusee')),
  created_at timestamptz not null default now(),
  handled_at timestamptz
);
alter table public.crop_info_requests enable row level security;
drop policy if exists crop_requests_select on public.crop_info_requests;
create policy crop_requests_select on public.crop_info_requests for select to authenticated using (requested_by = auth.uid() or public.is_admin());
drop policy if exists crop_requests_admin_update on public.crop_info_requests;
create policy crop_requests_admin_update on public.crop_info_requests for update to authenticated using (public.is_admin()) with check (public.is_admin());

create or replace function public.crop_request_on_custom() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.is_custom then
    insert into public.crop_info_requests (crop_id, requested_by) values (new.id, new.created_by) on conflict (crop_id) do nothing;
  end if;
  return new;
end; $$;
drop trigger if exists crop_request_on_custom on public.crops;
create trigger crop_request_on_custom after insert on public.crops for each row execute function public.crop_request_on_custom();

create or replace function public.crop_sheet_close_request() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update public.crop_info_requests set status = 'fiche_publiee', handled_at = now() where crop_id = new.crop_id and status = 'en_attente';
  return new;
end; $$;
drop trigger if exists crop_sheet_close_request on public.crop_sheets;
create trigger crop_sheet_close_request after insert or update on public.crop_sheets for each row execute function public.crop_sheet_close_request();

revoke all on function public.crop_sheet_guard() from public, anon, authenticated;
revoke all on function public.crop_request_on_custom() from public, anon, authenticated;
revoke all on function public.crop_sheet_close_request() from public, anon, authenticated;
