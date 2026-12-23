-- V4-49 (23/12/2026) — Audit général : fermeture des failles trouvées en simulant des abus.
-- Idempotente. N'efface aucune donnée.

-- 1. Appels d'offres : qui peut faire quoi sur une proposition.
create or replace function public.guard_tender_response() returns trigger
language plpgsql security definer set search_path = public as $$
declare t record;
begin
  if auth.uid() is null or public.is_admin() then return new; end if;
  select buyer_id, status into t from public.tenders where id = new.tender_id;
  if tg_op = 'INSERT' then
    if t.status is distinct from 'open' then raise exception 'Cet appel d''offres est fermé.'; end if;
    if new.status is distinct from 'pending' then raise exception 'Une proposition ne peut pas être créée déjà acceptée.'; end if;
  else
    if new.tender_id is distinct from old.tender_id or new.producer_id is distinct from old.producer_id then
      raise exception 'Modification non autorisée.';
    end if;
    if t.buyer_id = auth.uid() then
      if (to_jsonb(new) - 'status') is distinct from (to_jsonb(old) - 'status') then
        raise exception 'L''acheteur peut seulement accepter ou refuser la proposition.';
      end if;
      return new;
    end if;
    if new.status is distinct from old.status then raise exception 'Seul l''acheteur peut accepter ou refuser une proposition.'; end if;
    if old.status <> 'pending' then raise exception 'Proposition déjà traitée : elle ne peut plus être modifiée.'; end if;
  end if;
  if new.field_id is not null and not exists (select 1 from public.fields fi join public.farms f on f.id = fi.farm_id where fi.id = new.field_id and f.owner_id = auth.uid()) then
    raise exception 'Ce champ ne vous appartient pas.';
  end if;
  if new.herd_id is not null and not exists (select 1 from public.herds h join public.farms f on f.id = h.farm_id where h.id = new.herd_id and f.owner_id = auth.uid()) then
    raise exception 'Ce troupeau ne vous appartient pas.';
  end if;
  return new;
end $$;
revoke all on function public.guard_tender_response() from public, anon, authenticated;
drop trigger if exists a_guard_tender_response on public.tender_responses;
create trigger a_guard_tender_response before insert or update on public.tender_responses for each row execute function public.guard_tender_response();

-- 2. Tâches : l'ouvrier ne change que l'avancement ; l'inscription par code n'est plus bloquée.
create or replace function public.guard_task_worker_update() returns trigger
language plpgsql security definer set search_path = public as $$
declare owner boolean;
begin
  if auth.uid() is null then return new; end if; -- inscription (handle_new_user) et fonctions serveur
  select exists(select 1 from public.farms f where f.id = old.farm_id and f.owner_id = auth.uid()) into owner;
  if owner or public.is_admin() then return new; end if;
  if old.assigned_to = auth.uid() then
    if (to_jsonb(new) - array['status','completed_at','completed_by','completion_note']) is distinct from (to_jsonb(old) - array['status','completed_at','completed_by','completion_note']) then
      raise exception 'Un ouvrier ne peut modifier que l''avancement de sa tâche.';
    end if;
    if old.validated_at is not null then raise exception 'Tâche déjà validée : elle ne peut plus être modifiée.'; end if;
    if old.status = 'cancelled' then raise exception 'Tâche annulée par l''exploitant.'; end if;
    if new.status = 'cancelled' then raise exception 'Seul l''exploitant peut annuler une tâche.'; end if;
    if new.completed_by is not null and new.completed_by <> auth.uid() then raise exception 'Modification non autorisée.'; end if;
    return new;
  end if;
  raise exception 'Modification non autorisée';
end $$;

-- 3. Tâches : on n'assigne qu'un ouvrier de l'exploitation, sur un champ / troupeau de cette exploitation.
create or replace function public.guard_task_target() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or public.is_admin() then return new; end if;
  if new.assigned_to is not null and (tg_op = 'INSERT' or new.assigned_to is distinct from old.assigned_to) and new.assigned_to <> auth.uid()
     and not exists (select 1 from public.workers w where w.farm_id = new.farm_id and w.user_id = new.assigned_to) then
    raise exception 'Cette personne n''est pas un ouvrier de votre exploitation.';
  end if;
  if new.field_id is not null and (tg_op = 'INSERT' or new.field_id is distinct from old.field_id)
     and not exists (select 1 from public.fields fi where fi.id = new.field_id and fi.farm_id = new.farm_id) then
    raise exception 'Ce champ n''appartient pas à cette exploitation.';
  end if;
  if new.herd_id is not null and (tg_op = 'INSERT' or new.herd_id is distinct from old.herd_id)
     and not exists (select 1 from public.herds h where h.id = new.herd_id and h.farm_id = new.farm_id) then
    raise exception 'Ce troupeau n''appartient pas à cette exploitation.';
  end if;
  return new;
end $$;
revoke all on function public.guard_task_target() from public, anon, authenticated;
drop trigger if exists a_guard_task_target on public.tasks;
create trigger a_guard_task_target before insert or update on public.tasks for each row execute function public.guard_task_target();

-- 4. Ouvriers : ajout seulement par les fonctions serveur (compte créé par l'exploitant ou code d'invitation).
-- SECURITY INVOKER volontaire : current_user vaut 'authenticated' uniquement pour une écriture directe du navigateur.
create or replace function public.guard_workers_direct() returns trigger
language plpgsql set search_path = public as $$
begin
  if current_user in ('authenticated','anon') and not public.is_admin() then
    raise exception 'Ajoutez un ouvrier avec « Créer le compte » ou avec un code d''invitation.';
  end if;
  return new;
end $$;
drop trigger if exists a_guard_workers_direct on public.workers;
create trigger a_guard_workers_direct before insert or update on public.workers for each row execute function public.guard_workers_direct();

-- 5. Le marquage « démonstration » est réservé aux administrateurs ; une vente directe n'a pas d'acheteur imposé.
create or replace function public.guard_demo_flag() returns trigger
language plpgsql set search_path = public as $$
begin
  if current_user in ('authenticated','anon') and not public.is_admin() then
    if tg_op = 'INSERT' then new.is_demo := false; else new.is_demo := old.is_demo; end if;
  end if;
  return new;
end $$;
do $$ declare t text; begin
  foreach t in array array['tender_responses','tenders','commitments','cooperative_offers','market_listings','coop_posts','coop_replies','ai_diagnoses'] loop
    execute format('drop trigger if exists a_guard_demo_flag on public.%I', t);
    execute format('create trigger a_guard_demo_flag before insert or update on public.%I for each row execute function public.guard_demo_flag()', t);
  end loop;
end $$;

create or replace function public.guard_sale_insert() returns trigger
language plpgsql set search_path = public as $$
begin
  if current_user in ('authenticated','anon') and not public.is_admin() then new.buyer_id := null; end if;
  return new;
end $$;
drop trigger if exists a_guard_sale_insert on public.sales;
create trigger a_guard_sale_insert before insert on public.sales for each row execute function public.guard_sale_insert();

-- 6. Annonce du marché : toujours créée en brouillon (la soumission exige les 3 photos).
create or replace function public.guard_listing_insert() returns trigger
language plpgsql set search_path = public as $$
begin
  if current_user in ('authenticated','anon') and not public.is_admin() then
    if new.moderation_status is distinct from 'brouillon' then raise exception 'Statut de modération non autorisé à la création.'; end if;
    new.moderation_note := null; new.moderation_decided_by := null; new.moderation_decided_at := null;
  end if;
  return new;
end $$;
drop trigger if exists a_guard_listing_insert on public.market_listings;
create trigger a_guard_listing_insert before insert on public.market_listings for each row execute function public.guard_listing_insert();

-- 7. Nombres impossibles (surfaces, quantités, prix négatifs).
do $$ declare r record; begin
  for r in select * from (values
    ('farms','chk_v449_area','area_ha is null or (area_ha >= 0 and area_ha <= 1000000)'),
    ('fields','chk_v449_area','area_ha is null or (area_ha >= 0 and area_ha <= 1000000)'),
    ('fields','chk_v449_barea','boundary_area_ha is null or (boundary_area_ha >= 0 and boundary_area_ha <= 1000000)'),
    ('fields','chk_v449_gps','(latitude is null or latitude between -90 and 90) and (longitude is null or longitude between -180 and 180)'),
    ('herds','chk_v449_count','headcount is null or (headcount >= 0 and headcount <= 10000000)'),
    ('cooperative_offers','chk_v449_price','price_per_kg is null or (price_per_kg > 0 and price_per_kg <= 100000000)'),
    ('cooperative_offers','chk_v449_vol','target_volume_kg is null or (target_volume_kg > 0 and target_volume_kg <= 1000000000)'),
    ('harvest_forecasts','chk_v449_vol','estimated_volume_kg is null or (estimated_volume_kg >= 0 and estimated_volume_kg <= 1000000000)'),
    ('sales','chk_v449_pos','volume_kg > 0 and gross_amount > 0 and volume_kg <= 1000000000 and gross_amount <= 100000000000'),
    ('market_listings','chk_v449_price','price_per_kg is null or (price_per_kg > 0 and price_per_kg <= 100000000)'),
    ('stock','chk_v449_qty','quantity >= 0 and (threshold_alert is null or threshold_alert >= 0)'),
    ('tenders','chk_v449_tol','tolerance_days is null or tolerance_days between 0 and 365')
  ) v(t, n, c) loop
    if not exists (select 1 from pg_constraint where conname = r.n and conrelid = format('public.%I', r.t)::regclass) then
      execute format('alter table public.%I add constraint %I check (%s) not valid', r.t, r.n, r.c);
    end if;
  end loop;
end $$;

-- 8. Textes démesurés (un utilisateur pouvait enregistrer des millions de caractères).
do $$ declare r record; n text; begin
  for r in select * from (values
    ('profiles','full_name',120),('profiles','phone',30),('profiles','country',80),('profiles','city',80),
    ('farms','name',120),('farms','region',120),('fields','name',120),('herds','name',120),('herds','region',120),
    ('stock','name',150),('stock','unit',30),('stock','category',60),('crops','name',80),('livestock_types','name',80),
    ('tasks','title',200),('tasks','description',5000),('tasks','completion_note',1000),
    ('tenders','delivery_zone',200),('tenders','price_note',300),('tender_responses','note',1500),
    ('workers','phone',30),('worker_invites','phone',30),('worker_invites','full_name',120),('worker_invites','code',40),
    ('work_types','name',120),('app_feedback','user_name',120),('app_feedback','role',40),
    ('coop_posts','author_name',120),('coop_replies','author_name',120),('cooperative_offers','payment_terms',500),
    ('treatments','product',200),('treatments','notes',5000),('treatments','dose_unit',40),('treatments','photo_url',1000),
    ('sales','currency',10),('market_listings','currency',10),('market_listings','moderation_note',2000),('market_listing_images','path',500),
    ('input_products','name',200),('input_products','description',5000),('input_products','region',120),('input_products','price_note',300),('input_products','supplier_name',200),
    ('funding_programs','name',200),('funding_programs','description',5000),('funding_programs','organization',200),('funding_programs','region',120),('funding_programs','contact_url',500),
    ('herd_health_records','note',5000),('herd_health_records','type',60),
    ('transports','destination',300),('transports','driver',120),('weighings','notes',2000),('field_photos','caption',500),('field_photos','url',1000),
    ('purchase_intents','item_name',200),('purchase_intents','message',2000)
  ) v(t, c, m) loop
    n := 'len_v449_' || r.c;
    if not exists (select 1 from pg_constraint where conname = n and conrelid = format('public.%I', r.t)::regclass) then
      execute format('alter table public.%I add constraint %I check (%I is null or char_length(%I) <= %s) not valid', r.t, n, r.c, r.c, r.m);
    end if;
  end loop;
end $$;
