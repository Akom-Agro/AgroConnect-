-- Lot 49 / V4-15 : Élevage (mouvements d'effectif, mortalité, alimentation, vaccins/soins). Aucun dosage. Additif.
create table if not exists public.herd_events(
  id uuid primary key default gen_random_uuid(),
  herd_id uuid not null references public.herds(id) on delete cascade,
  farm_id uuid not null references public.farms(id) on delete cascade,
  kind text not null check (kind in ('naissance','achat','vente','mortalite','abattage','autre_sortie')),
  quantity integer not null check (quantity>0 and quantity<=1000000),
  reason text check (reason is null or char_length(reason)<=300),
  event_date date not null default current_date,
  created_by uuid default auth.uid(),
  created_at timestamptz not null default now());
create table if not exists public.herd_feedings(
  id uuid primary key default gen_random_uuid(),
  herd_id uuid not null references public.herds(id) on delete cascade,
  farm_id uuid not null references public.farms(id) on delete cascade,
  feed_date date not null default current_date,
  feed_name text not null check (char_length(feed_name) between 1 and 100),
  quantity_kg numeric not null check (quantity_kg>=0 and quantity_kg<=1000000),
  note text check (note is null or char_length(note)<=300),
  created_by uuid default auth.uid(),
  created_at timestamptz not null default now());
create table if not exists public.herd_care(
  id uuid primary key default gen_random_uuid(),
  herd_id uuid not null references public.herds(id) on delete cascade,
  farm_id uuid not null references public.farms(id) on delete cascade,
  kind text not null check (kind in ('vaccin','vermifuge','soin')),
  name text not null check (char_length(name) between 1 and 120),
  done_date date not null default current_date,
  next_due date,
  note text check (note is null or char_length(note)<=300),
  created_by uuid default auth.uid(),
  created_at timestamptz not null default now(),
  check (next_due is null or next_due>=done_date));
create index if not exists herd_events_herd on public.herd_events(herd_id,event_date desc);
create index if not exists herd_feedings_herd on public.herd_feedings(herd_id,feed_date desc);
create index if not exists herd_care_herd on public.herd_care(herd_id,done_date desc);

create or replace function public.herd_set_farm() returns trigger language plpgsql security definer set search_path=public as $$
declare f uuid; h int;
begin
  select farm_id, headcount into f,h from public.herds where id=new.herd_id for update;
  if f is null then raise exception 'Troupeau introuvable'; end if;
  new.farm_id:=f;
  if tg_table_name='herd_events' then
    if new.kind in ('naissance','achat') then
      update public.herds set headcount=coalesce(h,0)+new.quantity where id=new.herd_id;
    else
      if coalesce(h,0)<new.quantity then raise exception 'Effectif insuffisant : % tête(s) dans le troupeau.',coalesce(h,0); end if;
      update public.herds set headcount=coalesce(h,0)-new.quantity where id=new.herd_id;
    end if;
  end if;
  return new;
end $$;
revoke all on function public.herd_set_farm() from public, anon, authenticated;
drop trigger if exists herd_events_bi on public.herd_events;
create trigger herd_events_bi before insert on public.herd_events for each row execute function public.herd_set_farm();
drop trigger if exists herd_feedings_bi on public.herd_feedings;
create trigger herd_feedings_bi before insert or update on public.herd_feedings for each row execute function public.herd_set_farm();
drop trigger if exists herd_care_bi on public.herd_care;
create trigger herd_care_bi before insert or update on public.herd_care for each row execute function public.herd_set_farm();

alter table public.herd_events enable row level security;
alter table public.herd_feedings enable row level security;
alter table public.herd_care enable row level security;
revoke all on public.herd_events, public.herd_feedings, public.herd_care from anon;
create policy herd_events_sel on public.herd_events for select to authenticated using (public.is_farm_owner(farm_id) or public.is_admin());
create policy herd_events_ins on public.herd_events for insert to authenticated with check (exists(select 1 from public.herds h where h.id=herd_id and (public.is_farm_owner(h.farm_id) or public.is_admin())));
create policy herd_feedings_rw on public.herd_feedings for all to authenticated using (public.is_farm_owner(farm_id) or public.is_admin()) with check (exists(select 1 from public.herds h where h.id=herd_id and (public.is_farm_owner(h.farm_id) or public.is_admin())));
create policy herd_care_rw on public.herd_care for all to authenticated using (public.is_farm_owner(farm_id) or public.is_admin()) with check (exists(select 1 from public.herds h where h.id=herd_id and (public.is_farm_owner(h.farm_id) or public.is_admin())));
