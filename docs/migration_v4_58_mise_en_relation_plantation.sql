-- Lot duly-140 / V4-58 : après l'acceptation d'une proposition (cahier des charges §8).
-- 1. Mise en relation : chacun choisit de montrer son nom et son numéro à l'autre (rien par défaut).
-- 2. Le producteur enregistre, une seule fois, la date réelle de plantation ; l'acheteur est prévenu.
-- Additif et idempotent.

alter table public.tender_responses add column if not exists producer_shares_phone boolean not null default false;
alter table public.tender_responses add column if not exists buyer_shares_phone boolean not null default false;
alter table public.tender_responses add column if not exists actual_planting_date date;
alter table public.tender_responses add column if not exists planting_recorded_at timestamptz;
alter table public.tender_responses add column if not exists planting_harvest_date date;

-- Droits de modification : l'acheteur ne touche qu'à sa décision et à son propre partage ; le producteur,
-- après l'acceptation, ne touche qu'à son partage et à la plantation.
create or replace function public.guard_tender_response() returns trigger
language plpgsql security definer set search_path to 'public' as $$
declare t record;
begin
  if auth.uid() is null or public.is_admin() then return new; end if;
  select buyer_id, status into t from public.tenders where id = new.tender_id;
  if tg_op = 'INSERT' then
    if t.status is distinct from 'open' then raise exception 'Cet appel d''offres est fermé.'; end if;
    if new.status is distinct from 'pending' then raise exception 'Une proposition ne peut pas être créée déjà acceptée.'; end if;
  else
    if new.tender_id is distinct from old.tender_id or new.producer_id is distinct from old.producer_id then raise exception 'Modification non autorisée.'; end if;
    if t.buyer_id = auth.uid() then
      if (to_jsonb(new) - 'status' - 'refusal_reason' - 'buyer_shares_phone') is distinct from (to_jsonb(old) - 'status' - 'refusal_reason' - 'buyer_shares_phone') then
        raise exception 'L''acheteur peut seulement accepter ou refuser la proposition, et partager son numéro.';
      end if;
      return new;
    end if;
    if new.status is distinct from old.status then raise exception 'Seul l''acheteur peut accepter ou refuser une proposition.'; end if;
    if old.status = 'accepted' then
      if (to_jsonb(new) - 'producer_shares_phone' - 'actual_planting_date') is distinct from (to_jsonb(old) - 'producer_shares_phone' - 'actual_planting_date') then
        raise exception 'Proposition acceptée : seuls le partage du numéro et la date de plantation peuvent changer.';
      end if;
      return new;
    end if;
    if old.status <> 'pending' then raise exception 'Proposition déjà traitée : elle ne peut plus être modifiée.'; end if;
  end if;
  if new.field_id is not null and not exists (select 1 from public.fields fi join public.farms f on f.id = fi.farm_id where fi.id = new.field_id and f.owner_id = auth.uid()) then raise exception 'Ce champ ne vous appartient pas.'; end if;
  if new.herd_id is not null and not exists (select 1 from public.herds h join public.farms f on f.id = h.farm_id where h.id = new.herd_id and f.owner_id = auth.uid()) then raise exception 'Ce troupeau ne vous appartient pas.'; end if;
  return new;
end $$;
revoke all on function public.guard_tender_response() from public, anon, authenticated;

-- Règles qui valent aussi pour un administrateur : personne ne consent à la place d'un autre,
-- et la plantation n'est enregistrée que par le producteur, une fois, avec une date plausible.
create or replace function public.tender_response_follow() returns trigger
language plpgsql security definer set search_path to 'public' as $$
declare t record; v_today date := (now() at time zone 'Africa/Douala')::date; v_cycle int; v_phone text;
begin
  if auth.uid() is null then return new; end if;
  select buyer_id into t from public.tenders where id = new.tender_id;

  if tg_op = 'INSERT' then
    new.actual_planting_date := null;
    new.planting_recorded_at := null;
    new.planting_harvest_date := null;
    new.buyer_shares_phone := false;
    if auth.uid() is distinct from new.producer_id then new.producer_shares_phone := false; end if;
  else
    new.planting_recorded_at := old.planting_recorded_at;
    new.planting_harvest_date := old.planting_harvest_date;
    if new.producer_shares_phone is distinct from old.producer_shares_phone and auth.uid() is distinct from old.producer_id then
      raise exception 'Seul le producteur peut choisir de montrer son numéro.';
    end if;
    if new.buyer_shares_phone is distinct from old.buyer_shares_phone then
      if auth.uid() is distinct from t.buyer_id then raise exception 'Seul l''acheteur peut choisir de montrer son numéro.'; end if;
      if new.buyer_shares_phone and new.status <> 'accepted' then raise exception 'Le numéro se partage après l''acceptation.'; end if;
    end if;
    if new.actual_planting_date is distinct from old.actual_planting_date then
      if auth.uid() is distinct from old.producer_id then raise exception 'Seul le producteur enregistre la plantation.'; end if;
      if old.actual_planting_date is not null then raise exception 'La date de plantation est déjà enregistrée : elle ne peut plus être changée.'; end if;
      if old.status <> 'accepted' then raise exception 'La plantation s''enregistre après l''acceptation de la proposition.'; end if;
      if new.field_id is null then raise exception 'La plantation concerne seulement un champ.'; end if;
      if new.actual_planting_date is null or new.actual_planting_date > v_today or new.actual_planting_date < v_today - 730 then
        raise exception 'Indiquez une date de plantation réelle : aujourd''hui ou avant, depuis deux ans au plus.';
      end if;
      select c.cycle_days into v_cycle from public.fields fi join public.crops c on c.id = fi.crop_id where fi.id = new.field_id;
      new.planting_recorded_at := now();
      new.planting_harvest_date := case when v_cycle > 0 then new.actual_planting_date + v_cycle end;
    end if;
  end if;

  -- Un partage demande un numéro enregistré sur le profil.
  if (new.producer_shares_phone and (tg_op = 'INSERT' or not old.producer_shares_phone))
     or (tg_op = 'UPDATE' and new.buyer_shares_phone and not old.buyer_shares_phone) then
    select btrim(coalesce(p.phone, '')) into v_phone from public.profiles p where p.id = auth.uid();
    if coalesce(v_phone, '') = '' then raise exception 'Ajoutez d''abord votre numéro de téléphone dans « Profil ».'; end if;
  end if;
  return new;
end $$;
revoke all on function public.tender_response_follow() from public, anon, authenticated;
do $$ begin
  if not exists (select 1 from pg_trigger where tgname = 'c_tender_response_follow' and tgrelid = 'public.tender_responses'::regclass) then
    create trigger c_tender_response_follow before insert or update on public.tender_responses for each row execute function public.tender_response_follow();
  end if;
end $$;

-- Le nom et le numéro de l'autre partie ne sortent que d'ici : proposition acceptée ET accord donné.
-- La règle de lecture des profils (soi-même ou administrateur) ne change pas.
create or replace function public.tender_contacts()
returns table (response_id uuid, name text, phone text)
language sql stable security definer set search_path to 'public' as $$
  select r.id, p.full_name, p.phone
    from public.tender_responses r
    join public.tenders t on t.id = r.tender_id
    join public.profiles p on p.id = case when r.producer_id = auth.uid() then t.buyer_id else r.producer_id end
   where r.status = 'accepted'
     and ((r.producer_id = auth.uid() and r.buyer_shares_phone) or (t.buyer_id = auth.uid() and r.producer_shares_phone));
$$;
revoke all on function public.tender_contacts() from public, anon;
grant execute on function public.tender_contacts() to authenticated;

-- Notifications. « Réf. xxxxxxxx. » (début de l'identifiant de la proposition) permet d'ouvrir la bonne carte.
create or replace function public.notify_tender_response_decision() returns trigger
language plpgsql security definer set search_path to 'public' as $$
begin
  if new.status is distinct from old.status and new.status in ('accepted','rejected') then
    insert into public.notifications(user_id,title,body,type) values(new.producer_id,
      case when new.status='accepted' then 'Proposition acceptée' else 'Proposition refusée' end,
      case when new.status='accepted' then 'Votre proposition a été acceptée par l''acheteur. Ouvrez-la pour la mise en relation.'
           else 'Votre proposition a été refusée par l''acheteur.' || coalesce(' Motif : ' || rtrim(new.refusal_reason, ' .') || '.', '') end
      || case when new.herd_id is not null then ' (élevage)' else '' end || ' Réf. ' || left(new.id::text, 8) || '.', 'commercial');
  end if;
  return new;
end $$;
revoke all on function public.notify_tender_response_decision() from public, anon, authenticated;

create or replace function public.notify_tender_follow() returns trigger
language plpgsql security definer set search_path to 'public' as $$
declare t record; v_crop text; v_body text; v_ref text := ' Réf. ' || left(new.id::text, 8) || '.';
  v_sector text := case when new.herd_id is not null then ' (élevage)' else '' end;
begin
  if new.is_demo or new.status <> 'accepted' then return new; end if;
  begin
    select tn.buyer_id, tn.crop_id, tn.delivery_from, tn.delivery_to, tn.tolerance_days into t from public.tenders tn where tn.id = new.tender_id;

    if new.actual_planting_date is not null and old.actual_planting_date is null then
      select name into v_crop from public.crops where id = t.crop_id;
      v_body := coalesce(v_crop, 'Culture') || ' : plantation le ' || to_char(new.actual_planting_date, 'DD/MM/YYYY') || '.'
        || coalesce(' Récolte estimée : ' || to_char(new.planting_harvest_date, 'DD/MM/YYYY') || '.', '')
        || case when new.planting_harvest_date > coalesce(t.delivery_to, t.delivery_from) + coalesce(t.tolerance_days, 0)
                then ' Attention : après la date limite de votre appel.' else '' end;
      insert into public.notifications(user_id,title,body,type) values (t.buyer_id, 'Plantation enregistrée', v_body || v_ref, 'commercial');
    end if;

    if new.producer_shares_phone and not old.producer_shares_phone then
      v_body := 'Le producteur a partagé son numéro pour votre appel d''offres.' || v_sector || v_ref;
      insert into public.notifications(user_id,title,body,type)
        select t.buyer_id, 'Numéro partagé', v_body, 'commercial'
         where not exists (select 1 from public.notifications n where n.user_id = t.buyer_id and n.title = 'Numéro partagé' and n.body = v_body and n.created_at > now() - interval '24 hours');
    end if;
    if new.buyer_shares_phone and not old.buyer_shares_phone then
      v_body := 'L''acheteur a partagé son numéro pour votre proposition acceptée.' || v_sector || v_ref;
      insert into public.notifications(user_id,title,body,type)
        select new.producer_id, 'Numéro partagé', v_body, 'commercial'
         where not exists (select 1 from public.notifications n where n.user_id = new.producer_id and n.title = 'Numéro partagé' and n.body = v_body and n.created_at > now() - interval '24 hours');
    end if;
  exception when others then
    raise warning 'notification après acceptation : %', sqlerrm;
  end;
  return new;
end $$;
revoke all on function public.notify_tender_follow() from public, anon, authenticated;
do $$ begin
  if not exists (select 1 from pg_trigger where tgname = 'on_tender_response_follow' and tgrelid = 'public.tender_responses'::regclass) then
    create trigger on_tender_response_follow after update on public.tender_responses for each row execute function public.notify_tender_follow();
  end if;
end $$;
