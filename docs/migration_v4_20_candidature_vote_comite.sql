-- V4-20 : candidature au comité technique + vote des membres (additif).
-- Règle : un producteur dépose sa candidature ; chaque membre du comité vote une fois (pour / contre / abstention) ;
-- le super administrateur clôture. Accepté seulement si « pour » > moitié des membres (les abstentions comptent comme non).
-- Clôture possible : majorité atteinte, ou refus certain, ou tous ont voté, ou 14 jours écoulés. Comité vide : le super admin peut amorcer.
-- Maximum 15 membres. Aucune écriture directe : tout passe par les fonctions ci-dessous.
create table if not exists public.committee_candidates (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id),
  full_name text not null,
  city text,
  specialty text not null check (specialty in ('agronomie','protection_plantes','sol_fertilisation','elevage_veterinaire','aquaculture','economie_agricole','autre')),
  qualifications text not null check (char_length(qualifications) between 20 and 1500),
  motivation text not null check (char_length(motivation) between 20 and 1500),
  status text not null default 'en_attente' check (status in ('en_attente','accepte','refuse','retire')),
  created_at timestamptz not null default now(),
  decided_at timestamptz,
  decided_by uuid
);
create unique index if not exists committee_candidates_one_open on public.committee_candidates (user_id) where status = 'en_attente';
create table if not exists public.committee_votes (
  id uuid primary key default gen_random_uuid(),
  candidate_id uuid not null references public.committee_candidates(id),
  voter_id uuid not null default auth.uid(),
  voter_name text,
  vote text not null check (vote in ('pour','contre','abstention')),
  note text check (note is null or char_length(note) <= 500),
  created_at timestamptz not null default now(),
  unique (candidate_id, voter_id)
);
alter table public.committee_candidates enable row level security;
alter table public.committee_votes enable row level security;
drop policy if exists committee_candidates_select on public.committee_candidates;
create policy committee_candidates_select on public.committee_candidates for select to authenticated
  using (user_id = auth.uid() or public.is_admin() or public.is_committee());
drop policy if exists committee_votes_select on public.committee_votes;
create policy committee_votes_select on public.committee_votes for select to authenticated
  using (public.is_admin() or public.is_committee());
revoke all on public.committee_candidates, public.committee_votes from anon, authenticated;
grant select on public.committee_candidates, public.committee_votes to authenticated;

create or replace function public.committee_apply(p_specialty text, p_qualifications text, p_motivation text)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_role text; v_name text; v_city text; v_id uuid;
begin
  if auth.uid() is null then raise exception 'Connexion requise.'; end if;
  select role, full_name, city into v_role, v_name, v_city from public.profiles where id = auth.uid();
  if v_role is distinct from 'producteur' then raise exception 'Seuls les producteurs peuvent déposer une candidature.'; end if;
  if public.is_committee() then raise exception 'Vous êtes déjà membre du comité.'; end if;
  if exists (select 1 from public.committee_candidates where user_id = auth.uid() and status = 'en_attente') then
    raise exception 'Vous avez déjà une candidature en cours.'; end if;
  insert into public.committee_candidates(user_id, full_name, city, specialty, qualifications, motivation)
  values (auth.uid(), coalesce(nullif(btrim(v_name),''), 'Producteur'), v_city, p_specialty, btrim(p_qualifications), btrim(p_motivation))
  returning id into v_id;
  return v_id;
end $$;

create or replace function public.committee_withdraw()
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Connexion requise.'; end if;
  update public.committee_candidates set status = 'retire', decided_at = now(), decided_by = auth.uid()
   where user_id = auth.uid() and status = 'en_attente';
  if not found then raise exception 'Aucune candidature en cours.'; end if;
end $$;

create or replace function public.committee_vote(p_candidate uuid, p_vote text, p_note text default null)
returns void language plpgsql security definer set search_path = public as $$
declare v_cand public.committee_candidates; v_name text;
begin
  if auth.uid() is null or not public.is_committee() then raise exception 'Réservé aux membres du comité technique.'; end if;
  if p_vote not in ('pour','contre','abstention') then raise exception 'Vote inconnu.'; end if;
  select * into v_cand from public.committee_candidates where id = p_candidate;
  if not found or v_cand.status <> 'en_attente' then raise exception 'Candidature introuvable ou déjà clôturée.'; end if;
  if v_cand.user_id = auth.uid() then raise exception 'Vous ne pouvez pas voter pour votre propre candidature.'; end if;
  select coalesce(nullif(btrim(full_name),''),'Membre') into v_name from public.profiles where id = auth.uid();
  begin
    insert into public.committee_votes(candidate_id, voter_id, voter_name, vote, note)
    values (p_candidate, auth.uid(), v_name, p_vote, left(nullif(btrim(coalesce(p_note,'')),''), 500));
  exception when unique_violation then raise exception 'Vous avez déjà voté pour cette candidature.'; end;
end $$;

create or replace function public.committee_close(p_candidate uuid)
returns text language plpgsql security definer set search_path = public as $$
declare v_cand public.committee_candidates; m integer; pour integer; contre integer; total integer; ok boolean; res text;
begin
  if auth.uid() is null or not public.is_super_admin() then raise exception 'Réservé au super administrateur.'; end if;
  select * into v_cand from public.committee_candidates where id = p_candidate for update;
  if not found or v_cand.status <> 'en_attente' then raise exception 'Candidature introuvable ou déjà clôturée.'; end if;
  select count(*) into m from public.committee_members;
  select count(*) filter (where vote = 'pour'), count(*) filter (where vote = 'contre'), count(*) into pour, contre, total
    from public.committee_votes where candidate_id = p_candidate;
  if m = 0 then ok := true;                      -- amorçage : comité vide
  elsif pour * 2 > m then ok := true;            -- majorité des membres
  elsif contre * 2 >= m or total >= m or v_cand.created_at < now() - interval '14 days' then ok := false;
  else raise exception 'Vote en cours : % pour, % contre sur % membres. Attendez la majorité, le refus certain ou le délai de 14 jours.', pour, contre, m;
  end if;
  if ok then
    if m >= 15 then raise exception 'Le comité compte déjà 15 membres (maximum).'; end if;
    insert into public.committee_members(user_id, added_by) values (v_cand.user_id, auth.uid()) on conflict do nothing;
  end if;
  update public.committee_candidates set status = case when ok then 'accepte' else 'refuse' end, decided_at = now(), decided_by = auth.uid() where id = p_candidate;
  res := case when ok then 'accepte' else 'refuse' end;
  begin
    insert into public.audit_logs(user_id, action, table_name, record_id, details)
    values (auth.uid(), 'committee_candidacy_' || res, 'committee_candidates', p_candidate,
            jsonb_build_object('candidat', v_cand.user_id, 'pour', pour, 'contre', contre, 'votes', total, 'membres', m, 'amorcage', m = 0));
  exception when others then raise warning 'audit non enregistré : %', sqlerrm; end;
  return res;
end $$;

revoke all on function public.committee_apply(text, text, text) from public, anon;
revoke all on function public.committee_withdraw() from public, anon;
revoke all on function public.committee_vote(uuid, text, text) from public, anon;
revoke all on function public.committee_close(uuid) from public, anon;
grant execute on function public.committee_apply(text, text, text) to authenticated;
grant execute on function public.committee_withdraw() to authenticated;
grant execute on function public.committee_vote(uuid, text, text) to authenticated;
grant execute on function public.committee_close(uuid) to authenticated;
