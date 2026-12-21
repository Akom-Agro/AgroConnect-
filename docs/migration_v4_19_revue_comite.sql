-- V4-19 : File de revue du comité technique (additif).
-- 1) Journal des décisions du comité (ajout seulement).
-- 2) Fonctions de validation réservées aux membres du comité (le comité n'a plus besoin d'être administrateur).
-- 3) Confirmation des durées de cycle (cycle_days / cycle_verified) par le comité.
create table if not exists public.content_reviews (
  id uuid primary key default gen_random_uuid(),
  entity_type text not null check (entity_type in ('crop_sheet','plant_disease','crop_cycle','disease_ingredient')),
  entity_id uuid not null,
  decision text not null check (decision in ('approuve','correction_demandee','refuse')),
  note text check (note is null or char_length(note) <= 1000),
  reviewer_id uuid not null default auth.uid(),
  created_at timestamptz not null default now(),
  constraint content_reviews_note_required check (decision = 'approuve' or char_length(btrim(coalesce(note,''))) >= 5)
);
create index if not exists content_reviews_entity_idx on public.content_reviews (entity_type, entity_id, created_at desc);
alter table public.content_reviews enable row level security;
drop policy if exists content_reviews_select on public.content_reviews;
create policy content_reviews_select on public.content_reviews for select to authenticated using (public.is_admin() or public.is_committee());
-- aucune politique d'écriture : seules les fonctions ci-dessous (SECURITY DEFINER) écrivent ; pas de modification ni suppression.
revoke all on public.content_reviews from anon, authenticated;
grant select on public.content_reviews to authenticated;

create or replace function public.committee_review(p_type text, p_ids uuid[], p_decision text, p_note text default null)
returns integer language plpgsql security definer set search_path = public as $$
declare n integer := 0; v_id uuid; v_note text := nullif(btrim(coalesce(p_note,'')),'');
begin
  if auth.uid() is null or not public.is_committee() then raise exception 'Réservé aux membres du comité technique.'; end if;
  if p_type not in ('crop_sheet','plant_disease','crop_cycle','disease_ingredient') then raise exception 'Type inconnu.'; end if;
  if p_decision not in ('approuve','correction_demandee','refuse') then raise exception 'Décision inconnue.'; end if;
  if p_ids is null or coalesce(array_length(p_ids,1),0) = 0 then raise exception 'Aucun élément choisi.'; end if;
  if array_length(p_ids,1) > 200 then raise exception 'Maximum 200 éléments à la fois.'; end if;
  if p_decision <> 'approuve' and (v_note is null or char_length(v_note) < 5) then raise exception 'Un motif (5 caractères minimum) est obligatoire.'; end if;
  if v_note is not null and char_length(v_note) > 1000 then raise exception 'Motif trop long (1000 caractères maximum).'; end if;
  foreach v_id in array p_ids loop
    if p_type = 'crop_sheet' then
      update public.crop_sheets set validated = (p_decision = 'approuve') where crop_id = v_id;
    elsif p_type = 'plant_disease' then
      update public.plant_diseases set validated = (p_decision = 'approuve') where id = v_id;
    elsif p_type = 'crop_cycle' then
      update public.crops set cycle_verified = (p_decision = 'approuve') where id = v_id;
    else
      update public.disease_active_ingredients
         set status = case p_decision when 'approuve' then 'valide' when 'refuse' then 'rejete' else 'a_valider' end
       where id = v_id;
    end if;
    if found then
      insert into public.content_reviews(entity_type, entity_id, decision, note, reviewer_id) values (p_type, v_id, p_decision, v_note, auth.uid());
      n := n + 1;
    end if;
  end loop;
  return n;
end $$;

create or replace function public.committee_set_cycle(p_crop uuid, p_days integer, p_note text default null)
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or not public.is_committee() then raise exception 'Réservé aux membres du comité technique.'; end if;
  if p_days is null or p_days < 1 or p_days > 7300 then raise exception 'Durée de cycle invalide (1 à 7300 jours).'; end if;
  update public.crops set cycle_days = p_days, cycle_verified = true where id = p_crop;
  if not found then raise exception 'Culture introuvable.'; end if;
  insert into public.content_reviews(entity_type, entity_id, decision, note, reviewer_id)
  values ('crop_cycle', p_crop, 'approuve', left(coalesce(nullif(btrim(p_note),''), 'Durée corrigée à ' || p_days || ' jours'),1000), auth.uid());
end $$;

revoke all on function public.committee_review(text, uuid[], text, text) from public, anon;
revoke all on function public.committee_set_cycle(uuid, integer, text) from public, anon;
grant execute on function public.committee_review(text, uuid[], text, text) to authenticated;
grant execute on function public.committee_set_cycle(uuid, integer, text) to authenticated;
