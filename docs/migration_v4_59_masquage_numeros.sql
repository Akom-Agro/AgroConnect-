-- Lot duly-141 / V4-59 : les numéros ne circulent plus avant qu'une avance soit payée.
-- 1. Le vendeur / partenaire ne lit une commande (donc son téléphone et son adresse) qu'après un paiement.
-- 2. Plus de partage direct des numéros après un appel d'offres : le modérateur (DulyAgrivia) fait le lien.
-- 3. Les numéros, adresses e-mail et liens WhatsApp / Telegram écrits dans les textes d'annonce sont masqués.
-- Additif et idempotent (aucune donnée de commande supprimée).

-- 1. Lecture des commandes ----------------------------------------------------------------
alter policy market_orders_select on public.market_orders using (
  buyer_id = auth.uid() or public.is_admin()
  or (seller_id = auth.uid() and (paid_at is not null or deposit_paid_at is not null or payment_status <> 'a_payer')));
alter policy coop_orders_select on public.coop_orders using (
  buyer_id = auth.uid() or public.is_admin()
  or (seller_id = auth.uid() and (paid_at is not null or deposit_paid_at is not null or payment_status <> 'a_payer')));
alter policy shop_orders_select on public.shop_orders using (
  buyer_id = auth.uid() or public.is_admin()
  or (partner_id = auth.uid() and (paid_at is not null or payment_status <> 'a_payer')));

-- 2. Appels d'offres : fin du partage direct -----------------------------------------------
update public.tender_responses set producer_shares_phone = false, buyer_shares_phone = false
 where producer_shares_phone or buyer_shares_phone;

create or replace function public.tender_response_follow() returns trigger
language plpgsql security definer set search_path to 'public' as $$
declare v_today date := (now() at time zone 'Africa/Douala')::date; v_cycle int;
begin
  -- Les anciennes cases de partage restent en base mais ne peuvent plus être cochées.
  new.producer_shares_phone := false;
  new.buyer_shares_phone := false;
  if auth.uid() is null then return new; end if;

  if tg_op = 'INSERT' then
    new.actual_planting_date := null;
    new.planting_recorded_at := null;
    new.planting_harvest_date := null;
  else
    new.planting_recorded_at := old.planting_recorded_at;
    new.planting_harvest_date := old.planting_harvest_date;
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
  return new;
end $$;
revoke all on function public.tender_response_follow() from public, anon, authenticated;

-- L'ancienne fonction de lecture des numéros ne renvoie plus rien (une page non actualisée reste sans erreur).
create or replace function public.tender_contacts()
returns table (response_id uuid, name text, phone text)
language sql stable security definer set search_path to 'public' as $$
  select null::uuid, null::text, null::text where false;
$$;
revoke all on function public.tender_contacts() from public, anon;
grant execute on function public.tender_contacts() to authenticated;

create or replace function public.notify_tender_response_decision() returns trigger
language plpgsql security definer set search_path to 'public' as $$
declare v_tail text;
begin
  if new.status is distinct from old.status and new.status in ('accepted','rejected') then
    v_tail := case when new.herd_id is not null then ' (élevage)' else '' end || ' Réf. ' || left(new.id::text, 8) || '.';
    insert into public.notifications(user_id,title,body,type) values(new.producer_id,
      case when new.status='accepted' then 'Proposition acceptée' else 'Proposition refusée' end,
      case when new.status='accepted' then 'Votre proposition a été acceptée par l''acheteur. DulyAgrivia fait la mise en relation.'
           else 'Votre proposition a été refusée par l''acheteur.' || coalesce(' Motif : ' || rtrim(new.refusal_reason, ' .') || '.', '') end
      || v_tail, 'commercial');
    if new.status = 'accepted' and not new.is_demo then
      begin
        insert into public.notifications(user_id,title,body,type)
          select p.id, 'Mise en relation à faire', 'Une proposition vient d''être acceptée : contactez l''acheteur et le producteur.' || v_tail, 'commercial'
            from public.profiles p where p.role = 'super_admin';
      exception when others then raise warning 'notification au modérateur : %', sqlerrm;
      end;
    end if;
  end if;
  return new;
end $$;
revoke all on function public.notify_tender_response_decision() from public, anon, authenticated;

-- 3. Contacts écrits dans les textes d'annonce ----------------------------------------------
create or replace function public.mask_contacts(p text) returns text
language sql immutable set search_path to 'public' as $$
  select regexp_replace(regexp_replace(regexp_replace(p,
    -- liens de messagerie
    '(https?://)?(www\.)?(wa\.me|api\.whatsapp\.com|chat\.whatsapp\.com|t\.me)/[^\s]*', '[masqué]', 'gi'),
    -- adresses e-mail
    '[[:alnum:]._%+-]+@[[:alnum:].-]+\.[[:alpha:]]{2,}', '[masqué]', 'g'),
    -- numéros : avec indicatif (+… ou 00…), ou mobile camerounais de 9 chiffres ; les montants et quantités restent.
    '((\+|(?<![0-9])00)[\s]?[1-9]([\s.()-]{0,2}[0-9]){7,13}|(?<![0-9])(237[\s.-]?)?6[\s.-]?[256789]([\s.-]?[0-9]){7})(?![0-9])(?![\s]?(fcfa|xaf|frs?|francs|kg|tonnes?)\y)',
    '[masqué]', 'gi');
$$;
revoke all on function public.mask_contacts(text) from public, anon, authenticated;

-- Les colonnes à masquer sont les arguments du déclencheur. Un texte non modifié n'est pas retouché.
create or replace function public.mask_contact_fields() returns trigger
language plpgsql security definer set search_path to 'public' as $$
declare col text; n jsonb; o jsonb; patch jsonb := '{}'::jsonb;
begin
  if auth.uid() is null then return new; end if;
  n := to_jsonb(new);
  if tg_op = 'UPDATE' then o := to_jsonb(old); end if;
  foreach col in array tg_argv loop
    if n ->> col is null then continue; end if;
    if tg_op = 'UPDATE' and (n ->> col) is not distinct from (o ->> col) then continue; end if;
    if public.mask_contacts(n ->> col) is distinct from n ->> col then
      patch := patch || jsonb_build_object(col, public.mask_contacts(n ->> col));
    end if;
  end loop;
  if patch <> '{}'::jsonb then new := jsonb_populate_record(new, patch); end if;
  return new;
end $$;
revoke all on function public.mask_contact_fields() from public, anon, authenticated;

do $$
declare r record; cols text;
begin
  for r in select * from (values
      ('market_listings', array['product_name','note','locality']),
      ('tenders', array['description','price_note','delivery_zone','preferred_unit']),
      ('tender_responses', array['note','refusal_reason']),
      ('cooperative_offers', array['title','description']),
      ('shop_products', array['name','description'])
    ) as v(tbl, wanted)
  loop
    select string_agg(quote_literal(c.column_name), ',') into cols
      from information_schema.columns c where c.table_schema = 'public' and c.table_name = r.tbl and c.column_name = any(r.wanted);
    if cols is not null and not exists (select 1 from pg_trigger where tgname = 'a_mask_contacts' and tgrelid = ('public.' || r.tbl)::regclass) then
      execute format('create trigger a_mask_contacts before insert or update on public.%I for each row execute function public.mask_contact_fields(%s)', r.tbl, cols);
    end if;
  end loop;
end $$;
