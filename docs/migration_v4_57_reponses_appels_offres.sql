-- V4-57 (lot duly-139) : réponses aux appels d'offres (cahier des charges §8, maquette 15-16).
-- Culture du champ contrôlée, date de récolte comparée à la date demandée (+ tolérance), motif de refus facultatif.
-- Idempotent. Les lignes déjà en base ne sont pas recontrôlées.

alter table public.tender_responses add column if not exists field_harvest_date date;
alter table public.tender_responses add column if not exists refusal_reason text;

do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'len_v457_refusal_reason') then
    alter table public.tender_responses add constraint len_v457_refusal_reason check (refusal_reason is null or char_length(refusal_reason) <= 300);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'chk_v457_periode') then
    alter table public.tenders add constraint chk_v457_periode check (delivery_from is null or delivery_to is null or delivery_to >= delivery_from) not valid;
  end if;
end $$;

-- L'acheteur ne peut changer que la décision et son motif (le reste de la proposition est au producteur).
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
      if (to_jsonb(new) - 'status' - 'refusal_reason') is distinct from (to_jsonb(old) - 'status' - 'refusal_reason') then raise exception 'L''acheteur peut seulement accepter ou refuser la proposition.'; end if;
      return new;
    end if;
    if new.status is distinct from old.status then raise exception 'Seul l''acheteur peut accepter ou refuser une proposition.'; end if;
    if old.status <> 'pending' then raise exception 'Proposition déjà traitée : elle ne peut plus être modifiée.'; end if;
  end if;
  if new.field_id is not null and not exists (select 1 from public.fields fi join public.farms f on f.id = fi.farm_id where fi.id = new.field_id and f.owner_id = auth.uid()) then raise exception 'Ce champ ne vous appartient pas.'; end if;
  if new.herd_id is not null and not exists (select 1 from public.herds h join public.farms f on f.id = h.farm_id where h.id = new.herd_id and f.owner_id = auth.uid()) then raise exception 'Ce troupeau ne vous appartient pas.'; end if;
  return new;
end $$;
revoke all on function public.guard_tender_response() from public, anon, authenticated;

create or replace function public.tender_response_fit() returns trigger
language plpgsql security definer set search_path to 'public' as $$
declare t record; v_crop uuid; v_type uuid; v_planting date; v_cycle int; v_harvest date; v_max date;
begin
  if auth.uid() is null then return new; end if;
  select buyer_id, crop_id, livestock_type_id, delivery_from, delivery_to, tolerance_days into t from public.tenders where id = new.tender_id;

  if tg_op = 'UPDATE' then
    new.field_harvest_date := old.field_harvest_date;
    if new.refusal_reason is distinct from old.refusal_reason then
      new.refusal_reason := nullif(btrim(new.refusal_reason), '');
      if new.refusal_reason is not null and (new.status <> 'rejected' or not (t.buyer_id = auth.uid() or public.is_admin())) then
        raise exception 'Seul l''acheteur peut donner le motif d''un refus.';
      end if;
    end if;
    if new.status <> 'rejected' then new.refusal_reason := null; end if;
    if new.estimated_harvest_date is not distinct from old.estimated_harvest_date
       and new.field_id is not distinct from old.field_id and new.herd_id is not distinct from old.herd_id then
      return new;
    end if;
  else
    new.refusal_reason := null;
    new.field_harvest_date := null;
  end if;

  if new.is_demo and public.is_admin() then return new; end if;

  if new.field_id is not null then
    select fi.crop_id, fi.planting_date, c.cycle_days into v_crop, v_planting, v_cycle
      from public.fields fi left join public.crops c on c.id = fi.crop_id where fi.id = new.field_id;
    if t.crop_id is null or v_crop is distinct from t.crop_id then raise exception 'Ce champ ne porte pas la culture demandée.'; end if;
    select h.estimated_date into v_harvest from public.harvest_forecasts h where h.field_id = new.field_id order by h.created_at desc limit 1;
    if v_harvest is null and v_planting is not null and v_cycle > 0 then v_harvest := v_planting + v_cycle; end if;
  else
    select h.livestock_type_id into v_type from public.herds h where h.id = new.herd_id;
    if t.livestock_type_id is null or v_type is distinct from t.livestock_type_id then raise exception 'Ce troupeau n''est pas de l''espèce demandée.'; end if;
    select h.estimated_date into v_harvest from public.harvest_forecasts h where h.herd_id = new.herd_id order by h.created_at desc limit 1;
  end if;
  new.field_harvest_date := v_harvest;

  v_max := coalesce(t.delivery_to, t.delivery_from) + coalesce(t.tolerance_days, 0);
  if v_max is not null then
    if new.estimated_harvest_date is null then raise exception 'Indiquez la date de récolte estimée.'; end if;
    if new.estimated_harvest_date > v_max then
      raise exception 'La date annoncée arrive après la date limite de l''acheteur (%).', to_char(v_max, 'DD/MM/YYYY');
    end if;
    if v_harvest > v_max then
      raise exception 'D''après votre champ, la récolte est prévue le %, après la date limite (%). Si cette date est fausse, corrigez la prévision sur la page du champ.', to_char(v_harvest, 'DD/MM/YYYY'), to_char(v_max, 'DD/MM/YYYY');
    end if;
  end if;
  return new;
end $$;
revoke all on function public.tender_response_fit() from public, anon, authenticated;
do $$ begin
  if not exists (select 1 from pg_trigger where tgname = 'b_tender_response_fit' and tgrelid = 'public.tender_responses'::regclass) then
    create trigger b_tender_response_fit before insert or update on public.tender_responses for each row execute function public.tender_response_fit();
  end if;
end $$;

-- Le producteur reçoit le motif avec le refus.
create or replace function public.notify_tender_response_decision() returns trigger
language plpgsql security definer set search_path to 'public' as $$
begin
  if new.status is distinct from old.status and new.status in ('accepted','rejected') then
    insert into public.notifications(user_id,title,body,type) values(new.producer_id,
      case when new.status='accepted' then 'Proposition acceptée' else 'Proposition refusée' end,
      case when new.status='accepted' then 'Votre proposition a été acceptée par l''acheteur.'
           else 'Votre proposition a été refusée par l''acheteur.' || coalesce(' Motif : ' || new.refusal_reason, '') end,'commercial');
  end if;
  return new;
end $$;

-- Correction : l'application calculait la date de récolte un jour trop tôt (décalage horaire).
-- Seules les prévisions automatiques qui ont exactement ce décalage sont corrigées.
update public.harvest_forecasts h set estimated_date = h.estimated_date + 1
from public.fields f join public.crops c on c.id = f.crop_id
where h.field_id = f.id and h.status <> 'corrige_producteur' and h.estimated_date = f.planting_date + c.cycle_days - 1;
