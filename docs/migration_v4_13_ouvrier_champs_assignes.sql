-- V4-13 (lot 47) : l'ouvrier ne voit que les champs qui lui sont assignés ; les coûts sont réservés au propriétaire.
-- Additif : nouvelle table worker_fields, is_field_member durcie, table treatment_costs (propriétaire/admin).

create table if not exists public.worker_fields (
  id uuid primary key default gen_random_uuid(),
  farm_id uuid not null references public.farms(id) on delete cascade,
  field_id uuid not null references public.fields(id) on delete cascade,
  user_id uuid not null,
  created_at timestamptz not null default now(),
  unique (field_id, user_id)
);
alter table public.worker_fields enable row level security;

drop policy if exists worker_fields_owner_rw on public.worker_fields;
create policy worker_fields_owner_rw on public.worker_fields for all to authenticated
  using (public.is_admin() or exists (select 1 from public.farms f where f.id = worker_fields.farm_id and f.owner_id = auth.uid()))
  with check (public.is_admin() or exists (select 1 from public.farms f where f.id = worker_fields.farm_id and f.owner_id = auth.uid()));
drop policy if exists worker_fields_self_select on public.worker_fields;
create policy worker_fields_self_select on public.worker_fields for select to authenticated
  using (user_id = auth.uid());

create or replace function public.worker_fields_check() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from public.fields fi where fi.id = new.field_id and fi.farm_id = new.farm_id) then
    raise exception 'Ce champ n''appartient pas à cette exploitation.';
  end if;
  if not exists (select 1 from public.workers w where w.farm_id = new.farm_id and w.user_id = new.user_id) then
    raise exception 'Cet utilisateur n''est pas un ouvrier de cette exploitation.';
  end if;
  return new;
end $$;
revoke all on function public.worker_fields_check() from public, anon, authenticated;
drop trigger if exists worker_fields_check_trg on public.worker_fields;
create trigger worker_fields_check_trg before insert or update on public.worker_fields
  for each row execute function public.worker_fields_check();

-- Reprise des ouvriers existants : accès conservé à tous les champs actuels de leur exploitation
-- (le propriétaire peut ensuite en retirer).
insert into public.worker_fields (farm_id, field_id, user_id)
select w.farm_id, fi.id, w.user_id from public.workers w join public.fields fi on fi.farm_id = w.farm_id
on conflict do nothing;

-- Accès à un champ : propriétaire, OU ouvrier de la ferme assigné au champ (liste ou tâche assignée).
create or replace function public.is_field_member(p_field uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((
    select exists(select 1 from public.farms f where f.id = fi.farm_id and f.owner_id = auth.uid())
        or (exists(select 1 from public.workers w where w.farm_id = fi.farm_id and w.user_id = auth.uid())
            and (exists(select 1 from public.worker_fields wf where wf.field_id = fi.id and wf.user_id = auth.uid())
                 or exists(select 1 from public.tasks t where t.field_id = fi.id and t.assigned_to = auth.uid())))
    from public.fields fi where fi.id = p_field), false);
$$;

drop policy if exists fields_select_worker on public.fields;
create policy fields_select_worker on public.fields for select to authenticated
  using (public.is_field_member(id));

-- Coûts : table à part, propriétaire / admin seulement.
create table if not exists public.treatment_costs (
  treatment_id uuid primary key references public.treatments(id) on delete cascade,
  cost numeric not null check (cost >= 0),
  updated_at timestamptz not null default now()
);
alter table public.treatment_costs enable row level security;
drop policy if exists treatment_costs_owner_rw on public.treatment_costs;
create policy treatment_costs_owner_rw on public.treatment_costs for all to authenticated
  using (public.is_admin() or exists (select 1 from public.treatments t
     left join public.fields fi on fi.id = t.field_id left join public.herds h on h.id = t.herd_id
     join public.farms f on f.id = coalesce(fi.farm_id, h.farm_id)
     where t.id = treatment_costs.treatment_id and f.owner_id = auth.uid()))
  with check (public.is_admin() or exists (select 1 from public.treatments t
     left join public.fields fi on fi.id = t.field_id left join public.herds h on h.id = t.herd_id
     join public.farms f on f.id = coalesce(fi.farm_id, h.farm_id)
     where t.id = treatment_costs.treatment_id and f.owner_id = auth.uid()));
revoke all on public.treatment_costs from anon;

insert into public.treatment_costs (treatment_id, cost)
select id, cost from public.treatments where cost is not null on conflict do nothing;
-- La colonne treatments.cost est conservée (aucune suppression) mais neutralisée : toute valeur est ignorée.
create or replace function public.treatments_cost_null() returns trigger
language plpgsql set search_path = public as $$
begin new.cost := null; return new; end $$;
drop trigger if exists treatments_cost_null_trg on public.treatments;
create trigger treatments_cost_null_trg before insert or update on public.treatments
  for each row execute function public.treatments_cost_null();
update public.treatments set cost = null where cost is not null;
