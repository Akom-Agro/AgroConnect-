-- V4-14 (lot 48) : cycles de culture, observations, mouvements de stock, récoltes réelles et pertes, coûts.
-- Additif : aucune table existante modifiée (sauf stock.quantity mise à jour par les mouvements).
-- Droits : propriétaire/admin écrivent ; l'ouvrier lit/ajoute seulement des observations sur SES champs ; coûts = propriétaire/admin uniquement.

create or replace function public.is_farm_owner(p_farm uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_admin() or exists(select 1 from public.farms f where f.id = p_farm and f.owner_id = auth.uid());
$$;

create table if not exists public.crop_cycles (
  id uuid primary key default gen_random_uuid(),
  farm_id uuid not null references public.farms(id) on delete cascade,
  field_id uuid not null references public.fields(id) on delete cascade,
  crop_id uuid references public.crops(id),
  start_date date not null,
  end_date date,
  status text not null default 'en_cours' check (status in ('en_cours','termine','abandonne')),
  notes text check (char_length(notes) <= 1000),
  created_by uuid default auth.uid(),
  created_at timestamptz not null default now(),
  check (end_date is null or end_date >= start_date)
);
create table if not exists public.field_observations (
  id uuid primary key default gen_random_uuid(),
  farm_id uuid not null references public.farms(id) on delete cascade,
  field_id uuid not null references public.fields(id) on delete cascade,
  obs_date date not null default current_date,
  note text not null check (char_length(note) between 1 and 1000),
  created_by uuid not null default auth.uid(),
  created_at timestamptz not null default now()
);
create table if not exists public.harvest_records (
  id uuid primary key default gen_random_uuid(),
  farm_id uuid not null references public.farms(id) on delete cascade,
  field_id uuid not null references public.fields(id) on delete cascade,
  cycle_id uuid references public.crop_cycles(id) on delete set null,
  harvest_date date not null default current_date,
  quantity_kg numeric not null check (quantity_kg >= 0),
  lost_kg numeric not null default 0 check (lost_kg >= 0),
  loss_reason text check (char_length(loss_reason) <= 300),
  notes text check (char_length(notes) <= 1000),
  created_by uuid default auth.uid(),
  created_at timestamptz not null default now(),
  check (lost_kg <= quantity_kg)
);
create table if not exists public.stock_movements (
  id uuid primary key default gen_random_uuid(),
  farm_id uuid not null references public.farms(id) on delete cascade,
  stock_id uuid not null references public.stock(id) on delete cascade,
  field_id uuid references public.fields(id) on delete set null,
  movement_type text not null check (movement_type in ('entree','sortie','ajustement')),
  quantity numeric not null check (quantity > 0),
  reason text check (char_length(reason) <= 300),
  created_by uuid default auth.uid(),
  created_at timestamptz not null default now()
);
create table if not exists public.farm_costs (
  id uuid primary key default gen_random_uuid(),
  farm_id uuid not null references public.farms(id) on delete cascade,
  field_id uuid references public.fields(id) on delete set null,
  cycle_id uuid references public.crop_cycles(id) on delete set null,
  category text not null check (category in ('semences','engrais','phytosanitaire','main_oeuvre','materiel','transport','eau_energie','autre')),
  amount numeric not null check (amount >= 0),
  cost_date date not null default current_date,
  description text check (char_length(description) <= 300),
  created_by uuid default auth.uid(),
  created_at timestamptz not null default now()
);

-- Cohérence ferme / champ / cycle.
create or replace function public.lot48_check() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (to_jsonb(new)->>'field_id') is not null and not exists
     (select 1 from public.fields fi where fi.id = (to_jsonb(new)->>'field_id')::uuid and fi.farm_id = new.farm_id) then
    raise exception 'Ce champ n''appartient pas à cette exploitation.';
  end if;
  if (to_jsonb(new)->>'cycle_id') is not null and not exists
     (select 1 from public.crop_cycles c where c.id = (to_jsonb(new)->>'cycle_id')::uuid and c.farm_id = new.farm_id) then
    raise exception 'Ce cycle n''appartient pas à cette exploitation.';
  end if;
  return new;
end $$;
revoke all on function public.lot48_check() from public, anon, authenticated;
do $$ declare t text; begin
  foreach t in array array['crop_cycles','field_observations','harvest_records','stock_movements','farm_costs'] loop
    execute format('drop trigger if exists lot48_check_trg on public.%I', t);
    execute format('create trigger lot48_check_trg before insert or update on public.%I for each row execute function public.lot48_check()', t);
  end loop; end $$;

-- Mouvement de stock : met à jour la quantité, jamais négative, historique en ajout seulement.
create or replace function public.stock_movement_apply() returns trigger
language plpgsql security definer set search_path = public as $$
declare cur numeric; nxt numeric;
begin
  select quantity into cur from public.stock where id = new.stock_id and farm_id = new.farm_id for update;
  if not found then raise exception 'Ce stock n''appartient pas à cette exploitation.'; end if;
  nxt := case new.movement_type when 'entree' then coalesce(cur,0) + new.quantity
                                when 'sortie' then coalesce(cur,0) - new.quantity
                                else new.quantity end;
  if nxt < 0 then raise exception 'Stock insuffisant : % disponible.', coalesce(cur,0); end if;
  update public.stock set quantity = nxt where id = new.stock_id;
  return new;
end $$;
revoke all on function public.stock_movement_apply() from public, anon, authenticated;
drop trigger if exists stock_movement_apply_trg on public.stock_movements;
create trigger stock_movement_apply_trg before insert on public.stock_movements
  for each row execute function public.stock_movement_apply();

-- RLS
do $$ declare t text; begin
  foreach t in array array['crop_cycles','field_observations','harvest_records','stock_movements','farm_costs'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon', t);
  end loop; end $$;

drop policy if exists crop_cycles_owner_rw on public.crop_cycles;
create policy crop_cycles_owner_rw on public.crop_cycles for all to authenticated using (public.is_farm_owner(farm_id)) with check (public.is_farm_owner(farm_id));
drop policy if exists crop_cycles_member_select on public.crop_cycles;
create policy crop_cycles_member_select on public.crop_cycles for select to authenticated using (public.is_field_member(field_id));

drop policy if exists harvest_records_owner_rw on public.harvest_records;
create policy harvest_records_owner_rw on public.harvest_records for all to authenticated using (public.is_farm_owner(farm_id)) with check (public.is_farm_owner(farm_id));
drop policy if exists harvest_records_member_select on public.harvest_records;
create policy harvest_records_member_select on public.harvest_records for select to authenticated using (public.is_field_member(field_id));

drop policy if exists field_obs_owner_rw on public.field_observations;
create policy field_obs_owner_rw on public.field_observations for all to authenticated using (public.is_farm_owner(farm_id)) with check (public.is_farm_owner(farm_id));
drop policy if exists field_obs_member_select on public.field_observations;
create policy field_obs_member_select on public.field_observations for select to authenticated using (public.is_field_member(field_id));
drop policy if exists field_obs_member_insert on public.field_observations;
create policy field_obs_member_insert on public.field_observations for insert to authenticated
  with check (public.is_field_member(field_id) and created_by = auth.uid());

drop policy if exists stock_movements_owner_select on public.stock_movements;
create policy stock_movements_owner_select on public.stock_movements for select to authenticated using (public.is_farm_owner(farm_id));
drop policy if exists stock_movements_owner_insert on public.stock_movements;
create policy stock_movements_owner_insert on public.stock_movements for insert to authenticated with check (public.is_farm_owner(farm_id));

drop policy if exists farm_costs_owner_rw on public.farm_costs;
create policy farm_costs_owner_rw on public.farm_costs for all to authenticated using (public.is_farm_owner(farm_id)) with check (public.is_farm_owner(farm_id));
