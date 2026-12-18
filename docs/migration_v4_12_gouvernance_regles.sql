-- V4-12 (18/12/2026) — Lot 46 : gouvernance des règles techniques (cahier « Comité scientifique et technique » §4, §5, §8, §15).
-- Additif : aucune règle existante n'est modifiée. Les règles déjà validées le restent.
-- Correspondance des statuts du cahier : DRAFT=brouillon, IN_REVIEW=en_validation, CORRECTION_REQUESTED=correction_demandee,
-- VALIDATED+PUBLISHED=validee (fusionnés : une règle validée est aussitôt active), SUSPENDED=suspendue, OBSOLETE=obsolete.

alter table public.agro_rules drop constraint agro_rules_status_check;
alter table public.agro_rules add constraint agro_rules_status_check
  check (status in ('brouillon','en_validation','correction_demandee','validee','suspendue','obsolete'));

alter table public.agro_rules
  add column if not exists next_review_date date,
  add column if not exists stage text check (stage is null or char_length(stage) <= 120),
  add column if not exists region text check (region is null or char_length(region) <= 120),
  add column if not exists supersedes_id uuid references public.agro_rules(id) on delete restrict;

alter table public.governance_history add column if not exists reason text;

-- Avis motivés des évaluateurs (journal en ajout seulement : ni modification ni suppression).
create table if not exists public.rule_reviews (
  id uuid primary key default gen_random_uuid(),
  rule_id uuid not null references public.agro_rules(id) on delete restrict,
  reviewer_id uuid not null default auth.uid() references public.profiles(id),
  qualification text not null check (char_length(btrim(qualification)) between 3 and 200),
  decision text not null check (decision in ('approuve','refuse','correction_demandee','avis')),
  reason text not null check (char_length(btrim(reason)) between 3 and 2000),
  conflict_declared boolean not null default false,
  conflict_note text check (conflict_note is null or char_length(conflict_note) <= 500),
  created_at timestamptz not null default now()
);
create index if not exists rule_reviews_rule_idx on public.rule_reviews(rule_id, created_at);

-- Tests de référence : entrées, résultat attendu, tolérance, résultat obtenu.
create table if not exists public.rule_test_cases (
  id uuid primary key default gen_random_uuid(),
  rule_id uuid not null references public.agro_rules(id) on delete cascade,
  label text not null check (char_length(btrim(label)) between 2 and 200),
  inputs jsonb not null,
  expected jsonb not null,
  tolerance numeric not null default 0 check (tolerance >= 0),
  actual jsonb,
  passed boolean,
  created_by uuid default auth.uid() references public.profiles(id),
  created_at timestamptz not null default now(),
  tested_at timestamptz
);
create index if not exists rule_test_cases_rule_idx on public.rule_test_cases(rule_id);

alter table public.rule_reviews enable row level security;
alter table public.rule_test_cases enable row level security;
revoke all on public.rule_reviews, public.rule_test_cases from anon, public;
grant select, insert on public.rule_reviews to authenticated;
grant select, insert, update, delete on public.rule_test_cases to authenticated;

create policy rule_reviews_read on public.rule_reviews for select to authenticated
  using (public.is_committee() or public.is_admin());
create policy rule_reviews_insert on public.rule_reviews for insert to authenticated
  with check (public.is_committee() and reviewer_id = auth.uid());

create policy rule_tests_read on public.rule_test_cases for select to authenticated
  using (public.is_committee() or public.is_admin());
create policy rule_tests_insert on public.rule_test_cases for insert to authenticated
  with check ((public.is_committee() or public.is_admin())
    and exists (select 1 from public.agro_rules r where r.id = rule_id and r.status <> 'validee'));
create policy rule_tests_update on public.rule_test_cases for update to authenticated
  using ((public.is_committee() or public.is_admin())
    and exists (select 1 from public.agro_rules r where r.id = rule_id and r.status <> 'validee'))
  with check (public.is_committee() or public.is_admin());
create policy rule_tests_delete on public.rule_test_cases for delete to authenticated
  using ((public.is_committee() or public.is_admin())
    and exists (select 1 from public.agro_rules r where r.id = rule_id and r.status <> 'validee'));

-- Contrôles de publication (s'ajoutent au déclencheur existant enforce_validation_governance, qui s'exécute avant).
create or replace function public.agro_rules_gov2() returns trigger
language plpgsql security definer set search_path = public as $$
declare since timestamptz;
begin
  if new.is_demo or new.status is not distinct from old.status then
    return new;
  end if;

  if new.status = 'validee' then
    select coalesce(max(created_at), '-infinity') into since from public.governance_history
      where table_name = 'agro_rules' and record_id = new.id and new_status = 'en_validation';
    if not exists (select 1 from public.rule_reviews r join public.committee_members c on c.user_id = r.reviewer_id
                   where r.rule_id = new.id and r.decision = 'approuve' and r.created_at >= since
                     and r.reviewer_id is distinct from new.created_by) then
      raise exception 'Validation impossible : il faut l''avis « approuvé » d''un membre du comité autre que l''auteur de la règle, donné depuis la dernière soumission.';
    end if;
    if exists (select 1 from public.rule_reviews r where r.rule_id = new.id and r.decision in ('refuse','correction_demandee') and r.created_at >= since) then
      raise exception 'Validation impossible : un avis de refus ou de correction est en attente sur cette règle.';
    end if;
    if not exists (select 1 from public.rule_test_cases t where t.rule_id = new.id)
       or exists (select 1 from public.rule_test_cases t where t.rule_id = new.id and t.passed is not true) then
      raise exception 'Validation impossible : au moins un test de référence est requis et tous les tests doivent être réussis.';
    end if;
    if new.next_review_date is null then
      raise exception 'Validation impossible : indiquez la date de prochaine révision.';
    end if;
  elsif new.status = 'suspendue' then
    if btrim(coalesce(new.note, '')) = '' then
      raise exception 'Suspension impossible : le motif est obligatoire.';
    end if;
  elsif new.status in ('correction_demandee', 'obsolete') then
    if not public.is_committee() then
      raise exception 'Seul un membre du comité technique peut effectuer cette action.';
    end if;
    if btrim(coalesce(new.note, '')) = '' then
      raise exception 'Le motif est obligatoire.';
    end if;
    if new.status = 'correction_demandee' and old.status <> 'en_validation' then
      raise exception 'Une correction ne se demande que sur une règle en validation.';
    end if;
    if new.status = 'obsolete' and old.status <> 'suspendue' then
      raise exception 'Une règle devient obsolète seulement après suspension.';
    end if;
  end if;

  update public.governance_history set reason = new.note
   where id = (select id from public.governance_history
               where table_name = 'agro_rules' and record_id = new.id and new_status = new.status
               order by created_at desc limit 1);

  -- Une nouvelle version validée remplace l'ancienne : celle-ci est suspendue avec motif (puis rendue obsolète par le comité).
  if new.status = 'validee' and new.supersedes_id is not null then
    update public.agro_rules set status = 'suspendue',
           note = 'Remplacée par la version ' || new.version
     where id = new.supersedes_id and status = 'validee';
  end if;
  return new;
end $$;
revoke all on function public.agro_rules_gov2() from public, anon, authenticated;

drop trigger if exists z_agro_rules_gov2 on public.agro_rules;
create trigger z_agro_rules_gov2 before update on public.agro_rules
  for each row execute function public.agro_rules_gov2();
